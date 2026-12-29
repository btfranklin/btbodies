extends "figure.gd"
## Independent rigid assemblies following the same pose landmarks.
enum Form { GUIDES, SKELETON, ROBOT, HUMAN }
const Grip := preload("grip.gd")
const PIECES := preload("parts.res")
const IRON := "3b505e"
const BLACK := "14212b"
const RUBBER := "0b121a"
const STEEL := "c8dce4"
const PAINT := "eda342"
const RED := "cc492b"
const UP := Vector3.UP
const RIGHT := Vector3.RIGHT
const FRONT := Vector3.BACK
const Mechanism := preload("mechanism.gd")
var level := 1
var machine: Dictionary
static var assemblies := {}
var form := Form.GUIDES
var actuators := []


static func prepare() -> void:
	if not assemblies.is_empty():
		return
	for i in PIECES.get_surface_count():
		var part := ArrayMesh.new()
		part.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, PIECES.surface_get_arrays(i))
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = .64
		var name := PIECES.surface_get_name(i)
		part.surface_set_material(0, mat)
		assemblies[name] = part


func part(key: String, p: Vector3, frame: Basis, stretch := Vector3.ONE):
	place(assemblies[key], p, frame.scaled_local(stretch))


func piston(g: Dictionary, arm: bool):
	var u := scale_unit
	var dir: Vector3 = (g.b - g.a).normalized()
	var mouth: Vector3 = g.a + dir * g.barrel
	var diameter := .032 if arm else .044
	link(g.a, mouth, diameter, IRON, "rod")
	link(g.a.lerp(mouth, .15), g.a.lerp(mouth, .79), diameter * 1.04, PAINT, "rod")
	link(g.a.lerp(mouth, .91), mouth, diameter * 1.10, BLACK, "rod")
	link(g.b - dir * g.rod, g.b, diameter * .54, STEEL, "rod")
	link(g.cap, g.a, .024, STEEL, "rod")
	link(g.eye, g.b, .024, STEEL, "rod")
	for anchor in [g.a, g.b]:
		var edge: Vector3 = g.axis * diameter * u
		link(anchor - edge * .56, anchor + edge * .56, diameter * 1.19, BLACK, "rod")
		link(anchor + edge * .56, anchor + edge * .67, diameter * .7, STEEL, "rod")
		link(anchor + edge * .67, anchor + edge * .74, diameter * .34, IRON, "rod")


