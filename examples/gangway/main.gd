extends Control
## A fixed landing, moving deck and one clock for the rig and its supports.
const Stage := preload("stage.gd")
const Course := preload("course.gd")
const Heads := preload("res://examples/workshop/heads.gd")
const BACKGROUND := Color("101c2b")
const PANEL := Color("152438")
const LINE := Color("31465c")
const TEXT := Color("eef4f7")
const MUTED := Color("a9bfd0")
const ACCENT := Color("75e2c6")
const GOLD := Color("ffc17f")
const AREA := Vector2i(1016, 600)
const JUMPS := {"seam": "Crossing", "brake": "Brake", "release": "Set down", "rail": "Rail"}

var world_seed := 2857927792
var head_edits := {}
var build := BTHumanoids.Build.GENERATED
var pelvis := BTHumanoids.Pelvis.GENERATED
var generator := BTHumanoids.new()
var faces := BTFaces.new()
var overrides := {}
var movement := {}
var person_id := "port/00"
var embedded := false
var world := SubViewport.new()
var camera := Camera3D.new()
var stage: Stage
var viewport_frame := SubViewportContainer.new()
var clock := 0.
var running := false
var slow := false
var trial := Course.Trial.CROSSING
var moving := true
var loaded := true
var rail := true
var diagnostics := true
var dragging := false
var azimuth := -2.10
var elevation := .29
var zoom := 1.
var viewpoint := 1
var overview := Vector3(0., .45, -2.5)
var landing := Vector3(0., 1.15, -2.5)
var play: Button
var speed: Button
var time := HSlider.new()
var resolution := BTHumanoids.Detail.AUTO
var timecode: Label
var identity: Label
var status: Label
var contact_readout: Array[Label] = []
var jump_buttons := {}
var id_field := LineEdit.new()


func _ready() -> void:
	_panel(0, 0, 1440, 824 if embedded else 900, BACKGROUND)
	_label(30, 14, 580, 42, "Gangway crossing", 31)
	_label(32, 56, 770, 22, "Uneven ground  ›  Hinged gangway  ›  Landship deck", 16, MUTED)
	_button(884, 33, 162, 37, "Reset camera", _reset_view)
	_option(634, 32, 232, ["Gangway", "Obstacle course", "Shelter drill", "Distant rail", "Deck loss", "Narrow turn", "Wide turn"], trial, _select_trial)
	_create_view()
	_create_controls()
	_rebuild()


func _create_view() -> void:
	_panel(29, 86, AREA.x + 2, AREA.y + 2, LINE)
	_put(viewport_frame, 30, 87, AREA.x, AREA.y)
	viewport_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.size = AREA
	world.own_world_3d = true
	world.msaa_3d = Viewport.MSAA_2X
	viewport_frame.add_child(world)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("26394b")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("d6e7ff")
	environment.ambient_light_energy = .56
	camera.environment = environment
	world.add_child(camera)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-43, -52, 0)
	key.light_color = Color("fff1db")
	key.light_energy = 1.07
	key.shadow_enabled = true
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-21, 117, 0)
	fill.light_color = Color("c5dcf9")
	fill.light_energy = .57
	world.add_child(fill)


