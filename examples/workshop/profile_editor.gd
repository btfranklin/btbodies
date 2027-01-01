extends Control
## Edit one proportion at a time while the workshop continues showing the last applied body.
signal applied(overrides: Dictionary)
signal closed
const LABELS := {
	"age_years": "Age", "muscle": "Muscularity", "pelvis": "Pelvic breadth",
	"taper": "Limb taper", "upper_arm": "Upper arm fullness", "calf": "Calf fullness",
	"thigh": "Thigh fullness", "forearm": "Forearm fullness", "arch": "Foot arch",
}
const MEASURES := {
	"shoulder_breadth": ["shoulder_span", "Shoulder span"],
	"pelvis": ["hip_span", "Hip joint span"],
	"hand_span": ["wrist_reach", "Wrist reach"],
	"foot_length": ["foot_length", "Foot length"],
	"stride": ["stride", "Stride"],
	"step_width": ["step_width", "Step width"],
	"cadence": ["cadence", "Cadence"],
}
var draft := {}
var saved := {}
var baseline: BTHumanoids.Profile
var resolve: Callable
var traits := ItemList.new()
var title: Label
var readout: Label
var slider := HSlider.new()
var number := SpinBox.new()
var reset := Button.new()
var reset_all := Button.new()
var apply := Button.new()
var close := Button.new()
var selection := 0
var syncing := false


func build(workshop):
	workshop.panel(self, 0, 0, 388, 824, workshop.SURFACE)
	workshop.panel(self, 0, 0, 1, 824, workshop.LINE)
	workshop.label(self, 32, 20, 220, 40, "Proportions", 25, workshop.BRIGHT)
	workshop.button(self, 258, 20, 96, 40, "Close", func(): closed.emit(), close)
	workshop.label(self, 32, 74, 323, 28, "Select a body or movement trait", 16, workshop.MUTED)
	traits.add_theme_stylebox_override("panel", workshop.style(workshop.BASE, workshop.LINE))
	traits.add_theme_stylebox_override("selected", workshop.style(Color("173e40"), workshop.GREEN))
	traits.add_theme_stylebox_override("selected_focus", workshop.style(Color("173e40"), workshop.GREEN))
	traits.add_theme_color_override("font_color", workshop.BRIGHT)
	traits.add_theme_color_override("font_selected_color", workshop.GREEN)
	traits.add_theme_constant_override("v_separation", 5)
	for key in BTHumanoids.Profile.KEYS:
		traits.add_item(trait_label(key))
	traits.item_selected.connect(select_trait)
	workshop.put(self, traits, 32, 109, 322, 393)
	title = workshop.label(self, 32, 516, 320, 34, "", 20, workshop.BRIGHT)
	workshop.put(self, slider, 32, 560, 203, 40)
	slider.value_changed.connect(edit)
	number.allow_greater = true
	number.allow_lesser = true
	workshop.put(self, number, 247, 560, 107, 40)
	number.value_changed.connect(edit)
	number.get_line_edit().text_changed.connect(number_typed)
	readout = workshop.label(self, 32, 610, 322, 48, "", 15, workshop.MUTED)
	workshop.button(self, 32, 672, 156, 40, "Reset trait", reset_trait, reset)
	workshop.button(self, 198, 672, 156, 40, "Reset all", clear, reset_all)
	workshop.button(self, 32, 735, 322, 48, "Apply to body", submit, apply)


func trait_label(key: String) -> String:
	var words := key.replace("_", " ")
	return LABELS.get(key, words.left(1).to_upper() + words.substr(1))


func start(current: Dictionary, resolver: Callable):
	resolve = resolver
	baseline = resolve.call({})
	saved = current.duplicate()
	draft = current.duplicate()
	show()
	traits.select(selection)
	traits.ensure_current_is_visible()
	refresh()


func select_trait(index: int):
	selection = index
	refresh()


func refresh():
	syncing = true
	var key: String = BTHumanoids.Profile.KEYS[selection]
	var profile: BTHumanoids.Profile = resolve.call(draft)
	var years := key == "age_years"
	for field: Range in [slider, number]:
		field.min_value = BTHumanoids.Profile.MIN_AGE if years else -1.
		field.max_value = BTHumanoids.Profile.MAX_AGE if years else 1.
		field.step = .1 if years else .01
	slider.set_value_no_signal(profile.values[key])
	number.value = draft.get(key, profile.values[key])
	title.text = trait_label(key)
	readout.text = "Seeded value   %s" % display_value(key, baseline.values[key])
	if profile.limited.has(key):
		readout.text += "\nRequested %s  ·  Limited to %s" % [
			display_value(key, profile.limited[key]), display_value(key, profile.values[key])
		]
	elif years:
		readout.text += "\nHeight   %.1f cm" % (profile.measurements.height * 100.)
	elif MEASURES.has(key):
		var measure: Array = MEASURES[key]
		var value: float = profile.measurements[measure[0]]
		var units := "%.1f steps/min" % value if key == "cadence" else "%.1f cm" % (value * 100.)
		readout.text += "\n%s   %s" % [measure[1], units]
	for i in BTHumanoids.Profile.KEYS.size():
		var trait_key: String = BTHumanoids.Profile.KEYS[i]
		var suffix := ""
		if draft.has(trait_key):
			suffix = "   ·   " + display_value(trait_key, profile.values[trait_key])
		traits.set_item_text(i, trait_label(trait_key) + suffix)
	reset.disabled = not draft.has(key)
	reset_all.disabled = draft.is_empty()
	apply.disabled = draft == saved
	close.text = "Close" if apply.disabled else "Cancel"
	syncing = false


func display_value(key: String, value: float) -> String:
	return "%.1f years" % value if key == "age_years" else "%+.2f" % value


func number_typed(text: String):
	# Keep Apply reachable while the numeric field still has keyboard focus.
	if not syncing:
		var pending := text.is_valid_float() and not is_equal_approx(text.to_float(), number.value)
		apply.disabled = not pending and draft == saved
		close.text = "Close" if apply.disabled else "Cancel"


func edit(value: float):
	if not syncing:
		draft[BTHumanoids.Profile.KEYS[selection]] = value
		refresh()


func reset_trait():
	draft.erase(BTHumanoids.Profile.KEYS[selection])
	refresh()


func clear():
	draft.clear()
	refresh()


func submit():
	if number.get_line_edit().has_focus():
		number.apply()
	if draft != saved:
		applied.emit(draft.duplicate())