func chassis(body: Dictionary, hips: Basis, width: float, w: float, length: float):
	var u := scale_unit
	var p: Vector3 = body.pelvis
	var c: Vector3 = body.collar
	var frame: Basis = body.chest
	var x := frame.x * w
	var y := frame.y * length
	var z := frame.z * u
	var core := c - y * .119
	link(c, body.neck, .074, BLACK, "rod")
	if show_upper_neck:
		link(body.neck, body.skull, .067, STEEL, "rod")
	joint(body.neck, .088, IRON)
	match machine.chest:
		"diesel":
			part("engine", c, frame, Vector3(w, length, u * body.rib_depth))
		"tanks":
			piece("cube", BLACK, core, Vector3(.25*w, .217*length, .119*u), frame)
			for s in [-1., 1.]:
				var tank: Vector3 = core + x * .076 * s + z * .035
				link(tank - y * .1, tank + y * .089, .126, PAINT, "rod")
				for f in [-1., 1.]:
					joint(tank + y * .092 * f, .118, IRON)
					link(tank + y * .063 * f, tank + y * .081 * f, .133, STEEL, "rod")
		"turbine", "capsule":
			var turbine: bool = machine.chest == "turbine"
			var size := Vector3(.326 * w, .26 * length, .216 * u)
			piece("ball", STEEL if turbine else PAINT, core, size, frame)
			if turbine:
				link(core, core + z * .107, .195, IRON, "rod")
				link(core + z * .105, core + z * .118, .171, PAINT, "rod")
				link(core + z * .114, core + z * .124, .142, BLACK, "rod")
				joint(core + z * .115, .075, STEEL)
				if level == 1:
					for i in 12:
						var spoke := frame.y.rotated(frame.z, TAU * i / 12.)
						var hub := core + z * .124
						link(hub + spoke * u * .035, hub + spoke.rotated(frame.z, .32) * u * .066, .009, IRON)
			else:
				link(core - y * .023, core + y * .023, .22, BLACK, "rod")
				piece("cube", IRON, core + z * .094, Vector3(.186*w,.071*u,.035*u), frame)
				piece("cube", STEEL, core + z * .112, Vector3(.117*w,.015*u,.008*u), frame)
		_:
			for offset in [-.056, .056]:
				var crown: Vector3 = c + z * offset
				var base: Vector3 = crown - y * .23
				link(crown - .154*x, crown + .154*x, .04, IRON, "rod")
				link(base - .083*x, base + .083*x, .035, STEEL, "rod")
				for s in [-1.,1.]:
					link(crown + x * .15 * s, base + x * .08 * s, .031, PAINT, "rod")
					if machine.chest == "lattice":
						link(crown + x * .139 * s, base - x * .076 * s, .02, IRON, "rod")
					else:
						link(crown, base + x * .08 * s, .03, STEEL, "rod")
						link(crown + x * .15 * s, core + z * offset, .019, IRON, "rod")
			link(c - z * .06, c + z * .06, .071, BLACK, "rod")
			link(c - y*.23 - z*.061, c - y*.23 + z*.061, .069, BLACK, "rod")
	if machine.hip == "axle":
		part("axle", p, hips, Vector3(width, u, u))
	elif machine.hip == "saddle":
		piece("cube", IRON, p, Vector3(.24*width,.079*u,.129*u), hips)
		piece("cube", PAINT, p + hips.y*.045*u, Vector3(.176*width,.037*u,.15*u), hips)
	elif machine.hip == "drum":
		link(p - hips.x*.11*width, p + hips.x*.11*width, .145, STEEL, "rod")
		link(p - hips.x*.05*width, p + hips.x*.05*width, .159, BLACK, "rod")
	else:
		link(body.sides[0].hip, body.sides[1].hip, .041, IRON, "rod")
		for side in body.sides:
			link(side.hip, p + hips.y * .083 * u, .032, PAINT, "rod")
			joint(side.hip, .076, BLACK)
	for i in 2:
		var s := 2. * i - 1.
		var a := p + hips * Vector3(.065 * s * width, .009 * u, 0.)
		var b := c - y * .214 + x * s * .069
		if machine.spine in ["struts", "rams"]:
			link(a, b, .033, STEEL, "rod")
			link(a, a.lerp(b, .64), .064 if machine.spine == "rams" else .045, BLACK, "rod")
			link(a.lerp(b, .53), a.lerp(b, .64), .069, PAINT, "rod")
		elif machine.spine in ["truss", "ladder"]:
			link(a, b, .028, STEEL, "rod")
			for j in 3:
				var opposite := b - x * s * .138
				var start := a - hips.x * s * .13 * width
				var rise := 1 if machine.spine == "truss" else 0
				if rise or i == 0:
					link(a.lerp(b, j/3.), start.lerp(opposite, (j + rise)/3.), .017, IRON, "rod")
		var shoulder: Vector3 = body.sides[i].shoulder
		var root := c + x * s * .09
		link(c, shoulder, .058, BLACK, "rod")
		match machine.shoulder:
			"guard", "yoke":
				piece("cube", PAINT if machine.shoulder == "guard" else IRON, shoulder, Vector3(.106*w,.098*u,.13*u), frame)
				if machine.shoulder == "guard":
					piece("cube", STEEL, shoulder + y*.046, Vector3(.13*w,.026*u,.15*u), frame)
			"disc", "pod":
				joint(shoulder, .131 if machine.shoulder == "pod" else .089, IRON)
				link(shoulder, shoulder + x * s * .062, .103, PAINT, "rod")
				link(shoulder + x * s * .062, shoulder + x * s * .071, .073, STEEL, "rod")
			"fork":
				for sign_z in [-1.,1.]:
					var end: Vector3 = shoulder + z*.045*sign_z
					link(root + z*.056*sign_z, end, .033, STEEL, "rod")
					link(end, shoulder, .047, PAINT, "rod")
	if machine.spine not in ["ladder","truss"]:
		for j in 5:
			var a: Vector3 = body.back[j]
			var b: Vector3 = body.back[j+1]
			var d := .115 if machine.spine == "drums" else .083
			link(a, b, d, IRON, "rod")
			link(a.lerp(b, .14), a.lerp(b, .74), d * 1.21, STEEL if machine.spine == "column" else BLACK, "rod")
			link(a.lerp(b, .22), a.lerp(b, .39), d * 1.26, PAINT, "rod")


