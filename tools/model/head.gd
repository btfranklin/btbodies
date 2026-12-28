extends SceneTree
## Run from a BTFaces project, passing the output .res path after --.
## Bake a neutral workshop reference. Keep no external scripts or materials.


func _initialize():
	var faces = load("res://addons/btfaces/bt_faces.gd")
	var options = faces.Controls.new()
	options.hair_style = "crop"
	options.beard_style = "clean"
	options.age_years = 33.
	var actor = faces.new().generate_portrait(
		Seedpath.create(2857927792).child("person", "port/00"), options, 2
	)
	var result := ArrayMesh.new()
	for node in [actor] + actor.get_children():
		if not node.mesh or not node.visible:
			continue
		var mesh: ArrayMesh = node.mesh
		print(node.name, " ", mesh.get_aabb())
		for i in mesh.get_surface_count():
			var src := mesh.surface_get_arrays(i)
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			for field in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]:
				arrays[field] = src[field]
			var tint := Color("3b2926")
			if node == actor:
				tint = [
					Color("cf8860"),
					Color("613831"),
					Color("f6eedd"),
					Color("ded6bc"),
					Color("372726")
				][i]
			var colors := PackedColorArray()
			for p in src[Mesh.ARRAY_VERTEX]:
				var color := tint
				if node == actor and i == 0:
					var lip := (
						exp(-pow(absf((p.y + .067) / .009), 2.) - pow(absf(p.x / .026), 4.))
						* smoothstep(-.012, -.028, p.z)
					)
					color = color.lerp(Color("a44e46"), lip)
				colors.append(color)
			arrays[Mesh.ARRAY_COLOR] = colors
			print(i, " ", mesh.surface_get_name(i), " ", colors.size())
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	actor.free()
	quit(ResourceSaver.save(result, OS.get_cmdline_user_args()[0], ResourceSaver.FLAG_COMPRESS))
