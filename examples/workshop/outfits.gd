extends Control
## Keep just the edits to replay on another build of the same person.
signal closed
const Outfit := BTHumanoids.Outfit
const RECIPES := Outfit.RECIPES
const OPTIONS := {"outer": ["none", "jacket", "coat"], "footwear": ["bare", "shoes", "boots"]}
const FIELDS := {
	"fabric": ["light", "canvas", "leather"], "ease": [], "roll": [],
	"fastening": ["buttons", "zip", "open"], "wear": [],
	"view": ["normal", "pattern", "seams", "clearance"],
}
var workshop
var recipe := OptionButton.new()
var task := OptionButton.new()
var tabs := []
var clothes := Control.new()
var tailoring := Control.new()
var wind := preload("wind.gd").new()
var fitting := preload("fitting.gd").new()
var layers := {}
var fields := {}
var readouts := {}
var resets := {}
var motion := Button.new()
var cutaway := Button.new()
var compare := OptionButton.new()
var reset := Button.new()
var copy := Button.new()
var wearer: BTHumanoids.Body
var locked: StyleBoxFlat
var hint: Label
var original := {}
var edits := {}
var defaults := {}
var changes := {}


func build(app):
	workshop = app
	app.panel(self, 0, 0, 388, 824, app.SURFACE)
	app.panel(self, 0, 0, 1, 824, app.LINE)
	app.label(self, 32, 20, 220, 40, "Outfits", 25, app.BRIGHT)
	app.button(self, 258, 20, 96, 40, "Done", func(): closed.emit())
	app.label(self, 32, 74, 156, 24, "Recipe", 15, app.MUTED)
	app.decorate(recipe)
	var labels := {"base": "Base outfit", "gear": "Equipment", "seeded": "From seed"}
	for key in RECIPES:
		recipe.add_item(labels.get(key, key.capitalize()))
	recipe.item_selected.connect(select_recipe)
	app.put(self, recipe, 32, 100, 156, 42)
	app.label(self, 198, 74, 156, 24, "Motion", 15, app.MUTED)
	app.decorate(task)
	for i in app.motion.item_count:
		task.add_item(app.motion.get_item_text(i))
	task.item_selected.connect(app.choose_motion)
	app.put(self, task, 198, 100, 156, 42)
	tabs.append(app.button(self, 32, 158, 76, 42, "Layers", select_tab.bind(0)))
	tabs.append(app.button(self, 112, 158, 69, 42, "Fit", select_tab.bind(1)))
	tabs.append(app.button(self, 185, 158, 101, 42, "Headwear", select_tab.bind(2)))
	tabs.append(app.button(self, 290, 158, 64, 42, "Wind", select_tab.bind(3)))
	app.put(self, wind, 32, 218, 322, 326)
	wind.build(app)
	app.put(self, fitting, 32, 218, 322, 326)
	fitting.build(app)
	app.put(self, clothes, 32, 218, 322, 326)
	app.put(self, tailoring, 32, 218, 322, 326)
	build_layers()
	build_tailoring()
	select_tab(0)
	app.panel(self, 32, 551, 322, 1, app.LINE)
	motion.toggle_mode = true
	motion.button_pressed = true
	cutaway.toggle_mode = true
	app.button(self, 32, 568, 156, 42, "Cloth motion", toggle_motion, motion)
	app.button(self, 198, 568, 156, 42, "Half cutaway", inspect, cutaway)
	app.label(self, 32, 630, 322, 24, "Compare the same pattern", 15, app.MUTED)
	app.decorate(compare)
	compare.add_item("Single view")
	for fabric in FIELDS.fabric:
		compare.add_item("Fabric   /   " + fabric.capitalize())
	for shape in BTHumanoids.Motion.TYPES:
		compare.add_item("Build   /   " + shape[0])
	compare.item_selected.connect(select_comparison)
	app.put(self, compare, 32, 658, 322, 42)
	app.button(self, 32, 735, 156, 48, "Reset all", reset_all, reset)
	app.button(self, 198, 735, 156, 48, "Copy example", app.copy_example, copy)


