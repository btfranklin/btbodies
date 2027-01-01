extends Node
## Both panes use the same runtime API available to games.
const Character := preload("character.gd")
const Presets := preload("presets.gd")
const Heads := preload("heads.gd")
const HeadEditor := preload("head_editor.gd")
const Life := preload("life.gd")
const ConditionEditor := preload("condition_editor.gd")
const Outfits := preload("outfits.gd")
const ProfileEditor := preload("profile_editor.gd")
const MovementEditor := preload("movement_editor.gd")
const Silhouette := preload("silhouette.gdshader")
const Structure := preload("structure.gd")
const Stage := preload("stage.gd")
const Targets := preload("targets.gd")
const Route := preload("res://examples/route.gd")
const Supports := preload("res://examples/supports.gd")
const Elbow := preload("res://examples/elbow/elbow.tscn")
const Shoulder := preload("res://examples/shoulder/shoulder.tscn")
const Reach := preload("res://examples/shoulder/reach.tscn")
const Leg := preload("res://examples/leg/leg.tscn")
const Hand := preload("res://examples/hand/hand.tscn")
const Foot := preload("res://examples/foot/foot.tscn")
const Full := preload("res://examples/body/body.tscn")
const Gangway := preload("res://examples/gangway/main.tscn")
enum Tab { MOTION, ELBOW, SHOULDER, REACH, LEG, HAND, FOOT, FULL, GANGWAY }
const WORLD := 2857927792
const SURFACE := Color("142234")
const BASE := Color("0c1623")
const INSET := Color("203248")
const LINE := Color("30445a")
const BRIGHT := Color("f1f4f5")
const MUTED := Color("a3b8ca")
const GREEN := Color("75e2c6")
const AMBER := Color("ffc17f")
const FORMS := ["Joint guide", "Skeleton", "Robot", "Human", "Compare"]
const VIEWS := [BTHumanoids.Form.GUIDES, BTHumanoids.Form.SKELETON, BTHumanoids.Form.ROBOT, BTHumanoids.Form.HUMAN]
const COMPARE := 4
const CYCLES := ["Walk", "Lift case"]
const ACTIONS := {
	"Walk": "walk", "Lift case": "lift", "Full route": "route", "Idle and look": "idle",
	"Walk and run": "travel", "Turn": "turn", "Carry case": "carry", "Sit and stand": "sit",
	"Stairs": "stairs", "Ladder": "ladder",
}
# An oblique view keeps the ladder rails clear of the face.
const VIEW_ANGLES := {
	"Full route": .94, "Walk and run": -.92, "Carry case": .75,
	"Sit and stand": 1.20, "Stairs": 1.23, "Ladder": 1.94
}
const HEAD_TYPES := BTHumanoids.HEAD_TYPES
const AREA := Vector2i(1052, 708)
var ui := Control.new()
var settings := Control.new()
var editor := ProfileEditor.new()
var head_editor := HeadEditor.new()
var head_edits := {}
var history := {}
var condition_editor := ConditionEditor.new()
var condition_timeline := BTHumanoids.Condition.new()
var condition_initial := {}
var condition_changes: Array = []
var condition_sample := {}
var condition_seconds := 0.
var condition_running := false
# Keep the selected task available when the timeline restores support.
var condition_task := -1
var presets := Presets.new()
var world_seed := WORLD
var seed_field := LineEdit.new()
var outfits := Outfits.new()
var structure := Structure.new()
var overrides := {}
var movement_editor := MovementEditor.new()
var identity_locks := {}
var movement_edits := {}
var movement_comparison := ""
var shared_phase := false
var silhouette := false
var viewport_frame: SubViewportContainer
var world := SubViewport.new()
var camera := Camera3D.new()
var lab: Control
var bodies := []
var stages := []
var names := []
var form_buttons := []
var motion := OptionButton.new()
var targets := Targets.new()
var adjust := Button.new()
var action: Label
var frames: Array[Node3D] = []
var supports: Array[Supports] = []
var tabs := []
var id_field := LineEdit.new()
var build := OptionButton.new()
var pelvis := OptionButton.new()
var play := Button.new()
var speed := Button.new()
var time := HSlider.new()
var progress: Label
var stats := []
var copy := Button.new()
var form := COMPARE
var detail := OptionButton.new()
var paused := false
var slow := false
var phase := .055
var cycles := 0
var yaw := .36
var orbited := false
var zoom := 1.
var dragging := false
var sequence := 0
var identity := "port/00"
var generator := BTHumanoids.new()
var faces := generator.faces


func put(parent: Node, item: Control, x: float, y: float, w: float, h: float):
	parent.add_child(item)
	item.position = Vector2(x, y)
	item.size = Vector2(w, h)


func panel(parent: Node, x, y, w, h, hue: Color):
	var rect := ColorRect.new()
	rect.color = hue
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	put(parent, rect, x, y, w, h)


func label(parent: Node, x, y, w, h, words: String, pt: int, hue: Color, center := false) -> Label:
	var item := Label.new()
	item.add_theme_font_size_override("font_size", pt)
	item.add_theme_color_override("font_color", hue)
	item.text = words
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if center:
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	put(parent, item, x, y, w, h)
	return item


