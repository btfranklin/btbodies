extends RefCounted
## Independent artist controls. Resolve the anatomical relationships once,
## before posing either the rig or its surface.
const KEYS := [
	"age_years", "muscle", "body_fat", "shoulder_breadth", "shoulder_slope",
	"rib_depth", "rib_width", "chest_fullness", "waist", "abdomen", "pelvis",
	"hip_fullness", "upper_arm", "forearm", "thigh", "calf", "taper",
	"hand_span", "finger_length", "finger_taper", "foot_length", "foot_breadth",
	"arch", "toe_taper", "posture", "head_carriage", "stance", "step_width",
	"weight_transfer", "cadence", "stride", "arm_swing"
]
var values := {}
var limited := {}
var age: float
var muscle: float
var fat: float
var ribs: Vector2
var waist: float
var abdomen: float
var hips: float
var chest: float
var upper_arm: float
var forearm: float
var thigh: float
var calf: float
var knee: float
var neck: float
var palm: float
var fingers: float
var foot_length: float
var foot_breadth: float
var shoulder_drop: float
var hand_clearance: float
var signature := PackedFloat64Array()
var measurements := {}


static func valid(overrides: Dictionary) -> bool:
	for key in overrides:
		if key not in KEYS or typeof(overrides[key]) not in [TYPE_FLOAT, TYPE_INT]:
			return false
		if not is_finite(overrides[key]):
			return false
	return true


func _init(person: Seedpath.Seed, overrides: Dictionary):
	var body := person.child("body")
	var seed := body.child("profile")
	var gait := {"cadence": "tempo", "stride": "stride", "arm_swing": "arms", "pelvis": "pelvis"}
	for key in KEYS:
		var sample := seed.child(key).random().random()
		if gait.has(key):
			sample = body.child(gait[key]).random().random()
		var years: bool = key == "age_years"
		var initial := 2. * sample - 1.
		if years:
			# Reuse the person's existing portrait age without requiring a head.
			var age_seed := person.child("face", "age", "years").random()
			initial = 18. + 67. * age_seed.uint32() / 4294967296.
		elif key == "cadence":
			initial = -initial
		var value: float = overrides.get(key, initial)
		var resolved := clampf(value, 18., 85.) if years else clampf(value, -1., 1.)
		if value != resolved:
			limited[key] = value
		values[key] = resolved

	age = smoothstep(37., 85., values.age_years)
	muscle = values.muscle * .91 - age * .09
	fat = values.body_fat
	ribs = Vector2(1. + .08 * values.rib_width + .038 * muscle + .045 * fat,
		1. + .14 * values.rib_depth + .052 * muscle + .054 * fat)
	waist = 1. + .128 * values.waist + .155 * fat + .04 * age + .022 * muscle
	abdomen = 25. * values.abdomen + 16. * fat + 9. * age
	hips = .102 * values.hip_fullness + .074 * fat + .023 * muscle
	chest = 38. * pow(.5 + .5 * values.chest_fullness, 2.) + 6. * muscle
	upper_arm = 1. + .12 * muscle + .104 * fat + .075 * values.upper_arm
	forearm = 1. + .085 * muscle + .052 * fat + .078 * values.forearm - .045 * values.taper
	thigh = 1. + .088 * muscle + .097 * fat + .09 * values.thigh
	calf = 1. + .08 * muscle + .042 * fat + .09 * values.calf - .033 * values.taper
	knee = 1. + .046 * fat - .052 * values.taper
	neck = 1. + .055 * muscle + .048 * fat
	palm = 1. + .097 * values.hand_span
	fingers = 1. + .102 * values.finger_length
	foot_length = 1. + .065 * values.foot_length
	foot_breadth = 1. + .09 * values.foot_breadth
	shoulder_drop = 13. * values.shoulder_slope + 4. * age
	# Reserve space on the outer thigh for the widest descending knuckles.
	hand_clearance = .078 + maxf(0., .05 * (thigh - 1.) + .055 * hips + .012 * (palm - 1.))


func resolve_stride(legs: float, ankle_offset: float) -> float:
	# At the longest step the rear ankle still needs to be in reach.
	var base: float = 1.53 - .087 * age + .02 * values.foot_length
	var maximum := (legs * .72 - ankle_offset) / .384
	var limit := (maximum / legs - base) / .115
	if values.stride > limit:
		limited.get_or_add("stride", values.stride)
		values.stride = limit
	values.make_read_only()
	limited.make_read_only()
	signature = PackedFloat64Array(values.values())
	return legs * (base + .115 * values.stride)


func wrist_offset() -> Vector3:
	return preload("grip.gd").WRIST * Vector3(1., 1. + .055 * values.finger_length, palm)
