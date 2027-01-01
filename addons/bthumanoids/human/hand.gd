extends RefCounted
## A wrist and five articulated digits in grip space, in millimetres.
const Grip := preload("res://addons/bthumanoids/grip.gd")
const Surface := preload("surface.gd")
const PALM := Vector3(.27, 1., -.48)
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


func pose(arm: Vector3, close: float, correct: bool, approach := Vector3.ZERO, contact := true):
	points.clear()
	normals.clear()
	uv.clear()
	colors.clear()
	var wrist := palm_points(arm, correct, approach, contact)
	points.append_array(wrist)
	normals.append_array(palm.normals(wrist))
	for i in 5:
		var chain := Grip.thumb(close) if i == 4 else Grip.finger(i, close, length, taper)
		digit(i, chain, approach, correct, contact)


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
		center = center.lerp(Vector3(21., 76. - d, 0.) + approach, fan)
		var basis := transform.basis
		if fan > 0.:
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
		var depth := 20.5 + 14.5 * smoothstep(7., 175., -d)
		depth = (depth - 5. * fan - 3.5 * smoothstep(4., 44., d)) * taper
		var width := (27.5 + 12.5 * smoothstep(12., 187., -d) + 15.5 * smoothstep(0., 44., d)) * taper
		for j in sides:
			var angle := TAU * (float(j) / sides - .5)
			var x := cos(angle)
			var z := sin(angle)
			var tendon := pow(maxf(x, 0.), 2.) * Surface.bell(d - 39., 34.)
			var relief := tendon * (1.25 * cos(z * 12.8 - 2.2) + 1.1)
			relief += 4. * Surface.bell(d - 27., 20.) * maxf(0., -x) * maxf(0., z)
			relief += 2.3 * Surface.bell(d + 7., 9.) * pow(maxf(0., -z), 8.)
			if correct:
				relief += .55 * compression * Surface.bell(d, 26.)
			var radial := Vector3(x * (depth + relief * taper), 0., z * width)
			radial.x *= 1. + .42 * z * z * fan
			var flesh := lerpf(forearm_scale, 1., smoothstep(-100., -8., d))
			radial.x *= flesh
			radial.z *= flesh * lerpf(1., palm_span, smoothstep(-95., 0., d))
			var p := center + basis * radial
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


func digit(index: int, chain: PackedVector3Array, approach: Vector3, correct: bool, contact: bool):
	var thumb := index == 4
	var radius: float = 10. if thumb else Grip.PAD[index]
	var frames: Array[Basis] = []
	var lengths := [0.]
	for i in 3:
		var up := (chain[i] - chain[i + 1]).normalized()
		var back := Vector3(-1., 0., .65) if thumb else up.cross(Vector3.BACK)
		frames.append(frame(up, back))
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
			p.z = approach.z + palm_span * (p.z - approach.z)
			skin.append(press(p) if contact and correct else p)
			var ao := 1. - .32 * pow(absf(z), 4.) - .11 * inside - .1 * pad * inside
			colors.append(Color(ao, plate, crease * (.25 + .72 * inside)))
			uv.append(Vector2(along + 80. + radius * tip, a * 35.))
	points.append_array(skin)
	normals.append_array(finger.normals(skin))
