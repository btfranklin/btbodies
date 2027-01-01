extends RefCounted
## Editable BTFaces inputs. Omitted values keep the generator's choices.
## Age belongs to the shared body profile.
const Portrait := BTFaces.Portrait
const LAYERS := ["brows", "lashes", "scalp", "beard"]
const OPTICS := {"aim_x": [-1., 1.], "aim_y": [-1., 1.], "focus": [0., 1.], "signal": [0., 1.]}
const DETAILS := ["Full", "Medium", "Low", "Distant", "Automatic"]
const GROOM := ["hair_style", "beard_style", "hair_color", "gray_amount", "thinning",
	"hairline", "curl", "beard_density", "beard_length", "brow_density", "brow_arch", "lash_length"] + BTFaces.Hairstyles.OPTIONS


static func fields() -> Dictionary:
	var aging := []
	for region in BTFaces.AGING_REGIONS:
		for field in ["onset", "duration", "strength"]:
			aging.append(region + "_" + field)
	var features := BTFaces.TRAITS.keys().filter(func(key):
		return key != "age_years" and key not in GROOM and key not in BTFaces.HairAge.FIELDS and key not in aging \
				and key not in BTFaces.VOLUME_REGIONS and key not in BTFaces.CREASE_REGIONS)
	return {
		"Face": BTFaces.CONTROLS + features,
		"Aging": aging,
		"Facial volume": BTFaces.VOLUME_REGIONS,
		"Creases": BTFaces.CREASE_REGIONS,
		"Grooming": GROOM + LAYERS,
		"Hair aging": BTFaces.HairAge.FIELDS,
		"Expression": ["expression", "idle"] + Portrait.CHANNELS.keys(),
		"Portrait detail": ["face_detail"],
		"Robot": ["layout"] + OPTICS.keys(),
		"Skull": ["skull_jaw"],
	}


static func options(key: String) -> Array:
	if key in LAYERS or key == "idle":
		return [true, false]
	match key:
		"layout": return BTFaces.RobotLayout.keys()
		"expression": return Portrait.EXPRESSIONS
		"face_detail": return DETAILS
	return BTFaces.STYLES.get(key, [])


static func limits(key: String) -> Array:
	if key in BTFaces.CONTROLS:
		return [-2.1, 2.1]
	if key == "skull_jaw":
		return [0., 1.]
	return BTFaces.TRAITS.get(key, Portrait.CHANNELS.get(key, OPTICS.get(key, [])))


static func valid(edits: Dictionary) -> bool:
	for key in edits:
		if key is not String or key == "age_years":
			return false
		var value: Variant = edits[key]
		var choices := options(key)
		if not choices.is_empty():
			if typeof(value) != typeof(choices[0]) or value not in choices:
				return false
		else:
			var bounds := limits(key)
			if bounds.is_empty() or typeof(value) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(value):
				return false
			if value < bounds[0] or value > bounds[1]:
				return false
	return true


static func haircut_error(edits: Dictionary, length: float) -> String:
	if not edits.has("hair_style"):
		return ""
	var minimum: float = BTFaces.Hairstyles.LENGTH[edits.hair_style]
	if edits.get("hair_length", length) < minimum:
		return "%s needs at least %.1f cm.\nIncrease Hair length under Grooming." % [edits.hair_style.capitalize(), minimum * 100.]
	return ""


static func anatomy(edits: Dictionary) -> Dictionary:
	var result := {}
	for key in edits:
		if key in BTFaces.CONTROLS or key in BTFaces.TRAITS or key in BTFaces.STYLES:
			result[key] = edits[key]
	return result


static func controls(edits: Dictionary, age: Variant, exposure := {}) -> BTFaces.Controls:
	var traits := anatomy(edits)
	if traits.is_empty() and age == null and not exposure:
		return null
	var result := BTFaces.Controls.new()
	result.age_years = age
	result.history = exposure
	for key in traits:
		result.set(key, traits[key])
	return result


