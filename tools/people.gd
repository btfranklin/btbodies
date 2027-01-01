extends SceneTree
## Render the same four people at portrait scale, walking and lifting.
const View := preload("res://examples/body/view.gd")
const CAST := [
	["port/00", BTHumanoids.Build.BROAD],
	["port/05", BTHumanoids.Build.COMPACT],
	["port/03", BTHumanoids.Build.LONG_LEGS],
	["port/11", BTHumanoids.Build.BALANCED],
]
const FPS := 24
const PANEL := Vector2i(342, 622)
const TEAL := Color("72e1cb")
const WHITE := Color("ecf4fa")
var views: Array[View] = []
var outfit_recipe := "base"
var models: Array[BTHumanoids.Body] = []
var title: Label
var progress: ColorRect


func _initialize():
	run.call_deferred()


func label(x: int, y: int, words: String, size: int, color: Color) -> Label:
	var item := Label.new()
	item.position = Vector2(x, y)
	item.add_theme_font_size_override("font_size", size)
	item.add_theme_color_override("font_color", color)
	item.text = words
	root.add_child(item)
	return item


func build():
	root.content_scale_size = Vector2i(1440, 840)
	root.size = root.content_scale_size
	var bg := ColorRect.new()
	bg.color = Color("0e1825")
	bg.size = root.size
	root.add_child(bg)
	label(24, 14, "BTHumanoids   +   BTFaces", 27, TEAL)
	title = label(24, 56, "", 21, WHITE)
	label(1080, 22, "HUMAN MOTION     /     PORT SERIES", 17, Color("9db4ca"))
	var faces := BTFaces.new()
	var generator := BTHumanoids.new()
	for i in CAST.size():
		var x := 24 + i * 350
		var person := Seedpath.create(2857927792).child("person", CAST[i][0])
		var model := generator.generate_body(person, BTHumanoids.Form.HUMAN, CAST[i][1])
		var rig := model.rig
		var head := faces.generate_portrait(person)
		var panel := SubViewportContainer.new()
		panel.position = Vector2(x, 104)
		root.add_child(panel)
		var viewport := SubViewport.new()
		viewport.size = PANEL
		viewport.own_world_3d = true
		viewport.msaa_3d = Viewport.MSAA_2X
		panel.add_child(viewport)
		var camera := Camera3D.new()
		viewport.add_child(camera)
		var view := View.new(camera, null, null)
		viewport.add_child(view)
		view.add_child(model)
		model.rotation.y = PI
		model.skin_color = head.skin_color
		model.attach_head(head, .91)
		if outfit_recipe == "mixed":
			model.dress("coat")
			model.set_limb("left_arm", "mechanical")
			model.set_limb("right_leg", "mechanical")
		elif outfit_recipe != "base":
			model.dress(outfit_recipe)
		head.set_pose("resting")
		views.append(view)
		models.append(model)
		label(x, 741, CAST[i][0], 22, TEAL)
		var info := "%s    /    %d cm" % [BTHumanoids.Motion.TYPES[rig.type][0], roundi(rig.height * 100.)]
		label(x, 777, info, 19, WHITE)
	progress = ColorRect.new()
	progress.color = TEAL
	progress.position = Vector2(24, 820)
	root.add_child(progress)


func pose(t: float):
	var scene := int(t / 4.)
	var phase := fposmod(t, 4.) * .25
	var close := scene == 0
	var lift := scene == 2
	title.text = ["01    /    Portraits in motion", "02    /    Walking at individual pace", "03    /    Two-handed case lift"][scene]
	progress.size = Vector2(1392. * phase, 3.)
	for i in views.size():
		var view := views[i]
		var model := models[i]
		var rig := model.rig
		var cycle := phase if lift else t / rig.period
		model.lifting = lift
		var yaw: float = [lerpf(-.38, .42, phase), lerpf(.22, 1.18, phase), lerpf(.94, .64, phase)][scene]
		var angle := Basis(Vector3.RIGHT, .055 if close else .105) * Basis(Vector3.UP, yaw)
		var focus := Vector3(0., .916, .14 if lift else .072)
		if close:
			focus = rig.walk(cycle).skull - Vector3.UP * .038 * (rig.height / 1.74)
		view.camera.size = .455 * (rig.height / 1.74) if close else 2.04
		view.transform = Transform3D(angle, angle * -focus)
		model.seek(cycle)
		model.get_head().sample_at(t)
		view.draw_stage(model.pose, rig.height / 1.74, 0. if lift else cycle * rig.stride)


func run():
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("Pass an output directory after --")
		quit(1)
		return
	if args.size() > 1 and (args[1] == "mixed" or args[1] in BTHumanoids.Outfit.RECIPES):
		outfit_recipe = args[1]
		args.remove_at(1)
	build()
	pose(0.)
	for warmup in 3:
		await process_frame
	var times := [.15, 2., 3.85, 4., 6., 7.8, 8., 9., 10.]
	var preview := args.size() > 1
	for frame in times.size() if preview else FPS * 12:
		pose(times[frame] if preview else float(frame) / FPS)
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(args[0] + "/%04d.png" % frame) != OK:
			quit(1)
			return
	quit()
