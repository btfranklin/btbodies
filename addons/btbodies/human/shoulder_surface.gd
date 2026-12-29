extends RefCounted
## A changing cross section from the shared armhole to the sleeve.
## Positions are reference millimetres in right-side pose space.
const ROWS := 12
var aperture := PackedVector3Array()
var start := Vector3.ZERO
var end: Vector3
var first_handle: Vector3
var last_handle: Vector3
var opening: Basis
var cuff: Basis
var remaining_roll: float
var sweep: float


func _init(boundary: PackedVector3Array, socket: Vector3, chest: Basis, arm: Basis):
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
	var span := start.distance_to(end)
	sweep = smoothstep(0., .70, -upper.dot(chest.x))
	first_handle = start + normal * span * lerpf(.59, .92, sweep)
	last_handle = end - upper * span * .2


func section(f: float) -> PackedVector3Array:
	var center := start.bezier_interpolate(first_handle, last_handle, end, f)
	var frame := opening.slerp(cuff, pow(f, lerpf(1., .71, sweep)))
	var blend := smoothstep(0., 1., pow(f, .60))
	var bulge := sin(PI * f)
	var row := PackedVector3Array()
	for j in aperture.size():
		var a := TAU * j / aperture.size()
		var u := cos(a)
		var v := sin(a)
		var profile := aperture[j].lerp(Vector3(0., u * 43., v * 49.), blend)
		# The deltoid swells over the socket and narrows at the insertion.
		# The medial fold remains shallower beneath the arm.
		profile.y += u * bulge * (8. + 2. * u)
		profile.z += v * bulge * (8. - 4. * exp(-((u + .66) / .23) ** 2))
		row.append(center + frame * profile)
	return row
