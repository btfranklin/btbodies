extends SceneTree
## Simplification needs the editor's mesh optimizer. Store only original indices.
const Model := preload("res://addons/bthumanoids/human/body.gd")


func _initialize():
	var person := Seedpath.create(2857927792).child("person", "port/00")
	var rig := Model.Motion.new(person, 0)
	var skin := Model.new(rig, Color.WHITE)
	# Mark representative pad contacts through heel strike and push-off.
	var anchors := {}
	for phase in [0., .43, .57, .60]:
		for side in 2:
			skin.pose(rig.walk(phase + .5 * side), true)
			mark_sole(anchors, skin, skin.soles[side])
	# Sample both ends of the hand proportion range. A pad that rests on
	# the handle for long fingers may sit off it for short fingers.
	for span in [-1., 1.]:
		var grip_rig := Model.Motion.new(person, 0, Model.Motion.Pelvis.GENERATED, {
			"hand_span": span, "finger_length": -span, "finger_taper": span
		})
		var hand := Model.new(grip_rig, Color.WHITE)
		var lift := grip_rig.lift(.5)
		hand.pose(lift, true)
		for side in 2:
			mark_grip(anchors, hand, lift.sides[side].hand * 1000., side)
	skin.pose(rig.walk(.22), true)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	# Make the boundaries expensive to collapse during simplification.
	# Only the resulting indices ship. All levels use the original positions.
	var guide := skin.points.duplicate()
	var normals := skin.surface_normals()
	for i in guide.size():
		if anchors.has(i):
			guide[i] += normals[i] * 100.
		elif skin.colors[i] == Model.HEM or skin.colors[i] == Model.TRIM:
			guide[i] += normals[i] * 24.
	arrays[Mesh.ARRAY_VERTEX] = guide
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = skin.indices
	var mesh := ImporterMesh.new()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.generate_lods(25., 180., [])
	if mesh.get_surface_lod_count(0) < 5 or mesh.get_surface_arrays(0)[0] != guide:
		printerr("Need the editor build with mesh simplification and unchanged vertex indices.")
		quit(1)
		return
	var layout := Resource.new()
	for key in ["medium", "far"]:
		var level := 2 if key == "medium" else 4
		var indices := mesh.get_surface_lod_indices(0, level)
		layout.set_meta(key, indices)
		print(key, " triangles ", indices.size() / 3)
	quit(ResourceSaver.save(layout, "res://addons/bthumanoids/human/detail.res", ResourceSaver.FLAG_COMPRESS))


func mark_sole(anchors: Dictionary, skin: Model, bounds: Vector2i):
	var lowest := bounds.x
	for id in range(bounds.x, bounds.y):
		if skin.points[id].y < skin.points[lowest].y:
			lowest = id
	anchors[lowest] = true
	# Distribute support across the pad. Several vertices can meet
	# the floor at once, especially around the rounded toe tip.
	var first := lowest
	var last := lowest
	for id in range(bounds.x, bounds.y):
		var point := skin.points[id]
		if point.y > skin.points[lowest].y + .15 * skin.unit:
			continue
		if point.z < skin.points[first].z:
			first = id
		if point.z > skin.points[last].z:
			last = id
	anchors[first] = true
	anchors[last] = true


func mark_grip(anchors: Dictionary, skin: Model, grip: Vector3, side: int):
	var start := skin.palms[side].x
	for digit in 5:
		var tip := skin.digit_tips[side * 10 + 5 + digit]
		var pads := {}
		# Preserve opposing contacts around the bar for each finger as
		# well as the thumb. The first interval also includes the palm.
		for id in range(start, tip + 1):
			var p := (skin.points[id] - grip) / skin.unit
			var radial := Vector2(p.x, p.y)
			var gap := radial.length() - Model.Grip.RADIUS
			if absf(p.z) > Model.Grip.HALF_LENGTH or gap > .16:
				continue
			var sector := floori(radial.angle() / (PI / 2.))
			if not pads.has(sector) or gap < pads[sector].gap:
				pads[sector] = {"id": id, "gap": gap}
		for pad in pads.values():
			anchors[pad.id] = true
		start = tip + 1