func _create_controls() -> void:
	_panel(1070, 87, 340, 600, PANEL)
	_label(1090, 101, 296, 28, "Trial", 21)
	if not embedded:
		_button(1252, 24, 158, 43, "Body workshop", _open_workshop)
	_put(id_field, 1090, 139, 205, 39)
	id_field.placeholder_text = "Person ID"
	id_field.text_submitted.connect(_select_id)
	_button(1303, 139, 86, 39, "Next", _next_id)
	identity = _label(1090, 182, 304, 25, "", 14, MUTED)
	_toggle(1090, 224, 145, "Moving deck", moving, _toggle_motion)
	_toggle(1244, 224, 145, "Carry case", loaded, _toggle_load)
	_toggle(1090, 267, 145, "Rail present", rail, _toggle_rail)
	_toggle(1244, 267, 145, "Contact guides", diagnostics, _toggle_guides)
	_label(1090, 322, 110, 30, "Camera", 16, MUTED)
	_option(1203, 318, 186, ["Fixed course", "Follow worker", "Fixed landing"], viewpoint, _select_view)
	_label(1090, 371, 105, 30, "Body detail", 16, MUTED)
	_option(1203, 368, 186, ["Automatic", "Close", "Medium", "Far"], 0, _select_detail)
	_panel(1090, 427, 299, 1, LINE)
	_label(1090, 443, 296, 28, "Live contacts", 21)
	contact_readout.append(_label(1090, 512, 297, 24, "", 16, GOLD))
	contact_readout.append(_label(1090, 482, 297, 24, "", 16, ACCENT))
	status = _label(1090, 555, 296, 113, "", 15, MUTED)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_put(time, 31, 714, 869, 39)
	time.focus_mode = Control.FOCUS_NONE
	time.step = 0.
	time.value_changed.connect(scrub)
	timecode = _label(915, 710, 131, 43, "", 15, TEXT)
	timecode.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	play = _button(30, 766, 109, 41, "Play", _toggle_play)
	speed = _button(149, 766, 71, 41, "1×", _toggle_speed)
	var x := 251
	for mark: String in JUMPS:
		jump_buttons[mark] = _button(x, 766, 119, 41, JUMPS[mark], _jump.bind(mark))
		x += 129
	_button(882, 766, 164, 41, "Copy example", _copy_example)
	_label(1090, 714, 324, 26, "Drag to orbit  ·  Scroll to zoom", 14, MUTED)
	_label(1090, 742, 324, 26, "Space to play  ·  Arrows to step", 14, MUTED)


func example() -> String:
	return """extends Node3D
const Course := preload("res://examples/gangway/course.gd")
const Stage := preload("res://examples/gangway/stage.gd")
var stage := Stage.new()
var clock := %.9f

func _ready():
	var person := Seedpath.create(%d).child("person", %s)
	var body := BTHumanoids.new().generate_body(person, BTHumanoids.Form.HUMAN, %d, %d, %s, %s)
	body.dress("fitted")
	body.equip("footwear", "boots")
%s
	body.skin_color = body.get_head().get("skin_color")
	stage.animate_head = %s
	add_child(stage)
	stage.setup(body, Course.new(body.rig, %s, %s, %s, %d))
	body.detail = %d
	stage.show_contacts = %s
	stage.sample(clock)

func _process(delta):
	clock = fposmod(clock + delta * %s, stage.course.plan.duration)
	stage.sample(clock)
""" % [clock, world_seed, var_to_str(person_id), build, pelvis, var_to_str(overrides), var_to_str(movement),
		Heads.example("body", BTHumanoids.Form.HUMAN, head_edits, true, false, .91).indent("\t"),
		head_edits.get("idle", true),
		moving, rail, loaded, trial, resolution, diagnostics, ".25" if slow else "1."]


func _copy_example():
	DisplayServer.clipboard_set(example())


func _rebuild() -> void:
	if stage:
		stage.free()
	var person := Seedpath.create(world_seed).child("person", person_id)
	var body := generator.generate_body(person, BTHumanoids.Form.HUMAN, build, pelvis, overrides, movement)
	body.dress("fitted")
	body.equip("footwear", "boots")
	var traits := Heads.controls(head_edits, body.rig.profile.values.age_years)
	var head := faces.generate_portrait(person, traits)
	if head:
		Heads.style(head, head_edits, camera)
		body.skin_color = head.skin_color
		body.attach_head(head, .91)
	stage = Stage.new()
	stage.animate_head = head_edits.get("idle", true)
	world.add_child(stage)
	stage.setup(body, Course.new(body.rig, moving, rail, loaded, trial))
	stage.show_contacts = diagnostics
	id_field.text = person_id
	identity.text = "%s  ·  %d cm" % [BTHumanoids.Motion.TYPES[body.rig.type][0], roundi(body.rig.height * 100.)]
	_update_course()


func _select_trial(value: int):
	var was_turn := trial in [Course.Trial.NARROW, Course.Trial.WIDE]
	trial = value as Course.Trial
	if was_turn != (trial in [Course.Trial.NARROW, Course.Trial.WIDE]):
		_reset_view()
	_swap_course()


func _swap_course() -> void:
	if not stage:
		return
	stage.set_course(Course.new(stage.body.rig, moving, rail, loaded, trial))
	_update_course()


