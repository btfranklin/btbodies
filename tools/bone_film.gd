extends "res://tools/route_film.gd"
## Same driver and solver coordinates on both revisions. The left pane
## follows the wrist through pickup and release. The right follows a stride.
const Stage := preload("res://examples/workshop/stage.gd")
const PANEL := Vector2i(544, 372)
const FRAMES := 96
var walker: BTHumanoids.Body
var carrier: BTHumanoids.Body
var platform := Stage.new()
var case_stage := Stage.new()


func setup():
	timeline.free()
	root.content_scale_size = Vector2i(1112, 444)
	root.size = root.content_scale_size
	var bg := ColorRect.new()
	bg.color = INK
	bg.size = root.size
	root.add_child(bg)
	label(15, 6, "Wrist and fingers", TEAL)
	label(566, 6, "Heel, arch and toes", TEAL)
	var person := Seedpath.create(WORLD).child("person", "port/11")
	carrier = generator.generate_body(person, BTHumanoids.Form.SKELETON, BTHumanoids.Build.BALANCED)
	walker = generator.generate_body(person, BTHumanoids.Form.SKELETON, BTHumanoids.Build.BALANCED)
	var hands := camera_panel(Rect2i(8, 36, PANEL.x, PANEL.y))
	hands.add_child(carrier)
	hands.add_child(case_stage)
	var feet := camera_panel(Rect2i(560, 36, PANEL.x, PANEL.y))
	feet.add_child(walker)
	feet.add_child(platform)
	for viewport in [hands, feet]:
		viewport.msaa_3d = Viewport.MSAA_2X
	var route := BTHumanoids.Activity.new(carrier.rig)
	var pickup := Transform3D(Basis.IDENTITY, Vector3(0., .43, -.445))
	if not route.pick_up(pickup) or not route.place(pickup) or not carrier.follow(route):
		return false
	carrier.playing = false
	case_stage.rotation.y = PI
	platform.rotation.y = PI
	caption = label(16, 412, "", WHITE, 16)
	clock = label(566, 412, "", WHITE, 16)
	label(925, 412, "port/11    ·    Balanced", WHITE, 16)
	return true


func pose_at(frame: int):
	var phase := float(frame) / FRAMES
	# Use the central 58% of each action to include approach, finger
	# closure, loading, unloading and release at a uniform rate.
	var t := .7 + 3.4 * phase
	carrier.seek_time(t)
	var finger: Dictionary = carrier.pose.sides[1]
	var target: Vector3 = finger.hand.lerp(finger.wrist, .21)
	case_stage.cursor = 0
	case_stage.draw_case(carrier.pose.box, 1.)
	var hand_camera := carrier.figure.to_global(target)
	frame_camera(cameras[0], Transform3D.IDENTITY, hand_camera, .238, 1.07 if phase < .5 else 2.05, .37 if phase < .5 else -.27)
	caption.text = "%s    ·    %d%% closed    ·    %.2f s" % [
		"Pickup" if phase <= .5 else "Release", roundi(finger.curl * 100.), t]
	var stride := fposmod(phase * 2., 1.)
	walker.seek(fposmod(stride + .5, 1.))
	platform.draw_stage(walker.pose, phase * 2. * walker.rig.stride, 1.)
	var foot: Dictionary = walker.pose.sides[1]
	var focus: Vector3 = foot.heel.lerp(foot.toe, .5) + Vector3.UP * .04
	frame_camera(cameras[1], Transform3D.IDENTITY, walker.figure.to_global(focus),
		.232, 1.14 if phase < .5 else 1.48, .78 if phase < .5 else .17)
	clock.text = "Stride    ·    %d%%    ·    frame %02d" % [roundi(stride * 100.), frame]


func run():
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not setup():
		printerr("Pass the frame directory after --")
		quit(1)
		return
	pose_at(0)
	for warmup in 3:
		await process_frame
	for frame in range(0, FRAMES, 5 if args.has("preview") else 1):
		pose_at(frame)
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(args[0].path_join("%04d.png" % frame)) != OK:
			quit(1)
			return
	print("Completed bone film")
	quit()
