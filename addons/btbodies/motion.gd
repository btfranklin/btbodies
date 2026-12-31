extends RefCounted
## Orthogonal coordinates, +Y up, +Z forward, metres. One cycle is two steps.
## The six envelopes are deliberate stress cases, with independent seeded traits.
const Movement := preload("movement.gd")
const Profile := preload("profile.gd")
const Grip := preload("grip.gd")
const Girdle := preload("shoulder.gd")
enum Pelvis { GENERATED, MALE, FEMALE }
const TYPES := [
	["Balanced", 1.74, .477, .206],
	["Long legs", 1.83, .506, .200],
	["Long torso", 1.66, .451, .215],
	["Broad", 1.81, .467, .242],
	["Compact", 1.55, .463, .223],
	["Tall", 1.94, .491, .216]
]
# Fractions shared by the planted and moving feet and the skin study.
const FOOT_LENGTH := .148
const BALL_OFFSET := .758
const TOE_LENGTH := 1. - BALL_OFFSET
const ANKLE_OFFSET := .246
const ANKLE_HEIGHT := .322
const FORWARD := Vector3.BACK
const UP := Vector3.UP
const RIGHT := Vector3.RIGHT
var movement: Movement
var profile: Profile
var arm_clearance: float
var transfer: float
var forward_lean: float
var head_lean: float
var height: float
var legs: float
var thigh: float
var shin: float
var arm: float
var span: float
var width: float
var track: float
var roll_amplitude: float
var stride: float
var period: float
var swing: float
var trunk: float
var foot: float
var identity: Seedpath.Seed
var seed: Seedpath.Seed
var type: int
var inputs: Dictionary
var pelvis_choice: Pelvis


func variation(key: String) -> float:
	return seed.child(key).random().random() * 2.0 - 1.0


func _init(person: Seedpath.Seed, index: int, pelvis := Pelvis.GENERATED, overrides := {}, preferences := {}) -> void:
	movement = Movement.new(person, preferences)
	type = index
	inputs = overrides.duplicate()
	inputs.make_read_only()
	pelvis_choice = pelvis
	var shape: Array = TYPES[index]
	identity = person
	seed = person.child("body")
	profile = Profile.new(person, overrides)
	var v := profile.values
	height = profile.stature(shape[1])
	var youth := profile.youth
	legs = height * lerpf(shape[2], .436, .82 * youth)
	thigh = legs * (.505 + variation("femur") * .012)
	shin = legs - thigh
	var breadth := lerpf(.26, 1., profile.maturity)
	span = height * lerpf(.192, shape[3], breadth) * (1. + .105 * breadth * v.shoulder_breadth)
	# Let a larger upper arm pass the side of the chest on narrow builds.
	# Bring the forearm back in to keep the hand near its usual track.
	var half_span := span * 870. / height
	arm_clearance = smoothstep(1.10, 1.30, profile.upper_arm) * smoothstep(190., 156., half_span)
	# Overlapping proportions, with the same individual variation in each preset.
	var bias: float = [0., -.005, .005][pelvis]
	width = height * (.105 - .006 * youth + (bias + .008 * v.pelvis) * profile.maturity)
	# Feet fall closer to the midline than the sockets. Let the femur
	# take up most of a change in span while the stance foot stays planted.
	track = height * (.067 + .010 * v.step_width + .008 * youth) + .25 * (width - height * .105)
	transfer = .167 + .039 * v.weight_transfer
	roll_amplitude = atan2(.5 * (width - track), thigh) * (.72 + .10 * v.weight_transfer)
	forward_lean = .042 + .042 * v.posture + .043 * profile.age
	head_lean = .18 + .126 * v.head_carriage + .07 * profile.age
	arm = height * (.34 - .012 * youth + .012 * variation("arm"))
	foot = height * FOOT_LENGTH * profile.foot_length
	trunk = height * (.775 - .014 * youth) - legs
	stride = profile.resolve_stride(legs, foot * ANKLE_OFFSET)
	period = 1.08 * sqrt(legs / .83) * (1. - .11 * v.cadence + .045 * profile.age - .045 * youth)
	swing = 1. + .23 * v.arm_swing - .10 * profile.age
	profile.measurements = {
		"height": height, "shoulder_span": span, "hip_span": width,
		"thigh_length": thigh, "shin_length": shin, "arm_length": arm,
		"foot_length": foot, "step_width": track, "stride": stride,
		"cadence": 120. / period, "wrist_reach": profile.wrist_offset().length() * height / 1740.,
		"collar_radii": Vector2(.054, .050) * profile.neck * height / 1.74
	}
	profile.measurements.make_read_only()
	period *= movement.tempo


