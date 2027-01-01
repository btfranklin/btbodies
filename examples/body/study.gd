extends "../study.gd"
const Heads := preload("res://examples/workshop/heads.gd")
const Human := preload("res://addons/bthumanoids/human/body.gd")
const View := preload("view.gd")
var model: Human
var views: Array[View] = []
var face_controls: BTFaces.Controls
var head_edits := {}
var faces := BTFaces.new()
var cache := BTFaces.PortraitCache.new(4)
var zoom := 1.
var offset := Vector3.ZERO


func _init():
	joint = "FULL BODY"
	limit = 120.
	length_seconds = 16.
	scene_times = [0., 4., 8., 12.]
	preview_times = [
		0., .56, 1.12, 1.7, 2.3, 3.2, 4., 5.3, 6.1, 7.3, 8., 9., 10., 11.5, 12., 13., 14., 15.7
	]
	orbit_limit = PI


func build_view(x: int):
	super(x)
	var head := faces.generate_portrait(rig.identity, face_controls, 2, cache)
	var camera: Camera3D = cameras.back()
	var view := View.new(camera, objects.back(), head, .91)
	if not head_edits.is_empty():
		Heads.style(head, head_edits, camera)
		view.animate_head = head_edits.get("idle", true)
		view.automatic_detail = not head_edits.has("face_detail")
	if not model:
		model = Human.new(rig, view.attachment.skin_color(Color("ce8862")))
	camera.get_parent().add_child(view)
	views.append(view)


func draw_pose():
	var scene := int(fposmod(clock, length_seconds) / 4.)
	current_angle = manual if manual >= 0. else fposmod(clock, 4.) * 30.
	var phase := current_angle / limit
	var lift := scene >= 2
	for i in ticks.size():
		ticks[i].text = "%d%%" % (25 * i)
	indicator.position.x = 36 + 1198. * phase
	stage.text = [
		"01    /    Walking stride",
		"02    /    Walking pace",
		"03    /    Case lift",
		"04    /    Lift from behind"
	][scene]
	caption.text = [
		"Watch the heel land, the knee straighten and the opposite arm swing forward.",
		"Follow the shirt and waistband as the shoulders turn against the hips.",
		"Both hands hold the case as the hips rise and the knees straighten.",
		"Compare the shoulders, elbows and the backs of the knees through the squat."
	][scene]
	help.text = "Space   Pause     ← →   Step     Drag   Orbit     Wheel   Zoom     G   Grid     S   Slow     1 – 4   Scene     Home   Reset     Drag scale to scrub"
	if shooting:
		help.text = "Same body, pose and camera    /    Corrective shapes on the right."
	var cycle := phase * 4. / rig.period if scene == 1 else phase
	var body := rig.lift(cycle) if lift else rig.walk(cycle)
	readout.text = (
		"Height   %.0f cm" % (body.box.y * 100.)
		if lift
		else "Stride   %.0f%%" % (100. * fposmod(cycle, 1.))
	)
	var orbit: float = [1.27, .57 - .95 * phase, 1.13, -2.45][scene]
	var view := Basis(Vector3.RIGHT, tilt + .102) * Basis(Vector3.UP, orbit + yaw)
	var unit := rig.height / 1.74
	var focus := Vector3(0., .846, .115 if lift else .035) * unit
	var camera_frame := Transform3D(view, view * (-focus) - offset * unit)
	var travel := 0. if lift else cycle * rig.stride
	for i in 2:
		var actor := views[i]
		actor.camera.size = 1.91 * unit * zoom
		actor.transform = camera_frame
		actor.skin.material_override.set_shader_parameter("show_lines", lines)
		actor.draw(model, body, i == 1, phase * 4., travel)


func _input(event):
	if shooting:
		return
	if event is InputEventMouseButton and event.pressed:
		var cursor := get_local_mouse_position()
		if (
			cursor.y >= 124
			and cursor.y < 560
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		):
			var scale_by := .8 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.25
			var next := clampf(zoom * scale_by, .125, 1.)
			var center_x := 334. if cursor.x < 640. else 946.
			offset += (
				Vector3(cursor.x - center_x, 342. - cursor.y, 0.) * (zoom - next) * 1.91 / PANEL.y
			)
			zoom = next
			if zoom == 1.:
				offset = Vector3.ZERO
			draw_pose()
			return
	if (
		event is InputEventKey
		and event.pressed
		and event.keycode in [KEY_HOME, KEY_1, KEY_2, KEY_3, KEY_4]
	):
		offset = Vector3.ZERO
		zoom = 1.
	super(event)
