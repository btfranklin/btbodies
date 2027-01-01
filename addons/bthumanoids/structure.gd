extends RefCounted
## Resolve compatible parts before drawing. Each row gives the parts that
## fit that family. Explicit parts also constrain the choice of frame.
const FAMILIES := {
	"hydraulic": {
		"spine": ["struts", "rams"], "chest": ["diesel", "tanks"],
		"shoulder": ["yoke", "guard"], "hip": ["axle", "saddle"],
		"arm": ["boom", "sleeve"], "leg": ["pylon", "sleeve"],
		"drive": ["piston", "long_piston"], "hand": ["claw", "gripper"], "foot": ["boot", "tracks"],
	},
	"rotary": {
		"spine": ["drums", "column"], "chest": ["turbine", "capsule"],
		"shoulder": ["pod", "disc"], "hip": ["drum", "saddle"],
		"arm": ["shell", "spindle"], "leg": ["shell", "spindle"],
		"drive": ["hub", "ring"], "hand": ["gripper", "digits"], "foot": ["tracks", "split"],
	},
	"linkage": {
		"spine": ["truss", "ladder"], "chest": ["lattice", "bridge"],
		"shoulder": ["fork", "yoke"], "hip": ["truss", "axle"],
		"arm": ["rails", "braced"], "leg": ["rails", "braced"],
		"drive": ["rocker", "bellcrank"], "hand": ["digits", "claw"], "foot": ["split", "boot"],
	},
}
const SOCKETS := ["right_arm", "left_arm", "right_leg", "left_leg"]
const KINDS := ["native", "mechanical", "skeletal", "human"]
const STATES := ["intact", "damaged", "locked", "missing"]
const NATIVE := {"kind": "native", "state": "intact"}
const STANDARD := {"left_arm": NATIVE, "right_arm": NATIVE, "left_leg": NATIVE, "right_leg": NATIVE}


# Centre of each job's operating range, in the order of REQUIREMENTS.
const REQUIREMENTS := ["load", "reach", "precision", "exposure", "serviceability"]
const PURPOSES := {
	"industrial": [.74, .49, .46, .42, .60],
	"precision": [.21, .45, .95, .20, .31],
	"agricultural": [.41, .94, .32, .69, .91],
	"expedition": [.49, .57, .61, .96, .50],
	"salvage": [.40, .57, .38, .46, .96],
	"heavy_labor": [.95, .42, .34, .56, .54],
}
# Rated working moment at unit section, nominal rate, flexion stop, play in degrees.
const DRIVES := {
	"piston": [155., .94, 152., .8], "long_piston": [185., .79, 156., .6],
	"hub": [85., 1.17, 164., .16], "ring": [110., 1.03, 160., .24],
	"rocker": [92., 1.04, 151., 1.4], "bellcrank": [115., .90, 155., 1.1],
}


static func resolve(seed: Seedpath.Seed, options: Dictionary) -> Dictionary:
	return design(seed, options).parts


static func _reject(message: String) -> Dictionary:
	return {"parts": {}, "error": message}


