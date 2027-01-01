extends SceneTree
const Shoulder := preload("res://addons/bthumanoids/human/shoulder.gd")
const Reach := preload("res://examples/shoulder/reach.gd")
const Motion := preload("res://addons/bthumanoids/motion.gd")


# Projected area of the material loop halfway across the shoulder cap.
# The area vector follows the section as the shoulder turns.
func cap(points: PackedVector3Array) -> float:
	var first := roundi(6.5 * Shoulder.STEPS) * Shoulder.SIDES
	var area := Vector3.ZERO
	for i in Shoulder.SIDES:
		area += points[first + i].cross(points[first + (i + 1) % Shoulder.SIDES])
	return area.length() * .5


func verify(patch: Shoulder) -> bool:
	var rest_volume := patch.volume(patch.rest)
	var rest_cap := cap(patch.rest)
	var worst_error := 0.
	var minimum_cap := 1.
	var previous := 0.
	if patch.pose(0., true) != patch.rest or patch.pose(0., false) != patch.rest:
		return false
	for degree in range(151):
		var bones := patch.skeleton(degree)
		var fixed := patch.skeleton(degree, false)
		var collar: Transform3D = bones.clavicle
		var blade: Transform3D = bones.scapula
		var arm: Transform3D = bones.arm
		if not (collar * patch.sternum).is_equal_approx(patch.sternum):
			return false
		if (collar * Shoulder.AC).distance_to(blade * Shoulder.AC) > .001:
			return false
		if arm.origin != blade.origin or fixed.arm.origin != Vector3.ZERO:
			return false
		if arm.basis != fixed.arm.basis or arm.origin.y < previous:
			return false
		previous = arm.origin.y
		var points := patch.pose(degree, true)
		var ratio := cap(points) / rest_cap
		minimum_cap = minf(minimum_cap, ratio)
		worst_error = maxf(worst_error, absf(patch.volume(points) / rest_volume - 1.))
		for i in Shoulder.SIDES:
			if points[i] != patch.rest[i]:
				return false
			var end := points.size() - Shoulder.SIDES + i
			if points[end].distance_to(arm * patch.rest[end]) > .001:
				return false
		if degree % 5 == 0:
			var normals := patch.normals(points)
			for i in points.size():
				if not points[i].is_finite() or not normals[i].is_normalized():
					return false
				if i >= Shoulder.SIDES and normals[i].dot(normals[i - Shoulder.SIDES]) <= 0.:
					return false
		if degree % 30 == 0:
			var plain := patch.pose(degree, false)
			print(
				(
					"%3d° | socket rise %.1f mm | cap area %.2f%% -> %.2f%%"
					% [degree, previous, 100. * cap(plain) / rest_cap, 100. * ratio]
				)
			)
	print(
		(
			"Maximum volume change %.3f%% | smallest cap %.2f%%"
			% [100. * worst_error, 100. * minimum_cap]
		)
	)
	return previous > 40. and previous < 60. and worst_error < .005 and minimum_cap > .90


# Paired triangles share the diagonal of each quad. Compare their
# winding locally to catch a fold even if total volume looks good.
func check_faces(patch: Shoulder, points: PackedVector3Array) -> bool:
	var ids := patch.indices
	for i in range(0, ids.size(), 6):
		var a := points[ids[i]]
		var b := points[ids[i + 1]]
		var c := points[ids[i + 2]]
		var d := points[ids[i + 5]]
		var n := (b - a).cross(c - a)
		var m := (c - d).cross(b - d)
		if not n.is_finite() or not m.is_finite() or n.dot(m) <= 0.:
			return false
	return true


func verify_reach(patch: Reach) -> bool:
	var rest_cap := cap(patch.rest)
	var rest_volume := patch.volume(patch.rest)
	var worst_error := 0.
	var minimum := 1.
	var maximum := 1.
	var elbow := Vector3.DOWN * patch.length_mm
	var ahead := patch.reach(60., 0.)
	var previous_z := 0.
	var previous_tip := Reach.BLADE_TIP
	for step in range(242):
		var travel := float(step) if step <= 120 else 60.
		var roll := 0. if step <= 120 else float(step - 181)
		var bones := patch.reach(travel, roll)
		var fixed := patch.reach(travel, roll, false)
		var arm: Transform3D = bones.arm
		var blade: Transform3D = bones.scapula
		var tip := blade * Reach.BLADE_TIP
		if (blade * Reach.AC).distance_to(bones.clavicle * Reach.AC) > .001:
			return false
		if not blade.basis.is_conformal() or not is_equal_approx(blade.basis.determinant(), 1.):
			return false
		if fixed.arm.origin != Vector3.ZERO or fixed.arm.basis != arm.basis:
			return false
		if step <= 120:
			if arm.origin.z < previous_z or tip.x < previous_tip.x or tip.z < previous_tip.z:
				return false
			previous_z = arm.origin.z
			previous_tip = tip
			if step == 120 and (arm * elbow).x >= patch.sternum.x:
				return false
		else:
			if (arm * elbow).distance_to(ahead.arm * elbow) > .001 or blade != ahead.scapula:
				return false
			if absf(rad_to_deg(arm.basis.x.angle_to(ahead.arm.basis.x)) - absf(roll)) > .001:
				return false
		var points := patch.deform(bones, true)
		var ratio := cap(points) / rest_cap
		worst_error = maxf(worst_error, absf(patch.volume(points) / rest_volume - 1.))
		minimum = minf(minimum, ratio)
		maximum = maxf(maximum, ratio)
		for i in Reach.SIDES:
			var end := points.size() - Reach.SIDES + i
			if points[i] != patch.rest[i] or points[end].distance_to(arm * patch.rest[end]) > .001:
				return false
		if (step % 5 == 0 or step == 121 or step == 241) and not check_faces(patch, points):
			push_error("Surface folded at sample %d" % step)
			return false
		if step in [0, 60, 120, 121, 241]:
			var raw := patch.deform(bones, false)
			print(
				(
					"Travel %3d twist %+3d° | socket forward %.1f mm | cap %.2f%% -> %.2f%%"
					% [travel, roll, arm.origin.z, cap(raw) * 100. / rest_cap, 100. * ratio]
				)
			)
	print(
		(
			"Reach volume error %.3f%% | cap %.2f%% to %.2f%%"
			% [100. * worst_error, 100. * minimum, 100. * maximum]
		)
	)
	return worst_error < .005 and minimum > .85 and maximum < 1.1 and previous_z > 75.


func _initialize():
	var person := Seedpath.create(2857927792).child("person", "port/00")
	var rig := Motion.new(person, 0)
	var passed := verify(Shoulder.new(rig)) and verify_reach(Reach.new(rig))
	print("Completed check_shoulder")
	quit(0 if passed else 1)
