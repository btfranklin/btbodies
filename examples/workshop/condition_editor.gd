extends Control
## Author changes at explicit times. The same clock drives scrubbing and replay.
signal closed

const Life := preload("life.gd")
const SOCKETS := BTHumanoids.Structure.SOCKETS
const BODY_FIELDS := ["age_years", "training", "weight", "fatigue", "effort", "endurance", "recovery"]
const LIMB_FIELDS := ["joint", "injury", "wear", "kind", "state", "replacement", "coordination"]
const DEMOS := {
	"Aging": [
		{"age_years": 24.},
		[{"time": 3., "age_years": 47.}, {"time": 6., "age_years": 77.}]
	],
	"Training and weight": [
		{"age_years": 39.},
		[{"time": 3., "training": .85}, {"time": 6., "training": -.65, "weight": .72}]
	],
	"Exertion and recovery": [
		{},
		[{"time": 1., "duration": 2., "effort": .85, "fatigue": .92},
			{"time": 5., "duration": 3., "effort": 0., "fatigue": 0., "recovery": .8}]
	],
	"Injury and prosthetic": [
		{},
		[{"time": 2., "duration": 1.5, "limbs": {"left_leg": {"joint": "knee", "injury": .72}}},
			{"time": 5., "limbs": {"left_leg": {"kind": "mechanical", "state": "intact",
				"replacement": "Workshop brace", "injury": 0., "coordination": .36}}},
			{"time": 6., "duration": 3., "limbs": {"left_leg": {"coordination": 1.}}}]
	],
	"Machine service": [
		{},
		[{"time": 1., "duration": 2., "limbs": {"right_arm": {"joint": "elbow", "wear": .82}}},
			{"time": 4., "limbs": {"right_arm": {"state": "damaged"}}},
			{"time": 6., "limbs": {"right_arm": {"state": "intact", "wear": .18}}},
			{"time": 8., "limbs": {"right_arm": {"kind": "mechanical", "state": "intact",
				"replacement": "Workshop spare", "wear": 0.}}}]
	],
}

var workshop
var demo := OptionButton.new()
var timeline := HSlider.new()
var clock: Label
var events := ItemList.new()
var replay := Button.new()
var remove := Button.new()
var save_time := Button.new()
var at := SpinBox.new()
var span := SpinBox.new()
var region := OptionButton.new()
var field := OptionButton.new()
var amount := SpinBox.new()
var choices := OptionButton.new()
var identifier := LineEdit.new()
var summary: Label
var saved_value: Label
var status: Label
var copy := Button.new()
var selection := 0


