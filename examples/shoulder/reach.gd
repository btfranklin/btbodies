extends "shoulder.gd"
## Right shoulder. Travel 0–60 lifts to horizontal, 60–120 sweeps
## across the chest. Twist is independent rotation around the shaft.
const STEP := 15.
const FORWARD := 60.
const SWEEP := 120.
var lift_keys: Array[PackedVector3Array] = []
var sweep_keys: Array[PackedVector3Array] = []
var twist_keys: Array[PackedVector3Array] = []


# Carry the blade tip along an elliptical rib section. Its height follows
# from the fixed distance to the AC joint. Rotate the whole blade rigidly.
func blade_frame(pivot: Vector3, turn: float, across: float) -> Basis:
	var center := sternum.x - 14.
	var radius := 128.
	var start := asin((BLADE_TIP.x - center) / radius)
	var angle := start + turn * .62 + across * .48
	var tip := Vector3(center + radius * sin(angle), 0., BLADE_TIP.z * cos(angle) / cos(start))
	var lever := BLADE_TIP - AC
	var direction := tip - pivot
	direction.y = -sqrt(lever.length_squared() - direction.x ** 2 - direction.z ** 2)
	var nominal := (
		Basis(Vector3.UP, -turn * .22 - across * .52) * Basis(Vector3.BACK, turn * deg_to_rad(26.))
	)
	return Basis(Quaternion((nominal * lever).normalized(), direction.normalized())) * nominal


func reach(travel: float, twist: float, mobile := true) -> Dictionary:
	# The twist study holds the arm straight ahead.
	travel = clampf(travel, 0., SWEEP) if twist == 0. else FORWARD
	twist = clampf(twist, -60., 60.)
	var lift := deg_to_rad(minf(travel * 1.5, 90.))
	var across := deg_to_rad(maxf(travel - FORWARD, 0.) * .75)
	var turn := smoothstep(0., PI * .5, lift)
	var wrap := turn * .19 + across * .38
	var collar := Basis(Vector3.UP, -wrap) * Basis(Vector3.BACK, turn * deg_to_rad(7.54))
	var clavicle := (
		Transform3D(collar, sternum - collar * sternum) if mobile else Transform3D.IDENTITY
	)
	var pivot := clavicle * AC
	var rotation := blade_frame(pivot, turn, across) if mobile else Basis.IDENTITY
	var scapula := Transform3D(rotation, pivot - rotation * AC)
	var axis := Basis(Vector3.UP, -across) * Basis(Vector3.RIGHT, -lift)
	var arm := Transform3D(axis * Basis(Vector3.DOWN, deg_to_rad(twist)), scapula.origin)
	return {"clavicle": clavicle, "scapula": scapula, "arm": arm, "travel": travel, "twist": twist}


func _init(rig):
	super(rig)
	var target := volume(rest)
	for i in 5:
		lift_keys.append(corrective(reach(i * STEP, 0.), target))
	sweep_keys.append(lift_keys.back())
	for i in range(1, 5):
		sweep_keys.append(corrective(reach(FORWARD + i * STEP, 0.), target))
	for i in range(-2, 3):
		twist_keys.append(
			lift_keys.back() if i == 0 else corrective(reach(FORWARD, i * 30.), target)
		)


# Outer and inner edges in XZ, then the upper and lower heights.
# The inside turns tightly at the pectoral fold while the back fans out.
func contours(arm: Transform3D, fraction: float) -> Array:
	var c := fraction
	var edges := [
		[-260, -95, -260, 95, 245, -345],
		[-102, -110, -102, 103, 155, -260],
		[-90, -107, -90, 102, 82, -197],
		[-63, -96, -69, 98, 59, -145],
		[-24, -77, -55, 91 + 5 * c, 61, -103],
		[21, -51, -42, 85 + 13 * c, 70, -63],
		[57, -15 + 26 * c, -33 - 7 * c, 89 + 24 * c, 80, -42],
		[73, 30 + 48 * c, -32 - 30 * c, 101 + 20 * c, 89, -32],
		[69 - 22 * c, 83 + 70 * c, -34 - 48 * c, 118 + 16 * c, 89, -29]
	]
	for dimensions in [
		Vector3(90, 52, 40), Vector3(135, 39, 39), Vector3(185, 45, 42), Vector3(length_mm, 38, 36)
	]:
		var outside: Vector3 = arm * Vector3(dimensions.y, -dimensions.x, 0)
		var inside: Vector3 = arm * Vector3(-dimensions.z, -dimensions.x, 0)
		edges.append([outside.x, outside.z, inside.x, inside.z, 80., -26.])
	return edges


