extends RefCounted
## Independent artist controls. Resolve the anatomical relationships once,
## before posing either the rig or its surface.
const MIN_AGE := 6.
const MAX_AGE := 85.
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
var youth: float
var maturity: float
var head_scale: float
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
var frame: float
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


func _init(person: Seedpath.Seed, overrides: Dictionary, frame_bias := 0.):
	frame = frame_bias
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
			initial = overrides.age_years if overrides.has("age_years") else BTFaces.seeded_age(person)
		elif key == "cadence":
			initial = -initial
		var value: float = overrides.get(key, initial)
		var resolved := clampf(value, MIN_AGE, MAX_AGE) if years else clampf(value, -1., 1.)
		if value != resolved:
			limited[key] = value
		values[key] = resolved

	age = smoothstep(37., MAX_AGE, values.age_years)
	youth = smoothstep(18., MIN_AGE, values.age_years)
	maturity = smoothstep(13., 18., values.age_years)
	head_scale = 1. + .10 * youth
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
	# Adult build traits emerge gradually. Keep the original seeded
	# controls intact so a refit can grow into the same adult shape.
	if youth > 0.:
		muscle *= .28 + .72 * maturity
		ribs = ribs.lerp(Vector2(.98, .95), .55 * (1. - maturity))
		waist = lerpf(waist, 1.04, .66 * (1. - maturity))
		abdomen *= 1. - .62 * youth
		hips *= maturity
		chest *= maturity
		upper_arm = lerpf(upper_arm, .86, .65 * youth)
		forearm = lerpf(forearm, .91, .60 * youth)
		thigh = lerpf(thigh, .87, .64 * youth)
		calf = lerpf(calf, .91, .55 * youth)
		neck = lerpf(neck, .94, .50 * youth)
		foot_length *= 1. + .035 * youth
	# The same build can carry different amounts of soft tissue. Keep
	# the frame bias gradual and separate from the seeded artist controls.
	var feminine := maxf(frame, 0.)
	var masculine := maxf(-frame, 0.)
	shoulder_drop = lerpf(shoulder_drop, 17. + .63 * shoulder_drop, maturity)
	upper_arm *= 1. - .14 * feminine * maturity
	forearm *= 1. - (.025 + .085 * feminine) * maturity
	waist = lerpf(waist, .97 + .8 * (waist - 1.) - .078 * feminine, maturity)
	hips += .035 * feminine * maturity
	abdomen *= 1. - .34 * maturity
	var volume := lerpf(chest, 16. + .55 * chest + 5. * fat, feminine)
	volume = lerpf(volume, .32 * chest + 4. * muscle, masculine)
	chest = maxf(0., lerpf(chest, volume, maturity))
	# Reserve space on the outer thigh for the widest descending knuckles.
	hand_clearance = .078 + maxf(0., .05 * (thigh - 1.) + .055 * hips + .012 * (palm - 1.))


# The span ends at the sockets. The deltoids and clothing add their
# own width. Preserve differences between builds without counting them twice.
func shoulder_fraction(build: float) -> float:
	var breadth := lerpf(.26, 1., maturity)
	var ratio: float = lerpf(.192, build, breadth) * (1. + .105 * breadth * values.shoulder_breadth)
	return lerpf(ratio, .198 - .010 * frame + .54 * (ratio - .217), maturity)


func stature(adult: float) -> float:
	# The shorter and taller builds start closer together. Growth slows
	# toward the adult endpoint, including for fractional ages.
	var remaining := maxf(0., (18. - values.age_years) / (18. - MIN_AGE))
	var at_six := 1.16 + .42 * (adult - 1.74)
	return lerpf(adult, at_six, pow(remaining, 1.25))


func resolve_stride(legs: float, ankle_offset: float) -> float:
	# At the longest step the rear ankle still needs to be in reach.
	var base: float = 1.53 - .087 * age - .10 * youth + .02 * values.foot_length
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
