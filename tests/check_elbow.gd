extends SceneTree
const Arm = preload("res://addons/bthumanoids/human/elbow.gd")
const Motion = preload("res://addons/bthumanoids/motion.gd")


func section(points: PackedVector3Array) -> float:
	var center := floori(Arm.RINGS * .5) * Arm.SIDES
	var area := 0.
	for i in Arm.SIDES:
		area += points[center + i].cross(points[center + (i + 1) % Arm.SIDES]).x
	return area * .5


func verify(arm: Arm) -> bool:
	var volume := arm.volume(arm.rest)
	var area := section(arm.rest)
	var worst_volume := 0.
	var minimum_area := 1.
	var min_distance := INF
	var maximum_roll_error := 0.
	var minimum_face := INF
	if arm.pose(0., 0., true) != arm.rest or arm.pose(0., 0., false) != arm.rest:
		push_error("The two bind poses must coincide")
		return false
	for degree in range(0, 121):
		var body := arm.pose(degree, 0., true)
		var area_ratio := section(body) / area
		var ratio := arm.volume(body) / volume
		worst_volume = maxf(worst_volume, absf(1. - ratio))
		minimum_area = minf(minimum_area, area_ratio)
		if degree % 30 == 0:
			var plain := arm.pose(degree, 0., false)
			print(
				(
					"%3d° | hinge section %.2f%% -> %.2f%% | arm volume %.2f%% -> %.2f%%"
					% [
						degree,
						section(plain) * 100. / area,
						area_ratio * 100.,
						arm.volume(plain) * 100. / volume,
						100. * ratio
					]
				)
			)
		for i in body.size():
			if not body[i].is_finite():
				return false
			if absf(arm.rest[i].x) > .01:
				min_distance = minf(min_distance, body[i].x * signf(arm.rest[i].x))
		if degree % 5 == 0:
			for i in range(0, arm.indices.size(), 3):
				var a := body[arm.indices[i]]
				var b := body[arm.indices[i + 1]]
				var c := body[arm.indices[i + 2]]
				minimum_face = minf(minimum_face, (b - a).cross(c - a).length() * .5)
			for roll in [-.75, .75]:
				var twist := arm.pose(degree, roll, true)
				maximum_roll_error = maxf(maximum_roll_error, absf(1. - arm.volume(twist) / volume))
				var plain := arm.pose(degree, roll, false)
				for i in twist.size():
					if absf(arm.rest[i].x) > 204. and twist[i].distance_to(plain[i]) > .001:
						return false
	print(
		(
			"Maximum volume change %.3f%% | with roll %.3f%% | smallest section %.2f%%"
			% [100. * worst_volume, 100. * maximum_roll_error, 100. * minimum_area]
		)
	)
	print(
		(
			"Minimum gap to bisector %.3f mm | smallest sampled face %.4f mm²"
			% [min_distance, minimum_face]
		)
	)
	return (
		worst_volume < .005
		and maximum_roll_error < .01
		and minimum_area > .85
		and min_distance > 0.
		and minimum_face > .001
	)


func _initialize():
	var arm := Arm.new(
		Motion.new(Seedpath.create(2857927792).child("person", "port/00"), 0).arm * 1000.
	)
	print("Completed check_elbow")
	quit(0 if verify(arm) else 1)
