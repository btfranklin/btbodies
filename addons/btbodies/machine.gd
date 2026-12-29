extends "figure.gd"
## Independent rigid assemblies following the same pose landmarks.
enum Form { GUIDES, SKELETON, ROBOT, HUMAN }
const Grip := preload("grip.gd")
const PIECES := preload("parts.res")
const IRON := "37434d"
const BLACK := "14212b"
const RUBBER := "0b121a"
const STEEL := "87969e"
const PAINT := "98744b"
const RED := "a74325"
const UP := Vector3.UP
const RIGHT := Vector3.RIGHT
const FRONT := Vector3.BACK
const Mechanism := preload("mechanism.gd")
const FINISH := preload("machine.gdshader")
const PAINTS := ["a38957", "c1c0b6", "924932", "54706b", "495c6e", "676b4c", "704642", "354449"]
const LAMPS := ["5afaff", "ffa436", "ff4f33", "66ffb7", "9bacff", "fff697"]
const SUFFIX := ["", "", "_medium", "_far"]
var level := 1
var machine: Dictionary
static var assemblies := {}
var form := Form.GUIDES
var actuators := []
var identity: Seedpath.Seed
var finish: ShaderMaterial


# BTFaces reads these same independent paths on the person, outside body/machine.
func coating() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FINISH
	if identity:
		var seed := identity.child("robot")
		var enamel := Color(PAINTS[seed.child("enamel").random().below(PAINTS.size())])
		var lamp := Color(LAMPS[seed.child("signal").random().below(LAMPS.size())])
		var trim := Color("778087") if seed.child("metal").random().below(2) else Color("a98558")
		mat.set_shader_parameter("enamel", Vector3(enamel.r, enamel.g, enamel.b))
		mat.set_shader_parameter("indicator", Vector3(lamp.r, lamp.g, lamp.b))
		mat.set_shader_parameter("trim", Vector3(trim.r, trim.g, trim.b))
	return mat


# Only split out surfaces the cast actually uses. Each rigid assembly is
# one draw surface, shared across all identities and both sides of a body.
static func assembly(key: String) -> ArrayMesh:
	if not assemblies.has(key):
		var i := PIECES.surface_find_by_name(key)
		var mesh := ArrayMesh.new()
		mesh.resource_name = key
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, PIECES.surface_get_arrays(i))
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = .64
		mesh.surface_set_material(0, mat)
		assemblies[key] = mesh
	return assemblies[key]


func part(key: String, p: Vector3, frame: Basis, stretch := Vector3.ONE):
	place(assembly(key), p, frame.scaled_local(stretch))


func hardware(key: String, p: Vector3, frame: Basis, stretch: Vector3):
	if not finish:
		finish = coating()
	place(assembly(key + SUFFIX[level]), p, frame.scaled_local(stretch), finish)


func piston(g: Dictionary, arm: bool):
	var u := scale_unit
	var dir: Vector3 = (g.b - g.a).normalized()
	var diameter := .032 if arm else .044
	var radius_scale := diameter * u / .032
	var shaft := Mechanism.basis(g.axis, dir)
	hardware("barrel", g.a, shaft, Vector3(radius_scale, g.barrel/.10, radius_scale))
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
	link(c, body.neck, .079, BLACK, "rod")
	if show_upper_neck:
		link(body.neck, body.skull, .075, IRON, "rod")
		for f in [.17, .39, .61]:
			link(body.neck.lerp(body.skull, f), body.neck.lerp(body.skull, f+.09), .082, STEEL, "rod")
	joint(body.neck, .092, IRON)
	hardware(machine.chest, c, frame, Vector3(w, length, u * body.rib_depth))
	hardware(machine.hip, p, hips, Vector3(width, u, u))
	for i in 2:
		var s := 2. * i - 1.
		var a := p + hips * Vector3(.065 * s * width, .009 * u, 0.)
		var b := c - y * .214 + x * s * .069
		if machine.spine in ["struts", "rams"]:
			link(a, b, .032, "64727a", "rod")
			link(a, a.lerp(b, .64), .064 if machine.spine == "rams" else .045, BLACK, "rod")
			var d := .069 if machine.spine == "rams" else .052
			link(a.lerp(b, .54), a.lerp(b, .64), d, IRON, "rod")
			link(a.lerp(b, .57), a.lerp(b, .59), d*1.02, PAINT, "rod")
		elif machine.spine in ["truss", "ladder"]:
			link(a, b, .031, "667883", "rod")
			for j in 3:
				var opposite := b - x * s * .138
				var start := a - hips.x * s * .13 * width
				var rise := 1 if machine.spine == "truss" else 0
				if rise or i == 0:
					link(a.lerp(b, j/3.), start.lerp(opposite, (j + rise)/3.), .017, IRON, "rod")
		var shoulder: Vector3 = body.sides[i].shoulder
		link(c, shoulder, .068, BLACK, "rod")
		if machine.shoulder == "fork":
			for offset in [-.048, .048]:
				var shift: Vector3 = frame.z * u * offset
				link(c + x * s * .09 + shift, shoulder + shift, .033, STEEL, "rod")
		hardware(machine.shoulder, shoulder, frame, Vector3(w*s, u, u))
	if machine.spine not in ["ladder","truss"]:
		for j in 3:
			var a: Vector3 = body.back[j]
			var b: Vector3 = body.back[j+1]
			# The chest encloses the top two sections of the back.
			var radius := u * (1.33 if machine.spine == "drums" else 1.)
			var stretch := Vector3(radius, a.distance_to(b)/.10, radius)
			hardware("vertebra", a, Mechanism.basis(frame.x, b-a), stretch)


