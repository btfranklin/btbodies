extends RefCounted
## Full-body reach on planted feet. The right-side construction is mirrored
## before the chest carries it into pose space (+Y up, +Z forward, metres).
const Girdle := preload("res://addons/bthumanoids/shoulder.gd")


static func sample(
	rig: BTHumanoids.Motion, lateral_degrees: float, reach_travel: float,
	twist_degrees: float, side_index := 1
) -> Dictionary:
	var body := rig.lift(.5)
	body.erase("box")
	# The supporting arm hangs quietly throughout each demonstration.
	for i in 2:
		var active := i == side_index
		var lateral := clampf(lateral_degrees, 0., 150.) if active else 0.
		var travel := clampf(reach_travel, 0., 120.) if active else 0.
		var twist := deg_to_rad(clampf(twist_degrees, -60., 60.)) if active else 0.
		var side := 2. * i - 1.
		var unit := rig.height / 1.74
		var width := rig.span * 500. / (unit * Girdle.HALF_SPAN)
		var lift := deg_to_rad(minf(90., travel * 1.5))
		var across := deg_to_rad(maxf(0., travel - 60.) * .75)
		var bones := Girdle.solve(smoothstep(0., PI * .5, lift), across, width, rig.profile.shoulder_drop)
		var arc := lateral - 15. if lateral >= 30. else lateral * lateral / 60.
		var blade := deg_to_rad(arc * 48. / 135.)
		var collar := Basis(Vector3.BACK, .34 * blade)
		var scapula := Basis(Vector3.BACK, blade)
		var scale_x := Vector3(width, 1., 1.)
		var sternum := Girdle.STERNUM * scale_x
		var ac := Girdle.AC * scale_x
		var raised := Transform3D(collar, sternum - collar * sternum)
		var combined: Basis = bones.scapula.basis * scapula
		bones.clavicle = bones.clavicle * raised
		bones.scapula = Transform3D(combined, bones.clavicle * ac - combined * ac)
		var frame: Basis = body.chest.scaled_local(Vector3(side, 1., 1.))
		var socket: Vector3 = body.collar + frame.x * rig.span * .5
		var limb: Dictionary = body.sides[i]
		for key in ["clavicle", "scapula"]:
			var b: Transform3D = bones[key]
			limb[key] = Transform3D(
				(frame * b.basis).scaled_local(scale_x * unit),
				socket + frame * b.origin * (.001 * unit)
			)
		limb.shoulder = limb.scapula.origin
		var rotation := Basis(Vector3.UP, -across) * Basis(Vector3.RIGHT, -lift)
		rotation *= Basis(Vector3.BACK, deg_to_rad(lateral)) * Basis(Vector3.DOWN, twist)
		var upper := frame * rotation * Vector3.DOWN
		var forearm := frame * rotation * Basis(Vector3.RIGHT, deg_to_rad(-18.)) * Vector3.DOWN
		limb.elbow = limb.shoulder + upper * rig.arm * .535
		limb.wrist = limb.elbow + forearm * rig.arm * .465
		limb.hand = limb.wrist + forearm * rig.height * .081 * rig.profile.fingers
	return body
