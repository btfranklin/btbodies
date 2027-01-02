extends "skin.gd"
## Whole-body study. The solver works in metres, the surface in millimetres.
const Motion := preload("../motion.gd")
const HeadAttachment := preload("../head_attachment.gd")
const Leg := preload("leg.gd")
const Foot := preload("foot.gd")
const Shoulder := preload("shoulder.gd")
const Sleeve := preload("shoulder_surface.gd")
const Elbow := preload("elbow.gd")
const Hand := preload("hand.gd")
const Grip := Hand.Grip
const Digits := preload("digits.gd")
const SHIRT := Color("287c83")
const TRIM := Color("ffb663")
const SHORTS := Color("293d59")
const HEM := Color("192941")
const N := 32
const PALM_START := 31
const PALM_STEP := 3
const CHEST := 48
const TOP := 5
const BOTTOM := TOP + 8
var skin_color: Color
var rig: Motion
var shape: Motion.Profile
var unit: float
var leg: Leg
var foot: Foot
var hand: Hand
var shoulder: Shoulder
var fingers := {}
var digit_roots: Array[PackedInt32Array] = []
var digit_tips := PackedInt32Array()
var soles: Array[Vector2i] = [Vector2i.ZERO, Vector2i.ZERO]
var palms: Array[Vector2i] = [Vector2i.ZERO, Vector2i.ZERO]
var armholes: Array[PackedInt32Array] = []
var hips: Array[PackedInt32Array] = []


func _init(model: Motion, pigment: Color):
	skin_color = pigment
	rig = model
	shape = rig.profile
	foot = Foot.new(2, N, 20, 16, shape)
	hand = Hand.new(shape)
	unit = rig.height / 1.74
	leg = Leg.new(rig, 2, N)
	shoulder = Shoulder.new(rig)


func pose(body: Dictionary, correct: bool):
	begin()
	digit_roots.clear()
	digit_tips.clear()
	torso(body)
	for index in 2:
		var sign_x := float(2 * index - 1)
		var mirror := Vector3(sign_x, 1., 1.)
		var limb: Dictionary = body.sides[index]
		lower_limb(body, limb, mirror, hips[index], correct)
		upper_limb(body, limb, mirror, armholes[index], correct)


static func hollow_at_arm(row: int, x: float) -> float:
	return Leg.bell(row - BOTTOM, 4.) * absf(x) ** 4


# The jersey spans the center and curves around each side of the ribs.
# The upper slope extends farther than the return below the fullest row.
func shirt_front(p: Vector3, x: float, z: float, row: int) -> Vector3:
	var volume := shape.chest
	var side := absf(x)
	var fullness := smoothstep(0., 40., volume)
	var apex := 14.55 + .95 * shape.age + .52 * fullness
	var d := row - apex + .65 * (side - .5)
	var vertical := Leg.bell(d, 4.65 if d < 0. else 3.52)
	var angle := asin(clampf(side, 0., 1.))
	var across := Leg.bell(angle - .60, .48)
	var bridge := .36 * Leg.bell(angle, .285)
	var panel := vertical * (across + bridge)
	p.z += volume * panel * 1.29 * smoothstep(.22, .76, z)
	p.x += signf(x) * volume * vertical * .35 * Leg.bell(angle - .83, .47) * smoothstep(.12, .72, z)
	return p


