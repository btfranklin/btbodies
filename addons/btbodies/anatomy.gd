extends "figure.gd"
## Independent rigid assemblies following the same pose landmarks.
enum Form { GUIDES, SKELETON, ROBOT, HUMAN }
const Grip := preload("grip.gd")
const PIECES := preload("parts.res")
const BONE := "e5d3a9"
const ENAMEL := "fff0ce"
const SHADOW := "947754"
const IRON := "3b505e"
const BLACK := "14212b"
const RUBBER := "0b121a"
const STEEL := "c8dce4"
const PAINT := "eda342"
const RED := "cc492b"
const UP := Vector3.UP
const RIGHT := Vector3.RIGHT
const FRONT := Vector3.BACK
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


static func basis(x: Vector3, y: Vector3) -> Basis:
	y = y.normalized()
	var z := x.cross(y).normalized()
	return Basis(y.cross(z), y, z)


func part(key: String, p: Vector3, frame: Basis, stretch := Vector3.ONE):
	place(assemblies[key], p, frame.scaled_local(stretch))


func dress(body: Dictionary) -> bool:
	actuators.clear()
	if form == Form.GUIDES:
		return false
	prepare()
	var u := scale_unit
	var machine := form == Form.ROBOT
	var chest: Basis = body.chest
	var hips := basis(body.sides[1].hip - body.sides[0].hip, UP)
	if not body.has("box"):
		hips = Basis(hips.z, asin((body.sides[1].hip - body.sides[0].hip).normalized().y)) * hips
	var p: Vector3 = body.pelvis
	var c: Vector3 = body.collar
	var h: Vector3 = body.skull
	var w: float = body.span / .36
	var length: float = p.distance_to(c) / .52
	var hip_span: float = body.sides[1].hip.distance_to(body.sides[0].hip) / .184
	if machine:
		part("engine", c, chest, Vector3(w, length, u * body.rib_depth))
		part("axle", p, hips, Vector3(hip_span, u, u))
		link(c, body.neck, .074, BLACK, "rod")
		if show_upper_neck:
			link(body.neck, h, .067, STEEL, "rod")
		joint(body.neck, .088, IRON)
		for i in 2:
			var offset: float = 2. * i - 1.
			var a := p + hips * Vector3(.069 * offset * hip_span, .027 * u, -.022 * u)
			var b := c + chest * Vector3(.075 * offset * w, -.169 * length, -.04 * u)
			link(a, b, .033, STEEL, "rod")
			link(a, a.lerp(b, .64), .052, BLACK, "rod")
			link(a.lerp(b, .57), a.lerp(b, .64), .056, PAINT, "rod")
			hose(
				a + hips.z * .058 * u,
				b + chest.z * .094 * u,
				hips.x * offset + FRONT * .3,
				.055,
				RED
			)
			hose(
				a - hips.z * .025 * u,
				b - chest.z * .024 * u,
				hips.x * offset - FRONT * .5,
				.063,
				RUBBER
			)
	else:
		part("cage", c, chest, Vector3(w, length, u * body.rib_depth))
		part("pelvis", p, hips, Vector3(hip_span, u, u))
		var neck_base := c - chest.z * .065 * u
		vertebrae(neck_base, body.neck - FRONT * .044 * u, 4, .031)
		if show_upper_neck:
			vertebrae(body.neck - FRONT * .044 * u, h - FRONT * .036 * u, 4, .029)
	for j in 5:
		var a: Vector3 = body.back[j]
		var b: Vector3 = body.back[j + 1]
		if machine:
			link(a, b, .077, IRON, "rod")
			link(a.lerp(b, .25), a.lerp(b, .72), .092, BLACK, "rod")
			link(a.lerp(b, .32), a.lerp(b, .42), .094, STEEL, "rod")
		else:
			vertebrae(a - chest.z * .065 * u, b - chest.z * .065 * u, 4, .044 - j * .002)
	for i in 2:
		var side := i * 2. - 1.
		var limb: Dictionary = body.sides[i]
		var shoulder: Vector3 = limb.shoulder
		if machine:
			var mount := c + chest * Vector3(.145 * w * side, -.015 * u, .005 * u)
			link(mount, shoulder, .06, BLACK, "rod")
			joint(shoulder, .086, IRON)
		else:
			for key in ["clavicle", "scapula"]:
				var bone: Transform3D = limb[key]
				part(key, bone.origin, bone.basis)
		segment(limb.hip, limb.knee, limb.ankle, side, false)
		segment(limb.shoulder, limb.elbow, limb.wrist, side, true)
		foot(limb, side, machine)
		palm(limb, side, machine, body.has("box") or limb.has("hand_basis"))
	return true


