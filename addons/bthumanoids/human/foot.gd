extends RefCounted
## Reference foot in millimetres, +Z forward, +X toward the great toe.
## The pose supplies the ankle, ball and toe axes for the selected build.
const Surface := preload("surface.gd")
const Motion := preload("res://addons/bthumanoids/motion.gd")
const LENGTH := 1740. * Motion.FOOT_LENGTH
const BALL := LENGTH * Motion.BALL_OFFSET
const ANKLE := Vector3(0., LENGTH * Motion.ANKLE_HEIGHT, LENGTH * Motion.ANKLE_OFFSET)
# Posterior and anterior contours (height, distance forward), half-width.
# The section turns under the heel, then runs from sole to instep.
const SECTIONS := [
	[447., 21., 447., 110., 49.],
	[305., -2., 305., 104., 52.],
	[214., 3., 214., 100., 43.],
	[160., 13., 160., 95., 34.],
	[120., 18., 123., 94., 29.],
	[90., 15., 99., 98., 31.],
	[68., 7., 86., 108., 33.],
	[47., -2., 78., 119., 33.],
	[23., -6., 72., 127., 33.],
	[8., -1., 66., 135., 34.],
	[.9, 9., 61., 142., 35.],
	[.1, 30., 57., 148., 36.],
	[1., 56., 53., 154., 37.],
	[5., 89., 50., 161., 39.],
	[6., 118., 47., 168., 43.],
	[3., 148., 44., 178., 47.],
	[.3, 175., 41., 189., 50.],
	[.2, 193., 36., 199., 51.],
	[2.4, 207., 31., 208., 49.],
	[7., 215., 26., 215., 41.],
	[16., 219., 17., 219., 3.],
]
# Lateral offset, half-width, end and rise of each toe.
const DIGITS := [
	[35., 13.3, 264., 13.],
	[11., 10.3, 259., 11.],
	[-9., 9.4, 250., 10.],
	[-27., 8.5, 240., 9.],
	[-43., 7.6, 228., 8.]
]
const STEPS := 6

var breadth := 1.
var arch_height := 0.
var taper := 0.
var sole: Surface
var toe: Surface
var rest := PackedVector3Array()
var weights := PackedVector2Array()
var offsets := PackedVector3Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var indices := PackedInt32Array()


func _init(steps := STEPS, resolution := 64, toe_rings := 35, toe_sides := 32, shape: Motion.Profile = null):
	if shape:
		breadth = shape.foot_breadth / shape.foot_length
		arch_height = shape.values.arch * 8.
		taper = shape.values.toe_taper
	sole = Surface.new((SECTIONS.size() - 1) * steps + 1, resolution)
	toe = Surface.new(toe_rings, toe_sides)
	indices = sole.indices.duplicate()
	for i in sole.rings:
		var k := mini(i / steps, SECTIONS.size() - 2)
		var f := float(i - k * steps) / steps
		var profile := PackedFloat32Array()
		for j in 5:
			profile.append(
				cubic_interpolate(
					SECTIONS[k][j],
					SECTIONS[k + 1][j],
					SECTIONS[maxi(k - 1, 0)][j],
					SECTIONS[mini(k + 2, SECTIONS.size() - 1)][j],
					f
				)
			)
		cross_section(profile, float(i) / steps)
	for digit in DIGITS:
		var start := rest.size()
		for index in toe.indices:
			indices.append(start + index)
		make_toe(digit)


func cross_section(profile: PackedFloat32Array, row: float):
	var foot := smoothstep(6., 11., row)
	for j in sole.sides:
		var a := TAU * (float(j) / sole.sides - .5)
		var x := cos(a)
		var top := sin(a)
		var bottom := maxf(0., -top)
		var ratio := .5 + .5 * top
		var h := lerpf(profile[0], profile[2], ratio)
		var z := lerpf(profile[1], profile[3], ratio)
		var w := profile[4]
		# The inner ankle sits higher and the Achilles narrows above the heel.
		var bump := Surface.bell(h - 76. - x * 7., 14.) * pow(absf(x), 6.) * (1. - foot)
		w += bump * 6. - 5. * bottom * Surface.bell(row - 5., 1.8)
		z += bump * 4. * x
		var arch := Surface.bell(z - 108., 44.) * foot
		var pad := foot * bottom * bottom * smoothstep(20., 18., row)
		var medial := smoothstep(-.65, .88, x)
		h += pad * arch * ((19. + arch_height) * medial - 6.)
		h -= pad * pow(x, 2.) * lerpf(17., 10., smoothstep(70., 180., z))
		h += pad * (.80 * Surface.bell(z - 25., 40.) + .27 * Surface.bell(z - 188., 30.))
		var lateral := x * w - arch * 6. + 2. * foot
		lateral -= smoothstep(15., 19., row) * 3. * maxf(0., -x * w / 50.)
		z -= smoothstep(15., 19., row) * 12. * pow(maxf(0., -x * w / 50.), 2.)
		var tendon := (
			smoothstep(20., 18., row) * pow(maxf(top, 0.), 3.) * Surface.bell(z - 158., 48.) * foot
		)
		h += tendon * (.72 + .69 * cos(x * 14.))
		var crease := Surface.bell(row - 5.9 - .3 * x, .19) * maxf(top, 0.)
		var ridge := Surface.bell(row - 4., 2.2) * pow(bottom, 10.)
		z += crease * (-.9) - ridge * 3.6
		w -= ridge * 6.
		var p := Vector3(lateral * lerpf(1., breadth, smoothstep(4., 13., row)), h, z)
		rest.append(p)
		var shin := smoothstep(8.1, 3.6, row)
		weights.append(Vector2(shin, smoothstep(BALL - 22., BALL + 23., z)))
		# Spread the heel and metatarsal pads, retaining the hollow of the arch.
		var heel := Surface.bell(z - 20., 40.)
		var front := Surface.bell(z - BALL, 34.)
		var drop := (6.3 * heel + 3.4 * front + 3.6 * arch) * pad
		offsets.append(
			Vector3(x * foot * smoothstep(20., 18., row) * (heel + front) * 2.4, -drop, 0.)
		)
		colors.append(Color(1., 0., crease * .7 + pad * .2))
		uv.append(Vector2(row * 23., a * 35.))


