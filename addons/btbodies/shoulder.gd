extends RefCounted
## Right shoulder relative to the resting socket, in millimetres.
## The rib cage, blade and clavicle widen together before either bone turns.
const HALF_SPAN := 179.22
const STERNUM := Vector3(14. - HALF_SPAN, 7., 49.)
const AC := Vector3(-9, 24, 0)
const BLADE_ROOT := Vector3(-132, 12, -70)
const BLADE_TIP := Vector3(-126, -81, -64)


static func solve(turn: float, across := 0., width := 1., drop := 0.) -> Dictionary:
	var scale_x := Vector3(width, 1., 1.)
	var sternum := STERNUM * scale_x
	var joint := AC * scale_x
	var rest_tip := BLADE_TIP * scale_x
	var wrap := turn * .19 + across * .38
	var collar := Basis(Vector3.UP, -wrap) * Basis(Vector3.BACK, turn * deg_to_rad(7.54) - atan2(drop, joint.x - sternum.x))
	var clavicle := Transform3D(collar, sternum - collar * sternum)
	var pivot := clavicle * joint

	# Slide the blade tip around an elliptical rib section. Its height
	# follows from the fixed distance to the moving collarbone joint.
	var center := -HALF_SPAN * width
	var radius := 128. * width
	var start := asin((rest_tip.x - center) / radius)
	var angle := start + turn * .62 + across * .48
	var tip := Vector3(center + radius * sin(angle), 0., rest_tip.z * cos(angle) / cos(start))
	var lever := rest_tip - joint
	var direction := tip - pivot
	direction.y = -sqrt(lever.length_squared() - direction.x ** 2 - direction.z ** 2)
	var nominal := (
		Basis(Vector3.UP, -turn * .22 - across * .52) * Basis(Vector3.BACK, turn * deg_to_rad(26.))
	)
	var rotation := (
		Basis(Quaternion((nominal * lever).normalized(), direction.normalized())) * nominal
	)
	var scapula := Transform3D(rotation, pivot - rotation * joint)
	return {"clavicle": clavicle, "scapula": scapula}
