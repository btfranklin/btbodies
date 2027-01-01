extends "res://tools/route_film.gd"
## Copy this driver unchanged to the previous checkout. See garment_review.py.
const Stage := preload("res://examples/workshop/stage.gd")
const Course := preload("res://examples/gangway/course.gd")
const Deck := preload("res://examples/gangway/stage.gd")
const PANEL := Vector2i(352, 512)
var viewport: SubViewport
var body: BTHumanoids.Body
var props := Stage.new()
var supports := Supports.new()
var directory: String
var record := {}
var tailored := false


func prepare(index: int) -> bool:
	var person := Seedpath.create(WORLD).child("person", "port/%02d" % index)
	body = generator.generate_body(person, BTHumanoids.Form.HUMAN)
	viewport.add_child(body)
	body.set_detail(BTHumanoids.Detail.CLOSE)
	var head := faces.generate_portrait(person, null, 1)
	head.set_pose("resting")
	body.skin_color = head.skin_color
	if not body.attach_head(head, .91) or not body.dress("coat"):
		return false
	if tailored:
		if not body.equip("scarf", true) or not body.call("tailor", {
			"pattern": 11, "fabric": "canvas", "ease": .5, "roll": 0.,
			"fastening": "buttons", "wear": 0.
		}):
			return false
	record = {
		"person": "port/%02d" % index, "build": body.rig.TYPES[body.rig.type][0],
		"height_m": body.rig.height, "period": body.rig.period, "outfit": body.outfit,
		"controls": body.get("tailoring") if tailored else {}, "frames": {}
	}
	return true


func cycle(phase: float, lift: bool, time: float):
	props.show()
	supports.hide()
	body.transform = Transform3D.IDENTITY
	body.lifting = lift
	body.seek(phase)
	props.draw_stage(body.pose, 0. if lift else phase * body.rig.stride, body.rig.height / 1.74)
	body.get_head().call("sample_at", time)


func route(plan: BTHumanoids.Activity, time: float):
	props.hide()
	supports.show()
	if body.activity != plan:
		body.follow(plan)
		body.playing = false
		supports.setup(plan)
	body.seek_time(time)
	body.transform = body.displacement
	body.get_head().call("sample_at", time)
	supports.update_pose(body)


func save_frame(key: String, time: float, yaw: float, focus := Vector3(0., .94, -.08),
		height := 2.18, pitch := .09, world := false) -> bool:
	var unit := body.rig.height / 1.74
	var pivot := Transform3D.IDENTITY if world else body.transform
	frame_camera(cameras[0], pivot, body.transform * (focus * unit), height * unit, yaw, pitch)
	await RenderingServer.frame_post_draw
	record.frames[key] = [time, body.phase, focus.x, focus.y, focus.z, height, yaw, pitch, world]
	return viewport.get_texture().get_image().save_png(directory.path_join(key + ".png")) == OK


func stills() -> bool:
	var unit := body.rig.height / 1.74
	var idle := BTHumanoids.Activity.new(body.rig)
	idle.idle(1.)
	route(idle, .5)
	if not await save_frame("rest", .5, .45):
		return false
	var pelvis: Vector3 = body.pose.pelvis
	if not await save_frame("belt", .5, -.29, Vector3(0., pelvis.y / unit + .072, 0.), .72):
		return false
	cycle(.1, false, .1 * body.rig.period)
	if not await save_frame("walk", .1 * body.rig.period, .52):
		return false
	cycle(0., true, 0.)
	if not await save_frame("squat", 0., 1.23, Vector3(0., .82, -.13)):
		return false
	var knee: Vector3 = body.pose.sides[0].knee
	if not await save_frame("knees", 0., -2.03, Vector3(0., knee.y / unit, -knee.z / unit), .84):
		return false
	cycle(.5, true, 2.)
	if not await save_frame("lift", 2., .87, Vector3(0., .94, -.17)):
		return false
	for i in 2:
		var wrist: Vector3 = BTHumanoids.Activity.FLIP * body.pose.sides[i].wrist
		if not await save_frame("wrist%d" % i, 2., (i * 2. - 1.) * 1.12, wrist / unit, .42, .2):
			return false
	var seat := Route.build(body.rig, "Sit and stand")
	var t := seat.duration * .5
	route(seat, t)
	if not await save_frame("seated", t, 1.23):
		return false
	if not await save_frame("seat", t, 2.36, Vector3(0., .62, .19), .88):
		return false
	var turn := Route.build(body.rig, "Turn")
	t = turn.duration * .55
	route(turn, t)
	if not await save_frame("turn", t, -1.7, Vector3(0., .94, 0.), 2.18, .09, true):
		return false
	var run_plan := Route.build(body.rig, "Walk and run", {"speed": 2.9})
	t = run_plan.duration * .5
	route(run_plan, t)
	if body.pose.action != &"run" or not await save_frame("run", t, 2.24):
		return false
	var ladder := Route.build(body.rig, "Ladder")
	t = ladder.clips[0].top * .65
	route(ladder, t)
	if not await save_frame("climb", t, 1.94, Vector3(0., .82, -.06), 2.75):
		return false
	for i in 2:
		var shoulder: Vector3 = BTHumanoids.Activity.FLIP * body.pose.sides[i].shoulder
		var focus := shoulder / unit - Vector3.UP * .055
		if not await save_frame("armhole%d" % i, t, (i * 2. - 1.) * 2.23, focus, .64, -.22):
			return false
	return true


