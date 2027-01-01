extends Node3D

const Girdle := preload("shoulder.gd")
const IVORY := "f1ebd9"
const JOINT := "9daad0"
const INK := "283753"
const GOLD := "ffac62"
const TEAL := "53d9d1"
var show_upper_neck := true
const Structure := preload("structure.gd")
var limbs := Structure.STANDARD
static var shapes := {}
var pool := []
var cursor := 0
var scale_unit := 1.


func piece(
	kind: String, pigment: String, pos: Vector3, size: Vector3, axes := Basis.IDENTITY
) -> void:
	var key := kind + pigment
	if not shapes.has(key):
		var shape: PrimitiveMesh
		match kind:
			"rod", "taper":
				var cone := CylinderMesh.new()
				cone.height = 1.
				cone.top_radius = .33 if kind == "taper" else .5
				cone.bottom_radius = .5
				cone.radial_segments = 12
				cone.rings = 1
				shape = cone
			"ball":
				var sphere := SphereMesh.new()
				sphere.radial_segments = 16
				sphere.rings = 9
				shape = sphere
			_:
				shape = BoxMesh.new()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(pigment)
		mat.roughness = .62
		if kind == "line":
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shape.material = mat
		shapes[key] = shape
	place(shapes[key], pos, axes.scaled_local(size))


func place(mesh: Mesh, pos: Vector3, axes: Basis, finish: Material = null) -> void:
	if cursor == pool.size():
		var node := MeshInstance3D.new()
		add_child(node)
		pool.append(node)
	var node: MeshInstance3D = pool[cursor]
	cursor += 1
	node.mesh = mesh
	node.material_override = finish
	node.transform = Transform3D(axes, pos)
	node.show()


func link(a: Vector3, b: Vector3, d: float, hue: String, kind := "taper") -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < .98 else Vector3.RIGHT).normalized()
	piece(
		kind,
		hue,
		(a + b) * .5,
		Vector3(d * scale_unit, a.distance_to(b), d * scale_unit),
		Basis(x, y, x.cross(y))
	)


func joint(a: Vector3, d: float, hue := IVORY) -> void:
	piece("ball", hue, a, Vector3.ONE * d * scale_unit)


func pose(body: Dictionary, scale_factor: float) -> void:
	cursor = 0
	scale_unit = scale_factor
	var u := scale_unit
	var p: Vector3 = body.pelvis
	var c: Vector3 = body.collar
	var h: Vector3 = body.skull
	var axis: Vector3 = body.chest.x
	var up: Vector3 = body.chest.y
	var front: Vector3 = body.chest.z
	if dress(body):
		for j in range(cursor, pool.size()):
			pool[j].hide()
		return
	for i in range(1, body.back.size()):
		link(body.back[i - 1], body.back[i], .041, IVORY, "rod")
		joint(body.back[i], .055, IVORY)
	link(c, body.neck, .05, JOINT)
	if show_upper_neck:
		link(body.neck, h, .05, IVORY)
		joint(h, .052, JOINT)
	# Thin ribs show turn and lean without simulating soft tissue.
	for j in 4:
		var center := c - up * (.052 + j * .045) * u
		var r: float = [.111, .134, .131, .113][j] * u
		for sign_x in [-1, 1]:
			var a: Vector3 = center + axis * r * sign_x - up * .021 * u
			var b := center + front * .085 * u - up * .034 * u
			link(center - front * .019 * u, a, .013, "bccad6", "rod")
			link(a, b, .013, "bccad6", "rod")
			joint(a, .014, "bccad6")
	link(c, c + front * .085 * u - up * .219 * u, .017, IVORY)
	for i in 2:
		var s: Dictionary = body.sides[i]
		var hue := TEAL if i == 0 else GOLD
		link(p, s.hip, .052, IVORY)
		var crest: Vector3 = s.hip.lerp(p, .04) + Vector3.UP * .076 * u
		link(crest, s.hip, .048, IVORY)
		link(crest, p + Vector3.UP * .028 * u, .037, IVORY)
		var pivot: Vector3 = s.clavicle * (Girdle.AC * .001)
		var anchor: Vector3 = s.clavicle * (Girdle.STERNUM * .001)
		var tip: Vector3 = s.scapula * (Girdle.BLADE_TIP * .001)
		var root: Vector3 = s.scapula * (Girdle.BLADE_ROOT * .001)
		link(c, anchor, .017, IVORY)
		link(anchor, pivot, .023, GOLD)
		link(root, pivot, .019, TEAL)
		link(root, tip, .012, TEAL)
		link(tip, pivot, .014, TEAL)
		link(pivot, s.shoulder, .025, IVORY)
		joint(pivot, .031, GOLD)
		var arm: String = limbs[Structure.SOCKETS[i]].state
		if arm != "missing":
			link(s.shoulder, s.elbow, .05, hue)
			link(s.elbow, s.wrist, .043, hue)
			if arm != "missing_hand":
				link(s.wrist, s.hand, .049, IVORY)
			joint(s.shoulder, .065, hue)
			joint(s.elbow, .052, hue)
			joint(s.wrist, .039, IVORY)
			if arm != "missing_hand":
				joint(s.hand, .046 if not body.has("box") else .067, IVORY)
		var leg: String = limbs[Structure.SOCKETS[i + 2]].state
		if leg == "missing":
			continue
		joint(s.hip, .079, hue)
		link(s.hip, s.knee, .066, hue)
		joint(s.knee, .071, hue)
		link(s.knee, s.ankle, .055, hue)
		joint(s.ankle, .046, hue)
		if leg == "missing_foot":
			continue
		var shift := Vector3.UP * .014 * u
		var heel: Vector3 = s.heel + shift
		var ball: Vector3 = s.ball + shift
		var toe: Vector3 = s.toe + shift
		link(s.ankle, heel, .026, hue)
		link(s.ankle, ball, .026, hue)
		link(heel, ball, .028, IVORY, "rod")
		link(ball, toe, .028, IVORY, "rod")
		joint(ball, .033, hue)
	for i in range(cursor, pool.size()):
		pool[i].hide()


func dress(_body: Dictionary) -> bool:
	return false