func torso(body: Dictionary):
	var up: Vector3 = (body.back[1] - body.pelvis).normalized()
	var across: Vector3 = (body.sides[1].hip - body.sides[0].hip).normalized()
	var front := across.cross(Vector3.UP + up).normalized()
	var waist := Basis(across, front.cross(across), front)
	var chest: Basis = body.chest
	var opening := HeadAttachment.collar(body)
	var back_slope := 26. * smoothstep(.15, .73, chest.y.z)
	var loops: Array[PackedInt32Array] = []
	var breadth := rig.span * 500. / unit
	# Carry the side of the rib cage with its collarbone and blade. Their
	# rest frames mirror about the sternum. Strip the rig scale after
	# resolving the rest transform so this is a rigid displacement in mm.
	var girdle := []
	for index in 2:
		var side := float(index * 2 - 1)
		var axes := chest.scaled_local(Vector3(side, 1., 1.))
		var from_rest := Transform3D(axes, 1000. * (body.collar + axes.x * rig.span * .5)).inverse()
		var bones := {}
		for key in ["clavicle", "scapula"]:
			var placed: Transform3D = body.sides[index][key]
			var rigid := Transform3D(placed.basis.orthonormalized(), placed.origin * 1000.)
			bones[key] = rigid * from_rest
		girdle.append(bones)
	for i in 30:
		var frame := chest
		var center: Vector3 = body.collar * 1000.
		var width := 0.
		var depth := 0.
		var fabric := SHIRT
		if i < TOP:
			frame = opening.basis
			center = opening.origin * 1000. - frame.y * unit * (i * 3.)
			width = [51., 53., 57., 63., 68.][i] * lerpf(shape.neck, 1., i * .15)
			depth = width * .93
			fabric = HEM
		elif i <= BOTTOM:
			if i == TOP:
				# A thick neck and forward carriage can lower the back edge
				# of the collar. Keep the shirt at least 1 mm below that rim.
				var nape := points[loops.back()[3 * CHEST / 4]]
				var clearance := (nape - center).dot(chest.y) / unit
				back_slope = maxf(back_slope, 51. - clearance)
			var f := float(i - TOP) / 8.
			center += chest.y * unit * (47. - 168. * f)
			width = lerpf(breadth * .67, breadth * .87, smoothstep(-.22, .62, f))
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
				# Two shoulder blades share a shallow groove along the spine.
				# The back draws in above the belt and rolls out over the pelvis.
				var lumbar := Leg.bell(i - 22., 4.5)
				var groove := 4. * Leg.bell(x, .17) * Leg.bell(i - 14., 8.)
				p.z += maxf(0., -z) * (groove + 9. * lumbar - 7. * smoothstep(24., 30., i))
				p.y += 4. * x * x * Leg.bell(i - TOP, 4.)
				p.y -= 9. * z * Leg.bell(i - TOP, 2.)
				p.y -= (back_slope + 6.) * maxf(0., -z) * Leg.bell(i - TOP, 3.)
			if i >= TOP and i <= 21:
				# Raise the floor of the axilla, then hollow the ribs under
				# the arm so the medial surface can pass clear of the chest.
				var hollow := hollow_at_arm(i, x)
				p.y += 15. * hollow
				p.x -= signf(x) * 15. * hollow
			if i < TOP:
				# The fitted neck meets the top ring. Drop the front of the
				# fabric towards the sternal notch and round the rear band.
				p.y -= (float(i) / TOP) * (8. * maxf(z, 0.))
			elif i <= 22:
				var lateral := absf(x)
				var anterior := maxf(0., z)
				var posterior := maxf(0., -z)
				p.z += 6. * anterior * Leg.bell(i - 7.4 + lateral, 1.2) * sin(PI * lateral)
				p.z += 13. * posterior * Leg.bell(i - 12., 6.)
				p.z -= 4. * posterior * Leg.bell(i - 11. - lateral, 3.5) * sin(PI * lateral)
				p.z += 5. * anterior * Leg.bell(i - 13., 2.2) * sin(PI * lateral)
				p.z += 3. * posterior * Leg.bell(x, .13) * Leg.bell(i - 15., 5.)
			# Round the four corners of each armhole on the rib cage. Fade
			# the same deformation into neighbouring torso rings.
			var across_hole := (posmod(j + 12, 24) - 12) / 4.
			var down_hole := (i - TOP - 4.) / 4.
			var square := maxf(absf(across_hole), absf(down_hole))
			if i >= TOP and square >= 1. and square < 1.8:
				var roundness := (1. - square / Vector2(across_hole, down_hole).length())
				roundness *= .88 * (1. - smoothstep(1., 1.8, square))
				p.y += 64. * down_hole * roundness
				var new_angle := a - across_hole * PI / 6. * roundness
				p.x += width * (cos(new_angle) - x)
				p.z += depth * (sin(new_angle) - z)
			if i >= TOP:
				# The fitted shirt follows the ribs, soft abdomen and iliac crest.
				# Keep the rib flare clear of the inside of the upper arm.
				var rib := Leg.bell(i - 13., 4.9)
				var middle := Leg.bell(i - 20.5, 5.4)
				var seat := smoothstep(20., 31., i)
				var room := 1. - .8 * hollow_at_arm(i, x)
				p.x *= 1. + (shape.ribs.x - 1.) * rib * room + (shape.waist - 1.) * middle
				# The waist ends above the hip joint. Let the outside continue
				# widening across the join, reaching its crest on the upper leg.
				p.x *= 1. + (.71 * shape.hips + .011) * seat
				p.z *= 1. + (shape.ribs.y - 1.) * rib + .74 * (shape.waist - 1.) * middle + shape.hips * seat
				p.z += maxf(0., z) * shape.abdomen * Leg.bell(i - 22.3, 6.4)
				if i >= 9 and i < 25:
					var fullness := smoothstep(0., 32., shape.chest)
					var rise := Leg.bell(i - 14.5, 4.1)
					# Widen the ribs above the waist. Reserve room on
					# the sides for a thick arm on a narrow frame.
					var curve: float = (5. + 8. * fullness - 3. * shape.values.waist) * rise
					curve -= 7. * fullness * Leg.bell(i - 21., 2.8)
					var lateral := smoothstep(.68, 1., absf(x))
					curve -= 19. * rig.arm_clearance * lateral * rise
					p.x += x * curve * smoothstep(-.93, .27, z) * smoothstep(9., 15.5, i)
				if z > 0. and i <= 22:
					p = shirt_front(p, x, z, i)
				p.z -= maxf(0., -z) * seat * (7. * shape.values.hip_fullness + 4. * shape.muscle)
			var point := center + frame * p * unit
			if i >= TOP and i < 21:
				var bones: Dictionary = girdle[int(x > 0.)]
				var back: Vector3 = bones.scapula * point
				var leading: Vector3 = bones.clavicle * point
				var follow := smoothstep(.22, .95, absf(x)) * (1. - smoothstep(8., 20., i))
				point = point.lerp(back.lerp(leading, smoothstep(-.5, .5, z)), .7 * follow)
			ids.append(vertex(point, fabric, i, j / 3.))
		if i == TOP:
			# Spread the shoulder load into the outer collar on a deep lean.
			# The fitted neck itself stays fixed to the attachment frame.
			for j in CHEST:
				var edge := points[ids[j]] - points[loops[TOP - 1][j]]
				var pull := edge * .25 * smoothstep(61., 92., edge.length() / unit)
				points[loops[TOP - 1][j]] += pull
				points[loops[TOP - 2][j]] += .32 * pull
		if i > 0:
			join(loops.back(), ids, false, i > TOP and i <= BOTTOM)
		loops.append(ids)
	# Round the collarbone into the chest without moving the neck rim
	# or borrowing vertices across the openings for the arms.
	var source := points.duplicate()
	for i in range(TOP - 1, loops.size() - 1):
		for j in CHEST:
			var a := loops[i - 1][j]
			var b := loops[i][j]
			var c := loops[i + 1][j]
			if a >= 0 and b >= 0 and c >= 0:
				points[b] = source[b].lerp((source[a] + source[c]) * .5, .48)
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
		# Follow the opening around each corner. At a deep reach the
		# shoulder blade can pull an isolated corner inside the armhole.
		for j in range(4, N, 8):
			var middle := (points[hole[j - 1]] + points[hole[j + 1]]) * .5
			points[hole[j]] = points[hole[j]].lerp(middle, .74)
		armholes.append(hole)
	var belt: PackedInt32Array = loops.back()
	var seam := PackedInt32Array([belt[12]])
	for j in range(1, 8):
		var a := PI * j / 8.
		var local := Vector3(0., 46. - 114. * sin(a), 110. * (1. + shape.hips) * cos(a))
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
	var turn := Vector3(-mirror.x, 1., 1.) * (unit * shape.foot_length)
	var leg_start := points.size()
	# Leg angles begin at the back. Foot angles begin on the medial side.
	for i in range(leg.hip_ring, leg.rings):
		var row := PackedVector3Array()
		var d := -leg.rest[i * N].y / unit
		for j in N:
			var p: Vector3 = limb.hip * 1000. + mirror * thigh[i * N + (j + 8) % N]
			if i < leg.hip_ring + 16:
				var edge := points[hips[0 if flip else 1][j]]
				var medial := smoothstep(.2, 1., -cos(TAU * j / N))
				var t := (i - leg.hip_ring + 1) / 17.
				var f := smoothstep(0., 1., t) * (1. - medial)
				var target: Vector3 = (
					limb.hip * 1000. + mirror * thigh[(leg.hip_ring + 16) * N + (j + 8) % N]
				)
				# Follow the waist into the rounded seat. The inner seam
				# stays straight so the legs can move independently.
				var flow := edge.lerp(target, t)
				var back := maxf(0., -sin(TAU * j / N))
				var outside := maxf(0., cos(TAU * j / N))
				flow += bones.waist * Vector3(7. * outside, 0., -20. * back) * mirror * unit * sin(PI * t)
				p = flow.lerp(p, f)
				p.x = (
					body.pelvis.x * 1000.
					+ mirror.x * maxf(3. * unit, mirror.x * (p.x - body.pelvis.x * 1000.))
				)
			# The leg and ankle studies each include a calf belly. Keep the
			# upper belly and continue its tangent down to the Achilles.
			var start := leg.knee_ring + 12
			if i > start:
				var id := start * N + (j + 8) % N
				var top: Vector3 = limb.hip * 1000. + mirror * thigh[id]
				var entry := (mirror * (thigh[id] - thigh[id - N])).normalized()
				var end := 8 * N + posmod(-j, N)
				var bottom := anchor + turn * lower[end]
				var exit := (turn * (lower[end + N] - lower[end - N])).normalized()
				var handle := top.distance_to(bottom) / 3.
				var t := float(i - start) / (leg.rings - start)
				p = top.bezier_interpolate(top + entry * handle, bottom - exit * handle, bottom, t)
			row.append(p)
		var color := SHORTS if d < 182. else skin_color
		if d >= 151. and d < 182.:
			color = TRIM
		var ids := ring(row, color, i)
		join(last, ids, flip)
		last = ids
	fair_limb(leg_start)
	var foot_start := points.size()
	for i in range(8, foot.sole.rings - 6):
		var row := PackedVector3Array()
		for j in N:
			row.append(anchor + turn * lower[i * N + posmod(-j, N)])
		var ids := ring(row, skin_color, i)
		join(last, ids, flip)
		last = ids
	var roots: Array[PackedVector3Array] = []
	var toes := []
	var spread: float = limb.get("toe_spread", 0.)
	for digit in 5:
		var rows: Array[PackedVector3Array] = []
		var start := foot.sole.rings * N + digit * foot.toe.rings * foot.toe.sides
		for i in range(10, foot.toe.rings):
			var row := PackedVector3Array()
			var shift := (2. - digit) * spread * smoothstep(5., 19., i) * 2.5
			for j in foot.toe.sides:
				var p := lower[start + i * foot.toe.sides + posmod(4 - j, foot.toe.sides)]
				p.x += shift
				row.append(anchor + turn * p)
			rows.append(row)
		roots.append(rows[0])
		toes.append(rows)
	var holes := Digits.sockets(self, Digits.rotate(last, N / 4), roots, skin_color, flip)
	for d in 5:
		finish_digit(holes[d], toes[d], flip, true)
	soles[int(not flip)] = Vector2i(foot_start, points.size())