func style(color: Color, edge: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(7)
	box.content_margin_left = 12
	box.content_margin_right = 12
	return box


func decorate(item: Button):
	item.focus_mode = Control.FOCUS_NONE
	item.add_theme_font_size_override("font_size", 16)
	item.add_theme_color_override("font_color", BRIGHT)
	item.add_theme_color_override("font_hover_color", GREEN)
	item.add_theme_color_override("font_pressed_color", GREEN)
	item.add_theme_color_override("font_hover_pressed_color", GREEN)
	item.add_theme_stylebox_override("normal", style(INSET, LINE))
	item.add_theme_stylebox_override("hover", style(Color("283e54"), MUTED))
	for state in ["pressed", "hover_pressed"]:
		item.add_theme_stylebox_override(state, style(Color("173e40"), GREEN))


func button(
	parent: Node, x, y, w, h, words: String, action: Callable, item := Button.new()
) -> Button:
	decorate(item)
	item.text = words
	item.pressed.connect(action)
	put(parent, item, x, y, w, h)
	return item


func select(buttons: Array, index: int):
	for i in buttons.size():
		buttons[i].toggle_mode = true
		buttons[i].set_pressed_no_signal(index == i)


func _ready():
	panel(self, 0, 0, 1440, 900, BASE)
	# Header and navigation stay available in both studies.
	var brand := label(self, 22, 12, 174, 50, "BTHumanoids", 24, GREEN)
	brand.add_theme_constant_override("outline_size", 1)
	panel(self, 200, 25, 1, 26, LINE)
	for i in Tab.size():
		var title := (
			[
				"Body motion",
				"Elbow lab",
				"Shoulder lab",
				"Reach lab",
				"Hip & knee",
				"Wrist & hand",
				"Ankle & foot",
				"Full body",
				"Gangway"
			][i]
			as String
		)
		tabs.append(button(self, 213 + 135 * i, 16, 128, 43, title, open_lab.bind(i)))
	select(tabs, 0)
	panel(self, 0, 75, 1440, 1, LINE)
	put(self, ui, 0, 76, 1440, 824)
	create_stage()
	create_controls()
	rebuild()


func create_stage():
	var container := SubViewportContainer.new()
	viewport_frame = container
	put(ui, container, 0, 0, AREA.x, AREA.y)
	world.size = AREA
	world.own_world_3d = true
	world.msaa_3d = Viewport.MSAA_2X
	container.add_child(world)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = Vector3(0, 1.56, 6)
	camera.rotation.x = -.108
	world.add_child(camera)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101d2d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfddfc")
	env.ambient_light_energy = .46
	# Reflect the studio in machined surfaces while keeping the flat backdrop.
	var studio := ProceduralSkyMaterial.new()
	studio.sky_top_color = Color("47556b")
	studio.sky_horizon_color = Color("bfd7ef")
	studio.ground_horizon_color = Color("c6c2b7")
	studio.ground_bottom_color = Color("11161d")
	env.sky = Sky.new()
	env.sky.sky_material = studio
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	camera.environment = env
	for i in 2:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-32, -36, 0) if i == 0 else Vector3(14, 132, 0)
		light.light_energy = 1.05 if i == 0 else .72
		world.add_child(light)
		var frame := Node3D.new()
		world.add_child(frame)
		frames.append(frame)
		var stage := Stage.new()
		world.add_child(stage)
		stages.append(stage)
		names.append(label(ui, 0, 642, 260, 36, "", 18, AMBER if i == 0 else GREEN, true))
	var hint := label(ui, 30, 14, 560, 32, "Drag to orbit     /     Scroll to zoom", 15, MUTED)
	action = label(ui, 298, 14, 220, 32, "", 16, GREEN, true)
	for caption in [hint, action] + names:
		caption.add_theme_color_override("font_outline_color", env.background_color)
		caption.add_theme_constant_override("outline_size", 5)
	button(ui, 533, 13, 110, 38, "Condition", open_condition)
	button(ui, 653, 13, 104, 38, "Head", open_head)
	button(ui, 768, 13, 124, 38, "Presets", open_presets)
	button(ui, 903, 13, 120, 38, "Reset view", reset_view)