static func design(seed: Seedpath.Seed, options: Dictionary) -> Dictionary:
	var root := seed.child("machine")
	var parts := {}
	var excluded := PackedStringArray()
	var trace := PackedStringArray()
	var purpose = options.get("purpose", "")
	if options.has("purpose"):
		if purpose is not String or not PURPOSES.has(purpose):
			return _reject("Unknown machine purpose.")
		var variant = options.get("variant", 0)
		if variant is not int or variant < 0 or variant > 999:
			return _reject("Variant must be an integer from 0 to 999.")
		root = root.child(purpose, str(variant))
		parts = {"purpose": purpose, "variant": variant}
		for i in REQUIREMENTS.size():
			var key: String = REQUIREMENTS[i]
			var center: float = PURPOSES[purpose][i]
			var noise := root.child(key).random().random() * .18 - .09
			var value = options.get(key, clampf(center + noise, 0., 1.))
			if (value is not float and value is not int) or not is_finite(value) or value < 0. or value > 1.:
				return _reject(key.capitalize() + " must be between 0 and 1.")
			parts[key] = float(value)
		# Bending moment increases with payload and lever arm. A wider
		# section also needs a larger housing and a longer outboard pin.
		parts.gauge = clampf(.69 + .60 * parts.load + .18 * parts.load * parts.reach, .72, 1.45)
		parts.footprint = clampf(.82 + .49 * parts.load + .36 * parts.exposure * parts.reach, .85, 1.45)
		if purpose == "agricultural":
			parts.footprint = minf(1.45, parts.footprint + .23)
		parts.redundant = parts.exposure >= .84
		parts.modules = clampi(2 + roundi(parts.load * 2.) + root.child("bays").random().below(2), 2, 5)
		parts.donor = 2 * root.child("donor").random().below(2) - 1
		var braces := ["truss", "plate"] if parts.serviceability > .72 else ["plate", "cage"]
		parts.reinforcement = braces[root.child("reinforcement").random().below(2)]
		trace.append("%s • %.0f%% load at %.0f%% reach" % [purpose.capitalize(), 100. * parts.load, 100. * parts.reach])
		trace.append("Section ×%.2f, sole ×%.2f" % [parts.gauge, parts.footprint])
	var candidates := {}
	for family in FAMILIES:
		var choices: Dictionary = FAMILIES[family].duplicate()
		var reason := ""
		if purpose != "":
			reason = _fit(family, choices, parts, excluded)
		if reason.is_empty():
			for key in options:
				if key is not String and key is not StringName:
					return _reject("Part names must be strings.")
				if key in parts:
					if key not in REQUIREMENTS and key not in ["purpose", "variant"] and parts[key] != options[key]:
						return _reject("The selected requirements determine " + str(key) + ".")
					continue
				var allowed: Array = [family] if key == "frame" else choices.get(key, [])
				if options[key] is not String or options[key] not in allowed:
					reason = "%s = %s does not fit" % [key, options[key]]
					break
		if reason.is_empty():
			candidates[family] = choices
		else:
			excluded.append(family.capitalize() + " • " + reason)
	if candidates.is_empty():
		return _reject("No compatible assembly. " + " / ".join(excluded))
	var family: String = candidates.keys()[root.child("frame").random().below(candidates.size())]
	parts["frame"] = family
	for key in candidates[family]:
		var choices: Array = candidates[family][key]
		parts[key] = options.get(key, choices[root.child(family, key).random().below(choices.size())])
	if purpose != "":
		trace.append("%s frame • %s drive" % [family.capitalize(), parts.drive.capitalize()])
		trace.append("Two independent feeds" if parts.redundant else "Single outboard feed")
	parts.make_read_only()
	return {"parts": parts, "trace": trace, "excluded": excluded, "error": ""}


# Eliminate whole families first, then intersect the remaining socket
# choices. Every surviving combination within one row is compatible.
static func _fit(family: String, choices: Dictionary, p: Dictionary, excluded: PackedStringArray) -> String:
	if p.gauge > 1.12 and family != "hydraulic":
		return "moment requires a ram"
	if p.precision >= .80 and family != "rotary":
		return "backlash exceeds placement tolerance"
	if p.reach > .81 and p.serviceability > .70 and family != "linkage":
		return "long field-serviceable links required"
	if p.redundant and family == "linkage":
		return "return crank occupies the second cable guide"
	if p.serviceability > .82 and family == "rotary":
		return "sealed bearing needs shop service"
	if p.gauge > 1.25:
		choices.spine = ["rams"]
		choices.shoulder = ["yoke"]
		choices.hip = ["axle"]
		excluded.append("Guard and saddle • peak load requires a through axle and yoke")
	if p.gauge > 1.17 and family == "hydraulic":
		choices.arm = ["boom"]
		excluded.append("Arm sleeve • bore intersects the ram at full flexion")
	if p.precision >= .80:
		choices.hand = ["digits"]
		excluded.append("Coarse tools • placement requires independent fingers")
	if p.footprint > 1.28 and "boot" in choices.foot:
		choices.foot = ["boot"]
	if p.redundant:
		choices.shoulder = ["guard"] if family == "hydraulic" else ["pod"]
		if p.gauge > 1.25:
			return "yoke blocks the redundant line"
		excluded.append("Open shoulder • exposed feed needs a guard")
	return ""


static func change(limbs: Dictionary, socket: String, kind: String, state: String) -> Dictionary:
	if socket not in SOCKETS or kind not in KINDS:
		return {}
	if state not in STATES and state != ("missing_hand" if socket.ends_with("arm") else "missing_foot"):
		return {}
	var value := {"kind": kind, "state": state}
	value.make_read_only()
	var result := limbs.duplicate()
	result[socket] = value
	result.make_read_only()
	return result


static func functional(limb: Dictionary) -> bool:
	return limb.state in ["intact", "damaged"]


static func supports(limbs: Dictionary, action: String) -> bool:
	if action == "idle":
		return true
	if not functional(limbs.left_leg) or not functional(limbs.right_leg):
		return false
	if action in ["travel", "walk", "run", "turn", "seat", "sit", "stairs"]:
		return true
	return (action in ["route", "lift", "ladder", "pick", "place", "carry"]
		and functional(limbs.left_arm) and functional(limbs.right_arm))


static func accepts(limbs: Dictionary, activity) -> bool:
	for clip in activity.clips:
		if not supports(limbs, clip.kind) or (clip.held and not supports(limbs, "carry")):
			return false
	return true