func standard(index: int) -> bool:
	# Use the same two walking clocks and four-second lift as tools/cast.gd.
	# Half-second excerpts across the cast. Preserve the full port/11 take.
	for frame: int in (range(169) if index == 11 else range(12) + range(36, 48) + range(89, 101)):
		var part := mini(frame / 36, 2)
		var t := (frame - 36 * part) / float(FPS)
		var phase: float = [t + .1, t / body.rig.period, t / 4.][part]
		cycle(phase, part == 2, t)
		var focus := Vector3(0., .94, -.17 if part == 2 else -.045)
		if not await save_frame("%03d" % frame, t, [.52, 1.23, .87][part], focus):
			return false
	return true


func inspection() -> bool:
	var idle := BTHumanoids.Activity.new(body.rig)
	idle.idle(1.)
	route(idle, .5)
	var center := Vector3(0., 1.06, -.05)
	for kind in ["normal", "pattern", "seams", "clearance", "cutaway", "repair", "roll"]:
		var view: String = kind if kind in ["pattern", "seams", "clearance"] else "normal"
		var edits := {"view": view, "wear": 1. if kind == "repair" else 0., "roll": 1. if kind == "roll" else 0.}
		body.cutaway = kind == "cutaway"
		if not body.call("tailor", edits) or not await save_frame(kind, .5, .38, center, 1.36):
			return false
	return body.call("tailor", record.controls)


func disturbance() -> bool:
	var stop := BTHumanoids.Activity.new(body.rig)
	stop.travel([1.5, 2.85, 2.85, 2.85, 2.85])
	var halt := stop.duration
	stop.idle(1.)
	var course := Course.new(body.rig, true, true, true)
	record.events = {"stop": halt, "deck": course.marks.brake}
	var deck := Deck.new()
	viewport.add_child(deck)
	viewport.remove_child(body)
	deck.setup(body, course)
	for wear in [0., 1.]:
		for fabric in ["light", "leather"]:
			if not body.call("tailor", {"wear": wear, "fabric": fabric}):
				return false
			var key := "%s-%d-" % [fabric, int(wear)]
			deck.props.hide()
			for surface in deck.supports.values():
				surface.hide()
			for i in 48:
				var t := halt + (i - 27.) / FPS
				route(stop, t)
				if not await save_frame(key + "%03d" % i, t, 2.33, Vector3(0., .97, 0.), 1.46):
					return false
			supports.hide()
			deck.set_course(course)
			for i in 48:
				var t: float = course.marks.brake + (i - 24.) / FPS
				deck.sample(t)
				if not await save_frame(key + "%03d" % (48 + i), t, -2.50, Vector3(0., .94, 0.), 1.55, .07, true):
					return false
	body.reparent(viewport)
	deck.free()
	return true


func run():
	timeline.free()
	var args := OS.get_cmdline_user_args()
	if args.size() != 4 or args[1] not in ["before", "after"]:
		printerr("Pass FRAMES before|after FIRST END after --")
		quit(1)
		return
	tailored = args[1] == "after"
	root.content_scale_size = PANEL
	root.size = PANEL
	viewport = camera_panel(Rect2i(Vector2i.ZERO, PANEL))
	viewport.add_child(props)
	props.rotation.y = PI
	viewport.add_child(supports)
	for index in range(int(args[2]), int(args[3])):
		directory = args[0].path_join(args[1]).path_join("%02d" % index)
		if DirAccess.make_dir_recursive_absolute(directory) != OK or not prepare(index):
			printerr("Cannot prepare ", index)
			quit(1)
			return
		for warmup in 3:
			await process_frame
		if not await stills() or not await standard(index):
			printerr("Failed at ", index, " ", body.pose.get("action"), " ", body.last_error)
			quit(1)
			return
		if tailored and index == 11 and (not await inspection() or not await disturbance()):
			printerr("Cannot capture fabric comparison")
			quit(1)
			return
		var manifest := FileAccess.open(directory.path_join("manifest.json"), FileAccess.WRITE)
		record.engine = Engine.get_version_info().string
		record.renderer = RenderingServer.get_current_rendering_method()
		record.device = RenderingServer.get_video_adapter_name()
		manifest.store_string(JSON.stringify(record))
		manifest.close()
		print("Captured ", index, " at ", Time.get_ticks_msec(), " ms")
		body.free()
	quit()