func create_controls():
	put(ui, settings, 1052, 0, 388, 824)
	panel(settings, 0, 0, 388, 824, SURFACE)
	panel(settings, 0, 0, 1, 824, LINE)
	label(settings, 32, 20, 204, 40, "Body settings", 25, BRIGHT)
	button(settings, 248, 20, 106, 40, "Outfits", open_outfits)
	label(settings, 32, 72, 123, 24, "World seed", 15, MUTED)
	label(settings, 163, 72, 100, 24, "Person ID", 15, MUTED)
	for field: LineEdit in [seed_field, id_field]:
		field.add_theme_stylebox_override("normal", style(BASE, LINE))
		field.add_theme_stylebox_override("focus", style(BASE, GREEN))
		field.add_theme_color_override("font_color", BRIGHT)
		field.add_theme_font_size_override("font_size", 15)
	seed_field.text = str(world_seed)
	seed_field.max_length = 17
	seed_field.text_submitted.connect(change_world)
	seed_field.focus_exited.connect(func(): change_world(seed_field.text))
	put(settings, seed_field, 32, 103, 123, 44)
	id_field.text = identity
	id_field.max_length = 72
	id_field.text_submitted.connect(change_id)
	id_field.focus_exited.connect(func(): change_id(id_field.text))
	put(settings, id_field, 163, 103, 99, 44)
	button(settings, 272, 103, 82, 44, "Next", next_id)
	label(settings, 32, 162, 320, 24, "Build", 15, MUTED)
	decorate(build)
	build.add_item("From seed")
	for shape in BTHumanoids.Motion.TYPES:
		build.add_item(shape[0])
	build.select(1)
	build.item_selected.connect(func(_i): rebuild())
	put(settings, build, 32, 192, 156, 44)
	label(settings, 198, 162, 156, 24, "Pelvis", 15, MUTED)
	decorate(pelvis)
	for preset in ["From seed", "Male", "Female"]:
		pelvis.add_item(preset)
	pelvis.item_selected.connect(func(_i): rebuild())
	put(settings, pelvis, 198, 192, 156, 44)
	label(settings, 32, 254, 156, 24, "Body", 15, MUTED)
	button(settings, 198, 244, 156, 33, "Structure", open_structure)
	for i in FORMS.size():
		form_buttons.append(
			button(
				settings,
				32 + 166 * (i % 2),
				284 + 51 * floori(i * .5),
				156,
				42,
				FORMS[i],
				set_form.bind(i)
			)
		)
	decorate(detail)
	for item in ["Auto detail", "Close", "Medium", "Far"]:
		detail.add_item(item)
	detail.item_selected.connect(func(i):
		bodies[0].set_detail(i)
		refresh()
	)
	put(settings, detail, 198, 386, 156, 42)
	label(settings, 32, 441, 320, 24, "Motion", 15, MUTED)
	decorate(motion)
	for task in CYCLES + Route.TASKS + ["Park"]:
		motion.add_item(task)
	motion.item_selected.connect(choose_motion)
	put(settings, motion, 32, 468, 206, 44)
	button(settings, 248, 468, 106, 44, "Targets", open_targets, adjust)
	panel(settings, 32, 532, 322, 1, LINE)
	label(settings, 32, 540, 322, 32, "Measurements", 19, BRIGHT)
	for i in 5:
		var y := 578 + i * 28
		label(
			settings,
			32,
			y,
			190,
			27,
			["Height", "Shoulder span", "Stride", "Walk cycle", "Hip joint span"][i],
			16,
			MUTED
		)
		var value := label(settings, 208, y, 146, 27, "", 16, BRIGHT)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		stats.append(value)
	button(settings, 32, 735, 156, 48, "Proportions", open_editor)
	button(settings, 198, 735, 156, 48, "Copy example", copy_example, copy)
	button(settings, 198, 434, 156, 28, "Personality", open_movement)
	for page in [presets, head_editor, condition_editor, movement_editor]:
		put(ui, page, 1052, 0, 388, 824)
		page.build(self)
		page.closed.connect(close_editor)
		page.hide()
	head_editor.applied.connect(apply_head)
	put(ui, editor, 1052, 0, 388, 824)
	editor.build(self)
	editor.closed.connect(close_editor)
	editor.applied.connect(apply_overrides)
	editor.hide()
	put(ui, targets, 1052, 0, 388, 824)
	targets.build(self)
	targets.changed.connect(prepare_motion)
	targets.closed.connect(close_editor)
	targets.hide()
	put(ui, outfits, 1052, 0, 388, 824)
	outfits.build(self)
	outfits.closed.connect(close_editor)
	outfits.hide()
	put(ui, structure, 1052, 0, 388, 824)
	structure.build(self)
	structure.closed.connect(close_editor)
	structure.hide()
	panel(ui, 0, 708, 1052, 1, LINE)
	button(ui, 32, 742, 110, 44, "Pause", toggle_play, play)
	button(ui, 154, 742, 89, 44, "1×", toggle_speed, speed)
	time.min_value = 0.
	time.max_value = 1.
	time.step = .00001
	time.focus_mode = Control.FOCUS_NONE
	time.value_changed.connect(scrub)
	put(ui, time, 275, 746, 633, 36)
	progress = label(ui, 924, 742, 100, 44, "", 17, BRIGHT, true)


func open_history():
	condition_running = false
	var dialog := Life.Editor.new()
	add_child(dialog)
	dialog.open(history,history.get("age",condition_actor().rig.profile.values.age_years),apply_history,condition_sample.get("age_years"))


func history_pair() -> bool:
	return form == BTHumanoids.Form.HUMAN and history.get("paired",false)


func apply_history(data: Dictionary) -> String:
	var error := Life.Editor.validate(data)
	if error:
		return error
	var age: Variant = condition_sample.get("age_years",data.get("age",overrides.get("age_years")))
	error = outfits.fitting.conflict(faces,person_for("body"),head_edits,age,outfits.fitting.request,data,condition_sample)
	if error:
		return error
	history = data.duplicate(true)
	if history:
		form = BTHumanoids.Form.HUMAN
		movement_comparison = ""
		outfits.compare.select(0)
	rebuild()
	condition_editor.status.text = ""
	condition_editor.refresh_clock()
	return ""


func state_for(body: BTHumanoids.Body, task: Dictionary) -> Dictionary:
	# A managed human already inherits the history in its identity.
	var state := task.duplicate()
	if history and body.figure.form != BTHumanoids.Form.HUMAN:
		state = Life.resolve(body.rig.identity, history, 0, task).condition
	# A change of age rebuilds the identity, never the existing actor.
	if body.identity:
		state.erase("age_years")
	return state


func open_condition():
	close_editor()
	settings.hide()
	condition_editor.open()


func condition_actor() -> BTHumanoids.Body:
	return bodies[1 if form == COMPARE else 0]


func condition_end() -> float:
	return Character.condition_end(condition_changes)