static func hinge(a: Vector3, b: Vector3, pole: Vector3, l1: float, l2: float) -> Vector3:
	var axis := (b - a).normalized()
	var d := a.distance_to(b)
	var along := (l1 * l1 - l2 * l2 + d * d) / (2. * d)
	var radius := sqrt(maxf(0., l1 * l1 - along * along))
	return a + axis * along + pole.slide(axis).normalized() * radius


static func curve(x: float, knots: Array) -> float:
	# Cubic Hermite, derivatives in units per cycle.
	for i in range(1, knots.size()):
		var a: Array = knots[i - 1]
		var b: Array = knots[i]
		if x <= b[0]:
			var h: float = b[0] - a[0]
			var t: float = (x - a[0]) / h
			return (
				lerpf(a[1], b[1], t * t * (3. - 2. * t))
				+ h * t * (1. - t) * ((1. - t) * a[2] - t * b[2])
			)
	return knots.back()[1]


# Cubic curves for the stationary heel, ball and toe pivots and free swing.
# The same four knot tables apply on both sides and at every sample.
const STEP_PITCH := [
	[0., 16., -40.],
	[.115, 0., 0.],
	[.35, 0., 0.],
	[.5, -17., -245.],
	[.60, -46., -205.],
	[.65, -51., 0.],
	[.8, -9., 245.],
	[.96, 17., 0.],
	[1., 16., -40.]
]
const STEP_BEND := [
	[0., 0., 0.],
	[.35, 0., 0.],
	[.50, 17., 245.],
	[.55, 26., 0.],
	[.6, 14., -250.],
	[.70, 0., 0.],
	[1., 0., 0.]
]
const STEP_TRAVEL := [
	[0., 0., -1.],
	[.60, -.60, -1.],
	[.65, -.629, 0.],
	[.79, -.272, 4.15],
	[.96, .021, 0.],
	[1., 0., -1.]
]
const STEP_LIFT := [
	[0., 0., 0.],
	[.6, 0., 0.],
	[.70, .030, 0.],
	[.81, .017, 0.],
	[.90, .028, 0.],
	[1., 0., 0.]
]


func step(p: float, side: float) -> Dictionary:
	var pitch := deg_to_rad(curve(p, STEP_PITCH))
	var bend := deg_to_rad(curve(p, STEP_BEND))
	var travel := curve(p, STEP_TRAVEL)
	var lift := curve(p, STEP_LIFT)
	var heel := Vector3(
		side * (.5 * track + .015 * sin(PI * clampf((p - .6) / .4, 0., 1.)) ** 2),
		lift * height / 1.74,
		stride * (.216 + travel)
	)
	var sole := Vector3(0., sin(pitch), cos(pitch))
	var tip := Vector3(0., sin(pitch + bend), cos(pitch + bend))
	if pitch < 0.:
		# Roll the heel forward around the loaded forefoot.
		heel.z += (
			foot * (1. - BALL_OFFSET * sole.z - TOE_LENGTH * tip.z) * (1. - smoothstep(.6, .82, p))
		)
	var ball := heel + sole * foot * BALL_OFFSET
	var toe := ball + tip * foot * TOE_LENGTH
	var roll := UP * (heel.y - minf(heel.y, minf(ball.y, toe.y)))
	heel += roll
	ball += roll
	toe += roll
	var ankle := (
		heel + foot * (ANKLE_OFFSET * sole + ANKLE_HEIGHT * Vector3(0., cos(pitch), -sin(pitch)))
	)
	return {"heel": heel, "ball": ball, "toe": toe, "ankle": ankle}


static func soft_min(a: float, b: float, margin: float) -> float:
	var k := maxf(margin - absf(a - b), 0.)
	return minf(a, b) - k * k / (4. * margin)


## The lower-body solution can be sampled on its own for motion history.
func walk_legs(cycle: float) -> Dictionary:
	var t := TAU * fposmod(cycle, 1.)
	var weight := -sin(t - .14 - movement.transfer)
	var pelvis := Vector3(
		width * transfer * weight,
		legs + ANKLE_HEIGHT * foot - legs * (.022 + .018 * cos(2. * t - .62)),
		0.
	)
	var tilt := Basis(UP, .165 * cos(t)) * Basis(FORWARD, roll_amplitude * weight)
	var sides := []
	for i in 2:
		var side := 2. * i - 1.
		var limb := step(fposmod(cycle + .5 * i, 1.), side)
		var offset := tilt.x * side * width * .5
		limb.offset = offset
		var delta: Vector3 = limb.ankle - (pelvis + offset)
		var limit := sqrt((legs * .998) ** 2 - delta.x ** 2 - delta.z ** 2)
		pelvis.y = soft_min(pelvis.y, limb.ankle.y + limit - offset.y, .019)
		sides.append(limb)
	for i in 2:
		var limb: Dictionary = sides[i]
		var side := 2. * i - 1.
		limb.hip = pelvis + limb.offset
		limb.knee = hinge(limb.hip, limb.ankle, FORWARD + .06 * side * RIGHT, thigh, shin)
	return {"pelvis": pelvis, "sides": sides}