func make_toe(digit: Array):
	var x: float = digit[0]
	var width: float = digit[1]
	var end: float = digit[2] - taper * (35. - x) * .105
	var rise: float = digit[3]
	var start := BALL - 17. - 7. * maxf(0., -x / 43.)
	for i in toe.rings:
		var f := float(i) / (toe.rings - 1)
		var z := lerpf(start, end, f)
		var joint := Surface.bell(f - .60, .105)
		var tip := smoothstep(.64, .88, f)
		var cap := sqrt(maxf(.0001, 1. - pow(maxf(0., (z - end + width * .7) / (width * .7)), 2.)))
		var base := smoothstep(.0, .51, f)
		var radius := (.85 + .14 * joint + .15 * tip) * cap * lerpf(.34, 1., base)
		var height := lerpf(18., rise, smoothstep(.12, .82, f)) + 1.45 * joint
		for j in toe.sides:
			var a := TAU * (float(j) / toe.sides - .5)
			var side := cos(a)
			var top := sin(a)
			var nail := (
				pow(absf(side / .72), 4.) + pow(absf((z - end + .89 * width) / (.65 * width)), 4.)
			)
			var plate := smoothstep(1.24, .64, nail) * smoothstep(.3, .7, top)
			var crease := Surface.bell(f - .61, .025) * maxf(0., top)
			var pos := Vector3(
				x * lerpf(.68, 1., smoothstep(.0, .81, f)) + side * width * radius,
				height + .05 + rise * top * radius + .4 * plate - .55 * crease,
				z
			)
			pos.x *= breadth
			rest.append(pos)
			weights.append(Vector2(0., smoothstep(BALL - 22., BALL + 23., z)))
			offsets.append(Vector3(side * .65 * tip, -3.1 * tip * maxf(0., -top), 0.))
			colors.append(Color(1. - .27 * pow(absf(side), 4.), plate, crease))
			uv.append(Vector2(500. + z, a * 35.))


# Transform the rest patch in a heel-relative frame, keeping world height.
func pose(leg: Dictionary, correct: bool) -> PackedVector3Array:
	var axis: Vector3 = (leg.ball - leg.heel).normalized()
	var forward: Vector3 = (leg.toe - leg.ball).normalized()
	var up: Vector3 = (leg.knee - leg.ankle).normalized()
	if leg.heel.x > 0.:
		up.x = -up.x
	var foot := Basis(Vector3.RIGHT, axis.cross(Vector3.RIGHT), axis)
	var toes := Basis(Vector3.RIGHT, forward.cross(Vector3.RIGHT), forward)
	var shin := Basis(Quaternion(foot.y, up)) * foot
	var scale_mm: float = BALL / leg.heel.distance_to(leg.ball)
	var origin: Vector3 = Vector3.UP * leg.heel.y * scale_mm
	var ankle: Vector3 = (leg.ankle - leg.heel) * scale_mm + origin
	var ball: Vector3 = (leg.ball - leg.heel) * scale_mm + origin
	var lean := maxf(0., up.dot(axis))
	var points := PackedVector3Array()
	points.resize(rest.size())
	for i in rest.size():
		var p := rest[i]
		var weight := weights[i]
		var v := origin + foot * p
		if weight.x > 0.:
			var local := p - ANKLE
			if correct:
				# As the shin tips forward, deepen the fold at the front of
				# the ankle and round out the tissue beside the tendon.
				local.z -= lean * colors[i].b * 5.
				local.x *= 1. + lean * weight.x * (1. - weight.x) * .44
				v = ankle + foot.slerp(shin, weight.x) * local
			else:
				v = v.lerp(ankle + shin * local, weight.x)
		elif weight.y > 0.:
			var local := p - Vector3.BACK * BALL
			if correct:
				v = ball + foot.slerp(toes, weight.y) * local
			else:
				v = v.lerp(ball + toes * local, weight.y)
		if correct:
			var load := 1. - smoothstep(2., 18., v.y)
			v += offsets[i] * load
			# Smoothly flatten the loaded pad at the ground.
			if v.y < 1.:
				v.y = .25 * pow(maxf(0., v.y + 1.), 2.)
		points[i] = v
	return points


# Minimum skin heights in each region, in reference millimetres.
func clearance(points: PackedVector3Array) -> Vector3:
	var result := Vector3(INF, INF, INF)
	for i in sole.rings * sole.sides:
		if rest[i].z < 70.:
			result.x = minf(result.x, points[i].y)
		elif rest[i].z > 145.:
			result.y = minf(result.y, points[i].y)
	for i in range(sole.rings * sole.sides, points.size()):
		result.z = minf(result.z, points[i].y)
	return result


func mesh(points: PackedVector3Array) -> ArrayMesh:
	var normals := sole.normals(points.slice(0, sole.rings * sole.sides))
	var step := toe.rings * toe.sides
	for i in DIGITS.size():
		var start := sole.rings * sole.sides + i * step
		normals.append_array(toe.normals(points.slice(start, start + step)))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result