func set_condition_timeline(initial: Dictionary, changes: Array, seconds: float) -> String:
	if not is_finite(seconds):
		return "Invalid condition playhead."
	var timeline := BTHumanoids.Condition.new(initial, changes)
	var limbs := BTHumanoids.Structure.STANDARD
	for socket in structure.edits:
		var part: Dictionary = structure.edits[socket]
		limbs = BTHumanoids.Structure.change(limbs, socket, part.kind, part.state)
	var error := Character.condition_error(timeline, changes, limbs)
	if not error.is_empty():
		return error
	var time := clampf(seconds, 0., Character.condition_end(changes))
	error = apply_condition_sample(timeline.sample(time))
	if not error.is_empty():
		return error
	condition_timeline = timeline
	condition_initial = initial.duplicate(true)
	condition_changes = changes.duplicate(true)
	condition_seconds = time
	condition_running = false
	return ""


func seek_condition(seconds: float) -> String:
	if not is_finite(seconds):
		return "Invalid condition playhead."
	var time := clampf(seconds, 0., condition_end())
	var error := apply_condition_sample(condition_timeline.sample(time))
	if error.is_empty():
		condition_seconds = time
	return error


func apply_condition_sample(sample: Dictionary) -> String:
	if sample == condition_sample:
		return ""
	for body: BTHumanoids.Body in bodies:
		if not body.validate_condition(state_for(body, sample)):
			return body.last_error
	var requested := motion.selected if condition_task < 0 else condition_task
	var shape_changed := BTHumanoids.Condition.shape(sample) != BTHumanoids.Condition.shape(condition_sample)
	if shape_changed:
		var reason := fit_error(head_edits, overrides, sample)
		if reason:
			return reason
	var previous := condition_sample
	var previous_task := condition_task
	condition_task = requested if requested < motion.item_count - 1 else -1
	condition_sample = sample
	if shape_changed:
		motion.select(requested)
		rebuild()
	else:
		for body: BTHumanoids.Body in bodies:
			if not body.set_condition(state_for(body, sample)):
				condition_sample = previous
				condition_task = previous_task
				for actor: BTHumanoids.Body in bodies:
					if actor == body:
						break
					actor.set_condition(state_for(actor, previous))
				return body.last_error
		update_motion_choices()
		if motion.is_item_disabled(motion.selected) or (on_route() and not all_routes_active()):
			prepare_motion()
		elif motion.selected != requested and not motion.is_item_disabled(requested):
			motion.select(requested)
			prepare_motion()
		else:
			refresh()
	condition_task = requested if motion.selected != requested else -1
	return ""


func all_routes_active() -> bool:
	for body: BTHumanoids.Body in bodies:
		if body.visible and body.activity == null:
			return false
	return true


func open_presets():
	close_editor()
	settings.hide()
	presets.open()


func capture_preset() -> Dictionary:
	return Character.capture(self)


func restore_preset(data: Dictionary) -> String:
	return Character.restore(self, data)


func open_head():
	close_editor()
	settings.hide()
	head_editor.open(self)


func apply_head(edits: Dictionary):
	if not Heads.valid(edits):
		return
	if not Heads.haircut_error(edits, faces.get_traits(person_for("body")).hair_length).is_empty():
		return
	if not accept_fit(fit_error(edits, overrides, condition_sample)):
		return
	head_edits = edits
	close_editor()
	rebuild()


func open_editor():
	settings.hide()
	editor.start(overrides, resolve_profile)


func open_movement():
	close_editor()
	settings.hide()
	movement_editor.open()


func source_for(domain: String) -> Dictionary:
	return identity_locks.get(domain, {"world": world_seed, "person": identity})


func person_for(domain: String) -> Seedpath.Seed:
	return Character.seed_for_source(source_for(domain))


func movement_for(index: int) -> Dictionary:
	if index == 1 and not movement_comparison.is_empty():
		return BTHumanoids.Movement.PRESETS[movement_comparison]
	return BTHumanoids.Movement.new(person_for("movement"), movement_edits).values


func set_identity_lock(domain: String, locked: bool):
	if domain == "body" and not can_change_person(world_seed, identity):
		movement_editor.locks.body.set_pressed_no_signal(not locked)
		return
	if locked:
		identity_locks[domain] = {"world": world_seed, "person": identity}
	else:
		identity_locks.erase(domain)
	rebuild()


func compare_movement(preset: String):
	movement_comparison = preset
	if preset and history:
		history.paired = false
	if not preset.is_empty() and form == COMPARE:
		form = BTHumanoids.Form.HUMAN
	rebuild()


func view_silhouette(enabled: bool):
	silhouette = enabled
	world.transparent_bg = enabled
	if enabled:
		var material := ShaderMaterial.new()
		material.shader = Silhouette
		viewport_frame.material = material
	else:
		viewport_frame.material = null
	refresh()


func resolve_profile(proposed: Dictionary) -> BTHumanoids.Profile:
	var rig: BTHumanoids.Motion = bodies[0].rig
	return BTHumanoids.Motion.new(rig.identity, rig.type, pelvis.selected, proposed).profile


func open_targets():
	settings.hide()
	targets.open(motion.text)


func open_outfits():
	if not movement_comparison.is_empty():
		compare_movement("")
	if form != BTHumanoids.Form.HUMAN:
		set_form(BTHumanoids.Form.HUMAN)
	settings.hide()
	outfits.open()


func compare_outfits(other_build: int):
	# Keep the primary wearer, pose and camera while changing the right pane.
	var variant := BTHumanoids.Form.HUMAN if outfits.comparing() else BTHumanoids.Form.GUIDES
	if bodies[1].rig.type != other_build or bodies[1].figure.form != variant:
		bodies[1].free()
		bodies[1] = make_actor(variant, 1, other_build)
	show_panes()
	prepare_motion()


