extends "../surface.gd"
## Right shoulder study in millimetres. +X is lateral, +Y up and +Z anterior.
## Zero is the resting arm. All elevations are measured from vertical.
const Girdle := preload("res://addons/btbodies/shoulder.gd")
const SIDES := 80
const STEPS := 10
const RINGS := 12 * STEPS + 1
const MAX_ANGLE := 150.
const SPACING := 30.
const NECK := Vector3(-22, -7, -23)
# Acromioclavicular joint shared by the collarbone and shoulder blade.
const AC := Girdle.AC
const BLADE_TIP := Girdle.BLADE_TIP
const BLADE_ROOT := Girdle.BLADE_ROOT
var sternum: Vector3
var length_mm: float
var rest := PackedVector3Array()
var weights := PackedVector3Array()
var offsets: Array[PackedVector3Array] = []


# The blade starts turning gradually in the first 30 degrees. At full
# reach it contributes 48 degrees, including the clavicle's elevation.
func skeleton(degrees: float, mobile := true) -> Dictionary:
	var a := deg_to_rad(degrees)
	var turn := degrees - 15. if degrees >= 30. else degrees * degrees / 60.
	var blade := deg_to_rad(turn * 48. / 135.) if mobile else 0.
	var collar := Basis(Vector3.BACK, blade * .34)
	var clavicle := Transform3D(collar, sternum - collar * sternum)
	var rotation := Basis(Vector3.BACK, blade)
	var scapula := Transform3D(rotation, clavicle * AC - rotation * AC)
	var arm := Transform3D(Basis(Vector3.BACK, a), scapula.origin)
	return {"clavicle": clavicle, "scapula": scapula, "arm": arm, "blade": blade}


func _init(rig):
	super(RINGS, SIDES)
	sternum = Vector3(-rig.span * 500. + 14., 7., 49.)
	length_mm = rig.arm * 535.
	for i in RINGS:
		var u := float(i) / STEPS
		for j in SIDES:
			var v := TAU * j / SIDES
			# Outer cap follows the arm sooner than the chest. The front
			# follows the collarbone and the back follows the blade.
			var top := cos(v)
			var arm := smoothstep(4.1, 9.8, u + .55 * top)
			var girdle := smoothstep(1., 5., u + top) * (1. - arm)
			var clavicle := girdle * smoothstep(-.6, .7, sin(v))
			weights.append(Vector3(clavicle, girdle - clavicle, arm))
			uv.append(Vector2((u - 6.) * 29., v * 35.))
	rest = sculpt(0.)


func build_lateral_keys():
	# Store post-skin offsets so even a nearly collapsed blend has a
	# well-defined corrective shape, with no matrix inversion.
	var target_volume := volume(rest)
	offsets.append(PackedVector3Array())
	offsets[0].resize(rest.size())
	for i in range(1, int(MAX_ANGLE / SPACING) + 1):
		var angle := i * SPACING
		var goal := sculpt(angle)
		var raw := skin(skeleton(angle))
		# Keep both boundaries on their original bones.
		for j in rest.size():
			var u := floorf(float(j) / SIDES) / STEPS
			var mask := smoothstep(0., 1.5, u) * (1. - smoothstep(10., 11., u))
			goal[j] = raw[j].lerp(goal[j], mask)
		redistribute(goal, target_volume)
		for j in rest.size():
			goal[j] -= raw[j]
		offsets.append(goal)


# Volume is linear in depth. Spread the compensation over the chest
# and underarm while leaving the cap and both end rings free.
func redistribute(points: PackedVector3Array, target_volume: float):
	var narrow := points.duplicate()
	for i in RINGS:
		var u := float(i) / STEPS
		var mask := smoothstep(.0, 1.8, u) * (1. - smoothstep(3., 6.5, u))
		for j in SIDES:
			narrow[i * SIDES + j].z *= 1. - .1 * mask
	var full := volume(points)
	var factor := (full - target_volume) / (full - volume(narrow))
	for i in points.size():
		points[i].z = lerpf(points[i].z, narrow[i].z, factor)


