extends RefCounted
## Right elbow patch. Distances are in mm. +X runs down the extended arm,
## +Y faces the elbow crease, +Z points out along the hinge.
const SIDES := 80
const RINGS := 225
const STEP := 2.5
const KEYS := 5
const SPACING := 30.0
const HALF_BLEND := 88.0
var rest := PackedVector3Array()
var weights := PackedFloat32Array()
var roll_weights := PackedFloat32Array()
var indices := PackedInt32Array()
var uv := PackedVector2Array()
var keys: Array[PackedVector3Array] = []
var upper_length: float
var lower_length: float


static func bell(x: float, width: float) -> float:
	return exp(-x * x / (width * width))


# Anatomical landmarks share one continuous surface. The broad triceps
# taper into the olecranon and the forearm narrows toward the wrist.
static func surface(x: float, v: float) -> Vector3:
	var y := cos(v)
	var z := sin(v)
	var front := maxf(0., y)
	var back := maxf(0., -y)
	var width := 32. + 12. * bell(x + 157., 112.) + 9. * bell(x - 84., 76.)
	width -= 10. * smoothstep(98., 246., x)
	var depth := 30. + 13. * bell(x + 157., 105.) + 10. * bell(x - 92., 81.)
	depth -= 13. * smoothstep(106., 260., x)
	var muscle := 10.5 * bell(x + 139., 78.) * pow(front, 3.)
	muscle += 7. * bell(x + 148., 116.) * pow(back, 2.)
	muscle += 5.8 * bell(x - 70., 61.) * bell(v - .86, .51)
	muscle += 3.6 * bell(x - 56., 59.) * bell(v + .84, .61)
	muscle -= 2.3 * bell(x + 34., 42.) * bell(v - .54, .31)
	muscle += 4.3 * bell(x - 3., 24.) * pow(back, 9.)
	muscle += (5. if z < 0. else 3.) * bell(x + 6., 21.) * pow(absf(z), 10.)
	muscle += 1.9 * bell(x + 19., 39.) * bell(v - 1.95, .38)
	muscle -= 1.5 * bell(x + 26., 58.) * bell(v - 1.29, .24)
	muscle += 2.5 * bell(x - 69., 65.) * bell(v - 1.19 - .006 * x, .27)
	muscle -= 1.9 * bell(x - 51., 58.) * bell(v - 1.57 - .006 * x, .21)
	muscle -= 1.7 * bell(x - 23., 21.) * bell(v - 2.28, .4)
	var offset := 3. * bell(x - 65., 93.) - 1.8 * bell(x + 40., 75.)
	return Vector3(x, offset + (depth + muscle) * y, (width + muscle) * z)


func _init(arm_length: float):
	upper_length = arm_length * .535
	lower_length = arm_length * .465
	for i in RINGS:
		var x := (i - (RINGS - 1) * .5) * STEP
		# Keep identical topology across builds, with the pivot at ring center.
		x *= upper_length / 314. if x < 0. else lower_length / 272.
		for j in SIDES:
			var v := (float(j) / SIDES - .5) * TAU
			var p := surface(x, v)
			rest.append(p)
			weights.append(smoothstep(-HALF_BLEND, HALF_BLEND, x))
			roll_weights.append(smoothstep(15., lower_length * .85, x))
			uv.append(Vector2(x, v * 35.))
			if i == RINGS - 1:
				continue
			var a := i * SIDES + j
			var b := i * SIDES + (j + 1) % SIDES
			indices.append_array(PackedInt32Array([a, a + SIDES, b, b, a + SIDES, b + SIDES]))
	for k in KEYS:
		keys.append(sculpt(k * SPACING))


# Make original pose targets in the plane bisecting the two bones.
# On the inside the two banks push against each other. Outside, the
# surface wraps over the bony tip. No imported scans or learned weights.
static func target(p: Vector3, c: float, s: float, rigid: Vector3) -> Vector3:
	var x := p.x
	var y := p.y
	var u := absf(x)
	var load := s * s / .75
	var pad := smoothstep(-6., 26., y)
	var tip := smoothstep(6., 30., -y)
	var arm := bell(x + 117., 64.)
	var fore := bell(x - 62., 47.)
	var swell := load * (9. * arm + 3.5 * fore)
	var height := y + swell * pad
	var across := u * c - height * s
	# Smooth positive envelope keeps the squeezed skin on its own side.
	var space := u * lerpf(.23, .014, load) + (3.8 - 3. * load) * tanh(u / 10.)
	var d := maxf(0., 15. - absf(across - space))
	var contact := maxf(space, across) + d * d / 60.
	var wrapped := u * c - height * s * tanh(u / 35.)
	var fold := contact * tanh(u / 4.)
	var out_x := signf(x) * lerpf(wrapped, fold, smoothstep(-9., 17., y))
	var bridge := lerpf(67., 29., pad)
	var out_y := height * c + u * s * tanh(u / bridge)
	out_y += (1. - c) * y * bell(x, 45.)
	out_y += load * (pad * (1. * bell(x, 54.) - 5. * bell(x, 20.)) - tip * 3. * bell(x - 3., 22.))
	var out_z := p.z * (1. + load * (.021 * bell(x, 37.) - .035 * arm - .016 * fore))
	# Blend the target back to rigid skin at both ends.
	var result := Vector3(out_x, out_y, out_z)
	# A supple depression develops before the two sides close.
	var inner := smoothstep(-9., 20., y)
	result = rigid.lerp(result, 1. - inner * (1. - smoothstep(.19, .88, s)))
	return rigid.lerp(result, 1. - smoothstep(127., 198., u))


