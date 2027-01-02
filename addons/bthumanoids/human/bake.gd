extends RefCounted
## Prepare immutable local-space positions and normals. No rendering or nodes
## are needed to sample the corrected reference surface.
const Binding := preload("binding.gd")
const Model := Binding.Model
const DETAIL := preload("detail.res")
const WIDTH := 1024
var action := preload("action_skin.gd").new()
var binding: Binding
var image: Image
var rows: int
var arrays := []
var surfaces: Array[Array] = []
var sections := {}


func _init(rig: Model.Motion, stop: Semaphore = null):
	if stop and stop.try_wait():
		return
	var skin := Model.new(rig, Color(0., 0., 0., 0.))
	var stream := PackedByteArray()
	for index in Binding.WALK + Binding.LIFT:
		if stop and stop.try_wait():
			return
		var pose := Binding.sample_pose(rig, index)
		skin.pose(pose, true)
		var joints := Binding.frames(pose)
		var normals := skin.surface_normals()
		if not binding:
			binding = Binding.new(skin)
			rows = ceili(float(skin.points.size()) / WIDTH)
			if stop and stop.try_wait():
				return
			prepare_mesh(skin, normals)
		for field in [binding.localize(skin.points, joints, false), binding.localize(normals, joints, true)]:
			field.resize(rows * WIDTH)
			stream.append_array(field.to_byte_array())
	if stop and stop.try_wait():
		return
	var cycles := Image.create_from_data(WIDTH, stream.size() / (12 * WIDTH), false, Image.FORMAT_RGBF, stream)
	cycles.convert(Image.FORMAT_RGBAH)
	var rest := action.bake(skin, binding, WIDTH, rows)
	stream = cycles.get_data()
	stream.append_array(rest.get_data())
	image = Image.create_from_data(WIDTH, cycles.get_height() + rest.get_height(), false, Image.FORMAT_RGBAH, stream)


func prepare_mesh(skin: Model, normals: PackedVector3Array):
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = Transform3D.IDENTITY.scaled(Vector3.ONE * .001) * skin.points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var coords := PackedVector2Array()
	# Each panel inherits the skin's ordered section samples. Store the
	# circumferential direction instead of an angle so the seam interpolates
	# across the wrap, including on the simplified meshes.
	var pattern := PackedByteArray()
	var measures := PackedFloat32Array()
	measures.resize(30)
	# Use longitudinal coordinates for hems. A simplified triangle may
	# span several rings on either side of a fabric edge.
	var fabric := PackedVector2Array()
	var colors := skin.colors.duplicate()
	for bone in Binding.BONES:
		for id in range(binding.starts[bone], binding.starts[bone + 1]):
			coords.append(Vector2(id, bone))
			var section := (bone - 3) % Binding.SIDE
			var cuff := 12.
			var belt := -14.
			if bone < 3:
				var row := skin.uv[id].y
				belt = row - 25.
				if row <= 5.:
					belt = -20. - (5. - row)
				cuff = -14.
			elif section < 5:
				belt = minf(12., 4. + .42 * (id - binding.starts[bone - section]) / Model.N)
				if section == 0:
					var ring := skin.leg.hip_ring + (id - binding.starts[bone]) / Model.N
					cuff = (-skin.leg.rest[ring * Model.N].y / skin.unit - 151.) / 10.
			elif section < 7:
				var start := binding.starts[bone - (section - 5)]
				cuff = float((id - start) / Model.N - 10)
			var course := skin.uv[id].y
			if bone < 3:
				if course in [15., 21., 24., 28.]:
					var prev := id - 1 if skin.uv[id].x > 0. else id + Model.CHEST - 1
					measures[int(course)] += skin.points[id].distance_to(skin.points[prev]) * .001
			else:
				var first := bone - section
				if section < 2:
					course = (id - binding.starts[first]) / Model.N
				elif section == 5 or section == 6:
					course = (id - binding.starts[first + 5]) / Model.N
				elif section == 7:
					course = mini(18, (id - binding.starts[bone]) / Model.N)
			var angle := TAU * skin.uv[id].x / 16.
			pattern.append(roundi(127. * cos(angle)) + 127)
			pattern.append(roundi(127. * sin(angle)) + 127)
			pattern.append(roundi(course))
			pattern.append(int(bone >= 11))
			fabric.append(Vector2(belt, cuff))
			if colors[id].a == 1.:
				colors[id] = Color(0., 0., 0., 0.)
	sections = {"chest": measures[15], "waist": measures[21], "belt": measures[24], "hips": measures[28],
		"biceps": ring_length(skin.points, binding.starts[8] + 12 * Model.N),
		"wrist": ring_length(skin.points, binding.starts[10] - Model.N),
		"upper_leg": ring_length(skin.points, binding.starts[3] + 12 * Model.N)}
	sections.make_read_only()
	arrays[Mesh.ARRAY_CUSTOM0] = pattern
	arrays[Mesh.ARRAY_TEX_UV] = fabric
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV2] = coords
	arrays[Mesh.ARRAY_INDEX] = skin.indices
	surfaces = [arrays, simplified(DETAIL.get_meta("medium")), simplified(DETAIL.get_meta("far"))]


static func ring_length(points: PackedVector3Array, start: int) -> float:
	var perimeter := 0.
	for i in Model.N:
		perimeter += points[start + i].distance_to(points[start + (i + 1) % Model.N])
	return perimeter * .001


# Retain original atlas coordinates while dropping unused vertex attributes.
func simplified(order: PackedInt32Array) -> Array:
	var result := []
	result.resize(Mesh.ARRAY_MAX)
	var compact := PackedInt32Array()
	var source := PackedInt32Array()
	var remap := {}
	for id in order:
		if not remap.has(id):
			remap[id] = source.size()
			source.append(id)
		compact.append(remap[id])
	for field in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		var values = arrays[field].slice(0, source.size())
		for i in source.size():
			values[i] = arrays[field][source[i]]
		result[field] = values
	var pattern := PackedByteArray()
	pattern.resize(4 * source.size())
	var full: PackedByteArray = arrays[Mesh.ARRAY_CUSTOM0]
	for i in source.size():
		pattern.encode_u32(4 * i, full.decode_u32(4 * source[i]))
	result[Mesh.ARRAY_CUSTOM0] = pattern
	result[Mesh.ARRAY_INDEX] = compact
	return result


func meshes() -> Array[ArrayMesh]:
	var result: Array[ArrayMesh] = []
	for surface in surfaces:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
		result.append(mesh)
	return result
