extends RefCounted
## Store the choices that built a character, including which values are still seeded.
const Life := preload("life.gd")
const Heads := preload("heads.gd")
const Targets := preload("targets.gd")
const Patterns := BTHumanoids.Body.Wardrobe.Patterns
const Structure := BTHumanoids.Structure


static func capture(app) -> Dictionary:
	var data := {
		"world": app.world_seed, "person": app.identity, "form": app.FORMS[app.form],
		"build": BTHumanoids.Build.find_key(app.build.selected - 1),
		"pelvis": BTHumanoids.Pelvis.find_key(app.pelvis.selected), "traits": app.overrides,
		"head": app.head_edits, "machine": app.structure.frame, "limbs": app.structure.edits,
		"recipe": BTHumanoids.Outfit.RECIPES[app.outfits.recipe.selected],
		"headwear": app.outfits.fitting.request,
		"wind": app.outfits.wind.values,
		"layers": app.outfits.edits, "tailoring": app.outfits.changes,
		"cloth_motion": app.outfits.motion.button_pressed,
		"motion": app.motion.text, "targets": app.targets.values,
		"phase": app.phase, "cycles": app.cycles, "paused": app.paused, "slow": app.slow,
		"detail": BTHumanoids.Detail.find_key(app.detail.selected),
		"yaw": app.yaw, "zoom": app.zoom, "orbited": app.orbited,
		"movement": app.movement_edits, "identity_locks": app.identity_locks,
		"movement_comparison": app.movement_comparison, "shared_phase": app.shared_phase,
		"silhouette": app.silhouette,
	}
	if app.history:
		data.history = app.history
	if not app.condition_initial.is_empty() or not app.condition_changes.is_empty():
		data.condition = {
			"initial": app.condition_initial, "changes": app.condition_changes,
			"seconds": app.condition_seconds,
		}
		if app.condition_task >= 0:
			data.condition.resume = app.motion.get_item_text(app.condition_task)
	return data.duplicate(true)


static func condition_end(changes: Array) -> float:
	var end := 0.
	for change: Dictionary in changes:
		end = maxf(end, change.time + change.get("duration", 0.))
	return end


static func condition_error(timeline: BTHumanoids.Condition, changes: Array, limbs: Dictionary) -> String:
	if not timeline.error.is_empty():
		return timeline.error
	var times := [0.]
	for change: Dictionary in changes:
		times.append(change.time)
		times.append(change.time + change.get("duration", 0.))
	for seconds in times:
		var error: String = BTHumanoids.Condition.resolve(limbs, timeline.sample(seconds)).get("error", "")
		if not error.is_empty():
			return error
	return ""


static func number(value: Variant, low := -INF, high := INF) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(value) and value >= low and value <= high


# JSON reads all numbers as floats. Only convert the fields that require integers.
static func integer(data: Dictionary, key: String, low: int, high: int) -> bool:
	var value: Variant = data.get(key)
	if not number(value, low, high) or value != int(value):
		return false
	data[key] = int(value)
	return true


static func valid_identity(data: Dictionary, max_length: int) -> bool:
	return integer(data, "world", -9007199254740991, 9007199254740991) and (
		data.get("person") is String and not data.person.strip_edges().is_empty()
		and data.person.length() <= max_length
	)


static func seed_for_source(source: Dictionary) -> Seedpath.Seed:
	return Seedpath.create(source.world).child("person", source.person)