func _update_course() -> void:
	time.max_value = stage.course.plan.duration
	var deck: Node3D = stage.supports.get("deck")
	if deck:
		landing = Vector3(deck.position.x, deck.position.y + deck.scale.y * .5 + .8, stage.course.seam_z)
		overview = stage.body.position.lerp(landing, .63) + Vector3.UP * .20
	for mark: String in JUMPS:
		jump_buttons[mark].disabled = stage.course.marks.get(mark, INF) > time.max_value and mark != "brake"
	scrub(minf(clock, time.max_value))


func _sample(seconds: float) -> void:
	if not stage:
		return
	clock = clampf(seconds, 0., time.max_value)
	stage.sample(clock)
	_update_view()
	time.set_value_no_signal(clock)
	timecode.text = "%.2f / %.2fs" % [clock, time.max_value]
	for i in 2:
		var leg: Dictionary = stage.body.pose.sides[i]
		var state := "Swing"
		if leg.get("planted", false):
			state = String(leg.get("support", "")).replace("_", " ").capitalize()
			if state.is_empty():
				state = "Planted"
			elif leg.has("pivot"):
				state += " · Toe" if leg.pivot == leg.toe else " · Heel"
		contact_readout[i].text = "%s foot   ·   %s" % ["Right" if i == 0 else "Left", state]
	var pose := stage.body.pose
	var held: bool = pose.get("held", false)
	var load_state := "Carried" if held else "On support"
	var rails := 0
	var errors := PackedStringArray()
	for side: Dictionary in pose.sides:
		var gripping: bool = held or side.get("rail", false)
		var error: float = side.get("grip_error", 0.) * 1000.
		errors.append("%.1f mm" % error if gripping else "—")
		rails += int(side.get("rail", false))
	status.text = "Balance response   %d %%\n" % roundi(pose.get("balance", 0.) * 100.)
	if loaded:
		status.text += "Case   %s\n" % load_state
	if held or rails > 0:
		status.text += "Grip error (R / L)   %s\n" % "  /  ".join(errors)
	if rails:
		status.text += "Rail   %d %s\n" % [rails, "hand" if rails == 1 else "hands"]
	if trial == Course.Trial.DRILL and moving:
		status.text += Course.drill_state(clock - stage.course.marks.rail)
	if stage.course.blocked:
		status.text += "Case blocked by landing barrier"
	if pose.get("support_lost", false):
		status.text += "Support lost"


func _update_view() -> void:
	var focus := Vector3(0., .45, -2.5)
	var distance := 5.35
	if viewpoint == 1 and stage:
		focus = stage.body.position + Vector3(0., .79, 0.)
		distance = 2.75
	elif viewpoint == 2:
		focus = landing
		distance = 3.20
	else:
		focus = overview
	var heading := Basis(Vector3.UP, azimuth) * Basis(Vector3.RIGHT, -elevation)
	camera.size = distance / zoom
	camera.position = focus + heading.z * 9.
	camera.look_at(focus)
	if stage:
		if stage.body.detail != resolution:
			stage.body.detail = resolution


func _process(delta: float) -> void:
	if running and stage and time.max_value > 0.:
		var next := clock + delta * (.25 if slow else 1.)
		if next >= time.max_value and (trial == Course.Trial.LOST_DECK or stage.course.blocked):
			scrub(time.max_value)
		else:
			_sample(fposmod(next, time.max_value))


func scrub(seconds: float) -> void:
	running = false
	play.text = "Play"
	_sample(seconds)


func _toggle_play() -> void:
	if not stage or time.max_value <= 0.:
		return
	running = not running
	play.text = "Pause" if running else "Play"


func _toggle_speed() -> void:
	slow = not slow
	speed.text = "0.25×" if slow else "1×"


func _select_id(value: String) -> void:
	var entered := value.strip_edges()
	if not entered.is_empty() and entered != person_id:
		person_id = entered
		_rebuild()
	id_field.text = person_id
	id_field.release_focus()


func _next_id() -> void:
	var next := 0
	if person_id.begins_with("port/") and person_id.substr(5).is_valid_int():
		next = posmod(person_id.substr(5).to_int() + 1, 25)
	_select_id("port/%02d" % next)


func _toggle_motion(value: bool) -> void:
	moving = value
	_swap_course()


func _toggle_load(value: bool) -> void:
	loaded = value
	_swap_course()


func _toggle_rail(value: bool) -> void:
	rail = value
	_swap_course()


