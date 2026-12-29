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


static func resolve(seed: Seedpath.Seed, options: Dictionary) -> Dictionary:
	var candidates := FAMILIES.keys()
	for key in options:
		if key is not String or options[key] is not String:
			return {}
		for family in candidates.duplicate():
			var allowed: Array = [family] if key == "frame" else FAMILIES[family].get(key, [])
			if options[key] not in allowed:
				candidates.erase(family)
	if candidates.is_empty():
		return {}
	var root := seed.child("machine")
	var family: String = candidates[root.child("frame").random().below(candidates.size())]
	var parts := {"frame": family}
	for key in FAMILIES[family]:
		var choices: Array = FAMILIES[family][key]
		parts[key] = options.get(key, choices[root.child(family, key).random().below(choices.size())])
	parts.make_read_only()
	return parts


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
