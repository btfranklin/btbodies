extends "res://tools/route_film.gd"
## Single-revision wardrobe studies. See wardrobe_review.py for assembly.
const Stage := preload("res://examples/workshop/stage.gd")
const CANVAS := Vector2i(1152, 656)
const LAYERS := ["base", "fitted", "gear", "coat"]
const STUDIES := {
	"walk": ["Walking", "port/11", BTHumanoids.Build.BALANCED, LAYERS],
	"lift": ["Lifting", "port/11", BTHumanoids.Build.BALANCED, LAYERS],
	"contacts": ["Pick up and carry", "port/05", BTHumanoids.Build.COMPACT, ["coat"]],
	"tails": ["Turn, run and stop", "port/03", BTHumanoids.Build.LONG_LEGS, ["coat", "coat"]],
	"seat": ["Sit and stand", "port/00", BTHumanoids.Build.BROAD, ["coat"]],
	"ladder": ["Climb", "port/03", BTHumanoids.Build.LONG_LEGS, ["coat"]],
	"layers": ["Layer inspection", "port/05", BTHumanoids.Build.COMPACT, ["coat", "coat", "coat"]],
}
var floors: Array[Stage] = []
var panel_names: Array[String] = []
var recipes: Array[String] = []


func panel(x: int, y: int, w: int, h: int, title: String, shared: World3D = null) -> SubViewport:
	var viewport := camera_panel(Rect2i(x, y, w, h), shared)
	label(x + 6, y - 28, title, WHITE, 17)
	panel_names.append(title)
	return viewport


func wearer(viewport: SubViewport) -> bool:
	var spec: Array = STUDIES[shot]
	var person := Seedpath.create(WORLD).child("person", spec[1])
	var i := models.size()
	var body := generator.generate_body(person, BTHumanoids.Form.HUMAN, spec[2])
	viewport.add_child(body)
	var head := faces.generate_portrait(person)
	head.set_pose("resting")
	body.skin_color = head.skin_color
	if not body.attach_head(head, .91):
		return false
	var recipe: String = spec[3][i]
	if not body.dress(recipe):
		return false
	if shot == "tails" and i == 0:
		body.coat_motion = false
	if shot == "layers" and i == 1:
		body.cutaway = true
	recipes.append(recipe)
	if shot in ["walk", "lift", "layers"]:
		body.lifting = shot == "lift"
		var cycles := 2 if shot == "layers" else 4
		duration = 4. if body.lifting else cycles * body.rig.period
		var floor_marks := Stage.new()
		viewport.add_child(floor_marks)
		floor_marks.rotation.y = PI
		floors.append(floor_marks)
	else:
		var plan: BTHumanoids.Activity
		if shot == "tails":
			plan = BTHumanoids.Activity.new(body.rig)
			plan.turn(1.25)
			plan.travel([1.1, 1.82, 2.66, 2.86, 2.72, 1.92, 1.15], -.32)
			plan.idle(.95)
		else:
			var task: String = {"contacts": "Carry case", "ladder": "Ladder", "seat": "Sit and stand"}[shot]
			plan = Route.build(body.rig, task)
		if not body.follow(plan):
			return false
		events = plan.events
		duration = plan.duration
		if shot == "ladder":
			duration = plan.clips[0].top + .25
		var supports := Supports.new()
		viewport.add_child(supports)
		supports.setup(plan)
		stages.append(supports)
	body.playing = false
	models.append(body)
	return true


func compose() -> bool:
	root.content_scale_size = CANVAS
	root.size = CANVAS
	var bg := ColorRect.new()
	bg.color = INK
	bg.size = CANVAS
	root.add_child(bg)
	var spec: Array = STUDIES[shot]
	label(16, 9, "BTHumanoids    /    " + spec[0], TEAL, 22)
	label(509, 13, "%s     ·     %s" % [spec[1], BTHumanoids.Motion.TYPES[spec[2]][0]])
	clock = label(929, 13, "")
	caption = label(16, 605, "", TEAL, 17)
	if shot in ["walk", "lift"]:
		var names := ["Base", "Fitted", "Equipment", "Coat"]
		for i in 4:
			if not wearer(panel(12 + i * 284, 76, 276, 520, names[i])):
				return false
	elif shot == "tails":
		for i in 2:
			var name := "Joint motion" if i == 0 else "Constrained panels"
			if not wearer(panel(12 + 568 * i, 76, 560, 520, name)):
				return false
	elif shot == "layers":
		for i in 3:
			if not wearer(panel(10 + 380 * i, 76, 372, 520, ["Complete", "Cutaway", "At distance"][i])):
				return false
	else:
		var main := panel(12, 76, 500, 520, "Coat")
		if not wearer(main):
			return false
		var world := main.find_world_3d()
		if shot == "seat":
			panel(520, 76, 620, 520, "Seat and back panels", world)
		else:
			var names := ["Glove and handle", "Boot soles"] if shot == "contacts" else ["Raised arm", "Coat tails"]
			for i in 2:
				panel(520, 76 + 276 * i, 620, 244, names[i], world)
	timeline.color = TEAL
	timeline.position = Vector2(12, 640)
	root.add_child(timeline)
	return true


