extends "skin.gd"
## Whole-body study. The solver works in metres, the surface in millimetres.
const Leg := preload("../leg/leg.gd")
const Foot := preload("../foot/foot.gd")
const Shoulder := preload("../shoulder/shoulder.gd")
const Elbow := preload("../elbow/elbow.gd")
const Hand := preload("../hand/hand.gd")
const Grip := Hand.Grip
const SHIRT := Color("287c83")
const TRIM := Color("ffb663")
const SHORTS := Color("293d59")
const HEM := Color("192941")
const N := 32
const CHEST := 48
const TOP := 5
const BOTTOM := TOP + 8
var skin_color: Color
var rig: BTBodies.Motion
var unit: float
var leg: Leg
var foot := Foot.new(2, N, 14, 12)
var hand := Hand.new()
var shoulder: Shoulder
var fingers := {}
var armholes: Array[PackedInt32Array] = []
var hips: Array[PackedInt32Array] = []


func _init(model: BTBodies.Motion, pigment: Color):
	skin_color = pigment
	rig = model
	unit = rig.height / 1.74
	leg = Leg.new(rig, 4, N)
	shoulder = Shoulder.new(rig)


func pose(body: Dictionary, correct: bool):
	begin()
	torso(body)
	for index in 2:
		var sign_x := float(2 * index - 1)
		var mirror := Vector3(sign_x, 1., 1.)
		var limb: Dictionary = body.sides[index]
		lower_limb(body, limb, mirror, hips[index], correct)
		upper_limb(body, limb, mirror, armholes[index], correct)


# The shirt opening and portrait share this frame in pose space.
static func collar(body: Dictionary) -> Transform3D:
	var chest: Basis = body.chest
	# Keep the rear rim above the rising back of the shirt in a deep squat.
	var lean := smoothstep(.15, .73, chest.y.z)
	var neck: Vector3 = body.neck - body.collar
	var rise := neck.lerp(chest.y * neck.length(), .4 * lean)
	var frame := chest.slerp(Basis.IDENTITY, lerpf(.57, .30, lean))
	return Transform3D(frame, body.collar + rise * lerpf(.90, .97, lean))


func torso(body: Dictionary):
	var up: Vector3 = (body.back[1] - body.pelvis).normalized()
	var across: Vector3 = (body.sides[1].hip - body.sides[0].hip).normalized()
	var front := across.cross(Vector3.UP + up).normalized()
	var waist := Basis(across, front.cross(across), front)
	var chest: Basis = body.chest
	var opening := collar(body)
	var back_slope := 26. * smoothstep(.15, .73, chest.y.z)
	var loops: Array[PackedInt32Array] = []
	var breadth := rig.span * 500. / unit
	for i in 30:
		var frame := chest
		var center: Vector3 = body.collar * 1000.
		var width := 0.
		var depth := 0.
		var fabric := SHIRT
		if i < TOP:
			frame = opening.basis
			center = opening.origin * 1000. - frame.y * unit * (i * 3.)
			width = [51., 56., 60., 64., 69.][i]
			depth = width * .93
			fabric = HEM
		elif i <= BOTTOM:
			var f := float(i - TOP) / 8.
			center += chest.y * unit * (47. - 168. * f)
			width = lerpf(breadth * .59, breadth * .87, smoothstep(-.22, .62, f))
			depth = lerpf(65., 115., smoothstep(-.1, .76, f))
		else:
			var f := float(i - BOTTOM) / 16.
			frame = chest.slerp(waist, f)
			var base: Vector3 = body.pelvis * 1000.
			var start: Vector3 = center - chest.y * 121. * unit
			center = start.lerp(base + waist.y * 46. * unit, f)
			width = lerpf(breadth * .87, rig.width * 500. / unit + 79., f) - 23. * sin(PI * f)
			depth = lerpf(115., 110., f) - 15. * sin(PI * f)
			if i >= 25:
				fabric = HEM if i < 27 else SHORTS
		var ids := PackedInt32Array()
		for j in CHEST:
			if i > TOP and i < BOTTOM and (j % 24 < 4 or j % 24 > 20):
				ids.append(-1)
				continue
			var a := TAU * j / CHEST
			var x := cos(a)
			var z := sin(a)
			var p := Vector3(width * x, 0., depth * z)
			if i >= TOP:
				p.z += 10. * maxf(z, 0.) * sin(absf(x) * PI) * Leg.bell(i - 12., 3.)
				p.z -= 7. * Leg.bell(x, .15) * maxf(0., -z)
				p.y -= 9. * z * Leg.bell(i - TOP, 2.)
				p.y -= back_slope * maxf(0., -z) * Leg.bell(i - TOP, 3.)
			ids.append(vertex(center + frame * p * unit, fabric, i, j / 3.))
		if i > 0:
			join(loops.back(), ids, false, i > TOP and i <= BOTTOM)
		loops.append(ids)
	# Each armhole has eight edges along each of its four sides.
	armholes.clear()
	for s in [-1, 1]:
		var hole := PackedInt32Array()
		for j in N:
			var h := clampi(j - 4, 0, 8) - clampi(j - 20, 0, 8)
			var offset := (
				j if j <= 4 else 4 if j <= 12 else 16 - j if j <= 20 else -4 if j <= 28 else j - N
			)
			hole.append(loops[TOP + h][posmod((24 if s < 0 else 0) + s * offset, CHEST)])
		armholes.append(hole)
	var belt: PackedInt32Array = loops.back()
	var seam := PackedInt32Array([belt[12]])
	for j in range(1, 8):
		var a := PI * j / 8.
		var local := Vector3(0., 46. - 114. * sin(a), 110. * cos(a))
		seam.append(vertex(body.pelvis * 1000. + waist * local * unit, SHORTS, 30., j))
	seam.append(belt[36])
	hips.clear()
	for s in [-1, 1]:
		var outline := PackedInt32Array()
		for j in N:
			if j >= 12 and j <= 20:
				outline.append(seam[j - 12])
			else:
				outline.append(
					belt[posmod((24 if s < 0 else 0) + s * (j if j < 16 else j - N), CHEST)]
				)
		hips.append(outline)


