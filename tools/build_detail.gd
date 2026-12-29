extends SceneTree
## Simplification needs the editor's mesh optimizer. Store only original indices.
const Model := preload("res://addons/btbodies/human/body.gd")


func _initialize():
	var person := Seedpath.create(2857927792).child("person", "port/00")
	var rig := Model.Motion.new(person, 0)
	var skin := Model.new(rig, Color.WHITE)
	# Mark representative pad contacts through heel strike and push-off.
	var anchors := {}
	for phase in [0., .43, .57, .60]:
		for side in 2:
			skin.pose(rig.walk(phase + .5 * side), true)
			var bounds := skin.soles[side]
			var lowest := bounds.x
			for id in range(bounds.x, bounds.y):
				if skin.points[id].y < skin.points[lowest].y:
					lowest = id
			anchors[lowest] = true
	var lift := rig.lift(.5)
	skin.pose(lift, true)
	for side in 2:
		var grip: Vector3 = lift.sides[side].hand * 1000.
		var palm := skin.palms[side]
		# Preserve separated contact pads on each side of the bar.
		var pads := {}
		for id in range(palm.x, palm.y):
			var p := (skin.points[id] - grip) / skin.unit
			var radial := Vector2(p.x, p.y)
			if absf(p.z) > Model.Grip.HALF_LENGTH or radial.length() > Model.Grip.RADIUS + .16:
				continue
			var sector := floori(radial.angle() / (PI / 2.))
			if not pads.has(sector):
				pads[sector] = id
		for pad in pads.values():
			anchors[pad] = true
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
	quit(ResourceSaver.save(layout, "res://addons/btbodies/human/detail.res", ResourceSaver.FLAG_COMPRESS))