func section(a: Vector3, b: Vector3, frame: Basis, style: String, arm: bool, damaged: bool):
	var u := scale_unit
	var d := .076 if arm else .104
	if style in ["rails", "braced"]:
		for s in [-1.,1.]:
			var shift: Vector3 = frame.z * s * d * .41 * u
			link(a + shift, b + shift, .025, STEEL, "rod")
			if style == "braced":
				link(a + shift, a.lerp(b, .5) - shift, .014, IRON, "rod")
				link(a.lerp(b, .5) - shift, b + shift, .014, IRON, "rod")
		link(a - frame.z*d*.44*u, a + frame.z*d*.44*u, d*.69, IRON, "rod")
		link(b - frame.z*d*.44*u, b + frame.z*d*.44*u, d*.65, IRON, "rod")
	else:
		link(a, b, d * .59, BLACK, "rod")
		if style == "shell" and not damaged:
			piece("ball", STEEL, a.lerp(b,.45), Vector3(d*1.11*u,a.distance_to(b)*.79,d*1.26*u), frame)
		elif not damaged:
			link(a.lerp(b,.18), a.lerp(b,.73), d, PAINT if style == "sleeve" else IRON, "rod")
		for f in [.16,.69]:
			link(a.lerp(b,f), a.lerp(b,f+.074), d*1.09, IRON if style == "sleeve" else PAINT, "rod")


func drive_limb(a: Vector3, b: Vector3, c: Vector3, arm: bool, s: float, g: Dictionary, state: String):
	var u := scale_unit
	var style: String = machine.arm if arm else machine.leg
	if style in ["boom","pylon"]:
		part("boom" if arm else "thigh", a, g.top, Vector3(u*s, g.prox / (.30 if arm else .42), u))
		part("gauntlet" if arm else "calf", b, g.bottom, Vector3(u*s, g.dist / (.26 if arm else .42), u))
	else:
		section(a, b, g.top, style, arm, false)
		section(b, c, g.bottom, style, arm, state == "damaged")
		joint(a, .082 if arm else .104, IRON)
		joint(b, .082 if arm else .11, BLACK)
		joint(c, .06 if arm else .079, STEEL)
	match machine.frame:
		"hydraulic":
			piston(g, arm)
		"rotary":
			var radius := .055 if g.drive == "hub" else .066
			var axis: Vector3 = g.axis * u
			link(b - axis*.043, b + axis*.044, radius*2., IRON, "rod")
			link(b + axis*.044, b + axis*.052, radius*1.83, PAINT, "rod")
			link(b + axis*.052, b + axis*.059, radius*1.52, BLACK, "rod")
			link(b + axis*.059, b + axis*.065, radius*.69, STEEL, "rod")
			for i in 3 if g.drive == "ring" else 1:
				var center := b + axis*.059
				var spoke: Vector3 = g.bottom.y.rotated(g.axis, i*TAU/3.) * radius * u
				link(center + spoke*.24, center + spoke*.71, .009, STEEL, "rod")
		"linkage":
			var pins := Mechanism.linkage(g,u)
			g.pins = pins
			for i in 4:
				var edge: Vector3 = g.axis * .012 * u
				var start: Vector3 = pins[i] - edge if i in [1,2] else pins[i] - g.axis * .052 * u
				link(start, pins[i] + edge, .029, BLACK, "rod")
				if i < 3:
					link(pins[i], pins[i+1], .018 if i == 1 else .023, STEEL if i == 1 else PAINT, "rod")
	if level != 3:
		var hose := Mechanism.cable(g, arm, u, 12 if level == 1 else 6, state in ["damaged", "locked"])
		g.cable = hose
		for end in [hose.first,hose.last]:
			var inner: Vector3 = end - g.axis * (hose.envelope + .015 * u)
			var frame: Basis = g.top if end == hose.first else g.bottom
			link(inner - frame.z * frame.z.dot(inner-b), inner, .023, IRON, "rod")
			link(inner, end, .018, IRON, "rod")
			joint(end, .023, STEEL)
		for i in range(1, hose.points.size()):
			link(hose.points[i-1], hose.points[i], .01, RED if state == "intact" else RUBBER, "rod")
	actuators.append(g)