func build_layers():
	locked = workshop.style(Color("173539"), Color("467776"))
	var keys := ["shirt", "trousers", "outer", "footwear", "hat", "gloves",
		"belt", "holster", "strap", "pack", "scarf"]
	for i in keys.size():
		var key: String = keys[i]
		var x := 166 * (i % 2)
		var y := 47 * floori(i * .5)
		if key in OPTIONS:
			var choices := OptionButton.new()
			workshop.decorate(choices)
			for value in OPTIONS[key]:
				var labels := {"none": "No outer layer", "bare": "Barefoot"}
				choices.add_item(labels.get(value, value.capitalize()))
			choices.item_selected.connect(func(index): equip(key, OPTIONS[key][index]))
			workshop.put(clothes, choices, x, y, 156, 39)
			layers[key] = choices
		else:
			var title := "Shoulder strap" if key == "strap" else key.capitalize()
			var item := Button.new()
			item.toggle_mode = true
			var toggle := func(): equip(key, item.button_pressed)
			workshop.button(clothes, x, y, 156, 39, title, toggle, item)
			layers[key] = item
	hint = workshop.label(clothes, 0, 280, 322, 46, "", 15, workshop.MUTED)


func build_tailoring():
	var y := 0
	for key in FIELDS:
		var title: String = "Sleeve roll" if key == "roll" else key.capitalize()
		workshop.label(tailoring, 0, y, 92, 42, title, 15, workshop.MUTED)
		if FIELDS[key].is_empty():
			var slider := HSlider.new()
			slider.max_value = 1.
			slider.step = .01
			slider.value_changed.connect(change.bind(key))
			workshop.put(tailoring, slider, 92, y, 100, 42)
			readouts[key] = workshop.label(tailoring, 198, y, 46, 42, "", 15, workshop.BRIGHT)
			fields[key] = slider
		else:
			var choices := OptionButton.new()
			workshop.decorate(choices)
			for value in FIELDS[key]:
				choices.add_item(value.capitalize())
			choices.item_selected.connect(func(index): change(FIELDS[key][index], key))
			workshop.put(tailoring, choices, 92, y, 144, 42)
			fields[key] = choices
		resets[key] = workshop.button(tailoring, 246, y, 76, 42, "Reset", func(): change(defaults[key], key))
		y += 55


func select_tab(index: int):
	workshop.select(tabs, index)
	clothes.visible = index == 0
	tailoring.visible = index == 1
	fitting.visible = index == 2
	wind.visible = index == 3
	compare.disabled = index >= 2 or workshop.history_pair()
	if wearer and visible:
		if index >= 2 and comparing():
			select_comparison(0)
		if index == 2:
			fitting.refresh()
		else:
			fitting.display()
		workshop.refresh()


func fit(body: BTHumanoids.Body):
	wearer = body
	wearer.dress(RECIPES[recipe.selected], workshop.person_for("outfit"))
	original = wearer.outfit
	defaults = wearer.tailoring
	# A different person can have a different seeded recipe.
	for key in edits.keys():
		if original[key] == edits[key] or not wearer.equip(key, edits[key]):
			edits.erase(key)
	if not changes.is_empty():
		wearer.tailor(changes)
	fitting.apply(wearer)
	wearer.set_weather(wind.sample())
	wearer.coat_motion = motion.button_pressed


func open():
	compare.disabled = workshop.history_pair()
	task.select(workshop.motion.selected)
	for i in task.item_count:
		task.set_item_disabled(i, workshop.motion.is_item_disabled(i))
	refresh()
	show()
	if fitting.visible:
		fitting.refresh()
		workshop.refresh()


func close():
	if visible:
		if comparing():
			select_comparison(0)
		cutaway.set_pressed_no_signal(false)
		inspect()
		if changes.has("view"):
			change(defaults.view, "view")
		select_tab(0)
		hide()


func reset_all():
	wind.restore(wind.DEFAULT)
	cutaway.set_pressed_no_signal(false)
	inspect()
	select_recipe(recipe.selected)
	if fitting.visible:
		fitting.refresh()


func select_recipe(index: int):
	recipe.select(index)
	fitting.request = {}
	edits.clear()
	changes.clear()
	motion.set_pressed_no_signal(true)
	fit(wearer)
	if workshop.history_pair():
		fit_other(workshop.bodies[1])
	elif comparing():
		select_comparison(compare.selected)
	refresh()
	if fitting.visible:
		fitting.refresh()


func equip(key: String, value: Variant):
	if wearer.equip(key, value):
		if key == "hat":
			fitting.request = {}
		edits.erase(key)
		if value != original[key]:
			edits[key] = value
		if comparing() or workshop.history_pair():
			workshop.bodies[1].equip(key, value)
	refresh()


func change(value: Variant, key: String):
	if wearer.tailor({key: value}):
		if value == defaults[key]:
			changes.erase(key)
		else:
			changes[key] = value
		if comparing() or workshop.history_pair():
			if key == "fabric" and comparing_fabric():
				select_comparison(compare.selected)
			else:
				workshop.bodies[1].tailor({key: value})
	refresh()


