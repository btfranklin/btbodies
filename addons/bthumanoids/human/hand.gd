extends RefCounted
## A wrist and five articulated digits in grip space, in millimetres.
const Grip := preload("res://addons/bthumanoids/grip.gd")
const Surface := preload("surface.gd")
const PALM := Vector3(.27, 1., -.48)
# Distance from the wrist crease to the metacarpal heads is longer
# than the projection of the knuckles against a cylindrical handle.
const KNUCKLES := [85., 90., 84., 74.]
const WRIST_RING := 60
const STEPS := 20
const CAP := 9
const DIGIT_RINGS := STEPS * 3 + CAP + 1
var palm_span := 1.
var forearm_scale := 1.
var length := 1.
var taper := 0.
var wrist_origin := Grip.WRIST
var palm := Surface.new(98, 64)
var finger := Surface.new(DIGIT_RINGS, 32)
var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var indices := PackedInt32Array()


static func approach_at(phase: float) -> Vector3:
	return Vector3(10, 49, 0) * (1. - smoothstep(.0, .51, phase) + smoothstep(.84, 1., phase))


static func closure_at(phase: float) -> float:
	return smoothstep(.06, .66, phase) * (1. - smoothstep(.79, 1., phase))


static func frame(up: Vector3, back: Vector3) -> Basis:
	var y := up.normalized()
	var z := back.cross(y).normalized()
	return Basis(y.cross(z), y, z)


func _init(shape: RefCounted = null):
	if shape:
		palm_span = shape.palm
		forearm_scale = shape.forearm
		length = shape.fingers
		taper = shape.values.finger_taper
		wrist_origin = shape.wrist_offset()
	indices = palm.indices.duplicate()
	for i in 5:
		var first := palm.rings * palm.sides + i * finger.rings * finger.sides
		for index in finger.indices:
			indices.append(first + index)


func mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


# In the standard pose, two rigid transforms act on the same bind point.
# For the correction, keep the interpolated center but recover the radius
# in a rotating section and let the inside crease compress.
static func section(a: Basis, b: Basis, d: float, span: float, correct: bool) -> Transform3D:
	var t := smoothstep(-span, span, d)
	var blend := Basis(a.x.lerp(b.x, t), a.y.lerp(b.y, t), a.z.lerp(b.z, t))
	var basis := a.slerp(b, t) if correct else blend
	return Transform3D(basis, -d * blend.y)


static func has_grip(pose: Dictionary, limb: Dictionary) -> bool:
	return pose.has("box") or limb.get("rail", false) or limb.get("rung", -1) >= 0


static func valid_controls(limb: Dictionary) -> bool:
	for key in ["curl", "spread", "grip_weight"]:
		if limb.has(key) and (typeof(limb[key]) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(limb[key])):
			return false
	if limb.has("closure"):
		if limb.closure is not PackedFloat32Array or limb.closure.size() != 5:
			return false
		for value in limb.closure:
			if not is_finite(value):
				return false
	if limb.has("hand_basis"):
		if limb.hand_basis is not Basis or not limb.hand_basis.is_finite():
			return false
		var basis: Basis = limb.hand_basis
		if basis.determinant() <= 0. or not basis.is_equal_approx(basis.orthonormalized()):
			return false
		if limb.elbow.is_equal_approx(limb.wrist):
			return false
	return true


# Resolve a free wrist in palm coordinates. Flexion and side bend share
# a range of motion. Preserve the requested twist and the wrist pivot.
static func fit_wrist(limb: Dictionary, side: int):
	var axis: Vector3 = limb.wrist.direction_to(limb.elbow)
	var basis: Basis = limb.hand_basis
	var up := PALM
	up.x *= side * 2 - 1
	var palm := basis * frame(up, Vector3.RIGHT)
	var local := palm.transposed() * axis
	var flex := atan2(local.x, local.y)
	var deviation := asin(clampf(local.z, -1., 1.))
	var reach := Vector2(flex / deg_to_rad(62.), deviation / deg_to_rad(22. if deviation > 0. else 34.)).length()
	if reach <= 1.:
		return
	var allowed := Vector3.UP.rotated(Vector3.RIGHT, deviation / reach).rotated(Vector3.BACK, -flex / reach)
	var adjust := Basis(Quaternion(palm * allowed, axis))
	limb.hand_basis = adjust * basis
	limb.hand = limb.wrist + adjust * (limb.hand - limb.wrist)