func walk(cycle: float) -> Dictionary:
	var lower_body := walk_legs(cycle)
	var sides: Array = lower_body.sides
	var t := TAU * fposmod(cycle, 1.)
	var weight := -sin(t - .14 - movement.transfer)
	var body := spine(lower_body.pelvis, .165 * cos(t), -.145 * movement.twist * cos(t - .30),
		forward_lean + movement.lean, -.032 * weight)
	for i in 2:
		var limb: Dictionary = sides[i]
		var side := 2. * i - 1.
		var timing := t + movement.arm_phase[i]
		var a := side * cos(timing - .24) * movement.arm_gain[i]
		var angle := -.133 + .33 * swing * a
		var flex := .32 + movement.flex + .145 * side * cos(timing - .73)
		if flex < .10:
			flex = -soft_min(-flex, -.065, .035)
		# The shoulder leads the hand and retracts on the back swing.
		# The collar still follows the stride when the arms swing very little.
		var drive := lerpf(side * cos(t - .24), a * movement.shoulder, .42)
		place_shoulder(body, limb, side, .26 * swing * drive)
		# Allow the hand to pass the outer thigh during weight transfer.
		# Share the extra reach between the upper arm and forearm, keeping
		# both segments at their solved lengths.
		var gap: float = (limb.shoulder.x - limb.hip.x) * side
		var clearance := profile.hand_clearance * height
		var extra := -soft_min(0., gap + .029 * arm - clearance, .016) / arm
		var out := (.095 + extra + .14 * arm_clearance) * side * RIGHT
		limb.elbow = (
			limb.shoulder + (Vector3(0., -cos(angle), sin(angle)) + out).normalized() * arm * .535
		)
		angle += flex
		var lower := (Vector3(0., -cos(angle), sin(angle)) + (extra - .043 - .105 * arm_clearance) * side * RIGHT).normalized()
		limb.wrist = limb.elbow + lower * arm * .465
		limb.hand = limb.wrist + lower * height * .081 * profile.fingers
	body.sides = sides
	return body


## A quiet standing pose for fit and silhouette inspections.
func stand() -> Dictionary:
	var bias: float = profile.values.stance
	var pelvis := Vector3(.021 * bias, legs * .976 + foot * ANKLE_HEIGHT, 0.)
	var body := spine(pelvis, 0., 0., forward_lean, -.023 * bias)
	body.sides = []
	for i in 2:
		var side := 2. * i - 1.
		var heel := Vector3(side * .62 * width, 0., .022 * side * bias - foot * ANKLE_OFFSET)
		var ankle := heel + foot * Vector3(0., ANKLE_HEIGHT, ANKLE_OFFSET)
		var hip := pelvis + RIGHT * side * width * .5
		var limb := {
			"hip": hip, "knee": hinge(hip, ankle, FORWARD, thigh, shin), "ankle": ankle,
			"heel": heel, "ball": heel + FORWARD * foot * BALL_OFFSET, "toe": heel + FORWARD * foot
		}
		place_shoulder(body, limb, side, 0.)
		var gap: float = (limb.shoulder.x - hip.x) * side
		var slope := maxf(.09, (height * profile.hand_clearance - gap) / arm + .022)
		var upper := Vector3((slope + .042 + .14 * arm_clearance) * side, -1., -.1).normalized()
		var lower := Vector3((slope - .048 - .105 * arm_clearance) * side, -1., .16).normalized()
		limb.elbow = limb.shoulder + upper * arm * .535
		limb.wrist = limb.elbow + lower * arm * .465
		limb.hand = limb.wrist + lower * height * .081 * profile.fingers
		body.sides.append(limb)
	return body


func place_shoulder(body: Dictionary, limb: Dictionary, side: float, turn: float) -> void:
	var u := height / 1.74
	var width_ratio := span * 500. / (u * Girdle.HALF_SPAN)
	limb.hand_span = profile.palm
	limb.finger_length = profile.fingers
	limb.finger_taper = profile.values.finger_taper
	limb.foot_breadth = profile.foot_breadth
	limb.toe_taper = profile.values.toe_taper
	limb.arch = profile.values.arch
	# Ease out of retraction before the blade runs out of travel on a broad chest.
	if turn < -.285:
		turn = -soft_min(-turn, .32, .035)
	var bones := Girdle.solve(turn, 0., width_ratio, profile.shoulder_drop)
	var frame: Basis = body.chest.scaled_local(Vector3(side, 1., 1.))
	var rest: Vector3 = body.collar + frame.x * span * .5
	# Map the two rigid pieces into pose space. Meshes use metres.
	for key in ["clavicle", "scapula"]:
		var bone: Transform3D = bones[key]
		limb[key] = Transform3D(
			(frame * bone.basis).scaled_local(Vector3(width_ratio, 1., 1.) * u),
			rest + frame * bone.origin * (.001 * u)
		)
	limb.shoulder = limb.scapula.origin