func _toggle_guides(value: bool) -> void:
	diagnostics = value
	if stage:
		stage.show_contacts = value


func _select_view(value: int) -> void:
	viewpoint = value
	_reset_view()


func _select_detail(value: int) -> void:
	resolution = [BTHumanoids.Detail.AUTO, BTHumanoids.Detail.CLOSE, BTHumanoids.Detail.MEDIUM, BTHumanoids.Detail.FAR][value]
	_update_view()


func _reset_view() -> void:
	var turn := trial in [Course.Trial.NARROW, Course.Trial.WIDE]
	azimuth = 2.65 if turn else -2.10
	elevation = .64 if turn else .29
	zoom = 1.
	_update_view()


func _jump(mark: String) -> void:
	if stage and stage.course.marks.has(mark):
		scrub(stage.course.marks[mark])


func _open_workshop() -> void:
	get_tree().change_scene_to_file("res://examples/workshop/main.tscn")


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not stage:
		return
	if event is InputEventKey and event.pressed and not id_field.has_focus():
		match event.keycode:
			KEY_SPACE:
				if not event.echo:
					_toggle_play()
			KEY_S:
				if not event.echo:
					_toggle_speed()
			KEY_HOME:
				_reset_view()
			KEY_LEFT:
				scrub(clock - 1. / 30.)
			KEY_RIGHT:
				scrub(clock + 1. / 30.)
			_:
				return
		get_viewport().set_input_as_handled()
	if event is InputEventMouseButton:
		var inside := viewport_frame.get_global_rect().has_point(event.position)
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed and inside
			if dragging:
				id_field.release_focus()
		if event.pressed and inside and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom = clampf(zoom * (1.10 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1. / 1.10), .67, 2.8)
			_update_view()
	if event is InputEventMouseMotion and dragging:
		azimuth -= event.relative.x * .007
		elevation = clampf(elevation + event.relative.y * .005, .04, 1.45)
		_update_view()


func _put(node: Control, x: float, y: float, width: float, height: float) -> void:
	add_child(node)
	node.position = Vector2(x, y)
	node.size = Vector2(width, height)


func _panel(x: float, y: float, width: float, height: float, color: Color) -> void:
	var panel := ColorRect.new()
	panel.color = color
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(panel, x, y, width, height)


func _label(x: float, y: float, width: float, height: float, words: String, font: int, color := TEXT) -> Label:
	var item := Label.new()
	item.text = words
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.add_theme_font_size_override("font_size", font)
	item.add_theme_color_override("font_color", color)
	_put(item, x, y, width, height)
	return item


func _style(color: Color, edge: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(6)
	box.content_margin_left = 11.
	box.content_margin_right = 11.
	return box


func _decorate(item: Button) -> void:
	item.focus_mode = Control.FOCUS_NONE
	item.add_theme_font_size_override("font_size", 15)
	item.add_theme_color_override("font_color", TEXT)
	item.add_theme_color_override("font_hover_color", ACCENT)
	item.add_theme_color_override("font_pressed_color", ACCENT)
	item.add_theme_color_override("font_hover_pressed_color", ACCENT)
	item.add_theme_stylebox_override("normal", _style(Color("203349"), LINE))
	item.add_theme_stylebox_override("hover", _style(Color("29425a"), MUTED))
	item.add_theme_stylebox_override("pressed", _style(Color("173c40"), ACCENT))
	item.add_theme_stylebox_override("hover_pressed", _style(Color("173c40"), ACCENT))


func _button(x: float, y: float, width: float, height: float, words: String, action: Callable) -> Button:
	var item := Button.new()
	_decorate(item)
	item.text = words
	item.pressed.connect(action)
	_put(item, x, y, width, height)
	return item


func _toggle(x: float, y: float, width: float, words: String, checked: bool, action: Callable) -> void:
	var item := Button.new()
	_decorate(item)
	item.text = words
	item.toggle_mode = true
	item.button_pressed = checked
	item.toggled.connect(action)
	_put(item, x, y, width, 35)


func _option(x: float, y: float, width: float, choices: Array, selected: int, action: Callable) -> void:
	var item := OptionButton.new()
	_decorate(item)
	for choice: String in choices:
		item.add_item(choice)
	item.select(selected)
	item.item_selected.connect(action)
	_put(item, x, y, width, 38)