func vertebrae(a: Vector3, b: Vector3, n: int, d: float):
	link(a, b, d * .67, SHADOW, "rod")
	for j in n:
		var p := a.lerp(b, (j + .08) / n)
		var q := a.lerp(b, (j + .87) / n)
		link(p, q, d, BONE, "rod")
		var spur := p - Vector3(.0, .005, .51 * d) * scale_unit
		link(p, spur - Vector3(.0, .009, .56 * d) * scale_unit, d * .49, BONE)
		for side in [-1, 1]:
			link(spur, spur + Vector3(side * .86 * d, .004, .008) * scale_unit, d * .32, BONE)


func hose(a: Vector3, b: Vector3, out: Vector3, sag: float, color: String):
	var prev := a
	for i in range(1, 10):
		var f := i / 9.
		var p := a.lerp(b, f) + sin(PI * f) * sag * scale_unit * out
		link(prev, p, .013, color, "rod")
		prev = p
	for end in [a, b]:
		joint(end, .023, STEEL)


# Use the hinge plane shared by both rigid links, including when the elbow
# swings out of the sagittal plane. The knee folds in the opposite direction.
static func geometry(
	a: Vector3, b: Vector3, c: Vector3, arm: bool, side: float, u: float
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
	var reach := l1 * .61
	var offset := axis * side * (.068 if arm else .086) * u
	var cap := b + upper * reach + top.z * .045 * l1 * bend
	var eye := b - lower * .15 * l2 + bottom.z * .072 * l2 * bend
	var base := cap + offset
	var end := eye + offset
	# Both lengths are constant per person. The rod retracts into the barrel.
	return {
		"a": base,
		"b": end,
		"cap": cap,
		"eye": eye,
		"axis": axis * side,
		"top": top,
		"bottom": bottom,
		"prox": l1,
		"dist": l2,
		"barrel": reach * .69,
		"rod": reach * .68
	}


func segment(a: Vector3, b: Vector3, c: Vector3, side: float, arm: bool):
	var u := scale_unit
	var g := geometry(a, b, c, arm, side, u)
	var top_key := "humerus" if arm else "femur"
	var bottom_key := "forearm" if arm else "shin"
	if form == Form.ROBOT:
		top_key = "boom" if arm else "thigh"
		bottom_key = "gauntlet" if arm else "calf"
	part(top_key, a, g.top, Vector3(u * side, g.prox / (.30 if arm else .42), u))
	part(bottom_key, b, g.bottom, Vector3(u * side, g.dist / (.26 if arm else .42), u))
	if form != Form.ROBOT:
		return
	actuators.append(g)
	var dir: Vector3 = (g.b - g.a).normalized()
	var mouth: Vector3 = g.a + dir * g.barrel
	var diameter := .032 if arm else .044
	link(g.a, mouth, diameter, IRON, "rod")
	link(g.a.lerp(mouth, .15), g.a.lerp(mouth, .79), diameter * 1.04, PAINT, "rod")
	link(g.a.lerp(mouth, .91), mouth, diameter * 1.10, BLACK, "rod")
	link(g.b - dir * g.rod, g.b, diameter * .54, STEEL, "rod")
	link(g.cap, g.a, .024, STEEL, "rod")
	link(b.lerp(c, .15), g.eye, .027, IRON, "rod")
	link(g.eye, g.b, .024, STEEL, "rod")
	for anchor in [g.a, g.b]:
		var edge: Vector3 = g.axis * diameter * u
		link(anchor - edge * .56, anchor + edge * .56, diameter * 1.19, BLACK, "rod")
		link(anchor + edge * .56, anchor + edge * .67, diameter * .7, STEEL, "rod")
		link(anchor + edge * .67, anchor + edge * .74, diameter * .34, IRON, "rod")
	var socket: Vector3 = a.lerp(b, .21) + g.axis * .027 * u - g.top.z * .019 * u
	hose(socket, g.a + dir * .032 * u, g.axis - g.top.z * .6, .039, RUBBER)


func foot(l: Dictionary, s: float, machine: bool):
	var u := scale_unit
	var breadth: float = u * l.foot_breadth
	var axis: Vector3 = (l.ball - l.heel).normalized()
	var lateral := Basis(UP, l.get("foot_yaw", 0.)).x
	var foot_frame := Basis(lateral, axis.cross(lateral), axis)
	var tip: Vector3 = (l.toe - l.ball).normalized()
	var toe_frame := Basis(lateral, tip.cross(lateral), tip)
	if machine:
		part("boot", l.heel, foot_frame, Vector3(breadth, u, l.heel.distance_to(l.ball) / .19))
		part("pad", l.ball, toe_frame, Vector3(breadth, u, l.ball.distance_to(l.toe) / .065))
		link(
			l.ball - .05 * breadth * lateral + .018 * u * UP,
			l.ball + .05 * breadth * lateral + .018 * u * UP,
			.031,
			STEEL,
			"rod"
		)
	else:
		piece(
			"ball",
			BONE,
			l.heel + foot_frame * Vector3(0, .029, .04) * u,
			Vector3(.061 * breadth, .055 * u, .081 * u),
			foot_frame
		)
		joint(l.ankle - UP * .021 * u, .056, BONE)
		for j in 5:
			var x: Vector3 = lateral * s * (j - 2) * .018 * breadth
			var t: Vector3 = l.ball + x + UP * .011 * u
			link(l.ankle + x * .53 - UP * .03 * u, t, .015, BONE)
			joint(t, .019, ENAMEL)
			var reach: float = l.ball.distance_to(l.toe) * (.94 - j * (.108 + .02 * l.toe_taper))
			link(t, t + tip * reach, .018 - j * .0017, ENAMEL)


func palm(l: Dictionary, s: float, machine: bool, grip: bool):
	var u := scale_unit
	var span: float = l.hand_span * u
	var along: Vector3 = (l.hand - l.wrist).normalized()
	var frame := basis(RIGHT, -along)
	if grip:
		frame = l.get("hand_basis", Basis.IDENTITY)
	var base: Vector3 = l.wrist
	var end: Vector3 = l.hand
	var hue := STEEL if machine else BONE
	if machine:
		var housing := base.lerp(end, .2 if grip else .34)
		piece("cube", IRON, housing, Vector3(.049 * u, .070 * u, .081 * span), frame)
		piece("cube", PAINT, housing + s * frame.x * .026 * u, Vector3(.011 * u, .054 * u, .059 * span), frame)
	if grip:
		grasp(l, s, machine)
		return
	for j in 3 if machine else 4:
		var delta := frame.z * (j - (1. if machine else 1.5)) * (.029 if machine else .019) * span
		var root: Vector3 = base.lerp(end, .48) + delta
		if not machine:
			link(base + delta * .35, root, .011, hue)
		var length: float = u * l.finger_length * (1. + .033 * l.finger_taper * (j - 2.))
		var mid: Vector3 = root + along * (.043 - .004 * absf(j - 1)) * length
		var tip: Vector3 = mid + along * .031 * length - frame.x * s * .019 * u
		var radius := .018 if machine else .011
		link(root, mid, radius, hue, "rod")
		joint(mid, radius * 1.18, BLACK if machine else ENAMEL)
		link(mid, tip, radius, hue, "rod")
	var thumb: Vector3 = base.lerp(end, .64) + frame.z * .052 * span - s * frame.x * .027 * u
	link(base + frame.z * .024 * span, thumb, .019, hue)


# The workshop skin uses these same joint centers at full closure.
func grasp(limb: Dictionary, side: float, machine: bool):
	var scale_mm := Vector3(side, 1., limb.hand_span) * (.001 * scale_unit)
	var hue := STEEL if machine else BONE
	for i in 5:
		if machine and i == 2:
			continue
		var curl: float = limb.get("curl", 1.)
		var chain := Grip.thumb(curl) if i == 4 else Grip.finger(i, curl, limb.finger_length, limb.finger_taper)
		var base: Vector3 = limb.wrist
		var finger_radius: float = 7.5 if i == 4 else Grip.PAD[i] - Grip.COMPRESSION
		for j in chain.size():
			var point: Vector3 = limb.hand + limb.get("hand_basis", Basis.IDENTITY) * (scale_mm * chain[j])
			var diameter := .002 * finger_radius if machine else .012 - .0015 * j
			link(base, point, diameter, hue, "rod")
			joint(point, diameter * 1.15, BLACK if machine else ENAMEL)
			base = point