# Sample a cubic B-spline through the six contour coordinates.
func section(edges: Array, u: float) -> PackedFloat32Array:
	var k := floori(u)
	var f := u - k
	var g := 1. - f
	var edge := PackedFloat32Array()
	for column in 6:
		edge.append(
			(
				(
					edges[maxi(0, k - 1)][column] * g * g * g
					+ edges[k][column] * (4. - 6. * f * f + 3. * f * f * f)
					+ (
						edges[mini(edges.size() - 1, k + 1)][column]
						* (4. - 6. * g * g + 3. * g * g * g)
					)
					+ edges[mini(edges.size() - 1, k + 2)][column] * f * f * f
				)
				/ 6.
			)
		)
	return edge


func landmark(edge: PackedFloat32Array, u: float, v: float, blade_inverse: Transform3D) -> Vector3:
	var w := .5 + .5 * sin(v)
	var q := Vector3(
		lerpf(edge[0], edge[2], w),
		lerpf(edge[5], edge[4], .5 + .5 * cos(v)),
		lerpf(edge[1], edge[3], w)
	)
	# Keep the collarbone and the groove along the front of the
	# deltoid readable as the chest tightens and the back stretches.
	var radial := (
		q - Vector3((edge[0] + edge[2]) * .5, (edge[4] + edge[5]) * .5, (edge[1] + edge[3]) * .5)
	)
	var groove := bell(u - 4.95 + .85 * cos(v), .51)
	var cuff := bell(u - 8.85 - .5 * cos(v), .69)
	var cap := bell(u - 7., 1.48)
	var front := maxf(0., sin(v))
	var rear := maxf(0., -sin(v))
	q += radial.normalized() * (1.8 * cap - 2. * cuff - groove * (7. * front + 4. * rear))
	# Anterior and posterior borders taper toward the insertion.
	var insertion := bell(u - 8.15 + 1.85 * absf(cos(v)), .61)
	q -= (
		radial.normalized()
		* rear
		* (3.7 * insertion * bell(cos(v), .67) + 2.6 * bell(cos(v) + .39, .17) * cap)
	)
	q.z += front * 5. * bell(q.y - 30., 10.) * bell(u - 3.25, 1.3)
	var back: Vector3 = blade_inverse * q
	q.z -= rear * 7. * bell(back.y - .15 * back.x - 26., 15.) * bell(back.x + 84., 58.)
	return q


func corrective(bones: Dictionary, target: float) -> PackedVector3Array:
	var goal := skin(bones)
	if bones.travel == 0.:
		goal.fill(Vector3.ZERO)
		return goal
	var raw := goal.duplicate()
	var amount := minf(1., bones.travel / FORWARD)
	var horizontal := reach(maxf(FORWARD, bones.travel), 0.)
	var blade_inverse: Transform3D = horizontal.scapula.affine_inverse()
	var edges := contours(horizontal.arm, (horizontal.travel - FORWARD) / FORWARD)
	var arm: Transform3D = bones.arm
	var roll := deg_to_rad(bones.twist)
	for i in RINGS:
		var u := float(i) / STEPS
		var edge := section(edges, u)
		var wrap := smoothstep(4.7, 11., u)
		var offset := smoothstep(1.5, 7.5, u)
		var angle := smoothstep(4., 9.75, u) * PI * .5
		var unwind := Basis(Vector3.RIGHT, angle)
		var pitch := Basis(Vector3.RIGHT, -angle * amount)
		for j in SIDES:
			var index := i * SIDES + j
			var p := rest[index]
			var v := TAU * j / SIDES - PI * .5 * wrap + roll * smoothstep(5.6, 11., u)
			var q := landmark(edge, u, v, blade_inverse)
			q = p.lerp(q, smoothstep(1., 4., u))
			# Interpolate in a turning frame, keeping the shaft at full length.
			var local: Vector3 = unwind * (q - horizontal.arm.origin * offset)
			q = pitch * p.lerp(local, amount) + arm.origin * offset
			goal[index] = q.lerp(raw[index], smoothstep(8.8, 10.8, u))
	redistribute(goal, target)
	for i in goal.size():
		goal[i] -= raw[i]
	return goal


func deform(bones: Dictionary, correct: bool) -> PackedVector3Array:
	var points := skin(bones)
	if not correct:
		return points
	var deltas: PackedVector3Array
	if bones.twist != 0.:
		deltas = interpolate(twist_keys, bones.twist + 60., 30.)
	elif bones.travel <= FORWARD:
		deltas = interpolate(lift_keys, bones.travel, STEP)
	else:
		deltas = interpolate(sweep_keys, bones.travel - FORWARD, STEP)
	for i in points.size():
		points[i] += deltas[i]
	return points