func build(app):
	workshop = app
	app.panel(self, 0, 0, 388, 824, app.SURFACE)
	app.panel(self, 0, 0, 1, 824, app.LINE)
	app.label(self, 32, 20, 222, 40, "Physical condition", 23, app.BRIGHT)
	app.button(self, 258, 20, 96, 40, "Done", func(): closed.emit())
	app.button(self, 218, 72, 136, 38, "Life history", app.open_history)
	menu(demo, 32, 72, 178, ["Load a demo"] + DEMOS.keys())
	demo.set_item_disabled(0, true)
	demo.item_selected.connect(load_demo)
	clock = app.label(self, 32, 116, 322, 27, "", 15, app.BRIGHT)
	timeline.step = .01
	timeline.value_changed.connect(seek)
	app.put(self, timeline, 32, 144, 322, 28)
	app.button(self, 32, 179, 100, 36, "Start", seek.bind(0.))
	app.button(self, 140, 179, 106, 36, "Play", toggle, replay)
	app.button(self, 254, 179, 100, 36, "End", func(): seek(workshop.condition_end()))
	events.add_theme_stylebox_override("panel", app.style(app.BASE, app.LINE))
	events.add_theme_stylebox_override("selected", app.style(Color("173e40"), app.GREEN))
	events.add_theme_stylebox_override("selected_focus", app.style(Color("173e40"), app.GREEN))
	events.add_theme_color_override("font_color", app.BRIGHT)
	events.add_theme_color_override("font_selected_color", app.GREEN)
	events.add_theme_constant_override("v_separation", 8)
	events.item_selected.connect(select_event)
	app.put(self, events, 32, 228, 322, 112)
	app.button(self, 32, 349, 156, 36, "Add change", add_event)
	app.button(self, 198, 349, 156, 36, "Remove change", remove_event, remove)
	app.label(self, 32, 390, 102, 22, "At seconds", 14, app.MUTED)
	app.label(self, 142, 390, 102, 22, "Ramp seconds", 14, app.MUTED)
	for i in 2:
		var control: SpinBox = [at, span][i]
		control.max_value = 3600.
		control.allow_greater = true
		control.step = .1
		app.put(self, control, 32 + 110 * i, 417, 102, 36)
	app.button(self, 252, 417, 102, 36, "Set time", retime, save_time)
	menu(region, 32, 465, 156, ["Whole body"] + SOCKETS.map(func(socket): return socket.capitalize()))
	region.item_selected.connect(func(_index): refresh_fields())
	menu(field, 198, 465, 156, [])
	field.item_selected.connect(func(_index): refresh_field())
	app.put(self, amount, 32, 514, 156, 36)
	menu(choices, 32, 514, 156, [])
	identifier.max_length = 72
	identifier.placeholder_text = "Component ID"
	identifier.add_theme_stylebox_override("normal", app.style(app.BASE, app.LINE))
	identifier.text_submitted.connect(func(_text): set_field())
	app.put(self, identifier, 32, 514, 156, 36)
	app.button(self, 198, 514, 74, 36, "Set", set_field)
	app.button(self, 280, 514, 74, 36, "Clear", clear_field)
	saved_value = app.label(self, 32, 557, 322, 25, "", 14, app.MUTED)
	app.panel(self, 32, 592, 322, 1, app.LINE)
	summary = app.label(self, 32, 601, 322, 75, "", 15, app.BRIGHT)
	status = app.label(self, 32, 681, 322, 42, "", 14, app.AMBER)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	app.button(self, 32, 735, 156, 48, "Reset timeline", reset)
	app.button(self, 198, 735, 156, 48, "Copy example", app.copy_example, copy)
	region.select(0)
	refresh_fields()


func menu(item: OptionButton, x: int, y: int, width: int, titles: Array):
	workshop.decorate(item)
	item.clip_text = true
	for title in titles:
		item.add_item(title)
	workshop.put(self, item, x, y, width, 36)


func open():
	status.text = ""
	refresh()
	show()


func refresh():
	events.clear()
	events.add_item("Baseline")
	for change: Dictionary in workshop.condition_changes:
		var names := []
		for key in change:
			if key == "limbs":
				for socket in change.limbs:
					names.append(socket.capitalize())
			elif key not in ["time", "duration"]:
				names.append(field_label(key))
		events.add_item("%.2f s  ·  %s" % [change.time, ", ".join(names) if names else "New change"])
		events.set_item_tooltip(events.item_count - 1, events.get_item_text(events.item_count - 1))
	selection = mini(selection, events.item_count - 1)
	show_event(selection)
	refresh_clock()


