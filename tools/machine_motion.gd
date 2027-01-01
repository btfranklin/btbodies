extends "res://tools/route_film.gd"
## Compare the same rig and head at fixed phase and at actual drive speed.
const Stage := preload("res://examples/workshop/stage.gd")
const Deck := preload("res://examples/gangway/stage.gd")
const Course := preload("res://examples/gangway/course.gd")
const WIDTH := 284
const HEIGHT := 468
var floors: Array[Stage] = []
var decks: Array[Deck] = []
var places: Array[SubViewport] = []
var description: Label
var readouts: Array[Label] = []
var path: String


func setup() -> bool:
	timeline.free()
	root.size = Vector2i(WIDTH * 6, 608)
	root.content_scale_size = root.size
	var bg := ColorRect.new()
	bg.color = INK
	bg.size = root.size
	root.add_child(bg)
	label(19, 11, "BTHumanoids     /     port/11", TEAL, 23)
	description = label(506, 11, "", WHITE, 23)
	label(1524, 16, "24 fps    /    Godot 4.8", WHITE, 15)
	var person := Seedpath.create(WORLD).child("person", "port/11")
	for job in BTHumanoids.Structure.PURPOSES:
		var x := models.size() * WIDTH
		var v := camera_panel(Rect2i(x + 1, 92, WIDTH - 2, HEIGHT))
		places.append(v)
		var model := generator.generate_body(person, BTHumanoids.Form.ROBOT)
		v.add_child(model)
		model.set_detail(BTHumanoids.Detail.CLOSE)
		if not model.configure_machine({"purpose":job}):
			return false
		var head := faces.generate_robot(person, 1)
		if not model.attach_head(head, .91):
			return false
		model.figure.finish.set_shader_parameter("enamel", Vector3(.72, .53, .30))
		model.figure.finish.set_shader_parameter("indicator", Vector3(.32, .93, 1.))
		model.figure.finish.set_shader_parameter("trim", Vector3(.55, .65, .71))
		label(x + 17, 54, job.capitalize(), WHITE, 19)
		readouts.append(label(x + 17, 571, model.machine.drive.capitalize(), TEAL, 16))
		var ground := Stage.new()
		v.add_child(ground)
		ground.rotation.y = PI
		floors.append(ground)
		models.append(model)
	return true


func record(count: int, title: String, action: String) -> bool:
	description.text = title
	for frame in count:
		var time := frame / float(FPS)
		for i in models.size():
			var body := models[i]
			var pivot := Transform3D.IDENTITY
			var yaw := .51
			var center := Vector3(0., 1., -.03)
			var height := 2.36
			if action == "deck":
				var deck := decks[i]
				deck.sample(deck.course.marks.seam + time - 1.5)
				pivot = body.transform
				yaw = -2.34
			else:
				if action == "lift":
					body.seek_motion(minf(.99999, time / body.motion_duration()))
					center.z = -.18
					yaw = .81
				else:
					body.seek(time / body.rig.period)
				body.get_head().call("sample_at", time)
				floors[i].draw_stage(body.pose, time / body.rig.period * body.rig.stride if action == "walk" else 0., body.rig.height / 1.74)
			frame_camera(cameras[i], pivot, pivot * center, height, yaw, .105)
		await RenderingServer.frame_post_draw
		var name := "%04d.png" % samples.size()
		if root.get_texture().get_image().save_png(path.path_join(name)) != OK:
			return false
		samples.append([name, action, time])
	print("Captured ", title)
	return true


func film() -> bool:
	if not setup() or not await record(54, "Walking    /    matched stride phase", "walk"):
		return false
	var longest := 0.
	for i in models.size():
		var body := models[i]
		if not body.lift(10.):
			return false
		body.playing = false
		longest = maxf(longest, body.motion_duration())
		readouts[i].text += "    /    %.2f s" % body.motion_duration()
	if not await record(ceili(longest * FPS) + 3, "Lift and lower    /    10 kg    /    elapsed time", "lift"):
		return false
	for i in models.size():
		var body := models[i]
		places[i].remove_child(body)
		floors[i].hide()
		var deck := Deck.new()
		places[i].add_child(deck)
		deck.setup(body, Course.new(body.rig))
		if not body.activity:
			printerr(body.last_error)
			return false
		decks.append(deck)
		readouts[i].text = body.machine.frame.capitalize()
	return await record(72, "Gangway transfer    /    matched deck time", "deck")


func run():
	path = OS.get_cmdline_user_args()[0]
	if DirAccess.make_dir_recursive_absolute(path) != OK or not await film():
		quit(1)
		return
	var file := FileAccess.open(path.path_join("frames.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(samples))
	file.close()
	quit()