# A cubic B-spline along each meridian rounds the transitions between
# the chest, deltoid and upper arm. Controls are (upper XY, lower XY,
# depth radius). The lower curve runs up the ribs and around the axilla.
func sculpt(degrees: float) -> PackedVector3Array:
	var bones := skeleton(degrees)
	var collar: Transform3D = bones.clavicle
	var socket: Vector3 = bones.arm.origin
	var a := deg_to_rad(degrees)
	var stretch := degrees / MAX_ANGLE
	var blade_inverse: Transform3D = bones.scapula.affine_inverse()
	var cap := Basis(Vector3.BACK, a * .57)
	var upper := [
		Vector3(-270, 245, 0),
		Vector3(-124, 155, 0),
		Vector3(-121, 82, 0),
		collar * Vector3(-81, 53, 0),
		collar * Vector3(-43, 46 - 9 * stretch, 0),
		socket + cap * Vector3(-10 + 7 * stretch, 49, 0),
		socket + cap * Vector3(22, 49, 0),
		socket + Basis(Vector3.BACK, a * .78) * Vector3(52, 24, 0),
		bones.arm * Vector3(60, -21, 0),
		bones.arm * Vector3(52, -76, 0),
		bones.arm * Vector3(39, -135, 0),
		bones.arm * Vector3(45, -185, 0),
		bones.arm * Vector3(38, -length_mm, 0)
	]
	var lower := [
		Vector3(-260, -345, 0),
		Vector3(-83, -260, 0),
		Vector3(-63, -197, 0),
		Vector3(-54, -150, 0),
		Vector3(-51, -107, 0),
		Vector3(-50, -75, 0).lerp(socket + Vector3(-29, -120, 0), stretch),
		Vector3(-46, -60, 0).lerp(socket + Vector3(4, -82, 0), stretch),
		socket + Basis(Vector3.BACK, a * .59) * Vector3(-42, -65 + 16 * stretch, 0),
		socket + Basis(Vector3.BACK, a * .82) * Vector3(-40, -83 + 18 * stretch, 0),
		bones.arm * Vector3(-40, -104 + 15 * stretch, 0),
		bones.arm * Vector3(-39, -135, 0),
		bones.arm * Vector3(-42, -185, 0),
		bones.arm * Vector3(-36, -length_mm, 0)
	]
	var depth := [92., 104., 100., 91., 76., 62., 63., 65., 61., 53., 50., 53., 35.]
	var points := PackedVector3Array()
	points.resize(RINGS * SIDES)
	for j in SIDES:
		var v := TAU * j / SIDES
		var t := cos(v)
		var z := sin(v)
		var row := PackedVector3Array()
		for k in upper.size():
			var p: Vector3 = lower[k].lerp(upper[k], .5 + .5 * t)
			p.z = z * depth[k]
			row.append(p)
		for i in RINGS:
			var u := float(i) / STEPS
			var k := floori(u)
			var f := u - k
			var g := 1. - f
			var p := (
				(
					row[maxi(k - 1, 0)] * g * g * g
					+ row[k] * (4. - 6. * f * f + 3. * f * f * f)
					+ row[mini(12, k + 1)] * (4. - 6. * g * g + 3. * g * g * g)
					+ row[mini(12, k + 2)] * f * f * f
				)
				/ 6.
			)
			# Anterior clavicular ridge and the groove where the deltoid
			# meets the pectoral. The rear spine follows the moving blade.
			if z > 0.:
				var ridge := bell(p.y - (collar * Vector3(p.x, 17., 0.)).y, 9.)
				p.z += (
					z
					* (
						7. * ridge * bell(u - 3.2, 1.8)
						- 5. * bell(u - 4.9 + t * 1.7, .59)
						+ 6. * bell(u - 3.3, 1.55) * bell(t + .16, .44)
						+ 5. * bell(u - 7.25, 1.8) * bell(t - .08, .49)
						- 3. * bell(u - 8.6, 1.7) * bell(t + .2, .16)
						- 8. * stretch * bell(u - 6.1, 1.7) * bell(t + .63, .25)
					)
				)
			else:
				var back: Vector3 = blade_inverse * p
				p.z += (
					z
					* (
						9. * bell(back.y - back.x * .15 - 26., 14.) * bell(back.x + 84., 64.)
						+ 12. * bell(back.x + 99., 36.) * bell(back.y + 29., 57.)
						- 5. * bell(u - 5.8 + t * .9, .58) * bell(t, .72)
					)
				)
			points[i * SIDES + j] = p
	return points


func skin(bones: Dictionary) -> PackedVector3Array:
	var points := PackedVector3Array()
	points.resize(rest.size())
	var collar: Transform3D = bones.clavicle
	var blade: Transform3D = bones.scapula
	var arm: Transform3D = bones.arm
	for i in rest.size():
		var p := rest[i]
		var w := weights[i]
		points[i] = p + (collar * p - p) * w.x + (blade * p - p) * w.y + (arm * p - p) * w.z
	return points


func pose(angle: float, correct: bool) -> PackedVector3Array:
	if offsets.is_empty():
		build_lateral_keys()
	angle = clampf(angle, 0., MAX_ANGLE)
	var points := skin(skeleton(angle))
	if correct:
		var deltas := interpolate(offsets, angle, SPACING)
		for i in points.size():
			points[i] += deltas[i]
	return points
