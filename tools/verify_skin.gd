extends SceneTree
## Read positions back from the same deformation code used for the visible surface.
## No images or readbacks belong in timed crowd measurements.
const Renderer := BTHumanoids.Body.Human
const Binding := Renderer.Binding
const Model := Binding.Model
const Volume := preload("joint_volume.gd")
const PROBE := preload("read_skin.gdshader")
const MAX_MM := 15.
const RMS_MM := 3.
var camera := Camera3D.new()
var dots := MeshInstance3D.new()
var stats := {}
var contacts := {}
var volume := {}
var dimensions := []
var detail_vertices := []


func _initialize():
	run.call_deferred()


func configure():
	root.content_scale_size = Vector2i(256, 160)
	root.size = root.content_scale_size
	root.msaa_3d = Viewport.MSAA_DISABLED
	camera.position = Vector3(0., 1., 3.)
	root.add_child(camera)
	root.add_child(dots)


func prepare(reader: Renderer, panels := false):
	var data := reader.data
	var coords := PackedVector2Array()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var vertices := PackedVector3Array()
	var source := data.meshes[0].surface_get_arrays(0)
	for slot in source[Mesh.ARRAY_TEX_UV2]:
		coords.append(slot)
		coords.append(slot)
	if panels:
		var pattern: PackedByteArray = source[Mesh.ARRAY_CUSTOM0]
		var pairs := PackedByteArray()
		pairs.resize(pattern.size() * 2)
		for i in range(0, pattern.size(), 4):
			var sample := pattern.decode_u32(i)
			pairs.encode_u32(2 * i, sample)
			pairs.encode_u32(2 * i + 4, sample)
		arrays[Mesh.ARRAY_CUSTOM0] = pairs
	vertices.resize(coords.size())
	dots.custom_aabb = reader.custom_aabb
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV2] = coords
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arrays)
	dots.mesh = mesh
	reader.material.shader = PROBE
	reader.material.set_shader_parameter("inspect_panels", panels)
	reader.material.set_shader_parameter("corrections", data.corrections)
	reader.material.set_shader_parameter("rows", data.rows)
	dots.material_override = reader.material
	detail_vertices.clear()
	for shape in data.meshes:
		var surface := shape.surface_get_arrays(0)
		var ids := PackedByteArray()
		ids.resize(coords.size() / 2)
		for index in surface[Mesh.ARRAY_INDEX]:
			ids[roundi(surface[Mesh.ARRAY_TEX_UV2][index].x)] = 1
		detail_vertices.append(ids)


func read_points(count: int) -> PackedVector3Array:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var data := image.get_data()
	var points := PackedVector3Array()
	points.resize(count)
	for i in count:
		var j := i * 6
		var a := Vector3(data[j], data[j + 1], data[j + 2])
		var b := Vector3(data[j + 3], data[j + 4], data[j + 5])
		points[i] = ((a - Vector3.ONE * 128.) * 256. + b) / 16.
	return points


func record(key: String, value: float, label: String):
	if not contacts.has(key) or contacts[key].mm < value:
		contacts[key] = {"mm": value, "sample": label}


