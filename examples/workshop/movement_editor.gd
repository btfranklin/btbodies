extends Control
## Keep uncommitted movement edits out of the playing previews.
signal closed

const LABELS := {
	"assurance": "Assurance", "restlessness": "Restlessness", "stiffness": "Stiffness",
	"coordination": "Coordination", "transfer": "Weight transfer", "handedness": "Hand preference",
	"bias": "Left/right bias",
}
const LOCKS := ["body", "outfit", "movement"]

var workshop
var draft := {}
var locks := {}
var edits := {}
var values := {}
var resets := {}
var preset := OptionButton.new()
var compare := OptionButton.new()
var timing := OptionButton.new()
var silhouette := CheckButton.new()
var source: Label
var readout: Label
var apply := Button.new()
var copy := Button.new()


func build(app):
	workshop = app
	app.panel(self, 0, 0, 388, 824, app.SURFACE)
	app.panel(self, 0, 0, 1, 824, app.LINE)
	app.label(self, 32, 20, 226, 40, "Movement personality", 21, app.BRIGHT)
	app.button(self, 266, 20, 88, 40, "Done", func(): closed.emit())
	source = app.label(self, 32, 69, 322, 25, "", 15, app.MUTED)
	source.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for i in LOCKS.size():
		var domain: String = LOCKS[i]
		var field := CheckButton.new()
		field.text = domain.capitalize()
		field.tooltip_text = "Lock this identity while browsing other people."
		field.toggled.connect(func(enabled): workshop.set_identity_lock(domain, enabled))
		app.put(self, field, 32 + 105 * i, 101, 103, 32)
		locks[domain] = field
	app.decorate(preset)
	preset.add_item("From seed")
	for name in BTHumanoids.Movement.PRESETS:
		preset.add_item(name)
	preset.add_item("Custom")
	preset.set_item_disabled(preset.item_count - 1, true)
	preset.item_selected.connect(pick_preset)
	app.put(self, preset, 32, 145, 322, 40)
	for i in BTHumanoids.Movement.KEYS.size():
		var key: String = BTHumanoids.Movement.KEYS[i]
		var y := 204 + i * 46
		app.label(self, 32, y, 138, 34, LABELS[key], 15, app.BRIGHT)
		var slider := HSlider.new()
		slider.min_value = -1.
		slider.max_value = 1.
		slider.step = .01
		slider.value_changed.connect(edit.bind(key))
		app.put(self, slider, 171, y, 112, 34)
		edits[key] = slider
		values[key] = app.label(self, 292, y, 42, 34, "", 14, app.MUTED, true)
		resets[key] = app.button(self, 337, y + 3, 25, 28, "↺", reset.bind(key))
		resets[key].tooltip_text = "Restore the seeded value."
	readout = app.label(self, 32, 530, 322, 65, "", 15, app.MUTED)
	app.decorate(compare)
	compare.add_item("Single preview")
	for name in BTHumanoids.Movement.PRESETS:
		compare.add_item("vs. " + name)
	compare.item_selected.connect(select_comparison)
	app.put(self, compare, 32, 609, 195, 39)
	app.decorate(timing)
	timing.add_theme_font_size_override("font_size", 14)
	for mode in ["Real time", "Shared phase"]:
		timing.add_item(mode)
	timing.item_selected.connect(func(index):
		workshop.shared_phase = index == 1
		workshop.refresh()
	)
	app.put(self, timing, 237, 609, 117, 39)
	silhouette.text = "Silhouettes"
	silhouette.toggled.connect(func(enabled): workshop.view_silhouette(enabled))
	app.put(self, silhouette, 32, 661, 156, 35)
	app.button(self, 198, 661, 156, 35, "Next identity", workshop.next_id)
	app.button(self, 32, 735, 156, 48, "Apply movement", submit, apply)
	app.button(self, 198, 735, 156, 48, "Copy example", workshop.copy_example, copy)


func open():
	draft = workshop.movement_edits.duplicate()
	show()
	refresh()


func pick_preset(index: int):
	draft = BTHumanoids.Movement.PRESETS[preset.get_item_text(index)].duplicate() if index else {}
	refresh_controls()


func edit(value: float, key: String):
	draft[key] = value
	refresh_controls()


func reset(key: String):
	draft.erase(key)
	refresh_controls()


func submit():
	workshop.movement_edits = draft.duplicate()
	workshop.rebuild()


func select_comparison(index: int):
	var names := BTHumanoids.Movement.PRESETS.keys()
	workshop.compare_movement(names[index - 1] if index else "")


func refresh():
	var selected: Dictionary = workshop.source_for("movement")
	source.text = "Movement   %s / %s" % [selected.world, selected.person]
	source.tooltip_text = source.text
	for domain in LOCKS:
		locks[domain].set_pressed_no_signal(workshop.identity_locks.has(domain))
		var entry: Dictionary = workshop.source_for(domain)
		locks[domain].tooltip_text = "Lock %s identity at %s / %s." % [domain, entry.world, entry.person]
	compare.select(BTHumanoids.Movement.PRESETS.keys().find(workshop.movement_comparison) + 1)
	timing.select(int(workshop.shared_phase))
	timing.disabled = workshop.movement_comparison.is_empty()
	silhouette.set_pressed_no_signal(workshop.silhouette)
	var rig: BTHumanoids.Motion = workshop.bodies[0].rig
	var hand := rig.movement.preferred_hand()
	var twist := 0.
	var reach := Vector2(INF, -INF)
	for i in 16:
		var pose := rig.walk(float(i) / 16.)
		var limb: Dictionary = pose.sides[0 if hand == "right" else 1]
		var offset: Vector3 = limb.hand - limb.shoulder
		reach = Vector2(minf(reach.x, offset.z), maxf(reach.y, offset.z))
		twist = maxf(twist, absf(pose.chest.get_euler().y))
	readout.text = "Walk cycle %.2f s   ·   %s hand\nHand swing %d cm   ·   Torso turn %.1f°\nWeight transfer shift %+.0f ms" % [
		rig.period, hand.capitalize(), roundi((reach.y - reach.x) * 100.), rad_to_deg(twist),
		1000. * rig.movement.transfer * rig.period / TAU,
	]
	refresh_controls()


func refresh_controls():
	var generated := BTHumanoids.Movement.new(workshop.person_for("movement"))
	var resolved := BTHumanoids.Movement.new(workshop.person_for("movement"), draft)
	var names := BTHumanoids.Movement.PRESETS.keys()
	preset.select(0 if draft.is_empty() else preset.item_count - 1)
	for i in names.size():
		if draft == BTHumanoids.Movement.PRESETS[names[i]]:
			preset.select(i + 1)
			break
	for key in BTHumanoids.Movement.KEYS:
		edits[key].set_value_no_signal(resolved.values[key])
		values[key].text = "%+.2f" % resolved.values[key]
		resets[key].disabled = not draft.has(key)
		resets[key].tooltip_text = "Restore the seeded value (%+.2f)." % generated.values[key]
	apply.disabled = draft == workshop.movement_edits
	copy.text = "Copy example"