func open_structure():
	settings.hide()
	structure.refresh()
	structure.show()


func close_editor():
	condition_running = false
	condition_editor.hide()
	presets.hide()
	head_editor.hide()
	movement_editor.hide()
	structure.hide()
	outfits.close()
	targets.hide()
	editor.hide()
	settings.show()


func apply_overrides(proposed: Dictionary):
	if not accept_fit(fit_error(head_edits, proposed, condition_sample)):
		return
	overrides = proposed
	close_editor()
	rebuild()


func age_controls(profile: BTHumanoids.Profile, index := 0) -> BTFaces.Controls:
	var age_edited := overrides.has("age_years") or condition_sample.has("age_years")
	return Heads.controls(head_edits, profile.values.age_years if age_edited or history else null,
		Life.sample(history,index,condition_sample))


func fit_error(edits: Dictionary, traits: Dictionary, sample: Dictionary) -> String:
	var age: Variant = sample.get("age_years", history.get("age",traits.get("age_years")))
	return outfits.fitting.conflict(faces, person_for("body"), edits, age, outfits.fitting.request,history,sample)


func can_change_person(world: int, id: String) -> bool:
	var next := Seedpath.create(world).child("person", id)
	var conflict := Heads.haircut_error(head_edits, faces.get_traits(next).hair_length)
	if not conflict:
		var age: Variant = condition_sample.get("age_years", history.get("age",overrides.get("age_years")))
		conflict = outfits.fitting.conflict(faces, next, head_edits, age, outfits.fitting.request,history,condition_sample)
	return accept_fit(conflict)


func accept_fit(conflict: String) -> bool:
	if conflict.is_empty():
		return true
	var notice := AcceptDialog.new()
	notice.title = "Head fitting"
	notice.dialog_text = conflict
	add_child(notice)
	notice.visibility_changed.connect(func():
		if not notice.visible:
			notice.queue_free()
	)
	notice.popup_centered()
	return false


func change_world(value: String):
	var clean := value.strip_edges()
	if clean.is_valid_int() and Seedpath.create(clean.to_int()) != null and clean.to_int() != world_seed and (identity_locks.has("body") or can_change_person(clean.to_int(), identity)):
		world_seed = clean.to_int()
		rebuild()
	seed_field.text = str(world_seed)
	seed_field.release_focus()


func change_id(value: String):
	var clean := value.strip_edges()
	if clean != "" and clean != identity and (identity_locks.has("body") or can_change_person(world_seed, clean)):
		identity = clean
		rebuild()
	id_field.text = identity
	id_field.release_focus()


func next_id():
	sequence += 1
	if identity == "port/%02d" % sequence:
		sequence += 1
	change_id("port/%02d" % sequence)


func resolve_head(person: Seedpath.Seed, variant: BTHumanoids.Form, index: int) -> BTFaces.Identity:
	if variant == BTHumanoids.Form.GUIDES:
		return null
	var age: Variant = condition_sample.get("age_years", history.get("age", overrides.get("age_years")))
	var edits := head_edits if variant == BTHumanoids.Form.HUMAN else {}
	var controls := Heads.controls(edits, age, Life.sample(history, index if history_pair() else 0, condition_sample))
	var layout := BTFaces.RobotLayout.GENERATED
	if variant == BTHumanoids.Form.ROBOT:
		layout = BTFaces.RobotLayout[head_edits.get("layout", "GENERATED")]
	return faces.resolve(person, controls, HEAD_TYPES[variant], layout)


func make_actor(variant: BTHumanoids.Form, index: int, body_build: int) -> BTHumanoids.Body:
	var person := person_for("body")
	var body: BTHumanoids.Body
	if variant == BTHumanoids.Form.GUIDES:
		body = generator.generate_body(person, variant, body_build, pelvis.selected, overrides, movement_for(index))
	else:
		var resolved := resolve_head(person, variant, index)
		var shape := overrides.duplicate()
		shape.erase("age_years")
		body = generator.from_identity(resolved, body_build, pelvis.selected, shape,
				movement_for(index), Heads.initial_level(head_edits))
		if variant == BTHumanoids.Form.HUMAN:
			body.auto_head_detail = head_edits.get("face_detail", "Automatic") == "Automatic"
			body.set_detail(detail.selected)
			Heads.style(body.get_head(), head_edits)
		elif not Heads.automatic(variant, head_edits):
			Heads.direct(body.get_head(), variant, head_edits)
	structure.fit(body)
	var state := state_for(body, condition_sample)
	if state and not body.set_condition(state):
		push_error(body.last_error)
	frames[index].add_child(body)
	return body


func has_pair() -> bool:
	return form == COMPARE or history_pair() or outfits.comparing() or not movement_comparison.is_empty()


func rebuild():
	for body in bodies:
		body.free()
	bodies.clear()
	for i in 2:
		var variant: BTHumanoids.Form = VIEWS[i + 1 if form == COMPARE else form]
		# The unused pane needs only a rig for the structure editor.
		if i == 1 and not has_pair():
			variant = BTHumanoids.Form.GUIDES
		bodies.append(make_actor(variant, i, build.selected - 1))
	if form == BTHumanoids.Form.HUMAN:
		outfits.fit(bodies[0])
	var rig: BTHumanoids.Motion = bodies[0].rig
	stats[0].text = "%d cm" % roundi(rig.height * 100.)
	stats[1].text = "%.1f cm" % (rig.span * 100.)
	stats[2].text = "%.2f m" % rig.stride
	stats[3].text = "%.2f s" % rig.period
	stats[4].text = "%.1f cm" % (rig.width * 100.)
	show_panes()
	prepare_motion()
	if movement_editor.visible:
		movement_editor.refresh()


