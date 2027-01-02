extends RefCounted
## A changing cross section from the shared armhole to the sleeve.
## Positions are reference millimetres in right-side pose space.
const ROWS := 12
const CUFF_WIDTH := 44.
const CUFF_DEPTH := 49.
var relaxed: float
var rim: Vector3
var lead: Vector3
var cap: Vector3
var tangent: Vector3
var aperture := PackedVector3Array()
var start := Vector3.ZERO
var end: Vector3
var first_handle: Vector3
var last_handle: Vector3
var opening: Basis
var cuff: Basis
var remaining_roll: float
var sweep: float
var inner_bend: Vector3
var curvature: float
var girth: float
var muscle: float


func _init(boundary: PackedVector3Array, socket: Vector3, chest: Basis, arm: Basis, size := 1., definition := 0.):
	girth = size
	muscle = definition
	for p in boundary:
		start += p
	start /= boundary.size()
	var normal := Vector3.ZERO
	for j in boundary.size():
		normal += (boundary[j] - start).cross(boundary[(j + 1) % boundary.size()] - start)
	normal = normal.normalized()
	var top := (boundary[0] - boundary[boundary.size() / 2]).slide(normal).normalized()
	opening = Basis(normal, top, normal.cross(top))
	for p in boundary:
		aperture.append(opening.transposed() * (p - start))

	var upper := -arm.y
	var transported := Basis(Quaternion(normal, upper)) * top
	var roll := transported.signed_angle_to(arm.x, upper)
	# Carry a quarter of the skin twist through the shoulder. Spread
	# the rest along the humerus before the skin meets the elbow hinge.
	remaining_roll = roll * .76
	var rotated := Basis(upper, roll - remaining_roll) * transported
	cuff = Basis(upper, rotated, upper.cross(rotated))

	end = socket + upper * 130.
	# At rest, the acromion leads into the outer deltoid. Use the
	# partially twisted cuff axis so elbow roll cannot drag the cap.
	relaxed = smoothstep(.65, .97, upper.dot(-chest.y))
	rim = boundary[0]
	# From the trapezius the outline flattens briefly over the bony tip
	# before turning down the outside of the upper arm.
	lead = socket + chest.y * 45. + chest.x * 18. * girth
	cap = socket + cuff.y * 41. * girth + upper * 14.
	tangent = upper * 31. + cuff.y * 3. * girth
	var span := start.distance_to(end)
	sweep = smoothstep(0., .70, -upper.dot(chest.x))
	var departure := normal - .31 * relaxed * chest.y
	first_handle = start + departure * span * lerpf(.62 - .17 * relaxed, .94, sweep)
	last_handle = end - upper * span / 3.
	# Follow the same shortest rotation as the interpolated sections. Its
	# turning direction stays in section space as the sleeve wraps the arm.
	var turn := (opening.transposed() * cuff).get_rotation_quaternion()
	if turn.w < 0.:
		turn = -turn
	inner_bend = Vector3(turn.x, turn.y, turn.z).cross(Vector3.RIGHT).normalized()
	curvature = normal.angle_to(upper) / span


# Two cubics meet with the same tangent, and finish parallel to the arm.
func outer_contour(f: float) -> Vector3:
	if f <= .5:
		return rim.bezier_interpolate(lead, cap - tangent, cap, 2. * f)
	var edge := end + cuff.y * CUFF_WIDTH * girth
	return cap.bezier_interpolate(cap + tangent, edge - cuff.x * 32., edge, 2. * f - 1.)


func section(f: float) -> PackedVector3Array:
	var center := start.bezier_interpolate(first_handle, last_handle, end, f)
	var frame := opening.slerp(cuff, pow(f, lerpf(1., .71, sweep)))
	var blend := smoothstep(0., 1., pow(f, .60))
	var bulge := sin(PI * f)
	var row := PackedVector3Array()
	var shift := Vector3.ZERO
	for j in aperture.size():
		var a := TAU * j / aperture.size()
		var u := cos(a)
		var v := sin(a)
		var profile := aperture[j].lerp(Vector3(0., u * CUFF_WIDTH * girth, v * CUFF_DEPTH * girth), blend)
		# The deltoid swells over the socket and narrows at the insertion.
		# The medial fold remains shallower beneath the arm.
		profile.y += u * bulge * (3. + .50 * u + 2. * muscle)
		profile.z += v * bulge * (5. + 2. * muscle - 4. * exp(-((u + .66) / .23) ** 2))
		# A contour reaching the radius of curvature would fold inside out.
		# Ease the inner tissue toward that limit between the two fixed rims.
		var inside := maxf(0., profile.dot(inner_bend))
		var compressed := inside / (1. + curvature * inside)
		profile -= inner_bend * ((inside - compressed) * bulge)
		var point := center + frame * profile
		if j == 0:
			shift = (outer_contour(f) - point) * relaxed
		row.append(point + shift * smoothstep(-.22, 1., u))
	return row
