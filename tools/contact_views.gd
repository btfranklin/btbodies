extends "people.gd"
## The same lift and handles seen from the two grips and floor.
var identity: String


func build():
	root.content_scale_size = Vector2i(1440, 456)
	root.size = root.content_scale_size
	var bg := ColorRect.new()
	bg.color = Color("0e1825")
	bg.size = root.size
	root.add_child(bg)
	var generator := BTHumanoids.new()
	var person := Seedpath.create(2857927792).child("person", identity)
	var portrait := BTFaces.new().generate_portrait(person)
	var color := portrait.skin_color
	portrait.free()
	for i in 3:
		var x := 12 + i * 476
		label(x, 9, identity + "    /    " + ["−X grip", "+X grip", "Foot contact · case hidden"][i], 20, TEAL)
		var panel := SubViewportContainer.new()
		panel.position = Vector2(x, 48)
		root.add_child(panel)
		var viewport := SubViewport.new()
		viewport.size = Vector2i(464, 396)
		viewport.own_world_3d = true
		viewport.msaa_3d = Viewport.MSAA_2X
		panel.add_child(viewport)
		var camera := Camera3D.new()
		viewport.add_child(camera)
		var view := View.new(camera, null, null)
		viewport.add_child(view)
		var model := generator.generate_body(person, BTHumanoids.Form.HUMAN)
		view.add_child(model)
		model.rotation.y = PI
		model.detail = BTHumanoids.Detail.CLOSE
		model.skin_color = color
		model.lifting = true
		views.append(view)
		models.append(model)


func pose(t: float):
	for i in 3:
		var view := views[i]
		var model := models[i]
		model.seek(t / 4.)
		var unit := model.rig.height / 1.74
		var yaw := .14
		var focus := Vector3(0., .094, .059) * unit
		view.camera.size = .5 * unit
		if i < 2:
			focus = model.pose.sides[i].hand + Vector3.UP * .029 * unit
			yaw = (1. - 2. * i) * 1.12
			view.camera.size = .23 * unit
		var angle := Basis(Vector3.RIGHT, .22) * Basis(Vector3.UP, yaw)
		view.transform = Transform3D(angle, angle * -focus)
		view.draw_stage(model.pose, unit, 0.)
		view.props.visible = i < 2


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or DirAccess.make_dir_recursive_absolute(args[0]) != OK:
		printerr("Pass OUTPUT_DIRECTORY and person ID after --")
		quit(1)
		return
	identity = args[1]
	build()
	pose(0.)
	for i in 3:
		await process_frame
	for frame in 4 * FPS:
		pose(float(frame) / FPS)
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(args[0].path_join("%04d.png" % frame)) != OK:
			quit(1)
			return
	quit()
