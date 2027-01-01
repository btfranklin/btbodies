extends Control
## Work on a draft so dragging a control never rebuilds a portrait per frame.
signal applied(edits: Dictionary)
signal closed
const Heads := preload("heads.gd")
const LABELS := {
	"hair_length": "Hair length (m)", "shaft_width": "Shaft width (µm)",
	"width": "Face width", "length": "Face length", "spacing": "Eye spacing",
	"opening": "Eye opening", "tilt": "Eye tilt", "jaw": "Jaw width", "idle": "Idle motion",
	"brows": "Show brows", "scalp": "Show hair", "beard": "Show beard", "lashes": "Show lashes",
	"layout": "Optics layout", "skull_jaw": "Jaw opening", "signal": "Signal intensity",
}
var groups := Heads.fields()
var group := OptionButton.new()
var rows := ItemList.new()
var slider := HSlider.new()
var number := SpinBox.new()
var menu := OptionButton.new()
var hint: Label
var title: Label
var apply := Button.new()
var reset := Button.new()
var initial := {}
var draft := {}
var defaults := {}
var key: String
var cost_label: String
var identity: Seedpath.Seed
var shared_age: float
var generator: BTFaces


func build(app):
	app.panel(self, 0, 0, 388, 824, app.SURFACE)
	app.label(self, 32, 20, 220, 40, "Head settings", 25, app.BRIGHT)
	app.button(self, 258, 20, 96, 40, "Close", func(): closed.emit())
	app.decorate(group)
	for label in groups:
		group.add_item(label)
	group.item_selected.connect(select_group)
	app.put(self, group, 32, 83, 322, 44)
	rows.add_theme_stylebox_override("panel", app.style(app.BASE, app.LINE))
	var selected: StyleBoxFlat = app.style(Color("173e40"), app.GREEN)
	rows.add_theme_stylebox_override("selected", selected)
	rows.add_theme_stylebox_override("selected_focus", selected)
	rows.add_theme_color_override("font_color", app.BRIGHT)
	rows.add_theme_color_override("font_selected_color", app.GREEN)
	rows.add_theme_constant_override("v_separation", 6)
	rows.item_selected.connect(select_field)
	app.put(self, rows, 32, 144, 322, 363)
	title = app.label(self, 32, 518, 322, 34, "", 20, app.BRIGHT)
	app.put(self, slider, 32, 560, 199, 40)
	app.put(self, number, 244, 560, 110, 40)
	for field: Range in [slider, number]:
		field.step = .01
		field.value_changed.connect(edit)
	number.get_line_edit().text_changed.connect(func(text):
		if text.is_valid_float():
			apply.disabled = false
	)
	app.decorate(menu)
	menu.item_selected.connect(func(i): edit(Heads.options(key)[i]))
	app.put(self, menu, 32, 560, 322, 40)
	hint = app.label(self, 32, 610, 322, 52, "", 15, app.MUTED)
	app.button(self, 32, 672, 156, 40, "Reset field", clear.bind(false), reset)
	app.button(self, 198, 672, 156, 40, "Reset all", clear.bind(true))
	app.button(self, 32, 735, 322, 48, "Apply to head", submit, apply)


func open(app):
	initial = app.head_edits.duplicate()
	draft = initial.duplicate()
	var rig: BTHumanoids.Motion = app.bodies[0].rig
	identity = rig.identity
	shared_age = rig.profile.values.age_years
	generator = app.faces
	var traits := Heads.controls({}, shared_age)
	defaults = app.faces.get_traits(rig.identity, traits)
	defaults.merge(app.faces.get_control_values(rig.identity))
	defaults.merge({"expression": "neutral", "layout": "GENERATED", "face_detail": "Automatic"})
	var head := app.bodies[0].get_head() as BTFaces.Portrait
	cost_label = "Applies to human portraits."
	if head:
		var cost := head.hair_cost()
		cost_label = "At open   ·   %s\nHair   ·   %d triangles   ·   %d strands" % [
				Heads.DETAILS[head.detail_level], cost.triangles, cost.strands]
	var page := "Face"
	if app.form in [BTHumanoids.Form.ROBOT, app.COMPARE]:
		page = "Robot"
	elif app.form == BTHumanoids.Form.SKELETON:
		page = "Skull"
	show()
	select_group(groups.keys().find(page))


