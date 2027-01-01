extends SceneTree
## Inspect distance cuts at native pixel size alongside the three locked surfaces.
const View := preload("res://examples/body/view.gd")
const FPS := 30
const PANEL := Vector2i(350, 632)
const SIZES := [[0, 530], [36, 320], [51, 304], [66, 336], [81, 304], [115, 100],
	[130, 95], [145, 105], [160, 95], [184, 65], [214, 125], [246, 365], [271, 530],
	[300, 65], [315, 65], [316, 530], [345, 530]]
var models: Array[BTHumanoids.Body] = []
var views: Array[View] = []
var status: Label
var selected: Label


func _initialize():
	run.call_deferred()


func label(x: int, y: int, caption: String) -> Label:
	var item := Label.new()
	item.position = Vector2(x, y)
	item.text = caption
	item.add_theme_font_size_override("font_size", 18)
	item.add_theme_color_override("font_color", Color("bde7e5"))
	root.add_child(item)
	return item


func build():
	root.content_scale_size = Vector2i(1440, 744)
	root.size = root.content_scale_size
	var bg := ColorRect.new()
	bg.color = Color("0e1825")
	bg.size = root.size
	root.add_child(bg)
	var person := Seedpath.create(2857927792).child("person", "port/11")
	var generator := BTHumanoids.new()
	var faces := BTFaces.new()
	status = label(12, 699, "")
	for i in 4:
		var x := 8 + 358 * i
		var title := label(x + 8, 16, ["Close", "Medium", "Far", "Automatic"][i])
		if i == 3:
			selected = title
		var panel := SubViewportContainer.new()
		panel.position = Vector2(x, 54)
		root.add_child(panel)
		var viewport := SubViewport.new()
		viewport.size = PANEL
		viewport.own_world_3d = true
		panel.add_child(viewport)
		var camera := Camera3D.new()
		viewport.add_child(camera)
		var view := View.new(camera, null, null)
		viewport.add_child(view)
		var body := generator.generate_body(person, BTHumanoids.Form.HUMAN, BTHumanoids.Build.BALANCED)
		view.add_child(body)
		body.rotation.y = PI
		body.set_detail((i + 1) % 4)
		var head := faces.generate_portrait(person)
		body.skin_color = head.skin_color
		body.attach_head(head, .91)
		head.set_pose("resting")
		views.append(view)
		models.append(body)


func size_at(frame: int) -> float:
	for i in range(1, SIZES.size()):
		if frame <= SIZES[i][0]:
			var t := smoothstep(SIZES[i - 1][0], SIZES[i][0], frame)
			return lerpf(SIZES[i - 1][1], SIZES[i][1], t)
	return 530.


func sample(frame: int):
	var size := size_at(frame)
	var lift := frame >= 225
	var time := float(frame) / FPS
	var phase := (frame - 225.) / 120. if lift else time / models[0].rig.period
	var rotation := Basis(Vector3.RIGHT, .085) * Basis(Vector3.UP, .72)
	var focus := Vector3(0., .91, .17 if lift else .045)
	for i in views.size():
		var view := views[i]
		var body := models[i]
		view.transform = Transform3D(rotation, rotation * -focus)
		view.camera.size = PANEL.y * body.rig.height / size
		body.lifting = lift
		body.seek(phase)
		body.get_head().sample_at(time)
		view.draw_stage(body.pose, 1., 0. if lift else phase * body.rig.stride)
	var auto := models.back() as BTHumanoids.Body
	selected.text = "Automatic    /    " + BTHumanoids.Detail.find_key(auto.active_detail).capitalize()
	status.text = "port/11    ·    Balanced     /     %s     /     %03d px     /     %.2f s     /     frame %03d" % [
		"Lift" if lift else "Walk", auto.projected_height(views[3].camera), time, frame]


func run():
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("Pass an output directory after --")
		quit(1)
		return
	build()
	sample(0)
	for i in 3:
		await process_frame
	var frames := [0, 36, 115, 184, 270, 315, 316] if args.size() > 1 else range(346)
	var previous := -1
	for frame in frames:
		sample(frame)
		await RenderingServer.frame_post_draw
		var auto := models[3]
		if previous != auto.active_detail:
			previous = auto.active_detail
			print("Frame ", frame, "   ", selected.text, "   ", status.text)
		if root.get_texture().get_image().save_png(args[0].path_join("%04d.png" % frame)) != OK:
			quit(1)
			return
	quit()
