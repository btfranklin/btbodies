extends "verify_skin.gd"
## Read back deformed skin and footwear, then sample the actual rigid foot meshes.
const Steps := preload("res://addons/bthumanoids/steps.gd")
const Machine := preload("res://addons/bthumanoids/machine.gd")
const Extremities := preload("res://addons/bthumanoids/extremities.gd")
const Shoes := preload("res://addons/bthumanoids/wear/accessories.gd")
const SHOE_PROBE := preload("read_shoe.gdshader")
const LABELS := ["close", "medium", "far"]
const PITCHES := [-.53, -.17, 0., .22]
const MAX_PENETRATION_MM := 2.
const MAX_GAP_MM := 1.


func stance(rig: Model.Motion, pitch: float) -> Dictionary:
	var pose := rig.stand()
	pose.action = &"travel"
	for side in 2:
		var sign := 2. * side - 1.
		# The two feet straddle a seam between independently oriented supports.
		var axes := Basis(Vector3.FORWARD, sign * .24) * Basis(Vector3.RIGHT, sign * .17)
		axes *= Basis(Vector3.UP, sign * .35)
		var limb: Dictionary = pose.sides[side]
		var center := Vector3(sign * rig.track * .5, sign * .04, sign * .05)
		var foot := Steps.sole(rig, Vector3.ZERO, 0., pitch, -minf(0., pitch) * .65, true)
		for key in [&"heel", &"ball", &"toe", &"ankle"]:
			limb[key] = center + axes * foot[key]
		limb.knee = Model.Motion.hinge(limb.hip, limb.ankle, axes.z, rig.thigh, rig.shin)
		limb.curl = .4
		limb.planted = true
		limb.foot_yaw = atan2(axes.z.x, axes.z.z)
		limb.foot_across = axes.x
		limb.support_y = center.y
		limb.support_normal = axes.y
		limb.pivot = center
	return pose


func measure_foot(label: String, kind: String, distance_mm: float):
	record(kind + " penetration", maxf(0., -distance_mm), label)
	record(kind + " gap", maxf(0., distance_mm), label)


func measure_skin(reader: Renderer, pose: Dictionary, label: String):
	reader.apply(pose, 0., false, 1.)
	var points := await read_points(detail_vertices[0].size())
	var slots: PackedVector2Array = reader.data.meshes[0].surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	for detail in 3:
		var used: PackedByteArray = detail_vertices[detail]
		for side in 2:
			var foot: Dictionary = pose.sides[side]
			var bone := 3 + Binding.SIDE * side
			var minimum := INF
			for slot in slots:
				if slot.y >= bone + 2 and slot.y <= bone + 4:
					var index := roundi(slot.x)
					if used[index]:
						minimum = minf(minimum, foot.support_normal.dot(points[index] - foot.pivot * 1000.))
			assert(is_finite(minimum))
			measure_foot(label + " side %d" % side, "skin " + LABELS[detail], minimum)


func shoe_points(shoe: MeshInstance3D) -> PackedVector3Array:
	var material := ShaderMaterial.new()
	material.shader = SHOE_PROBE
	for key in ["shin", "hinge", "ankle", "ball", "breadth", "calf", "height_scale", "sole_plane"]:
		material.set_shader_parameter(key, shoe.material_override.get_shader_parameter(key))
	var source := shoe.mesh.surface_get_arrays(0)
	var points := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in source[Mesh.ARRAY_VERTEX].size():
		var point: Vector3 = source[Mesh.ARRAY_VERTEX][i]
		var texel: Vector2 = source[Mesh.ARRAY_TEX_UV][i]
		points.append(point)
		points.append(point)
		uv.append(texel)
		uv.append(texel)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arrays)
	dots.mesh = mesh
	dots.material_override = material
	return await read_points(points.size() / 2)


func measure_rigid(machine: Machine, foot: Dictionary, detail: int, label: String, side: int):
	machine.level = detail
	for style in ["boot", "split", "tracks", "bone"]:
		machine.cursor = 0
		machine.machine = {"foot": style}
		if style == "bone":
			Extremities.foot(machine, foot, 2. * side - 1.)
		else:
			machine.foot(foot)
		var minimum := INF
		for i in machine.cursor:
			var piece: MeshInstance3D = machine.pool[i]
			var vertices: PackedVector3Array = piece.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for p in vertices:
				minimum = minf(minimum, foot.support_normal.dot(piece.transform * p - foot.pivot))
		measure_foot(label, "%s %s" % [style, LABELS[detail - 1]], minimum * 1000.)


func run():
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Use GL Compatibility and pass -- OUTPUT.json")
		quit(1)
		return
	configure()
	var generator := BTHumanoids.new()
	for i in 6:
		var id := "port/%02d" % i
		var person := Seedpath.create(2857927792).child("person", id)
		var body := generator.generate_body(person, BTHumanoids.Form.HUMAN, i, 1 + i % 2)
		var reader := body.human
		var rig := body.rig
		var shoes := Shoes.new(rig)
		var machine := Machine.new()
		machine.scale_unit = rig.height / 1.74
		for pitch: float in PITCHES:
			var pose := stance(rig, pitch)
			var label := "%s pitch %.2f" % [id, pitch]
			prepare(reader)
			await measure_skin(reader, pose, label)
			for detail in range(1, 4):
				for side in 2:
					var foot: Dictionary = pose.sides[side]
					var sample := label + " side %d" % side
					for kind in ["shoes", "boots"]:
						var shoe := shoes.feet[side]
						shoe.mesh = Shoes.Last.pattern(kind, detail)
						shoes.fit_foot(shoe, foot)
						var points := await shoe_points(shoe)
						var minimum := INF
						for p in points:
							var gap: float = foot.support_normal.dot(shoe.transform * (p * .001) - foot.pivot)
							minimum = minf(minimum, gap)
						measure_foot(sample, "%s %s" % [kind, LABELS[detail - 1]], minimum * 1000.)
					measure_rigid(machine, foot, detail, sample, side)
		machine.free()
		shoes.free()
		body.free()
		print("Checked planted soles for ", id)
	var valid := true
	for key in contacts:
		var limit := MAX_PENETRATION_MM if key.ends_with("penetration") else MAX_GAP_MM
		valid = valid and contacts[key].mm < limit
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(contacts, "  "))
	file.close()
	print("Support skin clearance ", "passed" if valid else "failed")
	quit(0 if valid else 1)
