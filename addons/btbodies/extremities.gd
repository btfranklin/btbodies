extends RefCounted
## Rigid bones in the solver's +Z frame. Grip and foot patterns use mm.
const Grip := preload("grip.gd")
const Hand := preload("human/hand.gd")
const Motion := preload("motion.gd")
const SIDES := 12
enum { SHAFT, TIP, BLOCK, HEEL }
# Longitudinal station and two section radii. Long bones have a narrow
# shaft between the broad base and paired distal condyles.
const PROFILES := [
	[[0., 0., 0.], [.03,.43,.36], [.11,.52,.46], [.21,.37,.34],
	[.43,.29,.28], [.64,.30,.29], [.78,.38,.37], [.88,.50,.46],
	[.94,.46,.43], [1.,0.,0.]],
	[[0.,0.,0.], [.06,.46,.38], [.16,.52,.44], [.34,.36,.31],
	[.56,.29,.23], [.74,.39,.29], [.87,.43,.31], [.96,.29,.23], [1.,0.,0.]],
	[[0.,0.,0.], [.07,.35,.39], [.27,.51,.46], [.67,.48,.51],
	[.91,.41,.34], [1.,0.,0.]],
	[[0.,0.,0.], [.035,.31,.27], [.10,.45,.44], [.32,.45,.50],
	[.57,.41,.36], [.76,.51,.43], [.93,.43,.36], [1.,0.,0.]]
]
static var meshes := {}


static func shape(kind: int) -> ArrayMesh:
	if meshes.has(kind):
		return meshes[kind]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = PROFILES[kind]
	for i in rows.size():
		var row: Array = rows[i]
		var t: float = row[0]
		for j in SIDES:
			var a := TAU * j / SIDES
			var x := cos(a)
			var z := sin(a)
			var p := Vector3(x * row[1], t, z * row[2])
			if kind == BLOCK or kind == HEEL:
				p.x += .06 * sin(a * 3. + .4) * sin(PI * t) + .09 * (t - .5)
				p.z += .06 * cos(2. * a) * sin(PI * t)
			else:
				p.z += .065 * sin(PI * t)
				p.z *= 1. - .19 * smoothstep(.72, .88, t) * (1. - absf(x))
			var end := smoothstep(.68, .98, t) + .42 * (1. - smoothstep(.02, .31, t))
			surface.set_color(Color("dcbf90").lerp(Color("fff1d0"), end))
			surface.add_vertex(p)
			if i > 0:
				var k := (i - 1) * SIDES + j
				var n := (i - 1) * SIDES + (j + 1) % SIDES
				# The poles collapse to a point, so only one triangle
				# per sector is needed at each end.
				if i > 1:
					for index in [k, n, n + SIDES]:
						surface.add_index(index)
				if i < rows.size() - 1:
					for index in [k, n + SIDES, k + SIDES]:
						surface.add_index(index)
	surface.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = .72
	surface.set_material(material)
	var mesh := surface.commit()
	meshes[kind] = mesh
	return mesh


# Carry the local transverse axis along the ray to keep the two condyles
# aligned with the bend. The ends overlap their joint center slightly.
static func bone(f, a: Vector3, b: Vector3, across: Vector3, width: float, kind := SHAFT, depth := .90):
	var y := (b - a).normalized()
	var x := across.slide(y)
	if x.length_squared() < .0001:
		x = (Vector3.RIGHT if absf(y.x) < .8 else Vector3.UP).slide(y)
	x = x.normalized()
	var d: float = width * .001 * f.scale_unit
	var margin := d * .17 if kind in [SHAFT, TIP] else 0.
	f.place(shape(kind), a - y * margin,
		Basis(x * d, b - a + y * (2. * margin), x.cross(y) * d * depth))


# Two rows of carpals, from the radial edge toward the little finger.
# Coordinates are relative to the bar. The pisiform sits on the palm side.
const CARPALS := [
	[Vector3(36,65,-9), Vector3(30,52,-3), 17.],
	[Vector3(38,66,-22), Vector3(34,52,-20), 15.],
	[Vector3(39,65,-35), Vector3(34,54,-34), 14.],
	[Vector3(30,62,-34), Vector3(25,54,-31), 10.],
	[Vector3(30,55,6), Vector3(24,42,12), 17.],
	[Vector3(34,54,-5), Vector3(29,41,1), 13.],
	[Vector3(35,56,-16), Vector3(28,37,-11), 16.],
	[Vector3(35,55,-27), Vector3(29,40,-28), 18.]
]


static func palm(l: Dictionary, s: float, unit: float, gripping: bool) -> Transform3D:
	var scale := Vector3(s, 1., l.hand_span) * (.001 * unit)
	if l.has("hand_basis") or gripping:
		return Transform3D(l.get("hand_basis", Basis.IDENTITY).scaled_local(scale), l.hand)
	var up: Vector3 = (l.elbow - l.wrist).normalized()
	var rest := Hand.PALM.normalized()
	rest.x *= s
	var axes := Basis(Quaternion(rest, up)).scaled_local(scale)
	return Transform3D(axes, l.wrist - axes * Grip.WRIST)