func set_form(index: int):
	if form == index:
		select(form_buttons, form)
		return
	form = index
	if form == COMPARE:
		movement_comparison = ""
	rebuild()


func show_panes():
	select(form_buttons, form)
	detail.disabled = form != BTHumanoids.Form.HUMAN
	for i in 2:
		var shown := i == 0 or has_pair()
		bodies[i].visible = shown
		frames[i].visible = shown
		stages[i].visible = shown and not on_route()
		names[i].visible = shown and not silhouette
		names[i].text = FORMS[bodies[i].figure.form].to_upper()
	if has_pair() and form == BTHumanoids.Form.HUMAN:
		outfits.fit_other(bodies[1])


func parked() -> bool:
	return motion.text == "Park"


func on_route() -> bool:
	return motion.selected >= CYCLES.size() and not parked()


func choose_motion(index: int):
	condition_task = -1
	motion.select(index)
	cycles = 0
	if not orbited:
		yaw = VIEW_ANGLES.get(motion.text, .36)
	if on_route():
		phase = 0.
	prepare_motion()


func update_motion_choices():
	for i in motion.item_count - 1:
		var action_name: String = ACTIONS[motion.get_item_text(i)]
		var available := true
		for actor: BTHumanoids.Body in bodies:
			if actor.visible and not actor.supports(action_name):
				available = false
		motion.set_item_disabled(i, not available)


func prepare_motion():
	update_motion_choices()
	if motion.is_item_disabled(motion.selected):
		motion.select(motion.item_count - 1)
	if parked() and condition_task < 0:
		phase = 0.
		cycles = 0
	play.disabled = parked()
	speed.disabled = parked()
	time.editable = not parked()
	adjust.disabled = not on_route()
	adjust.tooltip_text = "Choose a route to edit its targets." if adjust.disabled else ""
	if not on_route():
		for props in supports:
			props.free()
		supports.clear()
	for i in bodies.size():
		var body: BTHumanoids.Body = bodies[i]
		body.transform = Transform3D.IDENTITY
		stages[i].visible = body.visible and not on_route()
		if on_route():
			if i == supports.size():
				var props := Supports.new()
				frames[i].add_child(props)
				supports.append(props)
			if not body.follow(Route.build(body.rig, motion.text, targets.values)):
				motion.select(motion.item_count - 1)
				prepare_motion()
				return
			supports[i].setup(body.activity)
		elif parked():
			body.park()
		elif motion.selected == 0:
			body.walk()
		else:
			body.lift()
		body.playing = false
	if structure.visible:
		structure.refresh()
	refresh()


func duration() -> float:
	var actor := condition_actor()
	if history or not condition_sample.is_empty() or (actor.figure.form == BTHumanoids.Form.ROBOT and actor.machine.has("purpose")):
		return actor.motion_duration()
	if on_route():
		return bodies[0].activity.duration
	return 4. if motion.selected == 1 else bodies[0].rig.period


func refresh():
	copy.text = "Copy example"
	if bodies.is_empty():
		return
	action.visible = not silhouette
	var rig: BTHumanoids.Motion = bodies[0].rig
	camera.position.x = 0.
	camera.size = 2.49 * rig.height / 1.74 / zoom
	camera.position.y = (
		.646 + (.91 if zoom <= 1. else lerpf(.91, 1.38, (zoom - 1.) / 1.35)) * rig.height / 1.74
	)
	for i in 2:
		var body: BTHumanoids.Body = bodies[i]
		if not body.visible:
			continue
		names[i].visible = not silhouette
		if on_route() and supports.size() > i:
			supports[i].props.visible = not silhouette
		var offset: float = (i - .5) * 460. if bodies[1].visible else 0.
		stages[i].position.x = offset * camera.size / AREA.y
		stages[i].rotation.y = yaw
		var view := Transform3D(Basis(Vector3.UP, PI + yaw), stages[i].position)
		frames[i].transform = view.translated_local(-body.position)
		names[i].position.x = AREA.x * .5 + offset - 130.
	advance()


func pose(i: int):
	var body: BTHumanoids.Body = bodies[i]
	var unit := body.rig.height / 1.74
	if not parked():
		if not movement_comparison.is_empty():
			var progress := phase if shared_phase else phase * duration() / body.motion_duration()
			body.seek_motion(clampf(progress, 0., 1.) if on_route() else fposmod(progress, 1.))
		elif history or not condition_sample.is_empty() or (body.figure.form == BTHumanoids.Form.ROBOT and body.machine.has("purpose")):
			body.seek_motion(phase)
		elif on_route():
			body.seek_time(phase * bodies[0].activity.duration)
		else:
			body.seek(phase)
	if not on_route():
		var travel := (body.phase + cycles) * body.rig.stride if motion.selected == 0 else 0.
		stages[i].draw_stage(body.pose, travel, unit, body.limbs, not silhouette)
	else:
		body.transform = body.displacement
		# Track translation only. Turning the camera with the actor would hide pivots.
		frames[i].position = stages[i].position - frames[i].basis * body.position
		supports[i].update_pose(body)
	if body.supported_only:
		var platform: Stage = supports[i].props if on_route() else stages[i]
		platform.draw_support(body.pose.pelvis, unit)
	if body.figure.form == BTHumanoids.Form.HUMAN:
		names[i].text = outfits.caption(body) + "   /   " + BTHumanoids.Detail.find_key(body.active_detail)
	if history_pair():
		names[i].text = "%s   /   Age %.2f" % [Life.Editor.SIDES[i].to_upper(),body.rig.profile.values.age_years]
	if not movement_comparison.is_empty():
		names[i].text = "CURRENT" if i == 0 else movement_comparison.to_upper()
	var head := body.get_head()
	if head and Heads.automatic(body.figure.form, head_edits):
		head.sample_at((cycles + phase) * duration())


