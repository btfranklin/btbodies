extends "machine.gd"
const Extremities := preload("extremities.gd")
const BONE := "e5d3a9"
const SHADOW := "947754"
var gripping := false


func material_for(socket: String) -> String:
	var kind: String = limbs[socket].kind
	if kind == "native":
		return ["guide", "skeletal", "mechanical", "human"][form]
	return kind


func human_coverage() -> Vector4:
	var coverage := Vector4.ZERO
	if form != Form.GUIDES:
		for i in Structure.SOCKETS.size():
			var socket: String = Structure.SOCKETS[i]
			var state: String = limbs[socket].state
			if material_for(socket) == "human" and state != "missing":
				coverage[i] = 1. if state.begins_with("missing") else 2.
	return coverage


func dress(body: Dictionary) -> bool:
	actuators.clear()
	if form == Form.GUIDES:
		return false
	if form == Form.HUMAN and limbs == Structure.STANDARD:
		return true
	var u := scale_unit
	var chest: Basis = body.chest
	var width: Vector3 = body.sides[1].hip - body.sides[0].hip
	var hips := Mechanism.basis(width, UP)
	if not body.has("box"):
		hips = Basis(hips.z, asin(width.normalized().y)) * hips
	var p: Vector3 = body.pelvis
	var c: Vector3 = body.collar
	var h: Vector3 = body.skull
	var w: float = body.span / .36
	var length: float = p.distance_to(c) / .52
	var hip_span := width.length() / .184
	if form == Form.ROBOT:
		chassis(body, hips, hip_span, w, length)
	elif form == Form.SKELETON:
		part("cage", c, chest, Vector3(w, length, u * body.rib_depth))
		part("pelvis", p, hips, Vector3(hip_span, u, u))
		var neck_base := c - chest.z * .065 * u
		vertebrae(neck_base, body.neck - FRONT * .044 * u, 4, .031)
		if show_upper_neck:
			vertebrae(body.neck - FRONT * .044 * u, h - FRONT * .036 * u, 4, .029)
		for j in 5:
			vertebrae(body.back[j] - chest.z * .065 * u, body.back[j+1] - chest.z * .065 * u, 4, .044 - j * .002)
	for i in 2:
		var limb: Dictionary = body.sides[i]
		if form == Form.SKELETON:
			for key in ["clavicle", "scapula"]:
				var bone: Transform3D = limb[key]
				part(key, bone.origin, bone.basis)
		gripping = body.has("box") or limb.has("hand_basis")
		segment(limb, i, false)
		segment(limb, i, true)
	return true


func segment(l: Dictionary, index: int, arm: bool):
	var socket: String = Structure.SOCKETS[index if arm else index + 2]
	var kind := material_for(socket)
	var state: String = limbs[socket].state
	var u := scale_unit
	var s := 2. * index - 1.
	var a: Vector3 = l.shoulder if arm else l.hip
	var b: Vector3 = l.elbow if arm else l.knee
	var c: Vector3 = l.wrist if arm else l.ankle
	if state == "missing" or limbs[socket].kind != "native":
		joint(a, .126 if arm else .174, IRON)
		link(a, a.lerp(b, .18), .11 if arm else .154, BLACK, "rod")
		link(a.lerp(b, .15), a.lerp(b, .19), .116 if arm else .16, STEEL, "rod")
	if state == "missing":
		return
	var g := Mechanism.geometry(a, b, c, arm, s, u, machine.get("drive", "piston"), machine)
	if kind == "mechanical":
		drive_limb(a, b, c, arm, s, g, state, service_finish(socket))
	elif kind == "skeletal":
		part("humerus" if arm else "femur", a, g.top, Vector3(u * s, g.prox / (.30 if arm else .42), u))
		part("forearm" if arm else "shin", b, g.bottom, Vector3(u * s, g.dist / (.26 if arm else .42), u))
	if state in ["damaged", "locked"]:
		var d := .102 if arm else .138
		link(b.lerp(c, .14), b.lerp(c, .27), d, RED, "rod")
		for f in [.14, .25]:
			link(b.lerp(c, f), b.lerp(c, f + .026), d * 1.05, BLACK, "rod")
		if state == "damaged":
			# Splint the distal section while preserving its full range.
			var splint: Vector3 = g.axis * .45 * d * u
			link(b.lerp(c, .21) + splint, b.lerp(c, .62) + splint, .025, STEEL, "rod")
			link(b.lerp(c, .56), b.lerp(c, .65), d, RED, "rod")
		if state == "locked":
			var edge: Vector3 = g.axis * d * u * .51
			link(b.lerp(a, .26), b.lerp(a, .34), d * 1.15, RED, "rod")
			link(b.lerp(a, .29) + edge, b.lerp(c, .21) + edge, .035, STEEL, "rod")
	if state.begins_with("missing"):
		link(b.lerp(c, .86), c, .069 if arm else .096, IRON, "rod")
		link(b.lerp(c, .96), c, .073 if arm else .099, PAINT, "rod")
	elif kind == "mechanical":
		if arm:
			palm(l, s, gripping)
		else:
			foot(l, s)
	elif kind == "skeletal":
		if arm:
			Extremities.hand(self, l, s)
		else:
			Extremities.foot(self, l, s)


func vertebrae(a: Vector3, b: Vector3, n: int, d: float):
	link(a, b, d * .67, SHADOW, "rod")
	if level == 3:
		return
	for j in n:
		var p := a.lerp(b, (j + .08) / n)
		var q := a.lerp(b, (j + .87) / n)
		link(p, q, d, BONE, "rod")
		var spur := p - Vector3(.0, .005, .51 * d) * scale_unit
		link(p, spur - Vector3(.0, .009, .56 * d) * scale_unit, d * .49, BONE)
		for side in [-1, 1]:
			link(spur, spur + Vector3(side * .86 * d, .004, .008) * scale_unit, d * .32, BONE)
