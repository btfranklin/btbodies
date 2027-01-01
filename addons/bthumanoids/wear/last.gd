extends RefCounted
## Shared lasts and hat blocks. Model in millimetres, then scale each block to the wearer.
const Motion := preload("../motion.gd")
const LENGTH := Motion.FOOT_LENGTH * 1740.
const BALL := Motion.BALL_OFFSET * LENGTH
const AXLE := Vector3(0., LENGTH * Motion.ANKLE_HEIGHT, LENGTH * Motion.ANKLE_OFFSET)
const SOLE := 16.
enum { LEATHER, FELT, RUBBER, EDGE, BAND, THREAD, BRASS }
static var patterns := {}
var surface := SurfaceTool.new()
var count := 0
var last := -1


static func pattern(kind: String, level: int) -> ArrayMesh:
	var key := kind + str(level)
	if not patterns.has(key):
		patterns[key] = new().build(kind, level)
	return patterns[key]


# Stitch successive cross-sections. The second coordinate marks the cuff
# and boot shaft, which turn about the ankle independently of the sole.
func ring(points: PackedVector3Array, material: int, shaft := false):
	var start := count
	for point in points:
		surface.set_uv(Vector2(material, float(shaft)))
		surface.add_vertex(point * .001)
		count += 1
	if last >= 0:
		for i in points.size():
			var j := (i + 1) % points.size()
			for index in [last+i, start+i, start+j, last+i, start+j, last+j]:
				surface.add_index(index)
	last = start


func build(kind: String, level: int) -> ArrayMesh:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == "hat":
		field_hat([48, 24, 12][level - 1], level)
	else:
		shoe([24, 12, 8][level - 1], level, kind == "boots")
	surface.generate_normals()
	return surface.commit()


func field_hat(n: int, level: int):
	# A rolled edge, dipped front brim, leather band and pinched crown.
	var rows := [
		[.66, -6., BAND], [1., -6., BAND], [1.56, -4., FELT], [1.59, -2., EDGE],
		[1.59, 1., EDGE], [1.56, 3., FELT], [1.05, 3., FELT], [1.04, 5., LEATHER],
		[1.03, 24., LEATHER], [1.02, 26., LEATHER], [1., 27., FELT],
		[.98, 60., FELT], [.91, 98., FELT], [.81, 110., FELT],
		[.69, 110., FELT], [.51, 102., FELT], [0., 102., FELT]
	]
	for i in rows.size():
		if level == 3 and i in [1, 2, 5, 7, 9, 11, 13, 15]:
			continue
		var row: Array = rows[i]
		var r: float = row[0]
		var h: float = row[1]
		var loop := PackedVector3Array()
		for j in n:
			var a := TAU * j / n
			var x := cos(a)
			var z := -sin(a)
			var wave := (16. * x * x - 8. * z * z + 5. * z) * smoothstep(1., 1.6, r)
			var dent := smoothstep(28., 86., h) * smoothstep(.05, .61, -z)
			loop.append(Vector3(100. * r * x * (1. - .11 * dent), h + wave, 117. * r * z))
		ring(loop, row[2])
	if level == 1:
		# Two brass rivets on each side of the hatband.
		for s in [-1., 1.]:
			for z in [-11., 11.]:
				stud(Vector3(103. * s, 15., z), Vector3.RIGHT * s, false)


func stud(p: Vector3, axis: Vector3, shaft: bool):
	last = -1
	for h in [0., 2.8, 3.6]:
		var loop := PackedVector3Array()
		for j in 8:
			var a := TAU * j / 8.
			var r := 3.8 if h < 3. else .2
			loop.append(p + axis * h + Vector3(0., cos(a), sin(a)) * r)
		ring(loop, BRASS, shaft)


func shoe(n: int, level: int, boot: bool):
	# Distance from heel, half width and height along the instep. The
	# outsole contains the exact heel, ball and toe support sections.
	var sections := [
		[0., 24., 67.], [6., 35., 84.], [22., 42., 107.], [50., 44., 120.],
		[84., 45., 119.], [113., 44., 101.], [148., 48., 78.],
		[175., 53., 65.], [BALL, 55., 61.], [227., 52., 57.],
		[245., 44., 51.], [252., 36., 47.], [LENGTH, 21., 35.]
	]
	for sole in [true, false]:
		last = -1
		for i in range(-1, sections.size() + 1):
			if level == 3 and i in [1, 3, 5, 7, 10, 11]:
				continue
			var row: Array = sections[clampi(i, 0, sections.size() - 1)]
			var cap := i < 0 or i == sections.size()
			var loop := PackedVector3Array()
			for j in n:
				var a := TAU * j / n
				var x := cos(a)
				var y := sin(a)
				var top: float = SOLE if sole else row[2]
				var bottom := 0. if sole else SOLE - 3.
				var half_width: float = row[1] + (2. if sole else 0.)
				var u := signf(x) * pow(absf(x), .51)
				var v := signf(y) * pow(absf(y), .40 if sole else .68)
				if not sole:
					u *= 1. - .24 * maxf(0., v)
				if cap:
					u = 0.
					v = 0.
				loop.append(Vector3(half_width * u, lerpf(bottom, top, .5 + v * .5), row[0]))
			ring(loop, RUBBER if sole else LEATHER)
	var rows := [[-30., 38., 45., LEATHER], [5., 45., 56., LEATHER], [42., 43., 54., LEATHER]]
	if boot:
		rows.append_array([[80., 47., 56., LEATHER], [155., 54., 65., LEATHER], [192., 58., 71., LEATHER]])
	var top := 224. if boot else 73.
	rows.append_array([
		[top - 26., 60. if boot else 44., 73. if boot else 54., BAND],
		[top - 22., 63. if boot else 47., 76. if boot else 57., BAND],
		[top - 4., 63. if boot else 47., 76. if boot else 57., BAND],
		[top, 60. if boot else 44., 73. if boot else 54., EDGE],
		[top, 30., 35., LEATHER], [top - 12., 23., 29., RUBBER]
	])
	last = -1
	for row in rows:
		var loop := PackedVector3Array()
		for j in n:
			var a := TAU * j / n
			var back := -6. - 8. * smoothstep(40., 210., row[0])
			loop.append(AXLE + Vector3(row[1] * cos(a), row[0], -row[2] * sin(a) + back))
		ring(loop, row[3], true)
	if level == 1:
		for side in [-1., 1.]:
			stud(AXLE + Vector3((63. if boot else 47.) * side, top - 13., -9.), Vector3.RIGHT * side, true)
		# Crossed laces ride on the instep.
		for i in 4:
			for direction in [-1., 1.]:
				last = -1
				for j in 7:
					var x: float = (j - 3.) * 7. * direction
					var z := 116. + 12. * i + 2. * j
					var y := 178. - .655 * z - .013 * x * x
					var loop := PackedVector3Array()
					for k in 6:
						var a := TAU * k / 6.
						loop.append(Vector3(x, y + 2.2 * cos(a), z + 2.2 * sin(a)))
					ring(loop, THREAD)