# Signed volume of the patch with planar caps at its two ends.
func volume(points: PackedVector3Array) -> float:
	var sum := 0.
	for j in range(0, indices.size(), 3):
		sum -= points[indices[j]].dot(points[indices[j + 1]].cross(points[indices[j + 2]]))
	var end := points.size() - SIDES
	for j in SIDES:
		var k := (j + 1) % SIDES
		sum -= points[0].dot(points[j].cross(points[k]))
		sum += points[end].dot(points[end + j].cross(points[end + k]))
	return sum / 6.


# Changing only the Z coordinates makes volume linear in the applied
# scale. Solve once per key and keep the wrist and upper arm fixed.
func redistribute(points: PackedVector3Array):
	var narrow := points.duplicate()
	for i in points.size():
		var factor := 1. - smoothstep(93., 203., absf(rest[i].x))
		narrow[i].z *= 1. - .1 * factor
	var full := volume(points)
	var correction := (full - volume(rest)) / (full - volume(narrow))
	for i in points.size():
		points[i].z = lerpf(points[i].z, narrow[i].z, correction)


func sculpt(degrees: float) -> PackedVector3Array:
	var h := deg_to_rad(degrees) * .5
	var c := cos(h)
	var s := sin(h)
	var deltas := PackedVector3Array()
	deltas.resize(rest.size())
	if degrees == 0.:
		return deltas
	var goal := PackedVector3Array()
	goal.resize(rest.size())
	for i in rest.size():
		var p := rest[i]
		var k := (2. * weights[i] - 1.) * s
		var base := Vector3(c * p.x - k * p.y, k * p.x + c * p.y, p.z)
		goal[i] = target(p, c, s, base)
	redistribute(goal)
	for i in rest.size():
		var p := rest[i]
		if absf(p.x) >= 203.:
			continue
		var k := (2. * weights[i] - 1.) * s
		var base := Vector3(c * p.x - k * p.y, k * p.x + c * p.y, p.z)
		var d := goal[i] - base
		# Invert the two-bone skin matrix so the keys live in bind space.
		var det := c * c + k * k
		deltas[i] = Vector3((c * d.x + k * d.y) / det, (c * d.y - k * d.x) / det, d.z)
	return deltas


# Piecewise cubic interpolation. Endpoint derivatives use one-sided
# differences. The zero-degree sculpt is the exact bind pose.
func pose(degrees: float, roll: float, correct: bool) -> PackedVector3Array:
	var angle := clampf(degrees, 0., 120.)
	var h := deg_to_rad(angle) * .5
	var c := cos(h)
	var s := sin(h)
	var key := mini(int(angle / SPACING), KEYS - 2)
	var t := angle / SPACING - key
	var a := keys[maxi(0, key - 1)]
	var b := keys[key]
	var d := keys[key + 1]
	var e := keys[mini(KEYS - 1, key + 2)]
	var w := t * t * (3. - 2. * t)
	var l := t * (1. - t) * (1. - t) * (1. if key == 0 else .5)
	var r := t * t * (t - 1.) * (1. if key == KEYS - 2 else .5)
	var points := PackedVector3Array()
	points.resize(rest.size())
	for i in rest.size():
		var p := rest[i]
		if correct:
			p += b[i] * (1. - w - r) + d[i] * (w + l) - a[i] * l + e[i] * r
		if roll != 0. and roll_weights[i] > 0.:
			p = p.rotated(Vector3.RIGHT, roll * roll_weights[i])
		var k := s * (2. * weights[i] - 1.)
		points[i] = Vector3(c * p.x - k * p.y, k * p.x + c * p.y, p.z)
	return points


func normals(points: PackedVector3Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	result.resize(points.size())
	for i in RINGS:
		var prev := maxi(0, i - 1) * SIDES
		var next := mini(RINGS - 1, i + 1) * SIDES
		var start := i * SIDES
		for j in SIDES:
			var along := points[next + j] - points[prev + j]
			var around := points[start + (j + 1) % SIDES] - points[start + (j + SIDES - 1) % SIDES]
			result[start + j] = around.cross(along).normalized()
	return result


func mesh(points: PackedVector3Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals(points)
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m