func finish_digit(root: PackedInt32Array, rows: Array[PackedVector3Array], flip: bool, toe := false):
	digit_roots.append(root)
	var last := root
	for i in rows.size() - 1:
		var ids := ring(rows[i], skin_color, i + 1)
		if building:
			# A low-contrast nail bed sits on the dorsal surface.
			var progress := float(i) / (rows.size() - 1)
			var plate := smoothstep(.58 if toe else .73, .84, progress)
			for j in range(6, 11):
				var mix: float = plate * (.20 if abs(j - 8) < 2 else .08)
				colors[ids[j]] = skin_color.lerp(Color("ffd1bc"), mix)
		join(last, ids, flip)
		last = ids
	var tip := Digits.tip(rows.back())
	if toe:
		# The final sampled interval covers much of the curved toe pad.
		# Resolve its quarter ellipse instead of ending in a flat fan.
		var rim := rows[-2]
		var center := Digits.tip(rim)
		for angle in [PI / 6., PI / 3.]:
			var row := PackedVector3Array()
			for p in rim:
				var q := center.lerp(tip, sin(angle)) + (p - center) * cos(angle)
				# Flatten the new part of the pad against the same support plane.
				q.y = maxf(0., q.y)
				row.append(q)
			var ids := ring(row, skin_color, rows.size())
			join(last, ids, flip)
			last = ids
	digit_tips.append(points.size())
	cap(last, tip, skin_color, flip)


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
	# The flexion plane records humeral roll as well as the elbow bend.
	# Ease its influence near extension, where that plane becomes ambiguous.
	var bend_plane := lower.slide(upper)
	var roll := arm.z.signed_angle_to(bend_plane.normalized(), upper)
	roll *= smoothstep(.04, .24, bend_plane.length())
	arm = Basis(upper, clampf(roll, -1.31, 1.31)) * arm
	var armhole := last
	var boundary := PackedVector3Array()
	for id in armhole:
		boundary.append(points[id] * mirror / unit)
	var sleeve := Sleeve.new(boundary, origin * mirror / unit, chest, arm, shape.upper_arm, shape.muscle)
	var arm_start := points.size()
	# Transport the shoulder contours from the rib cage to the moving arm.
	for i in range(1, sleeve.ROWS + 1):
		var f := float(i) / sleeve.ROWS
		var row := PackedVector3Array()
		var contour := (48 + i * 4) * Shoulder.SIDES
		if correct:
			for point in sleeve.section(f):
				row.append(point * mirror * unit)
		else:
			for j in N:
				var a := TAU * j / N
				var p := shoulder.rest[contour + roundi(j * float(Shoulder.SIDES) / N)]
				var w := smoothstep(.06, .92, f + .08 * cos(a))
				var q := origin + mirror * (chest * p).lerp(arm * p, w) * unit
				row.append(points[armhole[j]].lerp(q, smoothstep(-.1, .49, f)))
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
		var remaining := 1. - smoothstep(start, -35., x) if correct else 0.
		var roll_offset := -sleeve.remaining_roll * remaining
		var k := s * (2. * smoothstep(-Elbow.HALF_BLEND, Elbow.HALF_BLEND, x) - 1.)
		var row := PackedVector3Array()
		for j in N:
			var a := TAU * j / N
			var normal := turn.x * cos(a + roll_offset) + turn.z * sin(a + roll_offset)
			var v := atan2(normal.dot(axis), normal.dot(inside))
			var p := Elbow.surface(x, v)
			var girth := lerpf(shape.upper_arm, shape.forearm, smoothstep(-52., 65., x))
			var tendon := .52 * Leg.bell(x, 60.)
			girth = lerpf(girth, 1., .65 * tendon)
			p.y *= girth + .036 * shape.muscle * Leg.bell(x + 100., 56.) * maxf(cos(v), 0.)
			p.z *= girth
			# Start with the actual ellipse of the sleeve. The elbow crease
			# can face a different direction, especially during a lift.
			if x < -48.:
				var weight := 1. - smoothstep(start, -48., x)
				var width := Sleeve.CUFF_WIDTH * cos(a)
				var depth := Sleeve.CUFF_DEPTH * sin(a)
				var cuff := (turn.x * width + turn.z * depth).rotated(down, roll_offset)
				cuff *= shape.upper_arm * lerpf(1., .76, smoothstep(start, 0., x))
				p.y = lerpf(p.y, cuff.dot(inside), weight)
				p.z = lerpf(p.z, cuff.dot(axis), weight)
			var q := Vector3(c * x - k * p.y, k * x + c * p.y, p.z)
			if correct:
				q = Elbow.target(p, c, s, q)
			row.append(elbow + mirror * (down * q.x + inside * q.y + axis * q.z) * unit)
		var ids := ring(row, skin_color, i)
		join(last, ids, flip)
		last = ids
	fair_limb(arm_start)
	# A relaxed hand follows the forearm. The lift instead fixes the hand
	# to the handle, letting the wrist accommodate the moving forearm.
	var basis := Basis.IDENTITY if grip else Basis(Quaternion(Hand.PALM.normalized(), -lower))
	var anchor := wrist - mirror * (basis * shape.wrist_offset()) * unit
	var palm := hand.palm_points(basis.inverse() * (-lower), correct, Vector3.ZERO, grip, PALM_START, PALM_STEP, N)
	var forearm := Basis(Quaternion(down, lower)) * turn
	var end := (
		basis * Hand.frame(basis.inverse() * (-lower), Vector3.RIGHT)
		if grip
		else basis * Hand.frame(Hand.PALM, Vector3.RIGHT)
	)
	var offset := forearm.x.signed_angle_to(end.x, lower) * N / TAU
	var hand_start := points.size()
	var layers: Array[PackedInt32Array] = []
	# Leave a four-by-four opening beside the index finger. Wind the
	# thumb socket around this hole, independently of forearm rotation.
	for i in 20:
		var ids := PackedInt32Array()
		for j in N:
			if i > 14 and i < 18 and j > 9 and j < 13:
				ids.append(-1)
				continue
			var u := j + N / 2 - offset * (1. - smoothstep(0., 11., i))
			var k := posmod(floori(u), N)
			var p := palm[i * N + k].lerp(palm[i * N + (k + 1) % N], u - floorf(u))
			ids.append(vertex(anchor + mirror * (basis * p) * unit, skin_color, i, j * .5))
		join(last, ids, flip)
		layers.append(ids)
		last = ids
	var thumb := PackedInt32Array()
	for j in 16:
		var i := 14 + clampi(j - 4, 0, 4) - clampi(j - 12, 0, 4)
		var k := 9 + clampi(j, 0, 4) - clampi(j - 8, 0, 4)
		thumb.append(layers[i][k])
	var close: float = limb.get("curl", 1. if grip else .36)
	var spread: float = limb.get("spread", 0.)
	var key := int(grip) * 2 + int(correct)
	var custom := limb.has("curl") or limb.has("closure") or spread != 0.
	var digits: PackedVector3Array
	if custom or not fingers.has(key):
		hand.pose(Hand.PALM.normalized(), close, correct, Vector3.ZERO, grip,
			limb.get("closure", PackedFloat32Array()), spread)
		digits = hand.points.slice(hand.palm.rings * hand.palm.sides)
		if not custom:
			fingers[key] = digits
	else:
		digits = fingers[key]
	var roots: Array[PackedVector3Array] = []
	var chains := []
	for digit in 5:
		var rows: Array[PackedVector3Array] = []
		for i in range(16 if digit == 4 else 6, Hand.DIGIT_RINGS, 2):
			var row := PackedVector3Array()
			for j in range(0, hand.finger.sides, 2):
				var p := digits[(digit * Hand.DIGIT_RINGS + i) * hand.finger.sides + j]
				row.append(anchor + mirror * (basis * p) * unit)
			rows.append(row)
		if digit < 4:
			roots.append(rows[0])
		chains.append(rows)
	var holes := Digits.sockets(self, last, roots, skin_color, flip)
	holes.append(Digits.rotate(thumb, 11))
	if not grip:
		# Carry the thenar mound into the thumb. Distribute the long,
		# oblique step out of the socket over the first joint.
		for j in 16:
			var rim := points[holes[4][j]]
			var knuckle: Vector3 = chains[4][6][j]
			for i in 6:
				var t := (i + 1.) / 7.
				var p: Vector3 = chains[4][i][j]
				chains[4][i][j] = rim.lerp(knuckle, t).lerp(p, smoothstep(.05, 1., t))
	for d in 5:
		finish_digit(holes[d], chains[d], flip)
	palms[int(not flip)] = Vector2i(hand_start, points.size())


# A symmetric five-ring average follows the length of the limb. Keep
# the end rings fixed at the joints. Never mix opposite sides of a limb.
func fair_limb(start: int) -> void:
	var samples := points.slice(start)
	for i in range(N, samples.size() - N):
		var near := samples[i - N] + samples[i + N]
		if i < 2 * N or i >= samples.size() - 2 * N:
			points[start + i] = .5 * samples[i] + .25 * near
		else:
			var far := samples[i - 2 * N] + samples[i + 2 * N]
			points[start + i] = .32 * samples[i] + .24 * near + .10 * far