func advance():
	for i in bodies.size():
		if bodies[i].visible:
			pose(i)
	if outfits.fitting.is_visible_in_tree() and bodies[0].get_head():
		var head: Node3D = bodies[0].get_head()
		var center: Vector3 = head.global_transform * Vector3(0., -.068, .074)
		camera.size = .69 * head.global_basis.x.length() / zoom
		camera.position.x = center.x
		camera.position.y = center.y + (camera.position.z-center.z) * tan(.108)
	time.set_value_no_signal(phase)
	if parked():
		action.text = "Support required" if bodies[0].supported_only else "Parked"
		progress.text = "At rest"
	elif not on_route():
		action.text = ""
		progress.text = "%d %%" % roundi(phase * 100.)
	else:
		action.text = String(bodies[0].pose.action).capitalize()
		progress.text = "%.2f s" % (phase * duration())


func _process(dt: float):
	if condition_running and condition_editor.visible and ui.visible:
		var time_next := minf(condition_seconds + dt, condition_end())
		var error := seek_condition(time_next)
		if not error.is_empty():
			condition_editor.status.text = error
		if not error.is_empty() or time_next >= condition_end():
			condition_running = false
		condition_editor.refresh_clock()
	if not ui.visible or paused or parked() or presets.visible:
		return
	phase += dt * (.25 if slow else 1.) / duration()
	cycles += floori(phase)
	phase = fposmod(phase, 1.)
	advance()


func scrub(value: float):
	if parked():
		return
	phase = value
	if not paused:
		toggle_play()
	advance()


func toggle_play():
	if parked():
		return
	paused = not paused
	play.text = "Play" if paused else "Pause"


func toggle_speed():
	if parked():
		return
	slow = not slow
	speed.text = "0.25×" if slow else "1×"


func reset_view():
	orbited = false
	yaw = VIEW_ANGLES.get(motion.text, .36)
	zoom = 1.
	refresh()


func open_lab(tab: Tab):
	close_editor()
	select(tabs, tab)
	ui.visible = tab == Tab.MOTION
	if lab != null:
		lab.free()
		lab = null
	if tab == Tab.GANGWAY:
		lab = Gangway.instantiate()
		lab.embedded = true
		var source := source_for("body")
		lab.person_id = source.person
		lab.world_seed = source.world
		lab.head_edits = head_edits
		lab.build = build.selected - 1
		lab.pelvis = pelvis.selected
		lab.overrides = overrides
		lab.movement = movement_edits if source_for("movement") == source else movement_for(0)
		lab.generator = generator
		lab.faces = faces
		put(self, lab, 0, 76, 1440, 824)
	elif not ui.visible:
		lab = [Elbow, Shoulder, Reach, Leg, Hand, Foot, Full][tab - 1].instantiate()
		lab.rig = bodies[0].rig
		lab.subject = BTHumanoids.Motion.TYPES[lab.rig.type][0].to_upper()
		if tab == Tab.LEG:
			lab.person = lab.rig.identity
			lab.overrides = overrides
		if tab == Tab.FULL:
			lab.face_controls = age_controls(lab.rig.profile)
			lab.head_edits = head_edits
		put(self, lab, 80, 128, 1280, 720)