func select_group(index: int):
	group.select(index)
	rows.clear()
	for field in groups[group.text]:
		rows.add_item("")
	select_field(0)


func select_field(index: int):
	rows.select(index)
	key = groups[group.text][index]
	var options := Heads.options(key)
	menu.visible = not options.is_empty()
	slider.visible = options.is_empty()
	number.visible = slider.visible
	if menu.visible:
		menu.clear()
		for option in options:
			menu.add_item(("On" if option else "Off") if option is bool else String(option).capitalize())
	else:
		var limits := Heads.limits(key)
		for field: Range in [slider, number]:
			field.set_block_signals(true)
			field.min_value = limits[0]
			field.max_value = limits[1]
			field.set_block_signals(false)
	refresh()


func refresh():
	var fallback: Variant = defaults.get(key, true if key in Heads.LAYERS or key == "idle" else 0.)
	if group.text in ["Grooming","Hair aging"]:
		var effective := generator.get_traits(identity,Heads.controls(draft,shared_age))
		fallback = effective.get(key, fallback)
	var value: Variant = draft.get(key, fallback)
	if menu.visible:
		menu.select(Heads.options(key).find(value))
	else:
		slider.set_value_no_signal(value)
		number.set_value_no_signal(value)
	for i in rows.item_count:
		var field: String = groups[group.text][i]
		rows.set_item_text(i, LABELS.get(field, field.capitalize()) + ("    •" if draft.has(field) else ""))
	title.text = LABELS.get(key, key.capitalize())
	reset.disabled = not draft.has(key)
	apply.disabled = draft == initial
	hint.text = "Age is shared with Proportions.\nEdits stay with this character preset."
	var error := Heads.haircut_error(draft, defaults.hair_length)
	if not error.is_empty():
		hint.text = error
		apply.disabled = true
	elif group.text == "Portrait detail":
		hint.text = cost_label
	elif group.text == "Grooming":
		var style: String = draft.get("hair_style", defaults.hair_style)
		hint.text = "%s  ·  %.1f cm minimum\n%.1f cm available" % [style.capitalize(),
				BTFaces.Hairstyles.LENGTH[style] * 100., draft.get("hair_length", defaults.hair_length) * 100.]
	elif group.text == "Hair aging":
		hint.text = "Set a color or density age to hold it.\nReset that field to follow the body."
		if draft.get("diffuse_loss",0.) >= 1. or draft.get("thinning",0.) >= 1. or draft.get("hair_density",1.) == 0.:
			hint.text = "No usable scalp hair. Showing bare.\nYour saved cut stays selected."
	elif group.text == "Aging":
		hint.text = "Onset and duration use years.\nStrength sets the final effect from 0 to 1."
	elif group.text == "Facial volume":
		hint.text = "Signed fullness with age. Descent moves\nthe cheek pad down or up."
	elif group.text == "Creases":
		hint.text = "Fine lines show up close. Try a smile\nor raised brows at Full detail."
	elif group.text == "Robot":
		hint.text = "Editing an actuator holds the optics.\nReset all four to resume animation."
	elif group.text == "Skull":
		hint.text = "Reset the jaw to resume animation."
	elif group.text == "Expression":
		hint.text = "Edited channels override the expression\nand idle animation."


func edit(value: Variant):
	draft[key] = value
	refresh()


func clear(all_fields: bool):
	if all_fields:
		draft.clear()
	else:
		draft.erase(key)
	refresh()


func submit():
	if number.visible and number.get_line_edit().has_focus():
		number.apply()
	if Heads.haircut_error(draft, defaults.hair_length).is_empty():
		applied.emit(draft.duplicate())
