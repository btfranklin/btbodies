extends RefCounted
## Case geometry and finger joint centers in millimetres, relative to +X grip.
## Mirror X for the opposite side. The bar runs along Z.
const CENTER := Vector3(246, 60, 0)
const CASE_WIDTH := 400.
const MOUNT_RADIUS := 11.5
const RADIUS := 12.5
const HALF_LENGTH := 90.
# The reference wrist lies 79 mm from the grip center.
const WRIST := Vector3(38, 63.780875, -27)
const DEPTH := [30., 9.5, -10.5, -29.]
const PAD := [8.3, 8.6, 8., 7.2]
const COMPRESSION := .65


static func center(side: float, unit: float) -> Vector3:
	return Vector3(CENTER.x * side, CENTER.y, 0.) * (.001 * unit)


# Intersect successive tangents to the padded cylinder to find each joint.
# The three links retain their lengths as they uncurl. The little finger
# starts first and the index finger finishes last.
static func finger(i: int, close: float, length := 1., taper := 0.) -> PackedVector3Array:
	length *= 1. + .033 * taper * (1. - i)
	var radius: float = RADIUS + PAD[i] - COMPRESSION
	var start := deg_to_rad([6., 4., 6., 9.][i])
	var middle := deg_to_rad([85., 87., 88., 88.][i])
	var end := deg_to_rad([148., 154., 152., 145.][i])
	var first := radius * tan(.5 * (middle - start))
	var last := radius * tan(.5 * (end - middle))
	# Longer proximal and terminal segments move the knuckle and tip
	# along the contact tangents without scaling the fixed handle.
	var reach: float = [15., 18., 15., 10.][i] + (length - 1.) * 33.
	# Reserve the knuckle transition before the first point of tangency.
	reach = maxf(reach, 7.)
	var root := Vector3(radius, reach, DEPTH[i]).rotated(Vector3.BACK, -start)
	var delay := (3 - i) * .035
	var curl := smoothstep(delay, .91 + delay, close)
	var tip := smoothstep(.15 + delay, .89 + delay, close)
	var angle := lerpf(deg_to_rad(-14. + 2. * i), start, curl)
	var p := root + Vector3.DOWN.rotated(Vector3.BACK, -angle) * (reach + first)
	angle += lerpf(.17, middle - start, curl)
	var q := p + Vector3.DOWN.rotated(Vector3.BACK, -angle) * (first + last)
	angle += lerpf(.09, end - middle, tip)
	var r := q + Vector3.DOWN.rotated(Vector3.BACK, -angle) * (last + 5. + (length - 1.) * 22.)
	return PackedVector3Array([root, p, q, r])


static func thumb(close: float) -> PackedVector3Array:
	var root := Vector3(22, 45, 12)
	var open := 1. - smoothstep(.18, 1., close)
	var swing := Basis(Vector3.UP, open * .65)
	var mcp := root + swing * Vector3(-21, -14, 23)
	var ip := mcp + swing * Vector3(-18, -14, 11).rotated(Vector3.BACK, -.43 * open)
	var tip := ip + swing * Vector3(-5, -22, 2).rotated(Vector3.BACK, -.82 * open)
	return PackedVector3Array([root, mcp, ip, tip])
