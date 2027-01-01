extends RefCounted
## Geometry in the solver's local metres. The hinge axis and both segment
## frames move together. Each endpoint belongs to exactly one segment.
const RIGHT := Vector3.RIGHT


static func family(drive: String) -> String:
	if drive in ["hub", "ring"]:
		return "rotary"
	return "linkage" if drive in ["rocker", "bellcrank"] else "hydraulic"


static func basis(x: Vector3, y: Vector3) -> Basis:
	y = y.normalized()
	var z := x.cross(y).normalized()
	return Basis(y.cross(z), y, z)


static func geometry(
	a: Vector3, b: Vector3, c: Vector3, arm: bool, side: float, u: float, drive := "piston", machine := {}
) -> Dictionary:
	var bend := 1. if arm else -1.
	var upper := (a - b).normalized()
	var lower := (b - c).normalized()
	var axis := lower.cross(upper) * bend
	if axis.length_squared() < .00001:
		axis = RIGHT.slide(upper)
	axis = axis.normalized()
	var top := basis(axis, upper)
	var bottom := basis(axis, lower)
	var l1 := a.distance_to(b)
	var l2 := b.distance_to(c)
	var reach := l1 * (.69 if drive == "long_piston" else .61)
	var gauge: float = machine.get("gauge", 1.)
	var frame: String = machine.get("frame", family(drive))
	var spacing := (.074 if arm else .092) * gauge * u
	var offset := axis * side * spacing
	# Leave the clevis on the working side of dead center even on a ladder.
	var cap := b + upper * reach + top.z * .026 * l1 * bend
	var eye := b - lower * .15 * l2 + bottom.z * .016 * l2 * bend
	return {
		"a": cap + offset, "b": eye + offset, "cap": cap, "eye": eye,
		"axis": axis * side, "top": top, "bottom": bottom, "prox": l1, "dist": l2,
		"barrel": reach * .69, "rod": reach * .68, "pivot": b, "drive": drive,
		"angle": upper.angle_to(lower), "gauge": gauge, "frame": frame, "offset": spacing,
	}


# A four-bar parallelogram. The two short arms follow the output angle,
# keeping the long tie the same length as the spacing between bearings.
static func linkage(g: Dictionary, u: float) -> PackedVector3Array:
	var outer: Vector3 = g.axis * .052 * u
	var crank: Vector3 = g.bottom.z * (.046 if g.drive == "rocker" else .059) * u
	var root: Vector3 = g.pivot + outer
	var remote: Vector3 = root + g.top.y * g.prox * .69
	return PackedVector3Array([root, root + crank, remote + crank, remote])


static func envelope(drive: String, arm: bool, gauge: float) -> float:
	if drive in ["piston", "long_piston"]:
		return ((.074 if arm else .092) + (.032 if arm else .044) * .74) * gauge
	return .066 * maxf(1., gauge)


# The fittings sit on the outboard face, beyond the widest moving part.
# In the plane of the hinge the chord changes as the two sections fold.
# Solve the half-angle of a circular service loop with fixed arc length.
static func cable(g: Dictionary, arm: bool, u: float, segments: int, braced := false, secondary := false) -> Dictionary:
	var sign_z := -1. if arm else 1.
	var outer := envelope(g.drive, arm, g.gauge)
	# The reserve line has its own pair of ports farther from the pivot.
	var port := .069
	var length := .182 * u
	if secondary:
		port += .028
		outer += .044
		length += .046 * u
	if braced:
		# Include the retaining bands, splint and immobilizer in the envelope.
		outer = maxf(outer, .07 if arm else .089)
	var clearance := (outer + .015) * u
	var hub: Vector3 = g.pivot + g.axis * clearance
	var first: Vector3 = hub + (g.top.y * port + g.top.z * .049 * sign_z) * u
	var last: Vector3 = hub + (-g.bottom.y * port + g.bottom.z * .049 * sign_z) * u
	var span := last - first
	var ratio := span.length() / length
	var lo := 0.
	var hi := PI
	for pass_index in 15:
		var half := (lo + hi) * .5
		if sin(half) > ratio * half:
			lo = half
		else:
			hi = half
	var angle := (lo + hi) * .5
	var radius := .5 * span.length() / sin(angle)
	var mid := (first + last) * .5
	var x := span.normalized()
	# The bow lifts away from the fittings, perpendicular to the hinge plane.
	var points := PackedVector3Array([first])
	for i in range(1, segments):
		var t := angle * (2. * i / segments - 1.)
		points.append(mid + radius * (x * sin(t) + g.axis * (cos(t) - cos(angle))))
	points.append(last)
	return {"first": first, "last": last, "length": length, "angle": angle, "radius": radius,
		"points": points, "envelope": outer * u, "tube": .0055 * u}
