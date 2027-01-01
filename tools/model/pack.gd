extends SceneTree


func _initialize():
	var input := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.READ)
	var pieces := ArrayMesh.new()
	while input.get_position() < input.get_length():
		var n := input.get_32()
		var count := input.get_32()
		var name := input.get_buffer(n).get_string_from_ascii()
		var data := input.get_buffer(count * 36).to_float32_array()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in range(0, data.size(), 9):
			st.set_normal(Vector3(data[k + 3], data[k + 4], data[k + 5]))
			st.set_color(Color(data[k + 6], data[k + 7], data[k + 8]))
			st.add_vertex(Vector3(data[k], data[k + 1], data[k + 2]))
		st.index()
		st.commit(pieces)
		pieces.surface_set_name(pieces.get_surface_count() - 1, name)
	if (
		ResourceSaver.save(pieces, "res://addons/bthumanoids/parts.res", ResourceSaver.FLAG_COMPRESS)
		!= OK
	):
		quit(1)
		return
	print("Baked ", pieces.get_surface_count(), " assemblies.")
	quit()
