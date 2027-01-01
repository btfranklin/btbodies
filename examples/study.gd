extends Control
const Motion := preload("res://addons/bthumanoids/motion.gd")
const SkinShader := preload("skin.gdshader")
const INK := Color("0e1825")
const DIM := Color("9dB2c5")
const LIGHT := Color("f3f0e8")
const GOLD := Color("ffbd82")
const TEAL := Color("6de1cb")
const FPS := 30
const PANEL := Vector2i(596, 436)
var rig := Motion.new(Seedpath.create(2857927792).child("person", "port/00"), 0)
var joint: String
var subject := "PORT 00"
var limit: float
var length_seconds: float
var scene_times: Array
var preview_times: Array
var orbit_limit: float
var skin_material := ShaderMaterial.new()
var objects := []
var cameras := []
var labels: Array[Label] = []
var ticks: Array[Label] = []
var clock := 0.
var stopped := false
var shooting := false
var lines := false
var yaw := 0.
var tilt := 0.
var manual := -1.
var scrubbing := false
var current_angle := 0.
var speed := 1.
var stage: Label
var readout: Label
var help: Label
var indicator: ColorRect
var caption: Label


func box(x, y, w, h, color: Color) -> ColorRect:
	var panel := ColorRect.new()
	panel.position = Vector2(x, y)
	panel.size = Vector2(w, h)
	panel.color = color
	add_child(panel)
	return panel


func text_at(x, y, width, word, size, hue, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.position = Vector2(x, y)
	label.size.x = width
	label.horizontal_alignment = align
	label.text = word
	label.add_theme_color_override("font_color", hue)
	label.add_theme_font_size_override("font_size", size)
	add_child(label)
	return label


func build_view(x: int):
	var container := SubViewportContainer.new()
	container.position = Vector2(x, 124)
	add_child(container)
	var panel := SubViewport.new()
	panel.size = PANEL
	panel.own_world_3d = true
	panel.msaa_3d = Viewport.MSAA_2X
	panel.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(panel)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position.z = 1.
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1b2c3f")
	camera.environment = env
	panel.add_child(camera)
	cameras.append(camera)
	var body := MeshInstance3D.new()
	body.material_override = skin_material
	panel.add_child(body)
	objects.append(body)


func _ready():
	if self == get_tree().current_scene:
		get_window().content_scale_size = Vector2i(1280, 720)
		get_window().size = Vector2i(1280, 720)
	skin_material.shader = SkinShader
	box(0, 0, 1280, 720, INK)
	text_at(36, 15, 200, "Human skin", 28, TEAL)
	text_at(224, 27, 350, joint + "    /    " + subject, 15, DIM)
	stage = text_at(606, 21, 637, "", 23, LIGHT, HORIZONTAL_ALIGNMENT_RIGHT)
	box(36, 66, 1208, 1, Color("3d5168"))
	for i in 2:
		var x := 36 + i * 612
		var hue := GOLD if i == 0 else TEAL
		box(x, 89, 4, 21, hue)
		labels.append(
			text_at(
				x + 14,
				81,
				564,
				["Standard skinning", "Skinning with corrective shapes"][i],
				21,
				hue
			)
		)
		build_view(x)
	caption = text_at(36, 576, 960, "", 18, LIGHT)
	readout = text_at(970, 571, 276, "", 24, TEAL, HORIZONTAL_ALIGNMENT_RIGHT)
	box(41, 624, 1198, 3, Color("425971"))
	for i in range(int(limit / 30.) + 1):
		var x := 41 + i * 1198. * 30. / limit
		box(x - 1, 621, 2, 9, DIM)
		ticks.append(
			text_at(
				clampf(x - 40, 6, 1194),
				634,
				80,
				"%d°" % (30 * i),
				15,
				DIM,
				HORIZONTAL_ALIGNMENT_CENTER
			)
		)
	indicator = box(36, 619, 10, 13, TEAL)
	help = text_at(36, 677, 1220, "", 16, DIM)
	var args := (
		OS.get_cmdline_user_args() if self == get_tree().current_scene else PackedStringArray()
	)
	if not args.is_empty():
		shooting = true
		capture.call_deferred(args[0], args.size() > 1)
	else:
		draw_pose()


func draw_pose():
	pass


func _process(dt):
	if shooting or stopped:
		return
	clock += dt * speed
	draw_pose()


func _input(event):
	if shooting:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		scrubbing = (
			event.pressed
			and get_local_mouse_position().y >= 609.
			and get_local_mouse_position().y <= 662.
		)
		if not scrubbing:
			return
		scrub(get_local_mouse_position().x)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if scrubbing:
			scrub(get_local_mouse_position().x)
		else:
			yaw = clampf(yaw + event.relative.x * .006, -orbit_limit, orbit_limit)
			tilt = clampf(tilt + event.relative.y * .006, -.97, .97)
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_LEFT, KEY_RIGHT:
				if manual < 0.:
					manual = roundf(current_angle)
				manual = clampf(manual + (1. if event.keycode == KEY_RIGHT else -1.), 0., limit)
				stopped = true
			KEY_SPACE:
				stopped = not stopped
				manual = -1.
			KEY_G:
				lines = not lines
			KEY_S:
				speed = 1. if speed < 1. else .25
			KEY_HOME, KEY_1, KEY_2, KEY_3, KEY_4:
				if event.keycode == KEY_4 and scene_times.size() < 4:
					return
				yaw = 0.
				tilt = 0.
				manual = -1.
				clock = scene_times[event.keycode - KEY_1] if event.keycode != KEY_HOME else 0.
				stopped = false
			_:
				return
	else:
		return
	draw_pose()


func scrub(x: float):
	manual = roundf(clampf((x - 41.) / 1198., 0., 1.) * limit)
	stopped = true


func capture(folder: String, preview: bool):
	var times := preview_times
	for i in times.size() if preview else int(length_seconds * FPS):
		clock = times[i] if preview else float(i) / FPS
		draw_pose()
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		if image.save_png(folder + "/%04d.png" % i) != OK:
			get_tree().quit(1)
			return
	get_tree().quit()