func foot(l: Dictionary):
	var u := scale_unit
	var breadth: float = u * l.foot_breadth
	var axis: Vector3 = (l.ball - l.heel).normalized()
	var lateral := Basis(UP, l.get("foot_yaw", 0.)).x
	var foot_frame := Basis(lateral, axis.cross(lateral), axis)
	var tip: Vector3 = (l.toe - l.ball).normalized()
	var toe_frame := Basis(lateral, tip.cross(lateral), tip)
	if machine.foot == "boot":
		part("boot", l.heel, foot_frame, Vector3(breadth, u, l.heel.distance_to(l.ball) / .19))
	else:
		var length: float = l.heel.distance_to(l.ball)
		var heel: Vector3 = l.heel + foot_frame.y * .022*u
		var ball: Vector3 = l.ball + foot_frame.y * .022*u
		piece("cube", IRON, heel.lerp(ball,.5), Vector3(.101*breadth,.04*u,length), foot_frame)
		link(heel.lerp(ball, .21), l.ankle, .071, BLACK, "rod")
		link(heel.lerp(ball, .75), l.ankle, .041, PAINT, "rod")
		if machine.foot == "tracks":
			for i in 6:
				piece("cube", RUBBER, heel.lerp(ball,(i+.5)/6.) - foot_frame.y*.016*u, Vector3(.115*breadth,.012*u,length*.13),foot_frame)
	if machine.foot != "split":
		part("pad", l.ball, toe_frame, Vector3(breadth, u, l.ball.distance_to(l.toe) / .065))
	else:
		for i in [-1.,1.]:
			var center: Vector3 = l.ball.lerp(l.toe,.5) + toe_frame.y*.017*u + lateral*.03*breadth*i
			piece("cube", PAINT, center, Vector3(.047*breadth,.033*u,l.ball.distance_to(l.toe)),toe_frame)
	link(l.ball - .052*breadth*lateral + .018*u*UP, l.ball + .052*breadth*lateral + .018*u*UP,.031,STEEL,"rod")


func palm(l: Dictionary, s: float, grip: bool):
	var u := scale_unit
	var span: float = l.hand_span * u
	var along: Vector3 = (l.hand - l.wrist).normalized()
	var frame := Mechanism.basis(RIGHT, -along)
	if grip:
		frame = l.get("hand_basis", Basis.IDENTITY)
	var base: Vector3 = l.wrist
	var end: Vector3 = l.hand
	var housing := base.lerp(end, .2 if grip else .34)
	piece("cube", IRON, housing, Vector3(.049 * u, .07 * u, .081 * span), frame)
	piece("cube", PAINT, housing + s * frame.x * .026 * u, Vector3(.011 * u, .054 * u, .059 * span), frame)
	var digits: Array = {"digits":[0,1,2,3], "gripper":[0,1,3], "claw":[0,3]}[machine.hand]
	if grip:
		var curl: float = l.get("curl", 1.)
		var scale_mm := Vector3(s, 1., l.hand_span) * (.001 * u)
		for i in digits + [4]:
			var chain := Grip.thumb(curl) if i == 4 else Grip.finger(i, curl, l.finger_length, l.finger_taper)
			var diameter: float = .002 * (7.5 if i == 4 else Grip.PAD[i] - Grip.COMPRESSION)
			var prev := base
			for j in chain:
				var point: Vector3 = end + frame * (scale_mm * j)
				link(prev, point, diameter, STEEL, "rod")
				joint(point, diameter * 1.15, BLACK)
				prev = point
		return
	for j in digits:
		var root: Vector3 = base.lerp(end, .48) + frame.z * (j - 1.5) * .019 * span
		var length: float = u * l.finger_length * (1. + .033 * l.finger_taper * (j - 2.))
		var mid := root + along * (.043 - .004 * absf(j - 1)) * length
		var tip := mid + along * .031 * length - frame.x * s * .019 * u
		link(root, mid, .016, STEEL, "rod")
		joint(mid, .019, BLACK)
		link(mid, tip, .016, STEEL, "rod")
	var thumb := base.lerp(end, .64) + frame.z * .052 * span - s * frame.x * .027 * u
	link(base + frame.z * .024 * span, thumb, .019, STEEL)