func refresh_clock():
	var end: float = workshop.condition_end()
	var time: float = workshop.condition_seconds
	timeline.set_block_signals(true)
	timeline.max_value = end
	timeline.set_value_no_signal(time)
	timeline.set_block_signals(false)
	timeline.editable = end > 0.
	replay.disabled = end <= 0.
	replay.text = "Pause" if workshop.condition_running else "Play"
	clock.text = "%.2f / %.2f s" % [time, end]
	if workshop.bodies.is_empty():
		return
	var actor: BTHumanoids.Body = workshop.condition_actor()
	var limits := actor.condition_limits()
	var capacity: float = limits.get("capacity_kg", INF)
	var load := "  ·  %.1f kg" % capacity if is_finite(capacity) else ""
	var limiting: String = limits.get("limiting", "")
	var motion := "Walking and lifting"
	if not actor.supports("walk"):
		motion = "Park and idle"
	elif not actor.supports("lift"):
		motion = "Walking"
	summary.text = "%.1f years  ·  %.0f%% speed%s\n%.2f m stride  ·  %s\n%s" % [
		limits.get("age_years", actor.rig.profile.values.age_years),
		100. * limits.get("speed", 1.), load, actor.rig.stride, motion,
		"No current limit" if limiting.is_empty() else limiting,
	]
	summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	summary.tooltip_text = summary.text
	if workshop.history:
		var notes := PackedStringArray()
		for i in 2 if workshop.history_pair() else 1:
			var result := Life.resolve(workshop.person_for("body"),workshop.history,i,workshop.condition_sample)
			var subject: BTHumanoids.Body = workshop.bodies[i]
			if subject.rig.profile.limited:
				var fields := PackedStringArray()
				for key in subject.rig.profile.limited:
					fields.append(key.capitalize())
				notes.append("%s limits · %s" % [Life.Editor.SIDES[i].capitalize(),", ".join(fields)])
			for note in result.limits:
				if note not in notes:
					notes.append(note)
		if not status.text or status.text == status.tooltip_text or status.text == "Multiple limits · hover for details.":
			status.tooltip_text = "\n".join(notes)
			status.text = status.tooltip_text if notes.size() < 2 else "Multiple limits · hover for details."


func seek(seconds: float):
	workshop.condition_running = false
	status.text = workshop.seek_condition(seconds)
	refresh_clock()


func toggle():
	if workshop.condition_running:
		workshop.condition_running = false
	else:
		if workshop.condition_seconds >= workshop.condition_end():
			seek(0.)
		workshop.condition_running = true
	refresh_clock()


func load_demo(index: int):
	var name := demo.get_item_text(index)
	demo.select(0)
	if not DEMOS.has(name):
		return
	var data: Array = DEMOS[name]
	var next_form := BTHumanoids.Form.ROBOT if name == "Machine service" else BTHumanoids.Form.HUMAN
	selection = 0
	if submit(data[0], data[1], 0.):
		workshop.set_form(next_form)
		refresh_clock()


func reset():
	selection = 0
	submit({}, [], 0.)


func show_event(index: int):
	selection = index
	events.select(index)
	events.ensure_current_is_visible()
	var event := selected_event()
	at.editable = index > 0
	span.editable = index > 0
	remove.disabled = index == 0
	save_time.disabled = index == 0
	at.set_value_no_signal(event.get("time", 0.))
	span.set_value_no_signal(event.get("duration", 0.))
	refresh_field()


func select_event(index: int):
	show_event(index)
	# Jump to the end of a ramp to review its target.
	seek(at.value + span.value if index > 0 else 0.)


func add_event():
	var changes: Array = workshop.condition_changes.duplicate(true)
	var time: float = maxf(.1, workshop.condition_seconds)
	selection = insert_event(changes, {"time": time}) + 1
	submit(workshop.condition_initial, changes, time)


func remove_event():
	if selection == 0:
		return
	var changes: Array = workshop.condition_changes.duplicate(true)
	changes.remove_at(selection - 1)
	selection -= 1
	submit(workshop.condition_initial, changes, workshop.condition_seconds)


# Insert after equal times so unchanged events keep their input order.
func insert_event(changes: Array, event: Dictionary) -> int:
	for index in changes.size():
		if changes[index].time > event.time:
			changes.insert(index, event)
			return index
	changes.append(event)
	return changes.size() - 1


func retime():
	if selection == 0:
		return
	var changes: Array = workshop.condition_changes.duplicate(true)
	update_time(changes, changes[selection - 1])
	submit(workshop.condition_initial, changes, at.value + span.value)


func update_time(changes: Array, event: Dictionary):
	for control in [at, span]:
		if control.get_line_edit().has_focus():
			control.apply()
	if event.time != at.value:
		changes.remove_at(selection - 1)
		event.time = at.value
		selection = insert_event(changes, event) + 1
	event.duration = span.value


