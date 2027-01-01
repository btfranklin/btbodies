extends "res://tools/route_film.gd"
## Use this same driver in the baseline checkout with the "baseline" argument.
const Stage := preload("res://examples/workshop/stage.gd")
const PORTRAIT := Vector2i(480, 720)
var viewport: SubViewport
var floor_marks := Stage.new()
var folder: String


func save_frame(name: String, model: BTHumanoids.Body, yaw := .51, target := Vector3(0., .99, -.025), height := 2.29) -> bool:
	frame_camera(cameras[0], Transform3D.IDENTITY, target, height, yaw, .105)
	floor_marks.draw_stage(model.pose, 0. if model.lifting else model.phase * model.rig.stride, model.rig.height / 1.74)
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image().save_png(folder.path_join(name + ".png")) == OK


func setup(i: int, job: String) -> BTHumanoids.Body:
	var person := Seedpath.create(WORLD).child("person", "port/%02d" % i)
	var model := generator.generate_body(person, BTHumanoids.Form.ROBOT)
	viewport.add_child(model)
	model.set_detail(BTHumanoids.Detail.CLOSE)
	if job != "baseline" and not model.configure_machine({"purpose": job}):
		printerr(model.last_error)
		model.free()
		return null
	model.figure.finish.set_shader_parameter("enamel", Vector3(.72, .53, .30))
	model.figure.finish.set_shader_parameter("indicator", Vector3(.32, .93, 1.))
	model.figure.finish.set_shader_parameter("trim", Vector3(.55, .65, .71))
	model.seek(.10)
	model.playing = false
	return model


func capture(i: int, job: String) -> bool:
	var model := setup(i, job)
	if not model:
		return false
	var person := model.rig.identity
	var key := "%02d" % i
	if not await save_frame(key + "-bare", model):
		return false
	var head := faces.generate_robot(person, i % 10)
	if not model.attach_head(head, .91):
		return false
	head.sample_at(.1)
	if not await save_frame(key, model):
		return false
	var record := {"id": "port/" + key, "parts": model.machine, "layout": i % 10,
		"height": model.rig.height, "engine": Engine.get_version_info().string,
		"renderer": RenderingServer.get_current_rendering_method(), "device": RenderingServer.get_video_adapter_name()}
	if job != "baseline":
		record.limits = model.call("machine_limits")
	model.lifting = true
	model.seek(.39)
	if not await save_frame(key + "-lift", model, .87):
		return false
	if i == 11:
		for t in [0., .45]:
			model.seek(t)
			var limb: Dictionary = model.pose.sides[0]
			for marker in ["shoulder","elbow","hand","hip","knee","ankle"]:
				var point: Vector3 = model.figure.transform * limb[marker]
				if not await save_frame("%s-%d" % [marker, int(t > 0.)], model, -1.25, point, .59):
					return false
		model.set_limb("left_arm", "native", "damaged")
		if not await save_frame("fault", model, .84):
			return false
		model.set_limb("left_arm", "mechanical", "intact")
		if not await save_frame("replacement", model, .84):
			return false
	var data := FileAccess.open(folder.path_join(key + ".json"), FileAccess.WRITE)
	data.store_string(JSON.stringify(record))
	data.close()
	model.free()
	return true


func run():
	timeline.free()
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("Pass OUTPUT and one or more purpose names or baseline after --")
		quit(1)
		return
	root.size = PORTRAIT
	root.content_scale_size = PORTRAIT
	viewport = camera_panel(Rect2i(Vector2i.ZERO, PORTRAIT))
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.add_child(floor_marks)
	floor_marks.rotation.y = PI
	for job in args.slice(1):
		folder = args[0].path_join(job)
		if DirAccess.make_dir_recursive_absolute(folder) != OK:
			quit(1)
			return
		for i in 25:
			if not await capture(i, job):
				printerr("Failed ", job, " ", i)
				quit(1)
				return
			print(job, " ", i)
	quit()