# The handle supplies joint lengths and the final contact tangents.
# In a loose hand the little finger leads, the DIP follows the PIP,
# and abduction comes from the knuckle, fading as the hand closes.
static func chain(index: int, curl: float, spread := 0., length := 1., taper := 0.) -> PackedVector3Array:
	var t := clampf(curl, 0., 1.)
	var fan := clampf(spread, 0., 1.) * (1. - smoothstep(.18, .88, t))
	if index == 4:
		# Opposition sweeps the thumb across the palm before the tip folds.
		var closed := Grip.thumb(1.)
		var thumb := PackedVector3Array([closed[0] - PALM.normalized() * 6.])
		var rest := [Vector3(-.33, -.34, .9), Vector3(-.44, -.63, .65), Vector3(-.35, -.84, .45)]
		for i in 3:
			var link := closed[i + 1] - closed[i]
			var start: Vector3 = rest[i].normalized().rotated(Vector3.RIGHT, -.26 * fan)
			var reach := smoothstep(.08 * i, 1., t)
			thumb.append(thumb[i] + start.slerp(link.normalized(), reach) * link.length())
		return thumb
	var closed := Grip.finger(index, 1., length, taper)
	# The outer knuckles sit closer to the wrist, especially the fifth.
	var palm := frame(PALM, Vector3.RIGHT)
	var root := Vector3(0., -KNUCKLES[index], Grip.DEPTH[index])
	var result := PackedVector3Array([Grip.WRIST + palm * root])
	var lead := (index - 1.5) * t * (1. - t)
	var bend := t + .22 * lead
	var angle := lerpf(.04, Vector3.DOWN.angle_to(closed[1] - closed[0]), t) + .22 * lead
	var splay := (1.5 - index) * (.03 * (1. - t) + .14 * fan)
	var align := Basis.IDENTITY.slerp(palm, .88 - .23 * smoothstep(.05, .95, t))
	for i in 3:
		var link := closed[i + 1] - closed[i]
		if i > 0:
			var target := (closed[i] - closed[i - 1]).angle_to(link)
			var f := bend if i == 1 else bend * (.64 + .36 * bend)
			angle += lerpf(.07 if i == 1 else .035, target, f)
		var direction := Vector3.DOWN.rotated(Vector3.BACK, -angle).rotated(Vector3.RIGHT, -splay)
		result.append(result[i] + align * direction * link.length())
	return result


func pose(arm: Vector3, close: float, correct: bool, approach := Vector3.ZERO, contact := true,
		closure := PackedFloat32Array(), spread := 0.):
	points.clear()
	normals.clear()
	uv.clear()
	colors.clear()
	var wrist := palm_points(arm, correct, approach, contact)
	points.append_array(wrist)
	normals.append_array(palm.normals(wrist))
	for i in 5:
		var curl := closure[(i + 1) % 5] if closure.size() == 5 else close
		var joints: PackedVector3Array
		if contact:
			joints = Grip.thumb(curl) if i == 4 else Grip.finger(i, curl, length, taper)
		else:
			joints = chain(i, curl, spread, length, taper)
		digit(i, joints, approach, correct, contact)


# Signed millimetres from the wrist. The palm has denser sections.
static func wrist_distance(row: int) -> float:
	return (row - WRIST_RING) * (3. if row < WRIST_RING else 2.)