func compare(skin: Model, pose: Dictionary, phase: float, points: PackedVector3Array, label: String):
	var binding := Binding.new(skin)
	for bone in Binding.BONES:
		var region: String = Binding.NAMES[bone if bone < 3 else 3 + (bone - 3) % Binding.SIDE]
		var key := ("lift " if pose.has("box") else "walk ") + region
		var metrics: Dictionary = stats.get(key, {"squares": 0., "count": 0, "max_mm": 0.})
		var peak: float = metrics.max_mm
		var worst := -1
		var sum := 0.
		for i in range(binding.starts[bone], binding.starts[bone + 1]):
			var distance := skin.points[i].distance_to(points[i])
			if distance > peak:
				peak = distance
				worst = i
			sum += distance * distance
		if worst >= 0:
			metrics.max_mm = peak
			metrics.worst = "%s vertex %d" % [label, worst]
		metrics.squares += sum
		metrics.count += binding.starts[bone + 1] - binding.starts[bone]
		stats[key] = metrics
	for side in 2:
		for joint in ["knee", "elbow"]:
			var start := 3 + side * Binding.SIDE
			var ring := binding.starts[start + (1 if joint == "knee" else 6)]
			var expected := Volume.measure(skin.points, ring)
			var measured := Volume.measure(points, ring)
			var error := 100. * absf(measured - expected) / expected
			var key: String = ("lift " if pose.has("box") else "walk ") + joint
			if not volume.has(key) or error > volume[key].percent:
				volume[key] = {"percent": error, "side": side, "sample": label,
					"reference_ml": expected / 1000., "measured_ml": measured / 1000.}
		var sole := skin.soles[side]
		var palm := skin.palms[side]
		for detail in 3:
			var on_mesh: PackedByteArray = detail_vertices[detail]
			var name := ["close", "medium", "far"][detail] as String
			var low := INF
			for i in range(sole.x, sole.y):
				if on_mesh[i]:
					low = minf(low, points[i].y)
			record(name + " penetration", maxf(0., -low), label)
			if pose.has("box") or fposmod(phase + side * .5, 1.) <= .60:
				record(name + " sole", absf(low), label)
			if pose.has("box"):
				var grip: Vector3 = pose.sides[side].hand * 1000.
				var radius := INF
				for i in range(palm.x, palm.y):
					if on_mesh[i]:
						var p := (points[i] - grip) / skin.unit
						if absf(p.z) <= Model.Grip.HALF_LENGTH:
							radius = minf(radius, Vector2(p.x, p.y).length())
				record(name + " grip", absf(radius - Model.Grip.RADIUS), label)


func run():
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Use GL Compatibility and pass -- OUTPUT.json [COUNT] [SAMPLES] [limits]")
		quit(1)
		return
	configure()
	var count := args[1].to_int() if args.size() > 1 else 6
	var frames := args[2].to_int() if args.size() > 2 else 48
	for i in count:
		var id := "port/%02d" % i
		var person := Seedpath.create(2857927792).child("person", id)
		var overrides := {}
		if args.size() > 3 and args[3] == "limits":
			overrides = preload("res://tests/profile_limits.gd").sample(1. if i % 2 else -1.)
		var rig := Model.Motion.new(person, i % 6, 1 + i % 2, overrides)
		var skin := Model.new(rig, Color.WHITE)
		# Sample the same proximal thigh section on each actual, varied bind.
		var circumference := 0.
		var base := (skin.leg.hip_ring + 16) * Model.N
		for j in Model.N:
			circumference += skin.leg.rest[base + j].distance_to(skin.leg.rest[base + (j + 1) % Model.N])
		dimensions.append({"id": id, "build": Model.Motion.TYPES[rig.type][0],
			"shoulder_mm": rig.span * 1000., "leg_mm": rig.legs * 1000., "thigh_mm": circumference})
		var reader := Renderer.new(Renderer.Geometry.new(Renderer.Bake.new(rig)), skin.unit)
		prepare(reader)
		for lift in [false, true]:
			for j in frames:
				var t := (j + .37) / frames * (.5 if lift else 1.)
				var pose := rig.lift(t) if lift else rig.walk(t)
				skin.pose(pose, true)
				reader.apply(pose, t, false, skin.unit)
				var points := await read_points(skin.points.size())
				if points[0].distance_to(skin.points[0]) > 1.:
					printerr("Bad readback at ", t, " measured ", points[0], " intended ", skin.points[0])
					reader.free()
					quit(1)
					return
				compare(skin, pose, t, points, "%s %s %.6f" % [id, "lift" if lift else "walk", t])
		reader.free()
		print("Read back ", id)
	var valid := true
	for key in stats:
		var m: Dictionary = stats[key]
		m.rms_mm = sqrt(m.squares / m.count)
		valid = valid and m.max_mm < MAX_MM and m.rms_mm < RMS_MM
		m.erase("squares")
	for key in contacts:
		var tolerance := .5 if key.ends_with("grip") else 1.
		valid = valid and contacts[key].mm < tolerance
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify({"regions": stats, "contacts": contacts,
		"joint_volume": volume, "dimensions": dimensions,
		"people": count, "limits": args.size() > 3 and args[3] == "limits", "samples_per_motion": frames, "renderer": RenderingServer.get_video_adapter_name()}, "  "))
	file.close()
	print(JSON.stringify(contacts))
	quit(0 if valid else 1)