static func hand(f, l: Dictionary, s: float):
	var frame := palm(l, s, f.scale_unit, f.gripping)
	var across := frame.basis.z.normalized() * -s
	var curl: float = l.get("curl", 1. if f.gripping else .52)
	for carpal in CARPALS:
		bone(f, frame * carpal[0], frame * carpal[1], across, carpal[2], BLOCK)
	for i in 5:
		var chain := Grip.thumb(curl) if i == 4 else Grip.finger(i, curl, l.finger_length, l.finger_taper)
		# The grip solver allows for fleshy finger pads. Bare bones close
		# a little further around the bar. Lift the thumb over its rim.
		if i == 4:
			var lift := -.14 * (1. - smoothstep(.45, 1., curl))
			var oppose := .081 * smoothstep(.65, 1., curl)
			for j in 3:
				var delta := chain[j + 1] - chain[0]
				delta = delta.rotated(Vector3.RIGHT, lift).rotated(Vector3.BACK, oppose)
				chain[j + 1] = chain[0] + delta / Vector3(1., 1., l.hand_span)
		else:
			var ratio: float = [.82, .815, .83, .845][i]
			for j in 4:
				chain[j] *= Vector3(ratio, ratio, 1.)
		var d: float = [12., 12.5, 11.5, 10., 14.][i]
		# The thumb chain already starts with its opposable metacarpal.
		if i < 4:
			var base: Vector3 = CARPALS[mini(5 + i, 7)][1]
			if i == 2:
				base.z += 6.
			if i == 3:
				base.z -= 5.
			bone(f, frame * base, frame * chain[0], across, d * 1.18)
		for j in 3:
			var axis := frame.basis.x.normalized() if i == 4 else across
			bone(f, frame * chain[j], frame * chain[j + 1], axis, d * (1. - .095 * j), TIP if j == 2 else SHAFT)


# Seven tarsals. The heel, talus, navicular, cuboid and three cuneiforms
# form a low lateral column and a higher medial arch.
const TARSALS := [
	[Vector3(2,19,-12), Vector3(6,29,88), 43., 47.],
	[Vector3(1,64,31), Vector3(-7,51,92), 45., 57.],
	[Vector3(-7,50,80), Vector3(-12,41,107), 44., 29.],
	[Vector3(20,26,72), Vector3(23,22,113), 31., 31.],
	[Vector3(-24,38,96), Vector3(-27,29,129), 21., 31.],
	[Vector3(-8,43,99), Vector3(-8,33,122), 17., 25.],
	[Vector3(6,37,95), Vector3(8,27,124), 18., 26.]
]


static func foot(f, l: Dictionary, s: float):
	var mm: float = f.scale_unit * .001
	var forward: Vector3 = (l.ball - l.heel).normalized()
	var tip: Vector3 = (l.toe - l.ball).normalized()
	var lateral: Vector3 = l.get("foot_across", Basis(Vector3.UP, l.get("foot_yaw", 0.)).x)
	var breadth: float = l.foot_breadth
	var length: float = l.heel.distance_to(l.ball) / (1740. * Motion.FOOT_LENGTH * Motion.BALL_OFFSET)
	var axes := Basis(lateral * s * breadth * mm, forward.cross(lateral) * length, forward * length)
	var foot_frame := Transform3D(axes, l.heel)
	var arch: float = l.get("arch", 0.) * 6.
	var roots := PackedVector3Array()
	for i in TARSALS.size():
		var row: Array = TARSALS[i]
		var lift := Vector3.UP * arch if i in [2, 4, 5, 6] else Vector3.ZERO
		var end: Vector3 = foot_frame * (row[1] + lift)
		var width: float = row[2] * breadth
		bone(f, foot_frame * (row[0] + lift), end, lateral, width,
			HEEL if i == 0 else BLOCK, row[3] * length / (width * mm))
		roots.append(end)
	# The solver pivots at ground level. Compensate for the height of
	# the knuckle above that pivot and the curved underside of the toe.
	# Rotate all five rays together, keeping their link lengths fixed.
	var reach: float = l.toe.distance_to(l.ball)
	var up := tip.cross(lateral)
	var knuckle := 2.8 + .47 * 20. * breadth
	var normal: Vector3 = l.get("support_normal", Vector3.UP)
	var projection := up.dot(normal)
	var rise := knuckle * (forward.cross(lateral).dot(normal) - projection)
	var roll := (rise + 1.17 * projection ** 3) * mm / (reach * maxf(.55, projection))
	tip = tip.rotated(lateral, roll)
	var toes := Transform3D(Basis(lateral * s * breadth * mm, tip.cross(lateral) * mm, tip), l.ball)
	for i in 5:
		var x: float = [-35., -13., 5., 21., 36.][i]
		var width: float = [20., 14., 13., 12., 11.][i] * breadth
		var base := roots[4 + i if i < 3 else 3]
		if i >= 3:
			base += lateral * s * (i - 3.5) * .014 * breadth * f.scale_unit
		var height := 2.8 + .47 * width
		toes.origin = l.ball + forward.cross(lateral) * (height * mm)
		var p := toes * Vector3(x, 0., 0.)
		bone(f, base, p, lateral, width * 1.11)
		var span: float = reach * (1. - i * (.108 + .02 * l.toe_taper))
		# The hallux has two phalanges. Each lesser toe has three.
		var joints := [.53, 1.] if i == 0 else [.46, .72, 1.]
		for t in joints:
			var y: float = -.66 * height * t + 2.5 * sin(t * PI)
			var q := toes * Vector3(x + (i - 1.5) * 1.4 * t, y, span * t)
			bone(f, p, q, lateral, width * (1. - .24 * t), TIP if t == 1. else SHAFT, .78)
			p = q