func palm_points(
	arm: Vector3,
	correct: bool,
	approach: Vector3,
	contact: bool,
	first := 0,
	step := 1,
	sides := 64
) -> PackedVector3Array:
	var forearm := frame(arm, Vector3.RIGHT)
	var hand := frame(PALM, Vector3.RIGHT)
	if not contact:
		var turn := Vector2(hand.y.x, hand.y.y).angle_to(Vector2(arm.x, arm.y))
		forearm = Basis(Vector3.BACK, turn) * hand
	var compression := 1. - forearm.y.dot(hand.y)
	var wrist := PackedVector3Array()
	for i in range(first, palm.rings, step):
		var d := wrist_distance(i)
		var transform := section(forearm, hand, d, 45., correct)
		# Flatten the palm into a fan across the four knuckles.
		var fan := smoothstep(6., 67., d)
		var center := wrist_origin + transform.origin + approach
		if contact:
			center = center.lerp(Vector3(21., 76. - d, 0.) + approach, fan)
		else:
			# Follow the metacarpals through the heel instead of pushing
			# the back of the hand outward to clear an imaginary bar.
			center -= hand.y * (KNUCKLES[1] - 69.) * smoothstep(8., 56., d)
		var basis := transform.basis
		if contact and fan > 0.:
			basis = (
				hand.slerp(Basis.IDENTITY, fan)
				if d >= 45.
				else Basis(
					basis.x.lerp(Vector3.RIGHT, fan),
					basis.y.lerp(Vector3.UP, fan),
					basis.z.lerp(Vector3.BACK, fan)
				)
			)
		var taper := sqrt(maxf(.0001, 1. - pow(maxf(0., (d - 58.) / 16.), 2.)))
		# Carry the thickness of the wrist into the heel of the hand.
		var depth := 21. + 14. * smoothstep(7., 175., -d)
		depth = (depth - 5. * fan - 3.5 * smoothstep(4., 44., d)) * taper
		var width := (28. + 12. * smoothstep(12., 187., -d) + 15.5 * smoothstep(0., 44., d)) * taper
		if not contact:
			var heel := smoothstep(-14., 29., d) * taper
			width += 1.6 * heel - 5.5 * smoothstep(20., 62., d)
			depth += 1.55 * heel - 2. * smoothstep(42., 58., d)
		for j in sides:
			var angle := TAU * (float(j) / sides - .5)
			var x := cos(angle)
			var z := sin(angle)
			var tendon := pow(maxf(x, 0.), 2.) * Surface.bell(d - 39., 34.)
			var relief := tendon * (1.25 * cos(z * 12.8 - 2.2) + 1.1)
			if not contact:
				# Four shallow metacarpal heads break up the straight ridge
				# where the palm meets the sockets. Stagger the outer pair.
				var knuckle := Surface.bell(d - 52. - 6. * z * z, 11.)
				relief += knuckle * maxf(0., x) * (-1.35 - 1.25 * cos(z * 13.))
			relief += 4. * Surface.bell(d - 27., 20.) * maxf(0., -x) * maxf(0., z)
			relief += 1.9 * Surface.bell(d + 7., 14.) * pow(maxf(0., -z), 8.)
			if correct:
				relief += .55 * compression * Surface.bell(d, 26.)
			var radial := Vector3(x * (depth + relief * taper), 0., z * width)
			radial.x *= 1. + .42 * z * z * fan
			var flesh := lerpf(forearm_scale, 1., smoothstep(-100., -8., d))
			radial.x *= flesh
			radial.z *= flesh * lerpf(1., palm_span, smoothstep(-95., 0., d))
			var p := center + basis * radial
			if not contact:
				p += hand.y * (16. if z < 0. else 8.) * z * z * fan
			wrist.append(press(p) if contact and correct else p)
			if step > 1:
				continue
			var line := Surface.bell(d - 9. + z * 4., 1.9) * maxf(-x, 0.)
			colors.append(Color(1., 0., line))
			uv.append(Vector2(d, angle * 35.))
	return wrist


# The compressed pad follows the round bar. Smooth the transition to free skin.
static func press(p: Vector3) -> Vector3:
	var r := Vector2(p.x, p.y).length()
	var distance := r - Grip.RADIUS
	if distance < 1.5:
		var offset := maxf(0., 1.5 - absf(distance))
		# Leave room for the straight edges between adjacent samples.
		var clearance := .105 * (1. - smoothstep(0., 1.5, distance))
		var scale := (Grip.RADIUS + clearance + maxf(distance, 0.) + offset * offset / 6.) / r
		p.x *= scale
		p.y *= scale
	return p