static func validate(app, data: Dictionary) -> String:
	for key in ["traits", "head", "machine", "limbs", "layers", "tailoring", "targets"]:
		if data.get(key) is not Dictionary:
			return "Missing or invalid %s settings." % key
	for key in ["cloth_motion", "paused", "slow", "orbited"]:
		if data.get(key) is not bool:
			return "Invalid %s setting." % key
	if not valid_identity(data, app.id_field.max_length):
		return "Invalid world seed or person ID."
	if data.get("form") not in app.FORMS or not BTHumanoids.Build.has(data.get("build")) or not BTHumanoids.Pelvis.has(data.get("pelvis")):
		return "Unknown body form or build."
	if not BTHumanoids.Profile.valid(data.traits) or not Heads.valid(data.head):
		return "Invalid body or head controls."
	var movement: Variant = data.get("movement", {})
	if movement is not Dictionary or not BTHumanoids.Movement.valid(movement):
		return "Invalid movement personality."
	var locks: Variant = data.get("identity_locks", {})
	if locks is not Dictionary:
		return "Invalid identity locks."
	for domain in locks:
		if domain not in ["body", "outfit", "movement"] or locks[domain] is not Dictionary or not valid_identity(locks[domain], app.id_field.max_length):
			return "Invalid identity lock."
	var comparison: Variant = data.get("movement_comparison", "")
	if comparison is not String or (comparison != "" and (comparison not in BTHumanoids.Movement.PRESETS or data.form == "Compare")):
		return "Invalid movement comparison."
	data.movement = movement
	data.identity_locks = locks
	data.movement_comparison = comparison
	for key in ["shared_phase", "silhouette"]:
		var mode: Variant = data.get(key, false)
		if mode is not bool:
			return "Invalid movement view."
		data[key] = mode
	if not BTHumanoids.Detail.has(data.get("detail")) or not number(data.get("yaw")) or not number(data.get("zoom"), .8, 2.35):
		return "Invalid view settings."
	if not number(data.get("phase"), 0., 1.) or not integer(data, "cycles", 0, 9007199254740991):
		return "Invalid playback position."
	if data.targets.size() != Targets.FIELDS.size():
		return "Incomplete motion targets."
	for key in Targets.FIELDS:
		var field: Array = Targets.FIELDS[key]
		if not number(data.targets.get(key), field[1], field[2]):
			return "Invalid target for %s." % field[0]
	var person := seed_for_source(locks.get("body", data))
	var conflict := Heads.haircut_error(data.head, app.faces.get_traits(person).hair_length)
	if not conflict.is_empty():
		return conflict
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
	var state: Variant = data.get("condition", {"initial": {}, "changes": [], "seconds": 0.})
	if state is not Dictionary or state.get("initial") is not Dictionary or state.get("changes") is not Array:
		return "Invalid condition settings."
	var timeline := BTHumanoids.Condition.new(state.initial, state.changes)
	var error := condition_error(timeline, state.changes, limbs)
	if not error.is_empty():
		return error
	if not number(state.get("seconds"), 0., condition_end(state.changes)):
		return "Invalid condition playhead."
	if state.has("resume") and not app.ACTIONS.has(state.resume):
		return "Unknown action to resume."
	data.condition = state
	var history: Variant = data.get("history",{})
	error = Life.Editor.validate(history)
	if error:
		return error
	if history.get("paired",false) and comparison:
		return "Choose a single comparison."
	data.history = history
	var effective := BTHumanoids.Condition.resolve(limbs, timeline.sample(state.seconds))
	if data.get("motion") != "Park" and (not app.ACTIONS.has(data.get("motion")) or not Structure.supports(effective.limbs, app.ACTIONS[data.motion])):
		return "The selected action needs working limbs."
	if data.get("recipe") not in BTHumanoids.Outfit.RECIPES:
		return "Unknown outfit."
	var outfit := BTHumanoids.Outfit.recipe(data.recipe, seed_for_source(locks.get("outfit", data)))
	# Apply dependencies in the order the wearer equipped them.
	for key in data.layers:
		outfit = BTHumanoids.Outfit.change(outfit, key, data.layers[key])
		if outfit.is_empty():
			return "Incompatible outfit layers."
	var wind: Variant = data.get("wind", app.outfits.wind.DEFAULT.duplicate())
	if wind is not Dictionary or wind.size() != 4 or wind.get("enabled") is not bool:
		return "Invalid wind settings."
	for key in app.outfits.wind.LIMITS:
		if not integer(wind, key, 0, app.outfits.wind.LIMITS[key]):
			return "Invalid wind %s." % key
	data.wind = wind
	if data.get("headwear", {}) is not Dictionary:
		return "Invalid headwear."
	data.headwear = data.get("headwear", {})
	if data.headwear:
		if data.layers.has("hat"):
			return "Choose a head covering in one place."
		var age: Variant = timeline.sample(state.seconds).get("age_years", history.get("age", data.traits.get("age_years")))
		var reason: String = app.outfits.fitting.conflict(app.faces, person, data.head, age, data.headwear, history, timeline.sample(state.seconds))
		if reason:
			return reason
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
	app.build.select(BTHumanoids.Build[data.build] + 1)
	app.pelvis.select(BTHumanoids.Pelvis[data.pelvis])
	app.overrides = data.traits
	app.movement_edits = data.movement
	app.identity_locks = data.identity_locks
	app.movement_comparison = data.movement_comparison
	app.shared_phase = data.shared_phase
	app.silhouette = data.silhouette
	app.head_edits = data.head
	app.history = data.history
	app.condition_initial = data.condition.initial
	app.condition_changes = data.condition.changes
	app.condition_timeline = BTHumanoids.Condition.new(data.condition.initial, data.condition.changes)
	app.condition_seconds = data.condition.seconds
	app.condition_sample = app.condition_timeline.sample(app.condition_seconds)
	app.condition_running = false
	app.condition_task = -1
	app.structure.frame = data.machine
	app.structure.edits = data.limbs
	app.outfits.recipe.select(BTHumanoids.Outfit.RECIPES.find(data.recipe))
	app.outfits.fitting.request = data.headwear
	app.outfits.wind.restore(data.wind)
	app.outfits.edits = data.layers
	app.outfits.changes = data.tailoring
	app.outfits.motion.set_pressed_no_signal(data.cloth_motion)
	app.targets.values = data.targets
	for i in app.motion.item_count:
		if app.motion.get_item_text(i) == data.motion:
			app.motion.select(i)
		if app.motion.get_item_text(i) == data.condition.get("resume", ""):
			app.condition_task = i
	app.phase = data.phase
	app.cycles = data.cycles
	app.paused = data.paused
	app.play.text = "Play" if data.paused else "Pause"
	app.slow = data.slow
	app.speed.text = "0.25×" if data.slow else "1×"
	app.detail.select(BTHumanoids.Detail[data.detail])
	app.yaw = data.yaw
	app.zoom = data.zoom
	app.orbited = data.orbited
	app.rebuild()
	app.view_silhouette(data.silhouette)
	return ""