func drive_limb(a: Vector3, b: Vector3, c: Vector3, arm: bool, s: float, g: Dictionary, state: String):
	var u := scale_unit
	var style: String = machine.arm if arm else machine.leg
	var beam: String = "boom" if style == "pylon" else style
	var span := u * (1. if arm else 1.29)
	hardware(beam, a, g.top, Vector3(span*s, g.prox/.30, span))
	hardware(beam, b, g.bottom, Vector3(span*s, g.dist/.30, span))
	joint(a, .082 if arm else .104, IRON)
	joint(c, .06 if arm else .079, IRON)
	if machine.frame != "rotary":
		var depth := .83*u if machine.frame == "linkage" else span
		hardware("hinge", b, g.bottom, Vector3(s*depth, span, span))
	match machine.frame:
		"hydraulic":
			piston(g, arm)
		"rotary":
			var radius := u if g.drive == "hub" else u*1.2
			hardware("stator", b, g.top, Vector3(s*u, radius, radius))
			hardware(g.drive, b, g.bottom, Vector3(s, 1., 1.) * u)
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
			joint(end, .024, IRON)
			link(end - g.axis*.014*u, end - g.axis*.006*u, .024, PAINT, "rod")
		for i in range(1, hose.points.size()):
			link(hose.points[i-1], hose.points[i], .011, "883922" if state == "intact" else RUBBER, "rod")
	actuators.append(g)


func foot(l: Dictionary):
	var u := scale_unit
	var breadth: float = u * l.foot_breadth
	var axis: Vector3 = (l.ball - l.heel).normalized()
	var lateral: Vector3 = l.get("foot_across", Basis(UP, l.get("foot_yaw", 0.)).x)
	var foot_frame := Basis(lateral, axis.cross(lateral), axis)
	var tip: Vector3 = (l.toe - l.ball).normalized()
	var toe_frame := Basis(lateral, tip.cross(lateral), tip)
	var base := "tracks" if machine.foot == "tracks" else "boot"
	hardware(base, l.heel, foot_frame, Vector3(breadth, u, l.heel.distance_to(l.ball) / .19))
	link(l.heel.lerp(l.ball, .33) + foot_frame.y * .055*u, l.ankle, .063, IRON, "rod")
	var size := Vector3(breadth, u, l.ball.distance_to(l.toe) / .065)
	if machine.foot == "split":
		for i in [-1., 1.]:
			hardware("split", l.ball + lateral*.03*breadth*i, toe_frame, size)
	else:
		hardware("pad", l.ball, toe_frame, size)
	var pin_up: Vector3 = l.get("support_normal", UP)
	var pin: Vector3 = l.ball + .018 * u * pin_up
	link(pin - .052 * breadth * lateral, pin + .052 * breadth * lateral, .031, STEEL, "rod")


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
	hardware("palm", housing, frame, Vector3(s*u, u, span))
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
