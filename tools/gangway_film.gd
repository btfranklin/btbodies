extends SceneTree
## Matched landing cameras. The left side is the fixed-support control.
const Course := preload("res://examples/gangway/course.gd")
const Stage := preload("res://examples/gangway/stage.gd")
const PANEL := Vector2i(424, 480)
const FPS := 24.
const WORLD := 2857927792
var stages: Array[Stage] = []
var cameras: Array[Camera3D] = []
var bodies := BTHumanoids.new()
var heads := BTFaces.new()
var out: String
var caption: Label
var actor: String


func _initialize():
	run.call_deferred()


func label(x: int, y: int, words: String, color: Color) -> Label:
	var l := Label.new()
	l.position = Vector2(x, y)
	l.text = words
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", color)
	root.add_child(l)
	return l


func build(titles := ["01    Stationary deck", "02    Moving deck"]):
	root.content_scale_size = Vector2i(880, 570)
	root.size = root.content_scale_size
	var bg := ColorRect.new()
	bg.color = Color("101d29")
	bg.size = root.size
	root.add_child(bg)
	caption = label(12, 535, "", Color("e4ecef"))
	for i in 2:
		var x := 12 + i * (PANEL.x + 8)
		label(x, 12, titles[i], Color("81dfcc") if i else Color("f5c481"))
		var panel := SubViewportContainer.new()
		panel.position = Vector2(x, 46)
		root.add_child(panel)
		var port := SubViewport.new()
		port.size = PANEL
		port.own_world_3d = true
		panel.add_child(port)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("293e51")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("d8eaff")
		env.ambient_light_energy = .62
		cam.environment = env
		port.add_child(cam)
		cameras.append(cam)
		for j in 2:
			var light := DirectionalLight3D.new()
			light.rotation_degrees = [Vector3(-46, 137, 0), Vector3(-28, -27, 0)][j]
			light.light_color = Color("ffe9cb") if not j else Color("b0d6ff")
			light.light_energy = 1.17 if not j else .76
			port.add_child(light)


func cast(index: int, rail: bool):
	for stage in stages:
		stage.free()
	stages.clear()
	actor = "port/%02d" % index
	var person := Seedpath.create(WORLD).child("person", actor)
	for i in 2:
		var body := bodies.generate_body(person, BTHumanoids.Form.HUMAN)
		body.dress("fitted")
		body.equip("footwear", "boots")
		var head := heads.generate_portrait(person, null, 1)
		body.skin_color = head.skin_color
		body.attach_head(head, .91)
		var stage := Stage.new()
		cameras[i].get_parent().add_child(stage)
		stage.setup(body, Course.new(body.rig, bool(i), rail, true))
		stages.append(stage)


func shot(time: float, view: String, path: String):
	var course: Course = stages[0].course
	var subject := Vector3(0., 1.10, course.seam_z)
	var direction := Vector3(-1., .18, -.51)
	var size := 2.74
	for stage in stages:
		stage.sample(time)
		stage.show_contacts = view == "contacts"
	if view == "boots" or view == "contacts":
		subject.y = .36
		direction = Vector3(-1., .12, -.19)
		size = .98
	elif view == "overhead":
		direction = Vector3(.06, 1., .14)
		size = 7.
		subject.z = -2.4
	elif view in ["rail", "opening", "brake", "placement"]:
		subject.z = stages[0].body.position.z
		direction = Vector3(.94, .19, .75) if view in ["rail", "opening"] else Vector3(-.94, .19, -.78)
	elif view == "journey":
		subject.z = stages[0].body.position.z
		subject.y = 1.02
		direction = Vector3(-1., .28, -.32)
		size = 3.1
	elif view == "crossing":
		subject.z = stages[0].body.position.z
		direction = Vector3(-1., .21, -.55)
	elif view == "route":
		subject.z = -2.4
		size = 8.3
		direction = Vector3(-1., .26, -.1)
	for cam in cameras:
		cam.size = size
		cam.position = subject + 6. * direction.normalized()
		cam.look_at(subject)
	caption.text = "%s      /      %s      /      %.3f s" % [actor, view.capitalize(), time]
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(path) != OK:
		push_error("Could not save " + path)
		quit(1)


func run():
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	out = args[0]
	build()
	var first := int(args[1]) if args.size() > 1 else 0
	var last := int(args[2]) if args.size() > 2 else 25
	for i in range(first, last):
		cast(i, true)
		var course: Course = stages[0].course
		var marks := course.marks
		var dest := out.path_join("%02d" % i)
		DirAccess.make_dir_recursive_absolute(dest)
		await process_frame
		await process_frame
		for view in ["landing", "boots", "contacts", "brake", "placement", "rail", "overhead", "route"]:
			var key: String = "release" if view == "placement" else view if marks.has(view) else "seam"
			await shot(marks[key], view, dest.path_join(view + ".png"))
		if args.size() >= 4 and args[3] == "journey":
			for j in ceili(course.plan.duration * FPS):
				await shot(j / FPS, "journey", dest.path_join("route-%03d.png" % j))
		elif args.size() < 4:
			for j in 48:
				await shot(marks.seam + (j - 24) / FPS, "crossing", dest.path_join("%03d.png" % j))
			if i == 0:
				for j in 240:
					var key: String = ["seam", "brake", "release", "rail"][j / 60]
					var view: String = ["crossing", "brake", "placement", "rail"][j / 60]
					await shot(marks[key] + (j % 60 - 30) / FPS, view, dest.path_join("take-%03d.png" % j))
		for stage in stages:
			stage.set_course(Course.new(stage.body.rig, stage == stages[1], false, true))
		await shot(marks.rail, "opening", dest.path_join("opening.png"))
		print("Captured ", actor)
	quit()