func selected_event() -> Dictionary:
	if selection > 0 and selection <= workshop.condition_changes.size():
		return workshop.condition_changes[selection - 1]
	return workshop.condition_initial


func field_label(key: String) -> String:
	return "Age (years)" if key == "age_years" else key.capitalize()


func socket_name() -> String:
	return SOCKETS[region.selected - 1] if region.selected > 0 else ""


func field_name() -> String:
	return field.get_item_metadata(field.selected) if field.selected >= 0 else ""


func refresh_fields():
	field.clear()
	for key in BODY_FIELDS if socket_name().is_empty() else LIMB_FIELDS:
		field.add_item(field_label(key))
		field.set_item_metadata(field.item_count - 1, key)
	refresh_field()


func refresh_field():
	var key := field_name()
	var socket := socket_name()
	var data := selected_event()
	if not socket.is_empty():
		data = data.get("limbs", {}).get(socket, {})
	var value: Variant = data.get(key)
	var options := []
	match key:
		"kind":
			options = BTHumanoids.Structure.KINDS
		"state":
			options = BTHumanoids.Structure.STATES + ["missing_hand" if socket.ends_with("arm") else "missing_foot"]
		"joint":
			options = ["shoulder", "elbow", "wrist", "hand"] if socket.ends_with("arm") else ["hip", "knee", "ankle", "foot"]
	choices.clear()
	for option in options:
		choices.add_item(option.capitalize())
		choices.set_item_metadata(choices.item_count - 1, option)
	if not options.is_empty():
		choices.select(maxi(0, options.find(value)))
	choices.visible = not options.is_empty()
	identifier.visible = key == "replacement"
	amount.visible = not choices.visible and not identifier.visible
	if identifier.visible:
		identifier.text = "" if value == null else value
	elif amount.visible:
		amount.min_value = BTHumanoids.Profile.MIN_AGE if key == "age_years" else (-1. if key in ["training", "weight"] else 0.)
		amount.max_value = BTHumanoids.Profile.MAX_AGE if key == "age_years" else 1.
		amount.step = .1 if key == "age_years" else .01
		var default := 0.
		if key == "age_years" and not workshop.bodies.is_empty():
			default = workshop.condition_actor().rig.profile.values.age_years
		elif key == "endurance":
			default = .5
		elif key == "coordination":
			default = 1.
		amount.set_value_no_signal(default if value == null else value)
	saved_value.text = "Inherits previous value" if value == null and selection > 0 else "Uses generated default"
	if value != null:
		saved_value.text = "Set to %s" % value
	saved_value.tooltip_text = saved_value.text
	saved_value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func set_field():
	if amount.visible and amount.get_line_edit().has_focus():
		amount.apply()
	var value: Variant = amount.value
	if choices.visible:
		value = choices.get_item_metadata(choices.selected)
	elif identifier.visible:
		value = identifier.text.strip_edges()
		if value.is_empty():
			status.text = "Enter a component ID."
			return
	edit(value)


func clear_field():
	edit(null)


func edit(value: Variant):
	var initial: Dictionary = workshop.condition_initial.duplicate(true)
	var changes: Array = workshop.condition_changes.duplicate(true)
	var event: Dictionary = initial if selection == 0 else changes[selection - 1]
	var data := event
	var socket := socket_name()
	if not socket.is_empty():
		data = event.get_or_add("limbs", {}).get_or_add(socket, {})
	if value == null:
		data.erase(field_name())
	else:
		data[field_name()] = value
	if not socket.is_empty() and data.is_empty():
		event.limbs.erase(socket)
		if event.limbs.is_empty():
			event.erase("limbs")
	var time: float = workshop.condition_seconds
	if selection > 0:
		update_time(changes, event)
		time = at.value + span.value
	submit(initial, changes, time)


func submit(initial: Dictionary, changes: Array, seconds: float) -> bool:
	status.text = workshop.set_condition_timeline(initial, changes, seconds)
	if status.text.is_empty():
		refresh()
		return true
	selection = events.get_selected_items()[0]
	return false