func spine(pelvis: Vector3, yaw: float, twist: float, lean: float, roll: float) -> Dictionary:
	var back := [pelvis]
	var pos := pelvis
	for i in 5:
		var u := (i + 1.) / 5.
		var arc: float = [.06, -.025, -.065, .032, .07][i]
		var b := (
			Basis(UP, lerpf(yaw, twist, u)) * Basis(FORWARD, roll * u) * Basis(RIGHT, lean + arc)
		)
		pos += b.y * trunk * .2
		back.append(pos)
	var neck := pos + Vector3(0., cos(lean + head_lean), sin(lean + head_lean)) * height * .046
	var skull := neck + Vector3(0., .061, .016) * height * profile.head_scale
	# The chest drives the shoulder girdle independently of either socket.
	var axis := (Basis(UP, twist) * Basis(FORWARD, roll)).x
	var up: Vector3 = (pos - back[2]).normalized()
	var front := axis.cross(up).normalized()
	return {
		"chest": Basis(up.cross(front), up, front),
		"span": span,
		"neck_scale": profile.neck,
		"head_scale": profile.head_scale,
		"rib_depth": profile.ribs.y,
		"pelvis": pelvis,
		"back": back,
		"collar": pos,
		"neck": neck,
		"skull": skull,
		"axis": axis
	}


func lift_time(cycle: float) -> float:
	var t := fposmod(cycle, 1.)
	return t + .017 * movement.values.assurance * sin(2. * TAU * t)


func lift_legs(cycle: float) -> Dictionary:
	var t := lift_time(cycle)
	var rise := smoothstep(.06, .44, t) - smoothstep(.56, .94, t)
	var size := height / 1.74
	var pelvis := Vector3(
		0,
		legs * .98 + foot * ANKLE_HEIGHT - .34 * size * (1. - rise),
		-.188 * size * (1. - rise) - .03
	)
	var sides := []
	for i in 2:
		var side := 2. * i - 1.
		var heel := Vector3(.149 * size * side, 0, -foot * ANKLE_OFFSET)
		var ankle := heel + foot * Vector3(0, ANKLE_HEIGHT, ANKLE_OFFSET)
		var hip := pelvis + RIGHT * side * width * .5
		var knee := hinge(hip, ankle, FORWARD + .27 * side * RIGHT, thigh, shin)
		sides.append({
			"hip": hip,
			"knee": knee,
			"ankle": ankle,
			"heel": heel,
			"ball": heel + FORWARD * foot * BALL_OFFSET,
			"toe": heel + FORWARD * foot
		})
	return {"pelvis": pelvis, "sides": sides, "rise": rise}


## Squat and lift a case from a low stand. The grip remains closed throughout.
func lift(cycle: float) -> Dictionary:
	var lower_body := lift_legs(cycle)
	var rise: float = lower_body.rise
	var t := lift_time(cycle)
	var extension := smoothstep(.10, .46, t) - smoothstep(.54, .90, t)
	var size := height / 1.74
	var lean := lerpf(.83, .047, extension)
	var body := spine(lower_body.pelvis, 0., 0., lean, 0.)
	var case_pos := Vector3(0., .43 + .535 * rise, .445 - .141 * extension) * size
	body.box = case_pos
	body.neck = body.collar + Vector3(0, cos(.5 * lean), sin(.5 * lean)) * height * .046
	body.skull = body.neck + Vector3(0, .060, .025 + .035 * (head_lean - .18)) * height * profile.head_scale
	# Both grips share a height and depth in the leaning chest frame.
	var reach: Vector3 = (
		body.chest.transposed() * (case_pos + UP * Grip.CENTER.y * .001 * size - body.collar)
	)
	var turn := smoothstep(0., PI * .5, atan2(reach.z, -reach.y))
	body.sides = lower_body.sides
	for i in 2:
		var side := 2. * i - 1.
		var limb: Dictionary = body.sides[i]
		var grip := case_pos + Grip.center(side, size)
		limb.hand = grip
		place_shoulder(body, limb, side, turn)
		# The bar fixes the palm. Solve the arm to the wrist so the elbow
		# can swing out without rolling the fingers off the handle.
		limb.wrist = grip + profile.wrist_offset() * Vector3(side, 1., 1.) * (.001 * size)
		var pole := Vector3(side * lerpf(1.32, .91, extension), 0., -.8)
		limb.elbow = hinge(limb.shoulder, limb.wrist, pole, arm * .535, arm * .465)
	return body