func lower_limb(
	body: Dictionary, limb: Dictionary, mirror: Vector3, last: PackedInt32Array, correct: bool
):
	var flip := mirror.x < 0.
	var proxy := {
		"hip": limb.hip * mirror, "knee": limb.knee * mirror, "ankle": limb.ankle * mirror
	}
	var bones := leg.frames(
		{
			"sides": [null, proxy],
			"pelvis": body.pelvis * mirror,
			"back": [null, body.back[1] * mirror]
		}
	)
	var thigh := leg.pose(bones, correct)
	var lower := foot.pose(limb, correct)
	var anchor := Vector3(limb.heel.x, 0., limb.heel.z) * 1000.
	var turn := Vector3(-mirror.x, 1., 1.) * unit
	# Leg angles begin at the back. Foot angles begin on the medial side.
	for i in range(leg.hip_ring, leg.rings):
		var row := PackedVector3Array()
		var d := -leg.rest[i * N].y / unit
		for j in N:
			var p: Vector3 = limb.hip * 1000. + mirror * thigh[i * N + (j + 8) % N]
			if d < 135.:
				var edge := points[hips[0 if flip else 1][j]]
				var medial := smoothstep(.2, 1., -cos(TAU * j / N))
				var f := smoothstep(-55., 100., d)
				var target: Vector3 = (
					limb.hip * 1000. + mirror * thigh[(leg.hip_ring + 7) * N + (j + 8) % N]
				)
				p = edge.lerp(p, f).lerp(edge.lerp(target, (i - leg.hip_ring + 1) / 8.), medial)
				p.x = (
					body.pelvis.x * 1000.
					+ mirror.x * maxf(3. * unit, mirror.x * (p.x - body.pelvis.x * 1000.))
				)
			# Blend the calf into the narrower ankle along their common shin.
			var k := leg.rings - i
			if k <= 6:
				var sample := 5. - .68 * k
				var start := floori(sample) * N + posmod(-j, N)
				var ankle := lower[start].lerp(lower[start + N], sample - floorf(sample))
				p = p.lerp(anchor + turn * ankle, smoothstep(7., 1., k))
			row.append(p)
		var color := SHORTS if d < 182. else skin_color
		if d >= 151. and d < 182.:
			color = TRIM
		var ids := ring(row, color, i)
		join(last, ids, flip)
		last = ids
	for i in range(5, foot.sole.rings):
		var row := PackedVector3Array()
		for j in N:
			row.append(anchor + turn * lower[i * N + posmod(-j, N)])
		var ids := ring(row, skin_color, i)
		join(last, ids, flip)
		last = ids
	var start := foot.sole.rings * N
	for digit in 5:
		for i in foot.toe.rings:
			var row := PackedVector3Array()
			for j in foot.toe.sides:
				row.append(anchor + turn * lower[start])
				start += 1
			var ids := ring(row, skin_color, i)
			if i > 0:
				join(last, ids, not flip)
			last = ids


