extends "res://addons/btbodies/anatomy.gd"
## Front view of the runtime skeleton from pelvis to toes.


func _ready():
	prepare()
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-27, -32, 0)
	get_parent().add_child(light)


func draw_rig(body: Dictionary, span: float):
	cursor = 0
	var left: Vector3 = body.sides[0].hip
	var right: Vector3 = body.sides[1].hip
	var offset := transform.basis.transposed() * FRONT * .105 * scale_unit
	var axis := (right - left).normalized()
	var hips := Basis(basis(axis, UP).z, asin(axis.y)) * basis(axis, UP)
	part("pelvis", body.pelvis, hips, Vector3(span / .184, scale_unit, scale_unit))
	for i in 2:
		var side := 2. * i - 1.
		var limb: Dictionary = body.sides[i]
		segment(limb.hip, limb.knee, limb.ankle, side, false)
		foot(limb, side, false)
		link(limb.hip + offset, limb.knee + offset, .005, TEAL, "rod")
		link(limb.knee + offset, limb.ankle + offset, .005, TEAL, "rod")
		for point in [limb.hip, limb.knee, limb.ankle]:
			joint(point + offset, .023, GOLD)
	link(left + offset, right + offset, .005, GOLD, "rod")
	piece("line", "586b80", Vector3(0., -.012, 0.), Vector3(.69, .004, .6))
