extends SceneTree
## Close-ups for the anatomy comparison. Uses the same rig and camera on both builds.
const View := preload("res://examples/body/view.gd")
const Human := preload("res://addons/bthumanoids/human/body.gd")
const Reach := preload("res://examples/body/reach_pose.gd")
const FPS := 24
const SHOTS := [
	"Webbing and opposition", "Cutaway grip", "Forefoot and toe roll",
	"Lateral raise", "Forward reach and twist", "Loaded shoulder and collar",
	"Rear shoulder", "Stride"
]
var view: View
var model: Human
var title: Label
var bar := View.Stage.new()


func _initialize():
	run.call_deferred()


func build():
	root.content_scale_size = Vector2i(768, 720)
	root.size = root.content_scale_size
	var person := Seedpath.create(2857927792).child("person", "port/00")
	var head := BTFaces.new().generate_portrait(person)
	model = Human.new(BTHumanoids.Motion.new(person, BTHumanoids.Build.BALANCED), head.skin_color)
	var camera := Camera3D.new()
	var skin := MeshInstance3D.new()
	root.add_child(camera)
	root.add_child(skin)
	view = View.new(camera, skin, head, .91)
	root.add_child(view)
	view.add_child(bar)
	var shade := ColorRect.new()
	shade.color = Color("0e1825")
	shade.size = Vector2(768, 46)
	root.add_child(shade)
	title = Label.new()
	title.position = Vector2(14, 9)
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color("8ee4d7"))
	root.add_child(title)


func pose(shot: int, phase: float, grid: bool):
	var rig := model.rig
	var t := smoothstep(0., 1., phase)
	var body := rig.lift(.5)
	var focus: Vector3 = body.sides[1].hand + Vector3(.012, .028, 0.)
	var size := .21
	var yaw := -.68
	var tilt := -.23
	if shot < 2:
		var close := Human.Hand.closure_at(phase)
		body.sides[1].curl = close
		body.sides[1].spread = sin(PI * phase * 2.) * (1. - close)
		if shot == 1:
			yaw = -.21 + .65 * t
			tilt = -.47
		else:
			yaw = -1.2 + .8 * t
			tilt = -.67
	elif shot == 2:
		body = rig.walk(phase * .78 + .5)
		var foot: Dictionary = body.sides[1]
		foot.toe_spread = sin(PI * t)
		focus = foot.ball.lerp(foot.toe, .23) + Vector3.UP * .015
		size = .24
		tilt = lerpf(-1.5, .56, t)
		yaw = -.54
	elif shot <= 4:
		body = Reach.sample(rig, 150. * t, 0., 0.) if shot == 3 else Reach.sample(
			rig, 0., 120. * t, 60. * sin(TAU * t))
		focus = body.collar.lerp(body.sides[1].shoulder, .76) - Vector3.UP * .045
		size = .64
		yaw = lerpf(-.17, -1.13, t) if shot == 3 else lerpf(-1.6, -3.3, t)
		tilt = .15
	elif shot <= 6:
		body = rig.lift(phase)
		focus = body.collar + Vector3.UP * .013
		size = .88
		yaw = -.85 + t * 1.7 if shot == 5 else PI + t * .94
		tilt = .24
	else:
		body = rig.walk(phase)
		focus = Vector3(0., .88, .04)
		size = 2.05
		yaw = -PI * t
		tilt = .09
	var angle := Basis(Vector3.RIGHT, tilt) * Basis(Vector3.UP, yaw)
	view.camera.size = size
	view.transform = Transform3D(angle, angle * -focus)
	view.floor_mesh.visible = shot > 2
	view.skin.material_override.set_shader_parameter("show_lines", grid)
	view.draw(model, body, true, phase * 4., phase * rig.stride if shot == 7 else 0.)
	view.props.visible = shot in [5, 6]
	bar.visible = shot == 1
	if bar.visible:
		var center: Vector3 = body.sides[1].hand
		bar.cursor = 0
		bar.bar(center - Vector3.BACK * .093, center)
	title.text = "%s    /    %s    /    %3d%%" % [OS.get_cmdline_user_args()[1], SHOTS[shot], roundi(phase * 100.)]


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("Pass output directory and revision label after --")
		quit(1)
		return
	build()
	pose(0, 0., false)
	for warmup in 3:
		await process_frame
	var stills := args.size() > 2
	var count := 4 if stills else FPS * 2
	for shot in SHOTS.size():
		for i in count:
			var phase: float = [.0, .34, .68, .86][i] if stills else float(i) / (count - 1)
			pose(shot, phase, stills and i == 3)
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png(args[0] + "/%04d.png" % (shot * count + i)) != OK:
				quit(1)
				return
	print("Captured anatomy")
	quit()
