extends RefCounted
## Store the choices that built a character, including which values are still seeded.
const Heads := preload("heads.gd")
const Targets := preload("targets.gd")
const Patterns := BTBodies.Body.Wardrobe.Patterns
const Structure := BTBodies.Structure


static func capture(app) -> Dictionary:
	return {
		"world": app.world_seed, "person": app.identity, "form": app.FORMS[app.form],
		"build": BTBodies.Build.find_key(app.build.selected - 1),
		"pelvis": BTBodies.Pelvis.find_key(app.pelvis.selected), "traits": app.overrides,
		"head": app.head_edits, "machine": app.structure.frame, "limbs": app.structure.edits,
		"recipe": BTBodies.Outfit.RECIPES[app.outfits.recipe.selected],
		"layers": app.outfits.edits, "tailoring": app.outfits.changes,
		"cloth_motion": app.outfits.motion.button_pressed,
		"motion": app.motion.text, "targets": app.targets.values,
		"phase": app.phase, "cycles": app.cycles, "paused": app.paused, "slow": app.slow,
		"detail": BTBodies.Detail.find_key(app.detail.selected),
		"yaw": app.yaw, "zoom": app.zoom, "orbited": app.orbited,
	}.duplicate(true)


static func number(value: Variant, low := -INF, high := INF) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(value) and value >= low and value <= high


# JSON reads all numbers as floats. Only convert the fields that require integers.
static func integer(data: Dictionary, key: String, low: int, high: int) -> bool:
	var value: Variant = data.get(key)
	if not number(value, low, high) or value != int(value):
		return false
	data[key] = int(value)
	return true


static func validate(app, data: Dictionary) -> String:
	for key in ["traits", "head", "machine", "limbs", "layers", "tailoring", "targets"]:
		if data.get(key) is not Dictionary:
			return "Missing or invalid %s settings." % key
	for key in ["cloth_motion", "paused", "slow", "orbited"]:
		if data.get(key) is not bool:
			return "Invalid %s setting." % key
	if not integer(data, "world", -9007199254740991, 9007199254740991):
		return "Invalid world seed."
	if data.get("person") is not String or data.person.strip_edges().is_empty() or data.person.length() > app.id_field.max_length:
		return "Invalid person ID."
	if data.get("form") not in app.FORMS or not BTBodies.Build.has(data.get("build")) or not BTBodies.Pelvis.has(data.get("pelvis")):
		return "Unknown body form or build."
	if not BTBodies.Profile.valid(data.traits) or not Heads.valid(data.head):
		return "Invalid body or head controls."
	if not BTBodies.Detail.has(data.get("detail")) or not number(data.get("yaw")) or not number(data.get("zoom"), .8, 2.35):
		return "Invalid view settings."
	if not number(data.get("phase"), 0., 1.) or not integer(data, "cycles", 0, 9007199254740991):
		return "Invalid playback position."
	if data.targets.size() != Targets.FIELDS.size():
		return "Incomplete motion targets."
	for key in Targets.FIELDS:
		var field: Array = Targets.FIELDS[key]
		if not number(data.targets.get(key), field[1], field[2]):
			return "Invalid target for %s." % field[0]
	var person := Seedpath.create(data.world).child("person", data.person)
	if data.machine.has("variant") and not integer(data.machine, "variant", 0, 999):
		return "Invalid machine variant."
	var design := Structure.design(person.child("body"), data.machine)
	if design.parts.is_empty():
		return design.error
	var limbs := Structure.STANDARD
	for key in data.limbs:
		var limb: Variant = data.limbs[key]
		if key not in Structure.SOCKETS or limb is not Dictionary or limb.get("kind") is not String or limb.get("state") is not String:
			return "Invalid limb settings."
		limbs = Structure.change(limbs, key, limb.kind, limb.state)
		if limbs.is_empty():
			return "Unknown limb construction or state."
	if data.get("motion") != "Park" and (not app.ACTIONS.has(data.get("motion")) or not Structure.supports(limbs, app.ACTIONS[data.motion])):
		return "The selected action needs working limbs."
	if data.get("recipe") not in BTBodies.Outfit.RECIPES:
		return "Unknown outfit."
	var outfit := BTBodies.Outfit.recipe(data.recipe, person)
	# Apply dependencies in the order the wearer equipped them.
	for key in data.layers:
		outfit = BTBodies.Outfit.change(outfit, key, data.layers[key])
		if outfit.is_empty():
			return "Incompatible outfit layers."
	if not data.tailoring.is_empty() and Patterns.change({}, data.tailoring).is_empty():
		return "Invalid tailoring settings."
	return ""


static func restore(app, saved: Dictionary) -> String:
	var data := saved.duplicate(true)
	var error := validate(app, data)
	if not error.is_empty():
		return error
	app.world_seed = data.world
	app.seed_field.text = str(data.world)
	app.identity = data.person
	app.id_field.text = data.person
	app.form = app.FORMS.find(data.form)
	app.build.select(BTBodies.Build[data.build] + 1)
	app.pelvis.select(BTBodies.Pelvis[data.pelvis])
	app.overrides = data.traits
	app.head_edits = data.head
	app.structure.frame = data.machine
	app.structure.edits = data.limbs
	app.outfits.recipe.select(BTBodies.Outfit.RECIPES.find(data.recipe))
	app.outfits.edits = data.layers
	app.outfits.changes = data.tailoring
	app.outfits.motion.set_pressed_no_signal(data.cloth_motion)
	app.targets.values = data.targets
	for i in app.motion.item_count:
		if app.motion.get_item_text(i) == data.motion:
			app.motion.select(i)
	app.phase = data.phase
	app.cycles = data.cycles
	app.paused = data.paused
	app.play.text = "Play" if data.paused else "Pause"
	app.slow = data.slow
	app.speed.text = "0.25×" if data.slow else "1×"
	app.detail.select(BTBodies.Detail[data.detail])
	app.yaw = data.yaw
	app.zoom = data.zoom
	app.orbited = data.orbited
	app.rebuild()
	return ""
