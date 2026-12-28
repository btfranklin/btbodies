extends SceneTree
const Shoulder := preload("res://examples/shoulder/shoulder.gd")
const Motion := preload("res://addons/btbodies/motion.gd")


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


func _initialize():
	var person := Seedpath.create(2857927792).child("person", "port/00")
	var passed := verify(Shoulder.new(Motion.new(person, 0)))
	print("Completed check_shoulder")
	quit(0 if passed else 1)
