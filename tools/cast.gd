extends SceneTree
## Fixed, phase-matched full body plates. Run the same driver in each revision.
const View := preload("res://examples/body/view.gd")
const WORLD := 2857927792
const PANEL := Vector2i(272, 456)
const FPS := 24
const WALK := 36
const TOTAL := 2 * WALK + 4 * FPS + 1
var outfit_recipe := "base"
var machines := false
var models: Array[BTHumanoids.Body] = []
var views: Array[View] = []
var caption: Label


func _initialize():
	run.call_deferred()


func label(x: int, y: int, words: String, color: Color) -> Label:
	var value := Label.new()
	value.position = Vector2(x, y)
	value.text = words
	value.add_theme_color_override("font_color", color)
	value.add_theme_font_size_override("font_size", 17)
	root.add_child(value)
	return value


func build(first: int, revision: String):
	root.content_scale_size = Vector2i(1408, 544)
	root.size = root.content_scale_size
	var bg := ColorRect.new()
	bg.color = Color("0e1825")
	bg.size = root.size
	root.add_child(bg)
	label(12, 10, "BTHumanoids     /     " + revision, Color("75e1cb"))
	caption = label(820, 10, "", Color("ebf3fc"))
	var faces := BTFaces.new()
	var generator := BTHumanoids.new()
	for i in 5:
		var id := "port/%02d" % (i + first)
		var person := Seedpath.create(WORLD).child("person", id)
		var build_index := person.child("body", "build").random().below(BTHumanoids.Motion.TYPES.size())
		var model := generator.generate_body(person, BTHumanoids.Form.ROBOT if machines else BTHumanoids.Form.HUMAN, build_index)
		var rig := model.rig
		var head := faces.generate_portrait(person) if not machines else null
		var x := 8 + i * (PANEL.x + 8)
		var panel := SubViewportContainer.new()
		panel.position = Vector2(x, 44)
		root.add_child(panel)
		var viewport := SubViewport.new()
		viewport.size = PANEL
		viewport.own_world_3d = true
		panel.add_child(viewport)
		var camera := Camera3D.new()
		viewport.add_child(camera)
		var view := View.new(camera, null, null)
		viewport.add_child(view)
		view.add_child(model)
		model.rotation.y = PI
		if head:
			model.skin_color = head.skin_color
			model.attach_head(head, .91)
			if outfit_recipe == "mixed":
				model.dress("coat")
				model.set_limb("left_arm", "mechanical")
				model.set_limb("right_leg", "mechanical")
			elif outfit_recipe != "base":
				model.dress(outfit_recipe)
			head.set_pose("resting")
		models.append(model)
		views.append(view)
		label(x + 4, 509, id, Color("75e1cb"))
		label(x + 90, 509, "%s  ·  %d cm" % [rig.TYPES[rig.type][0], roundi(rig.height * 100.)], Color("ebf3fc"))
		print(id, " ", rig.TYPES[rig.type][0], " period ", rig.period)


func sample(frame: int):
	var scene := mini(frame / WALK, 2)
	var t := float(frame - WALK * scene) / FPS
	var action: String = ["Matched stride", "Natural cadence", "Two-handed lift"][scene]
	caption.text = "%s     /     %.3f s     /     frame %03d" % [action, t, frame]
	for i in views.size():
		var view := views[i]
		var model := models[i]
		var rig := model.rig
		var cycle := [t + .1, t / rig.period, t / 4.]
		var phase: float = cycle[scene]
		var lift := scene == 2
		model.lifting = lift
		var yaw: float = [.52, 1.23, .87][scene]
		var angle := Basis(Vector3.RIGHT, .09) * Basis(Vector3.UP, yaw)
		var focus := Vector3(0., .97, .17 if lift else .045)
		view.camera.size = 2.17
		view.transform = Transform3D(angle, angle * -focus)
		model.seek(phase)
		if model.get_head():
			model.get_head().sample_at(t)
		view.draw_stage(model.pose, rig.height / 1.74, 0. if lift else phase * rig.stride)


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() < 3 or args[2].to_int() not in range(5):
		printerr("Pass output directory, revision label and row (0–4) after --")
		quit(1)
		return
	if args.size() > 3 and args[3] == "machines":
		machines = true
		args.remove_at(3)
	if args.size() > 3 and (args[3] == "mixed" or args[3] in BTHumanoids.Outfit.RECIPES):
		outfit_recipe = args[3]
		args.remove_at(3)
	build(args[2].to_int() * 5, args[1])
	sample(0)
	for warmup in 3:
		await process_frame
	var frames := [0, 40, 72, 120] if args.size() > 3 else range(TOTAL)
	for frame in frames:
		sample(frame)
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(args[0] + "/%04d.png" % frame) != OK:
			quit(1)
			return
	print("Captured ", frames.size(), " frames")
	quit()
