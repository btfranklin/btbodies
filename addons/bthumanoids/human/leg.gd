extends "surface.gd"
## Continuous right leg patch in millimetres, from the waist through the calf.
## The hip is the origin. +Z is forward, +X lateral and +Y up.
const Mechanism := preload("res://addons/bthumanoids/mechanism.gd")
const SIDES := 64
const HIP := 40
const KNEE := 132
const RINGS := 197
var rest := PackedVector3Array()
var weights := PackedFloat32Array()
var thigh: float
var unit: float
var rest_volume: float
var hip_ring: int
var knee_ring: int


# Ring profiles with distinct anterior, posterior and lateral landmarks.
static func profile(d: float, k: float, a: float) -> Vector3:
	var x := -sin(a)
	var z := cos(a)
	var front := maxf(z, 0.)
	var back := maxf(-z, 0.)
	var lateral := maxf(x, 0.)

	var width := 43. + 33. * bell(d - 70., 218.) + 20. * bell(d + 68., 121.)
	var depth := 48. + 38. * bell(d - 61., 224.) + 24. * bell(d + 98., 149.)
	var offset := -9. * bell(d, 113.) + 8. * bell(d - 208., 100.)
	# Gluteal contour, greater trochanter and the long lateral band.
	var relief := 23. * bell(d + 8., 86.) * pow(back, 2.)
	relief -= 6. * bell(d - 97. - 22. * x, 23.) * pow(back, 5.)
	relief += 7. * bell(d - 4., 43.) * pow(lateral, 9.)
	relief -= 3.5 * bell(d - 100., 81.) * bell(z + .26, .25) * lateral
	# The quadriceps taper into the patella at different heights.
	relief += 10. * bell(k + 170., 102.) * front * bell(x - .12, .39)
	relief += 10. * bell(k + 68., 54.) * front * bell(x + .64, .3)
	relief += 8. * bell(k + 148., 85.) * front * bell(x - .79, .37)
	relief -= 3.2 * bell(k + 78., 58.) * front * bell(x - .41, .19)
	width += 1.4 * bell(k + 4., 45.) - 14. * smoothstep(141., 318., k)
	depth -= 6. * bell(k - 31., 49.) + 15. * smoothstep(144., 315., k)
	# Patellar rim, shallow grooves on either side of the tendon and
	# the head of the fibula just below the outside of the joint.
	relief += 10. * bell(k + 6., 24.) * pow(front, 7.)
	relief -= 3.5 * bell(k - 8., 31.) * front * bell(absf(x) - .53, .17)
	relief += 3. * bell(k + 19., 21.) * front * bell(absf(x) - .81, .22)
	relief += 3.5 * bell(k - 26., 15.) * lateral * bell(z + .28, .28)
	relief -= 2.7 * bell(k - 11., 11.) * lateral * bell(z + .23, .43)
	relief += 4. * bell(k - 34., 19.) * pow(front, 15.)
	relief += 1.8 * bell(k - 9., 25.) * pow(absf(x), 9.)
	relief -= 4. * bell(k, 22.) * pow(back, 5.)
	# Two heads of the calf and a shallow ridge over the tibia.
	relief += 21. * bell(k - 116., 83.) * back * bell(x + .38, .58)
	relief += 15. * bell(k - 97., 75.) * back * bell(x - .47, .52)
	relief += 5. * bell(k - 139., 114.) * pow(front, 16.)
	relief += 9. * bell(k - 121., 76.) * absf(x)
	return Vector3((width + relief) * x, 0., offset + (depth + relief) * z)


func _init(rig, interval := 1, resolution := SIDES):
	super((RINGS - 1) / interval + 1, resolution)
	hip_ring = HIP / interval
	knee_ring = KNEE / interval
	thigh = rig.thigh * 1000.
	unit = rig.height / 1.74
	var shape: RefCounted = rig.profile
	var hip_scale: float = sqrt(rig.width / (.105 * rig.height))
	for i in range(0, RINGS, interval):
		var d := float(i - HIP) / (KNEE - HIP) * thigh
		if i < HIP:
			d = (i - HIP) * 5. * unit
		if i > KNEE:
			d = thigh + (i - KNEE) * rig.shin * 11.
		var hip := d < thigh * .5
		var radius := minf(thigh * .46, 187. * unit) if hip else thigh * .37
		var distance := d if hip else d - thigh
		weights.append(smoothstep(-radius, radius, distance))
		var breadth := lerpf(hip_scale, 1., smoothstep(0., thigh * .6, d))
		for j in sides:
			var a := TAU * (float(j) / sides - .5)
			var point := profile(d / unit, (d - thigh) / unit, a) * unit
			# Tissue is concentrated above the knee and behind the shin.
			# The joint and the tendon each retain their own taper.
			var lateral := maxf(0., -sin(a))
			var t := d / thigh
			var top := bell(t - .33, .44)
			var outside: float = shape.hips * bell(t - .16, .35)
			var bulk: float = (shape.thigh - 1.) * top
			# Keep the tibia and tendon under even the leanest muscle.
			var calf: float = (shape.calf - 1.) * bell(t - 1.30, .204)
			bulk += calf
			bulk += (shape.knee - 1.) * bell(t - 1., .17)
			point.x *= breadth * (1. + bulk * lerpf(.5, 1., lateral) + outside * lateral)
			point.z *= 1. + bulk - .58 * minf(calf, 0.) + outside * .55 * maxf(0., -cos(a))
			point.y = -d
			rest.append(point)
			uv.append(Vector2(d / unit, 35. * a))

	rest_volume = volume(rest)