func upper_limb(
	body: Dictionary, limb: Dictionary, mirror: Vector3, last: PackedInt32Array, correct: bool
):
	var flip := mirror.x < 0.
	var grip := body.has("box")
	var origin: Vector3 = limb.shoulder * 1000.
	var elbow: Vector3 = limb.elbow * 1000.
	var wrist: Vector3 = limb.wrist * 1000.
	var upper := ((elbow - origin) * mirror).normalized()
	var lower := ((wrist - elbow) * mirror).normalized()
	var chest: Basis = body.chest
	if flip:
		chest = Basis.FLIP_X * chest * Basis.FLIP_X
	var swing := Basis(Quaternion(-chest.y, upper))
	var arm := swing * chest
	# Transport the shoulder contours from the rib cage to the moving arm.
	for i in range(1, 13):
		var f := i / 12.
		var row := PackedVector3Array()
		var contour := (48 + i * 4) * Shoulder.SIDES
		for j in N:
			var a := TAU * j / N
			var p := shoulder.rest[contour + roundi(j * float(Shoulder.SIDES) / N)]
			var w := smoothstep(.06, .92, f + .08 * cos(a))
			var radial := (chest * p).lerp(arm * p, w)
			if correct:
				radial = chest.slerp(arm, w) * p
			var boundary := points[armholes[0 if flip else 1][j]]
			var q := origin + mirror * radial * unit
			row.append(boundary.lerp(q, smoothstep(-.1, .49, f)))
		var ids := ring(row, SHIRT if i < 11 else TRIM, i)
		join(last, ids, flip)
		last = ids
	# Project the elbow study into the actual hinge plane, retaining the
	# shoulder's angular correspondence even when the elbow swings outward.
	var down := (upper + lower).normalized()
	var inside := (lower - upper).normalized()
	var axis := down.cross(inside).normalized()
	var turn := Basis(Quaternion(upper, down)) * arm
	var half := upper.angle_to(lower) * .5
	var c := cos(half)
	var s := sin(half)
	var start := -origin.distance_to(elbow) / unit + 146.
	for i in 35:
		var x := lerpf(start, 0., i / 18.) if i <= 18 else (i - 18) * 8.
		var k := s * (2. * smoothstep(-Elbow.HALF_BLEND, Elbow.HALF_BLEND, x) - 1.)
		var row := PackedVector3Array()
		for j in N:
			var a := TAU * j / N
			var normal := turn.x * cos(a) + turn.z * sin(a)
			var v := atan2(normal.dot(axis), normal.dot(inside))
			var p := Elbow.surface(x, v)
			var q := Vector3(c * x - k * p.y, k * x + c * p.y, p.z)
			if correct:
				q = Elbow.target(p, c, s, q)
			row.append(elbow + mirror * (down * q.x + inside * q.y + axis * q.z) * unit)
		var ids := ring(row, skin_color, i)
		join(last, ids, flip)
		last = ids
	# A relaxed hand follows the forearm. The lift instead fixes the hand
	# to the handle, letting the wrist accommodate the moving forearm.
	var basis := Basis.IDENTITY if grip else Basis(Quaternion(Hand.PALM.normalized(), -lower))
	var anchor := wrist - mirror * (basis * Grip.WRIST) * unit
	var palm := hand.palm_points(basis.inverse() * (-lower), correct, Vector3.ZERO, grip, 31, 3, N)
	var forearm := Basis(Quaternion(down, lower)) * turn
	var end := (
		basis * Hand.frame(basis.inverse() * (-lower), Vector3.RIGHT)
		if grip
		else basis * Hand.frame(Hand.PALM, Vector3.RIGHT)
	)
	var offset := forearm.x.signed_angle_to(end.x, lower) * N / TAU
	for i in palm.size() / N:
		var row := PackedVector3Array()
		for j in N:
			var u := j + N / 2 - offset
			var k := posmod(floori(u), N)
			var point := palm[i * N + k].lerp(palm[i * N + (k + 1) % N], u - floorf(u))
			row.append(anchor + mirror * (basis * point) * unit)
		var ids := ring(row, skin_color, i)
		join(last, ids, flip)
		last = ids
	# Finger shapes are constant within each action.
	var key := int(grip) * 2 + int(correct)
	if not fingers.has(key):
		hand.pose(Hand.PALM.normalized(), 1. if grip else .52, correct, Vector3.ZERO, grip)
		fingers[key] = hand.points.slice(hand.palm.rings * hand.palm.sides)
	var digits: PackedVector3Array = fingers[key]
	for digit in 5:
		for i in range(0, Hand.DIGIT_RINGS, 3):
			var row := PackedVector3Array()
			for j in range(0, hand.finger.sides, 2):
				var point := digits[(digit * Hand.DIGIT_RINGS + i) * hand.finger.sides + j]
				row.append(anchor + mirror * (basis * point) * unit)
			var ids := ring(row, skin_color, i)
			if i > 0:
				join(last, ids, flip)
			last = ids