static func channels(edits: Dictionary) -> Dictionary:
	var result := {}
	for key in Portrait.CHANNELS:
		if edits.has(key):
			result[key] = edits[key]
	return result


static func style(head: Portrait, edits: Dictionary, camera: Camera3D = null):
	# In the workshop the managed actor selects detail. Labs supply their own camera.
	if camera and edits.has("face_detail"):
		var level := DETAILS.find(edits.face_detail)
		if level == DETAILS.find("Automatic"):
			head.set_auto_detail(camera)
		else:
			head.set_detail(level)
	for key in LAYERS:
		if edits.has(key):
			head.set_layer(key, edits[key])
	head.set_pose(edits.get("expression", "neutral"), channels(edits))


static func automatic(variant: int, edits: Dictionary) -> bool:
	match variant:
		BTHumanoids.Form.ROBOT:
			for key in OPTICS:
				if edits.has(key):
					return false
			return true
		BTHumanoids.Form.SKELETON: return not edits.has("skull_jaw")
	return edits.get("idle", true)


static func direct(head: BTFaces.Articulated, variant: int, edits: Dictionary):
	if variant == BTHumanoids.Form.SKELETON:
		head.set_jaw(edits.skull_jaw)
	else:
		head.set_controls(Vector2(edits.get("aim_x", 0.), edits.get("aim_y", 0.)),
			edits.get("focus", 0.), edits.get("signal", 0.))


static func initial_level(edits: Dictionary) -> int:
	var choice: String = edits.get("face_detail", "Automatic")
	return 1 if choice == "Automatic" else DETAILS.find(choice)


static func example_controls(variable: String, edits: Dictionary, age: String, history := false) -> String:
	var controls_name := variable + "_traits"
	var code := "var %s := BTFaces.Controls.new()\n" % controls_name
	if age:
		code += "%s.age_years = %s\n" % [controls_name, age]
	if history:
		code += "%s.history = %s_history\n" % [controls_name, variable]
	var traits := anatomy(edits)
	for key in traits:
		code += "%s.%s = %s\n" % [controls_name, key, var_to_str(traits[key])]
	return code


# The gangway lab mounts a separately scaled portrait.
static func example(variable: String, variant: int, edits: Dictionary, age: bool, play: bool, size := 1.) -> String:
	var code := example_controls(variable, edits, variable + ".rig.profile.values.age_years" if age else "")
	code += "%s.attach_head(BTFaces.new().generate_portrait(person, %s_traits, %d), %s)\n" % [
		variable, variable, initial_level(edits), size]
	return code + example_style(variable, variant, edits, play)


static func example_style(variable: String, variant: int, edits: Dictionary, play: bool) -> String:
	var code := ""
	var head := variable + ".get_head()"
	if variant == BTHumanoids.Form.HUMAN:
		if edits.get("face_detail", "Automatic") != "Automatic":
			code += "%s.auto_head_detail = false\n" % variable
		for key in LAYERS:
			if edits.has(key):
				code += '%s.set_layer("%s", %s)\n' % [head, key, edits[key]]
		if edits.has("expression") or not channels(edits).is_empty():
			code += '%s.set_pose("%s", %s)\n' % [head, edits.get("expression", "neutral"), JSON.stringify(channels(edits), "", true, true)]
	elif variant == BTHumanoids.Form.ROBOT:
		if not automatic(variant, edits):
			code += "%s.set_controls(Vector2(%s, %s), %s, %s)\n" % [head, edits.get("aim_x", 0.), edits.get("aim_y", 0.), edits.get("focus", 0.), edits.get("signal", 0.)]
	else:
		if edits.has("skull_jaw"):
			code += "%s.set_jaw(%s)\n" % [head, edits.skull_jaw]
	if play and automatic(variant, edits):
		code += "%s.play()\n" % head
	return code
