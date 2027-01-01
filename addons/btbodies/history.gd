extends RefCounted
## Resolve one caller-supplied life sample against the original condition.
## The body library has no dependency on a face generator or calendar.
const FIELDS := ["sun","hardship","nutrition","health","recovery","weight","training"]


static func validate(values: Dictionary) -> String:
	for key in values:
		if typeof(key) not in [TYPE_STRING, TYPE_STRING_NAME] or key not in FIELDS:
			return "Unknown history field " + str(key)
		var low := -1. if key in ["weight","training"] else 0.
		var value: Variant = values[key]
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value) or value < low or value > 1.:
			return "History %s needs a finite number from %d to 1." % [key,low]
	return ""


static func _response(person: Seedpath.Seed, key: String) -> float:
	return .75 + .25 * person.child("history",key).random().random()


## Supply a base color once. With an attached portrait use its resolved
## skin_color directly, including any explicit skin tone edit.
static func skin_color(person: Seedpath.Seed, base: Color, values: Dictionary) -> Color:
	var sun: float = values.get("sun",0.) * _response(person,"pigment")
	return base * Color(1.-.11*sun,1.-.23*sun,1.-.29*sun)


## Explicit task settings take precedence, including a zero. Return the
## condition and any limits together so a caller can explain a clamp.
static func resolve(person: Seedpath.Seed, values: Dictionary, task := {}) -> Dictionary:
	var error := validate(values)
	if error:
		return {"error":error}
	var lack: float = 1.-values.get("nutrition",1.)
	var hardship: float = values.get("hardship",0.)
	var strain: float = 1.-values.get("health",1.)
	var weight: float = values.get("weight",0.) - .39*lack*_response(person,"mass")
	var limits: Array[String] = []
	var result := task.duplicate(true)
	if weight != 0. and not task.has("weight"):
		result["weight"] = clampf(weight,-1.,1.)
		if weight < -1.:
			limits.append("Nutrition and weight reached the lower weight limit.")
	if values.get("training",0.) != 0. and not task.has("training"):
		result["training"] = values.training
	if hardship or strain or lack:
		var sensitivity := _response(person,"stamina")
		result.merge({"fatigue": (.28*hardship + .48*strain + .18*lack)*sensitivity,
			"effort": (.30*hardship + .40*strain)*sensitivity,
			"endurance": .5-(.13*hardship + .25*strain + .10*lack)*sensitivity})
	if values.get("recovery",0.) != 0. and not task.has("recovery"):
		result["recovery"] = values.recovery
	return {"condition":result,"limits":limits,"error":""}
