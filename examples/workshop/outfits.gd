extends Control
## Apply changes to the live actor. Keep just the edits to replay on a new build.
signal closed
const Outfit := BTBodies.Outfit
const RECIPES := Outfit.RECIPES
const OPTIONS := {"outer": ["none", "jacket", "coat"], "footwear": ["bare", "shoes", "boots"]}
var recipe := OptionButton.new()
var layers := {}
var motion := Button.new()
var cutaway := Button.new()
var reset := Button.new()
var copy := Button.new()
var wearer: BTBodies.Body
var locked: StyleBoxFlat
var hint: Label
var original := {}
var edits := {}


func build(workshop):
	workshop.panel(self, 0, 0, 388, 824, workshop.SURFACE)
	workshop.panel(self, 0, 0, 1, 824, workshop.LINE)
	workshop.label(self, 32, 20, 220, 40, "Outfits", 25, workshop.BRIGHT)
	workshop.button(self, 258, 20, 96, 40, "Done", func(): closed.emit())
	workshop.label(self, 32, 76, 322, 24, "Recipe", 15, workshop.MUTED)
	workshop.decorate(recipe)
	var labels := {"base": "Base outfit", "gear": "Equipment", "seeded": "From seed"}
	for key in RECIPES:
		recipe.add_item(labels.get(key, key.capitalize()))
	recipe.item_selected.connect(select_recipe)
	workshop.put(self, recipe, 32, 106, 322, 44)
	var column := 32
	for key in OPTIONS:
		var choices := OptionButton.new()
		var title := "Outer layer" if key == "outer" else "Footwear"
		workshop.label(self, column, 214, 156, 24, title, 15, workshop.MUTED)
		workshop.decorate(choices)
		for value in OPTIONS[key]:
			choices.add_item("Barefoot" if value == "bare" else value.capitalize())
		choices.item_selected.connect(func(index): equip(key, OPTIONS[key][index]))
		workshop.put(self, choices, column, 240, 156, 44)
		layers[key] = choices
		column += 166
	locked = workshop.style(Color("173539"), Color("467776"))
	for row in [
		["shirt", "trousers", 162], ["hat", "gloves", 296],
		["belt", "holster", 402], ["strap", "pack", 456]
	]:
		for i in 2:
			var key: String = row[i]
			var title := "Shoulder strap" if key == "strap" else key.capitalize()
			var item := Button.new()
			item.toggle_mode = true
			var toggle := func(): equip(key, item.button_pressed)
			workshop.button(self, 32 + 166 * i, row[2], 156, 42, title, toggle, item)
			layers[key] = item
	workshop.panel(self, 32, 350, 322, 1, workshop.LINE)
	workshop.label(self, 32, 358, 322, 34, "Equipment", 19, workshop.BRIGHT)
	hint = workshop.label(self, 32, 506, 322, 54, "", 15, workshop.MUTED)
	workshop.panel(self, 32, 578, 322, 1, workshop.LINE)
	workshop.label(self, 32, 586, 322, 34, "Inspection", 19, workshop.BRIGHT)
	motion.toggle_mode = true
	motion.button_pressed = true
	cutaway.toggle_mode = true
	workshop.button(self, 32, 630, 156, 42, "Coat motion", toggle_motion, motion)
	workshop.button(self, 198, 630, 156, 42, "Half cutaway", inspect, cutaway)
	workshop.label(self, 32, 680, 322, 28, "The cutaway closes when you leave.", 15, workshop.MUTED)
	workshop.button(self, 32, 735, 156, 48, "Reset layers", func(): select_recipe(recipe.selected), reset)
	workshop.button(self, 198, 735, 156, 48, "Copy example", workshop.copy_example, copy)


func fit(body: BTBodies.Body):
	wearer = body
	wearer.dress(RECIPES[recipe.selected])
	original = wearer.outfit
	# A different person can have a different seeded recipe.
	for key in edits.keys():
		if original[key] == edits[key] or not wearer.equip(key, edits[key]):
			edits.erase(key)
	wearer.coat_motion = motion.button_pressed


func open():
	refresh()
	show()


func close():
	if visible:
		cutaway.set_pressed_no_signal(false)
		inspect()
		hide()


func select_recipe(index: int):
	recipe.select(index)
	edits.clear()
	fit(wearer)
	refresh()


func equip(key: String, value: Variant):
	if wearer.equip(key, value):
		edits.erase(key)
		if value != original[key]:
			edits[key] = value
	refresh()


func toggle_motion():
	wearer.coat_motion = motion.button_pressed
	copy.text = "Copy example"


func inspect():
	wearer.cutaway = cutaway.button_pressed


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
	hint.text = "A belt needs trousers.\nA shoulder strap needs a shirt."
	if outfit.trousers and outfit.shirt:
		hint.text = "The belt holds the holster.\nThe shoulder strap holds the pack."
	motion.disabled = outfit.outer != "coat"
	reset.disabled = edits.is_empty()
	copy.text = "Copy example"


func example() -> String:
	var code := 'human.dress("%s")\n' % RECIPES[recipe.selected]
	for key in edits:
		code += 'human.equip("%s", %s)\n' % [key, JSON.stringify(edits[key])]
	if not motion.button_pressed:
		code += "human.coat_motion = false\n"
	return code