static func link_frame(joints: PackedVector3Array, link: int, thumb: bool) -> Basis:
	var up := (joints[link] - joints[link + 1]).normalized()
	return frame(up, Vector3(-1., 0., .65) if thumb else up.cross(Vector3.BACK))


func digit(index: int, chain: PackedVector3Array, approach: Vector3, correct: bool, contact: bool):
	var thumb := index == 4
	var radius: float = 10. if thumb else Grip.PAD[index]
	var frames: Array[Basis] = []
	var lengths := [0.]
	for i in 3:
		frames.append(link_frame(chain, i, thumb))
		lengths.append(lengths.back() + chain[i].distance_to(chain[i + 1]))
	var skin := PackedVector3Array()
	for i in DIGIT_RINGS:
		var link := mini(i / STEPS, 2)
		var joint := clampi(roundi(float(i) / STEPS), 1, 2)
		var t := minf(1., float(i - STEPS * link) / STEPS)
		var along := lerpf(lengths[link], lengths[link + 1], t)
		var d: float = along - lengths[joint]
		var span := minf(1.8 * radius, .5 * (lengths[2] - lengths[1]))
		var a1 := frames[joint - 1]
		var a2 := frames[joint]
		var roll := section(a1, a2, d, span, correct)
		# Round the inside of the joint along a quadratic arc tangent to both bones.
		if correct and absf(d) < span:
			var f := .5 + .5 * d / span
			roll.origin = -d * a1.y + (a1.y - a2.y) * (span * f * f)
			roll.basis = a1.slerp(a2, f)
		var tip := maxf(0., float(i - 3 * STEPS) / CAP) * 1.565
		var center := chain[joint] + roll.origin + approach - frames[2].y * radius * .84 * sin(tip)
		var crease := Surface.bell(d, 1.4) + .45 * Surface.bell(d - 2.65, 1.)
		var pad := Surface.bell(d, 6.5)
		var size := radius * (1.08 - .17 * smoothstep(5., lengths[3], along))
		if not contact:
			size *= 1.07 - .13 * smoothstep(lengths[1], lengths[3], along)
		if thumb:
			size += 6. * (1. - smoothstep(0., 34., along))
		# Bury the first section in the palm and round the base of each knuckle.
		var base := smoothstep(0., 13. if thumb else 8., along)
		center = center.lerp(
			Vector3(23., 40. if thumb else 24., chain[0].z * .83) + approach, (1. - base) * .66
		)
		size *= .32 + .68 * sqrt(base)
		var bend := 1. - a1.y.dot(a2.y)
		var nail_d: float = along - lengths[3] + radius * sin(tip)
		var nail_y := pow(absf((nail_d + 2.3) / (radius * .86)), 4.)
		for j in finger.sides:
			var a := TAU * (float(j) / finger.sides - .5)
			var x := cos(a)
			var z := sin(a)
			var outside := maxf(0., x)
			var inside := maxf(0., -x)
			var depth := size + .9 * pad - .38 * crease + .85 * inside
			if correct:
				depth += bend * pad * (4.1 * outside - 1.65 * inside)
			var nail := nail_y + pow(absf(z / .69), 4.)
			var plate := (1. - smoothstep(.74, 1.25, nail)) * smoothstep(.0, .55, x)
			depth += plate * .44
			var radial := Vector3(depth * x, 0., (size + .6 * pad) * z) * cos(tip)
			var p := center + roll.basis * radial
			if contact:
				p.z = approach.z + palm_span * (p.z - approach.z)
			else:
				# Move the socket with the palm without stretching the links.
				p.z += (palm_span - 1.) * chain[0].z
			skin.append(press(p) if contact and correct else p)
			var ao := 1. - .32 * pow(absf(z), 4.) - .11 * inside - .1 * pad * inside
			colors.append(Color(ao, plate, crease * (.25 + .72 * inside)))
			uv.append(Vector2(along + 80. + radius * tip, a * 35.))
	points.append_array(skin)
	normals.append_array(finger.normals(skin))
