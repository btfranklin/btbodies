extends Control
const Arm := preload("res://examples/elbow/elbow.gd")
const Motion := preload("res://addons/btbodies/motion.gd")
const SkinShader := preload("skin.gdshader")
const INK := Color("0e1825")
const DIM := Color("9dB2c5")
const LIGHT := Color("f3f0e8")
const GOLD := Color("ffbd82")
const TEAL := Color("6de1cb")
const FPS := 30
const LENGTH := 12.
const PANEL := Vector2i(596, 436)
var rig := Motion.new(Seedpath.create(2857927792).child("person", "port/00"), 0)
var arm := Arm.new(rig.arm * 1000.)
var skin_material := ShaderMaterial.new()
var objects := []
var cameras := []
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
	skin_material.shader = SkinShader
	box(0, 0, 1280, 720, INK)
	text_at(36, 15, 200, "Human skin", 28, TEAL)
	text_at(224, 27, 350, "ELBOW    /    PORT 00", 15, DIM)
	stage = text_at(606, 21, 637, "", 23, LIGHT, HORIZONTAL_ALIGNMENT_RIGHT)
	box(36, 66, 1208, 1, Color("3d5168"))
	for i in 2:
		var x := 36 + i * 612
		var hue := GOLD if i == 0 else TEAL
		box(x, 89, 4, 21, hue)
		text_at(
			x + 14, 81, 564, ["Standard skinning", "Skinning with corrective shapes"][i], 21, hue
		)
		build_view(x)
	caption = text_at(36, 576, 960, "", 18, LIGHT)
	readout = text_at(970, 571, 276, "", 24, TEAL, HORIZONTAL_ALIGNMENT_RIGHT)
	box(41, 624, 1198, 3, Color("425971"))
	for i in 5:
		var x := 41 + i * 299.5
		box(x - 1, 621, 2, 9, DIM)
		text_at(
			clampf(x - 26, 24, 1207),
			634,
			52,
			"%d°" % (30 * i),
			15,
			DIM,
			HORIZONTAL_ALIGNMENT_CENTER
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


# Use a common orthographic frame centered on the joint. Only the
# bind-space offsets differ between viewports.
func draw_pose():
	var seconds := fposmod(clock, LENGTH)
	var angle := 0.
	var rotation := 0.
	var orbit := 0.
	var pitch := 0.
	var bank := 0.
	var zoom := .249
	if seconds < 5.:
		stage.text = "01    /    Flexion"
		angle = 120. * smoothstep(.17, 3.24, seconds) - 43. * smoothstep(3.62, 5., seconds)
		caption.text = "Follow the lower contour as the skin stretches over the point of the elbow."
	elif seconds < 9.:
		stage.text = "02    /    Crease and contour"
		var u := (seconds - 5.) / 4.
		angle = 77. + 38. * smoothstep(.0, .5, u) - 28. * smoothstep(.60, 1., u)
		pitch = .73 * sin(PI * u)
		orbit = .28 * sin(2. * PI * u)
		rotation = .75 * sin(2. * PI * u)
		zoom -= .068 * pow(sin(PI * u), 2)
		caption.text = "The view turns toward the inside crease as the forearm rolls."
	else:
		stage.text = "03    /    Case lift"
		var l: Dictionary = rig.lift((seconds - 9.) / 3.).sides[1]
		var humerus: Vector3 = (l.elbow - l.shoulder).normalized()
		var forearm: Vector3 = (l.wrist - l.elbow).normalized()
		angle = rad_to_deg(humerus.angle_to(forearm))
		bank = atan2(forearm.y, forearm.z) - deg_to_rad(angle) * .5
		caption.text = "Elbow angle from the case lift. The camera tracks the joint."
	if manual >= 0.:
		angle = manual
		stage.text = "Manual    /    Flexion"
		caption.text = "Use the arrow keys to vary the bend. Drag to inspect the surface."
	current_angle = angle
	var h := deg_to_rad(angle) * .5
	readout.text = "Bend   %5.1f°" % angle
	indicator.position.x = 36 + 1198. * angle / 120.
	skin_material.set_shader_parameter("bone", Vector2(cos(h), sin(h)))
	skin_material.set_shader_parameter("load", sin(h))
	skin_material.set_shader_parameter("show_lines", lines)
	var view := (
		Basis(Vector3.BACK, bank)
		* Basis(Vector3.UP, clampf(yaw + orbit, -.78, .78))
		* Basis(Vector3.RIGHT, clampf(pitch + tilt, -1., 1.))
	)
	var middle := view * Vector3(0., zoom * .245 * sin(h), 0.)
	for i in 2:
		cameras[i].size = zoom
		objects[i].transform = Transform3D(view.scaled(Vector3.ONE * .001), -middle)
		objects[i].mesh = arm.mesh(arm.pose(angle, rotation, i == 1))
	help.text = (
		"Identical mesh, weights, motion and light      /      Five poses at 30° intervals drive the right side."
		if shooting
		else "Space   Pause     ← →   Bend     Drag   Orbit     G   Grid     S   Slow     1 – 3   Scene     Home   Reset     Drag scale to scrub"
	)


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
			yaw = clampf(yaw + event.relative.x * .006, -.78, .78)
			tilt = clampf(tilt + event.relative.y * .006, -.97, .97)
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_LEFT, KEY_RIGHT:
				if manual < 0.:
					manual = roundf(current_angle)
				manual = clampf(manual + (1. if event.keycode == KEY_RIGHT else -1.), 0., 120.)
				stopped = true
			KEY_SPACE:
				stopped = not stopped
				manual = -1.
			KEY_G:
				lines = not lines
			KEY_S:
				speed = 1. if speed < 1. else .25
			KEY_HOME, KEY_1, KEY_2, KEY_3:
				yaw = 0.
				tilt = 0.
				manual = -1.
				clock = 5. if event.keycode == KEY_2 else (9. if event.keycode == KEY_3 else 0.)
				stopped = false
			_:
				return
	else:
		return
	draw_pose()


func scrub(x: float):
	manual = roundf(clampf((x - 41.) / 1198., 0., 1.) * 120.)
	stopped = true


func capture(folder: String, preview: bool):
	var times := [0., 1.64, 2.24, 3.4, 5.85, 7., 9., 10.5]
	for i in times.size() if preview else int(LENGTH * FPS):
		clock = times[i] if preview else float(i) / FPS
		draw_pose()
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		if image.save_png(folder + "/%04d.png" % i) != OK:
			get_tree().quit(1)
			return
	get_tree().quit()