func toggle_motion():
	wearer.coat_motion = motion.button_pressed
	if comparing() or workshop.history_pair():
		workshop.bodies[1].coat_motion = motion.button_pressed
	refresh()


func inspect():
	wearer.cutaway = cutaway.button_pressed
	if comparing() or workshop.history_pair():
		workshop.bodies[1].cutaway = cutaway.button_pressed
	refresh()


func comparing() -> bool:
	return compare.selected > 0


func comparing_fabric() -> bool:
	return comparing() and compare.selected <= FIELDS.fabric.size()


func select_comparison(index: int):
	compare.select(index)
	var build := wearer.rig.type
	if comparing_fabric():
		# Keep the comparison distinct when changing the first fabric.
		if wearer.tailoring.fabric == FIELDS.fabric[index - 1]:
			compare.select(1 + index % FIELDS.fabric.size())
	elif comparing():
		build = index - FIELDS.fabric.size() - 1
	workshop.compare_outfits(build)
	refresh()


func fit_other(other: BTHumanoids.Body):
	other.set_detail(wearer.detail)
	other.dress(RECIPES[recipe.selected], workshop.person_for("outfit"))
	for key in edits:
		other.equip(key, edits[key])
	fitting.apply(other)
	other.set_weather(wind.sample())
	other.tailor(options(true))
	other.coat_motion = motion.button_pressed
	other.cutaway = cutaway.button_pressed


func options(second: bool) -> Dictionary:
	var result := changes.duplicate()
	if second and comparing_fabric():
		result.fabric = FIELDS.fabric[compare.selected - 1]
	return result


func caption(body: BTHumanoids.Body) -> String:
	if comparing_fabric():
		return body.tailoring.fabric.to_upper()
	if comparing():
		return BTHumanoids.Motion.TYPES[body.rig.type][0].to_upper()
	return "HUMAN"


func refresh():
	var outfit := wearer.outfit
	for key in layers:
		if key in OPTIONS:
			layers[key].select(OPTIONS[key].find(outfit[key]))
		else:
			var item: Button = layers[key]
			item.set_pressed_no_signal(outfit[key])
			item.disabled = Outfit.change(outfit, key, not outfit[key]).is_empty()
			if item.disabled and item.button_pressed:
				item.add_theme_stylebox_override("disabled", locked)
				item.add_theme_color_override("font_disabled_color", Color("9ccac3"))
			else:
				item.remove_theme_stylebox_override("disabled")
				item.remove_theme_color_override("font_disabled_color")
	layers.outer.disabled = not outfit.shirt
	hint.text = "A belt needs trousers. The strap and\nscarf need a shirt."
	if outfit.trousers and outfit.shirt:
		hint.text = "The belt holds the holster.\nThe shoulder strap holds the pack."
	for key in fields:
		var value: Variant = wearer.tailoring[key]
		if key in readouts:
			fields[key].set_value_no_signal(value)
			readouts[key].text = "%d%%" % roundi(value * 100.)
		else:
			fields[key].select(FIELDS[key].find(value))
		resets[key].disabled = not changes.has(key)
		resets[key].tooltip_text = "Generated value" if resets[key].disabled else "Fixed. Restore generated value."
	fields.roll.editable = outfit.shirt
	fields.fastening.disabled = not outfit.shirt
	motion.disabled = outfit.outer != "coat" and not outfit.scarf
	for i in FIELDS.fabric.size():
		compare.set_item_disabled(i + 1, wearer.tailoring.fabric == FIELDS.fabric[i])
	for i in BTHumanoids.Motion.TYPES.size():
		compare.set_item_disabled(i + 1 + FIELDS.fabric.size(), wearer.rig.type == i)
	reset.disabled = wind.values == wind.DEFAULT and fitting.request.is_empty() and edits.is_empty() and changes.is_empty() and motion.button_pressed and not cutaway.button_pressed
	copy.text = "Copy example"


func example(variable: String, second: bool) -> String:
	var code := '%s.dress("%s", outfit_person)\n' % [variable, RECIPES[recipe.selected]]
	for key in edits:
		code += '%s.equip("%s", %s)\n' % [variable, key, JSON.stringify(edits[key])]
	if fitting.request:
		var r := fitting.request
		code += '%s.equip_headwear("%s", %s, %s)\n' % [variable, r.choice, str(r.restyle), JSON.stringify(r.alternatives)]
	var values := options(second)
	if not values.is_empty():
		code += "%s.tailor(%s)\n" % [variable, JSON.stringify(values, "", true, true)]
	if not motion.button_pressed:
		code += "%s.coat_motion = false\n" % variable
	if cutaway.button_pressed:
		code += "%s.cutaway = true\n" % variable
	return code + wind.example(variable)