func example() -> String:
	var paired := has_pair()
	var source := source_for("body")
	var outfit_source := source_for("outfit")
	var code := (
		'var person := Seedpath.create(%d).child("person", %s)\n'
		% [source.world, JSON.stringify(source.person)]
	)
	if form == BTHumanoids.Form.HUMAN:
		code += 'var outfit_person := Seedpath.create(%d).child("person", %s)\n' % [
			outfit_source.world, JSON.stringify(outfit_source.person)
		]
	if on_route():
		code += '# Include both scene helpers below and res://examples/workshop/stage.gd.\n'
		code += 'const Route := preload("res://examples/route.gd")\n'
		code += 'const Supports := preload("res://examples/supports.gd")\n'
		code += 'var targets := %s\n' % JSON.stringify(targets.values, "", true, true)
	code += "var generator := BTHumanoids.new()\n"
	var shape := overrides.duplicate()
	if form != BTHumanoids.Form.GUIDES:
		shape.erase("age_years")
	var proportions := "{}"
	if shape:
		code += "var proportions := %s\n" % JSON.stringify(shape, "", true, true)
		proportions = "proportions"
	var age := var_to_str(history.get("age", overrides.get("age_years")))
	var has_condition := not condition_initial.is_empty() or not condition_changes.is_empty()
	if has_condition:
		code += "var timeline := BTHumanoids.Condition.new(%s, %s)\n" % [
			JSON.stringify(condition_initial, "", false, true),
			JSON.stringify(condition_changes, "", false, true),
		]
		code += "var condition := timeline.sample(%s)\n" % JSON.stringify(condition_seconds, "", false, true)
		code += 'var age: Variant = condition.get("age_years", %s)\n' % age
		if form != BTHumanoids.Form.GUIDES:
			code += 'condition.erase("age_years")\n'
		age = "age"
	var build_name: String = BTHumanoids.Build.find_key(build.selected - 1)
	var profile: String = BTHumanoids.Pelvis.find_key(pelvis.selected)
	for i in 2 if paired else 1:
		var variant: BTHumanoids.Form = VIEWS[1 + i if form == COMPARE else form]
		var key: String = BTHumanoids.Form.find_key(variant)
		var variable := key.to_lower()
		if i == 1 and (history_pair() or outfits.comparing() or not movement_comparison.is_empty()):
			variable = "other"
			build_name = BTHumanoids.Build.find_key(bodies[i].rig.type)
		var args := "BTHumanoids.Build.%s, BTHumanoids.Pelvis.%s, %s, %s" % [
			build_name, profile, proportions, JSON.stringify(movement_for(i), "", true, true)]
		if history:
			code += Life.example(variable, history, i if history_pair() else 0, age, has_condition)
		if variant == BTHumanoids.Form.GUIDES:
			code += "var %s := generator.generate_body(person, BTHumanoids.Form.GUIDES, %s)\n" % [variable, args]
		else:
			var controls := "null"
			var edits := head_edits if variant == BTHumanoids.Form.HUMAN else {}
			if age != "null" or history or Heads.anatomy(edits):
				code += Heads.example_controls(variable, edits, age, not history.is_empty())
				controls = variable + "_traits"
			var kind: String = BTFaces.HeadType.find_key(HEAD_TYPES[variant])
			var layout := ""
			if variant == BTHumanoids.Form.ROBOT and head_edits.has("layout"):
				layout = ", BTFaces.RobotLayout." + head_edits.layout
			code += "var %s_identity := generator.faces.resolve(person, %s, BTFaces.HeadType.%s%s)\n" % [
				variable, controls, kind, layout]
			code += "var %s := generator.from_identity(%s_identity, %s, %d)\n" % [
				variable, variable, args, Heads.initial_level(edits)]
			code += Heads.example_style(variable, variant, head_edits, not parked())
		code += structure.example(variable)
		if history and variant != BTHumanoids.Form.HUMAN:
			var task := "condition" if has_condition else "{}"
			if variant == BTHumanoids.Form.GUIDES:
				task = '{"age_years": %s}.merged(%s)' % [age, task]
			code += "%s.set_condition(BTHumanoids.History.resolve(person, %s_history, %s).condition)\n" % [
				variable, variable, task]
		elif has_condition:
			code += "%s.set_condition(condition)\n" % variable
		if variant == BTHumanoids.Form.HUMAN:
			code += "%s.set_detail(BTHumanoids.Detail.%s)\n" % [variable, BTHumanoids.Detail.find_key(detail.selected)]
			code += outfits.example(variable, i == 1)
		if not on_route():
			code += "add_child(%s)\n" % variable
			if paired:
				code += "%s.position.x = %.2f\n" % [variable, .75 * (i * 2 - 1)]
			code += "%s.%s()\n" % [variable, "park" if parked() else ACTIONS[motion.text]]
		else:
			var group := variable + "_stage"
			var props := variable + "_props"
			code += "var %s := Node3D.new()\nadd_child(%s)\n" % [group, group]
			if paired:
				code += "%s.position.x = %.2f\n" % [group, .75 * (i * 2 - 1)]
			code += "%s.add_child(%s)\n" % [group, variable]
			code += '%s.follow(Route.build(%s.rig, "%s", targets))\n' % [variable, variable, motion.text]
			code += "var %s := Supports.new()\n" % props
			code += "%s.add_child(%s)\n%s.follow(%s)\n" % [group, props, props, variable]
	return code


func copy_example():
	DisplayServer.clipboard_set(example())
	copy.text = "Copied"
	outfits.copy.text = "Copied"
	structure.copy.text = "Copied"
	condition_editor.copy.text = "Copied"
	movement_editor.copy.text = "Copied"


func _input(event):
	if not ui.visible:
		return
	if presets.visible and presets.confirmation.visible:
		return
	if not settings.visible and event is InputEventKey:
		if event.pressed and event.keycode == KEY_ESCAPE:
			close_editor()
			get_viewport().set_input_as_handled()
			return
		if editor.visible or presets.visible or head_editor.visible:
			return
		if event.keycode in [KEY_LEFT, KEY_RIGHT] and get_viewport().gui_get_focus_owner() is Slider:
			return
	if presets.visible:
		return
	var field := seed_field if seed_field.has_focus() else id_field
	if field.has_focus():
		if (
			event is InputEventMouseButton
			and event.pressed
			and not field.get_global_rect().has_point(event.position)
		):
			field.release_focus()
		else:
			return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				toggle_play()
			KEY_HOME:
				reset_view()
			KEY_LEFT, KEY_RIGHT:
				var direction := 1. if event.keycode == KEY_RIGHT else -1.
				if not on_route():
					scrub(fposmod(phase + .01 * direction, 1.))
				else:
					scrub(clampf(phase + direction / (30. * duration()), 0., 1.))
			KEY_S:
				toggle_speed()
	if event is InputEventMouseButton:
		var inside := Rect2(0, 134, 1052, 650).has_point(event.position)
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = inside and event.pressed
		if (
			inside
			and event.pressed
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		):
			zoom = clampf(
				zoom * (1.11 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1. / 1.11),
				.8,
				2.35
			)
			refresh()
	if event is InputEventMouseMotion and dragging:
		orbited = true
		yaw += event.relative.x * .009
		refresh()