func frames(body: Dictionary) -> Dictionary:
	var leg: Dictionary = body.sides[1]
	var bones := Mechanism.geometry(leg.hip, leg.knee, leg.ankle, false, 1., unit)
	# The waistband takes half the lower spine's lean, keeping the transverse
	# axis on the line through the two hip sockets.
	var across: Vector3 = (leg.hip - body.pelvis).normalized()
	var spine: Vector3 = (body.back[1] - body.pelvis).normalized()
	var forward := across.cross(Vector3.UP + spine).normalized()
	var waist := Basis(across, forward.cross(across), forward)
	return {
		"waist": waist,
		"upper": bones.top,
		"lower": bones.bottom,
		"knee": (leg.knee - leg.hip) * 1000.,
		"flex": waist.y.angle_to(bones.top.y),
		"bend": bones.top.y.angle_to(bones.bottom.y)
	}


func pose(bones: Dictionary, correct: bool) -> PackedVector3Array:
	var points := PackedVector3Array()
	points.resize(rest.size())
	var split := (hip_ring + knee_ring + 1) / 2
	bend(points, 0, split, Vector3.ZERO, bones.waist, bones.upper, correct)
	bend(points, split, rings, bones.knee, bones.upper, bones.lower, correct)
	if correct:
		redistribute(points, bones.upper.x)
	return points


# Compensate for the bend across the width of the leg. With every
# displacement parallel, signed volume varies linearly with the amount.
# Protect the two boundary rings and the bony centers of both joints.
func redistribute(points: PackedVector3Array, axis: Vector3):
	var narrow := points.duplicate()
	for i in rings:
		var d := -rest[i * sides].y
		var distance := minf(absf(d), absf(d - thigh)) / unit
		var mask := smoothstep(0., 55., distance) * (1. - smoothstep(120., 190., distance))
		var center := Vector3.ZERO
		for j in sides:
			center += points[i * sides + j]
		center /= sides
		for j in sides:
			var id := i * sides + j
			narrow[id] -= axis * (.1 * mask * axis.dot(points[id] - center))
	var full := volume(points)
	var amount := (full - rest_volume) / (full - volume(narrow))
	for i in points.size():
		points[i] = points[i].lerp(narrow[i], amount)


func bend(
	points: PackedVector3Array,
	start: int,
	end: int,
	pivot: Vector3,
	upper: Basis,
	lower: Basis,
	correct: bool
):
	var hip := start == 0
	var center := 0. if hip else thigh
	var half := upper.y.angle_to(lower.y) * .5
	var c := cos(half)
	var s := sin(half)
	var down := -(upper.y + lower.y).normalized()
	var inside := (upper.y - lower.y).normalized()
	var radius := minf(thigh * .465, 190. * unit) if hip else thigh * .4
	var scale := unit * (1.65 if hip else 1.)
	var a := Basis(Quaternion(upper.y, -down)) * upper
	var b := Basis(Quaternion(lower.y, -down)) * lower
	for i in range(start, end):
		var d := 0. if i == hip_ring or i == knee_ring else -rest[i * sides].y - center
		var u := absf(d)
		var w := weights[i]
		var raw := Basis(
			upper.x.lerp(lower.x, w), upper.y.lerp(lower.y, w), upper.z.lerp(lower.z, w)
		)
		var amount := 1. - smoothstep(.72 * radius, radius, u) if correct and s > .0001 else 0.
		# Transport each end onto the bisector, then distribute the remaining
		# twist. The fold follows the actual bend plane, even with knee splay.
		var frame := Basis.IDENTITY
		if amount > 0.:
			frame = a.slerp(b, w)
		var turn := s * tanh(d / (49. * scale))
		var depth := sqrt(1. - turn * turn)
		var arch := d * s * tanh(d / (77. * scale))
		var gap := .055 * u + 2. * scale * tanh(u / (12. * scale))
		var crease := 5. * scale * s * s * bell(d, 18. * scale)
		var cap := 3. * scale * s * s * bell(d, 37. * scale)
		for j in sides:
			var id := i * sides + j
			var p := rest[id]
			p.y = -d
			var base := raw * p
			if amount > 0.:
				p.y = 0.
				var radial := frame * p
				var h := radial.dot(inside)
				var fold := smoothstep(0., 38. * scale, h)
				var along := d * c - h * turn
				# Keep opposite banks of the crease on their own sides.
				var clearance := signf(d) * along
				var slack := maxf(0., 8. * scale - absf(clearance - gap))
				var contact := maxf(clearance, gap) + slack * slack / (32. * scale)
				along = lerpf(along, signf(d) * contact, fold)
				var height := (
					arch + h * depth - crease * fold - cap * smoothstep(0., 40. * scale, -h)
				)
				var target := radial + down * along + inside * (height - h)
				base = base.lerp(target, amount)
			points[id] = pivot + base