func direct(body: BTHumanoids.Body, i: int, t: float):
	var unit := body.rig.height / 1.74
	var focus := body.transform * (Vector3(0., .93, -.05) * unit)
	var yaw := .7
	var pitch := .09
	var height := 2.15 * unit
	var pivot := body.transform
	var progress := smoothstep(0., duration, t)
	var pelvis := body.figure.to_global(body.pose.pelvis)
	match shot:
		"walk":
			yaw = lerpf(.38, 2.75, progress)
		"lift":
			yaw = lerpf(.46, 1.12, progress)
			height = 2.30 * unit
			focus = Vector3(0., .93, -.15) * unit
		"layers":
			yaw = lerpf(-.54, .54, progress)
			if i == 2:
				height = unit * 12.
		"tails":
			# Keep the camera fixed in world yaw through the turn.
			pivot = Transform3D.IDENTITY
			yaw = -1.75
			focus = pelvis - Vector3.UP * .108 * unit
			height = 1.19 * unit
		"contacts":
			var prop := body.prop_transform
			var grip := prop * (Vector3(.246, .06, 0.) * unit)
			frame_camera(cameras[1], prop, grip, .29 * unit, -1.12, .2)
			var soles := body.transform * (Vector3(0., .122, -.02) * unit)
			frame_camera(cameras[2], body.transform, soles, .45 * unit, 1.27, .12)
		"seat":
			yaw = 1.36
			var seat := body.transform * (Vector3(0., .65, .17) * unit)
			frame_camera(cameras[1], body.transform, seat, 1.02 * unit, 2.29, .12)
		"ladder":
			yaw = 2.01
			# Allow for a trailing boot two rungs below the leading foot.
			height = 2.75 * unit
			focus.y -= .18 * unit
			var arm := body.figure.to_global(body.pose.collar) + Vector3.UP * .065 * unit
			frame_camera(cameras[1], body.transform, arm, .72 * unit, -2.12, .1)
			frame_camera(cameras[2], body.transform, pelvis - Vector3.UP * .12 * unit, .72 * unit, 2.75, .09)
	frame_camera(cameras[i], pivot, focus, height, yaw, pitch)


func pose_at(frame: int, t: float):
	var action := "Lift" if shot == "lift" else "Walk"
	var detail := []
	for i in models.size():
		var body := models[i]
		if body.activity:
			body.seek_time(t)
			body.transform = body.displacement
			stages[i].update_pose(body)
			action = String(body.pose.action).capitalize()
		else:
			var phase := t / (4. if body.lifting else body.rig.period)
			body.seek(phase)
			var travel := 0. if body.lifting else phase * body.rig.stride
			floors[i].draw_stage(body.pose, travel, body.rig.height / 1.74)
		direct(body, i, t)
		body.get_head().call("sample_at", t)
		detail.append(body.active_detail)
	caption.text = "%s     /     frame %03d" % [action, frame]
	timeline.size = Vector2((CANVAS.x - 24.) * t / duration, 3.)
	clock.text = "%05.2f s     /     %05.2f s" % [t, duration]
	var views := []
	for camera in cameras:
		var tr := camera.transform
		views.append([tr.origin.x, tr.origin.y, tr.origin.z, tr.basis.get_euler().y, tr.basis.get_euler().x, camera.size])
	samples.append({"frame": frame, "seconds": t, "action": action, "detail": detail, "cameras": views})


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() not in [2, 3] or args[1] not in STUDIES or (args.size() == 3 and args[2] != "preview"):
		printerr("Pass OUTPUT SHOT [preview]. Shots: ", STUDIES.keys())
		quit(1)
		return
	shot = args[1]
	var output := args[0].path_join(shot)
	if DirAccess.make_dir_recursive_absolute(output) != OK or not compose():
		printerr("Cannot prepare wardrobe study ", shot)
		quit(1)
		return
	pose_at(0, 0.)
	for warmup in 3:
		await process_frame
	samples.clear()
	var count := ceili(duration * FPS)
	var preview := args.size() == 3
	for frame in range(0, count + 1, maxi(1, count / 8) if preview else 1):
		pose_at(frame, minf(frame / float(FPS), duration))
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(output.path_join("%04d.png" % frame)) != OK:
			quit(1)
			return
	var spec: Array = STUDIES[shot]
	var file := FileAccess.open(output.path_join("manifest.json"), FileAccess.WRITE)
	if not file:
		quit(1)
		return
	file.store_string(JSON.stringify({
		"world": WORLD, "person": spec[1], "build": BTHumanoids.Motion.TYPES[spec[2]][0],
		"pelvis": "generated", "overrides": {}, "task": spec[0], "outfits": recipes,
		"panels": panel_names, "events": events, "duration": duration, "fps": FPS,
		"resolution": [CANVAS.x, CANVAS.y], "preview": preview, "engine": Engine.get_version_info().string,
		"renderer": RenderingServer.get_current_rendering_method(), "device": RenderingServer.get_video_adapter_name(),
		"command": "godot --audio-driver Dummy --disable-vsync --script tools/wardrobe_film.gd -- FRAMES " + shot,
		"camera": "Orthographic. Global X, Y, Z in metres, yaw and pitch in radians, vertical size in metres.",
		"lighting": "Camera key (-36,-33,0) 1.12, fill (-18,129,0) 0.76 in degrees. Ambient dce5ff 0.54.",
		"height_m": models[0].rig.height, "head_scale": .91, "samples": samples,
	}, "  "))
	file.close()
	print("Captured ", samples.size(), " frames of ", shot)
	quit()
