extends RefCounted
## A task clock supplied by the host, independent of the animation clock.
## Compile each property separately so interrupting one ramp leaves the others alone.
const Motion := preload("motion.gd")
const Structure := preload("structure.gd")
const SHAPE := ["age_years", "training", "weight"]
const ARM := ["shoulder", "elbow", "wrist", "hand"]
const LEG := ["hip", "knee", "ankle", "foot"]
const DEFAULTS := {"endurance": .5, "coordination": 1.}
var error := ""
var _tracks := {}


func _init(initial := {}, changes := []):
	_record(initial, 0., 0.)
	var previous := 0.
	for change in changes:
		if not error.is_empty():
			return
		if change is not Dictionary or not _number(change.get("time")) or change.time < previous:
			error = "Supply nonnegative times in ascending order."
			return
		var duration = change.get("duration", 0.)
		if not _number(duration) or duration < 0. or not is_finite(float(change.time) + duration):
			error = "Supply a finite, nonnegative duration."
			return
		previous = change.time
		var patch: Dictionary = change.duplicate()
		patch.erase("time")
		patch.erase("duration")
		_record(patch, previous, duration)


static func _number(value: Variant) -> bool:
	return typeof(value) in [TYPE_FLOAT, TYPE_INT] and is_finite(value)


static func _valid(key: Variant, value: Variant, socket: String) -> bool:
	if key is not String:
		return false
	if socket == "":
		if key == "age_years":
			return _number(value)
		if key in ["training", "weight"]:
			return _number(value) and absf(value) <= 1.
		if key not in ["effort", "fatigue", "endurance", "recovery"]:
			return false
	else:
		var arm := socket.ends_with("arm")
		match key:
			"joint": return value is String and value in (ARM if arm else LEG)
			"state": return value is String and (value in Structure.STATES or value == ("missing_hand" if arm else "missing_foot"))
			"kind": return value is String and value in Structure.KINDS
			"replacement": return value is String and not value.strip_edges().is_empty()
			"coordination", "injury", "wear": pass
			_: return false
	return _number(value) and value >= 0. and value <= 1.


func _record(patch: Dictionary, time: float, duration: float, socket := ""):
	for key in patch:
		var value = patch[key]
		if socket == "" and key == "limbs" and value is Dictionary:
			for side in value:
				if side is not String or side not in Structure.SOCKETS or value[side] is not Dictionary:
					error = "Invalid limb socket or properties."
					return
				_record(value[side], time, duration, side)
		elif not _valid(key, value, socket):
			error = "Invalid condition property or value for " + str(key)
			return
		else:
			if key == "age_years":
				value = clampf(value, Motion.Profile.MIN_AGE, Motion.Profile.MAX_AGE)
			var track: Array = _tracks.get_or_add([socket, key], [])
			var span := 0. if key in SHAPE or value is String else duration
			var start = _at(track.back(), time) if track else DEFAULTS.get(key, 0.)
			track.append({"time": time, "duration": span, "start": start, "end": value})


static func _at(point: Dictionary, seconds: float) -> Variant:
	if point.duration == 0. or seconds >= point.time + point.duration:
		return point.end
	return lerpf(point.start, point.end, (seconds - point.time) / point.duration)


func sample(seconds: float) -> Dictionary:
	if not error.is_empty() or not is_finite(seconds) or seconds < 0.:
		return {}
	var state := {}
	for path in _tracks:
		var track: Array = _tracks[path]
		for i in range(track.size() - 1, -1, -1):
			if track[i].time <= seconds:
				var target := state
				if path[0] != "":
					target = state.get_or_add("limbs", {}).get_or_add(path[0], {})
				target[path[1]] = _at(track[i], seconds)
				break
	return state


static func shape(state: Dictionary) -> Dictionary:
	var result := {}
	for key in SHAPE:
		if key in state:
			result[key] = state[key]
	return result


static func refit(base: Motion, state: Dictionary) -> Motion:
	if shape(state).is_empty():
		return base
	var edits := base.inputs.duplicate()
	var v := base.profile.values
	var training: float = state.get("training", 0.)
	var weight: float = state.get("weight", 0.)
	edits.age_years = state.get("age_years", v.age_years)
	edits.muscle = v.muscle + .96 * training
	edits.body_fat = v.body_fat + weight - .25 * training
	edits.waist = v.waist + .47 * weight
	edits.abdomen = v.abdomen + .55 * weight - .21 * training
	edits.hip_fullness = v.hip_fullness + .38 * weight
	edits.posture = v.posture + .28 * weight - .35 * training
	edits.shoulder_slope = v.shoulder_slope - .28 * training
	return Motion.new(base.identity, base.type, base.pelvis_choice, edits, base.movement.values)


static func resolve(base: Dictionary, state: Dictionary) -> Dictionary:
	var limbs := base
	var strain := {}
	var joints := {}
	var weak := 0.
	var wear := 0.
	var effort: float = state.get("effort", 0.)
	var fatigue := clampf(state.get("fatigue", 0.) * (1.3 - .6 * state.get("endurance", .5))
		- state.get("recovery", 0.), 0., 1.)
	var limiting := "Fatigue" if fatigue > 0. else ""
	var socket := ""
	var parts: Dictionary = state.get("limbs", {})
	for side in Structure.SOCKETS:
		var edit: Dictionary = parts.get(side, {})
		var part: Dictionary = base[side]
		var kind: String = edit.get("kind", part.kind)
		var status: String = edit.get("state", part.state)
		var joint: String = edit.get("joint", "elbow" if side.ends_with("arm") else "knee")
		if (status == "missing" and (edit.has("joint") or edit.has("replacement") or edit.get("wear", 0.) > 0.
				or edit.get("injury", 0.) > 0. or edit.has("coordination"))) or status == "missing_" + joint:
			return {"error": "No " + joint + " available on " + side}
		joints[side] = joint
		var injury: float = edit.get("injury", 0.)
		var rehab: float = 1. - edit.get("coordination", 1.)
		strain[side] = maxf(injury, .85 * rehab)
		if injury >= 1. and status in ["intact", "damaged"]:
			status = "locked"
		if status != part.state or kind != part.kind:
			limbs = Structure.change(limbs, side, kind, status)
		var play: float = edit.get("wear", 0.)
		wear = maxf(wear, play)
		var loss := maxf(strain[side], .7 * play)
		if not Structure.functional(limbs[side]):
			socket = side
			limiting = side.capitalize() + " • " + status
		elif loss > weak and (socket == "" or Structure.functional(limbs[socket])):
			socket = side
			limiting = side.capitalize() + " • " + (joint if loss > .7 * play else "wear")
		weak = maxf(weak, loss)
	return {"limbs": limbs, "strain": strain, "joints": joints, "effort": effort, "fatigue": fatigue,
		"limiting": limiting, "socket": socket, "wear": wear, "speed": (1. - .32 * fatigue) * (1. - .46 * weak),
		"capacity": (1. - .37 * fatigue) * (1. - .81 * weak)}
