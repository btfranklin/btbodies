extends RefCounted
## The common route for comparing movement at the same task targets.


static func build(rig: BTHumanoids.Motion) -> BTHumanoids.Activity:
	var plan := BTHumanoids.Activity.new(rig)
	var case_position := Vector3(0., .43, -.445) * (rig.height / 1.74)
	plan.idle(7., Vector3(.8, rig.height * .87, -1.2))
	plan.travel([.72, 1., 1.12, 1.12, 1.4, 1.57, 1.57, 1.28, .8])
	plan.turn(deg_to_rad(72))
	plan.idle(.7)
	plan.pick_up(plan.end_frame.translated_local(case_position))
	plan.travel([.77, .95, 1., .82, .62], -.18)
	plan.place(plan.end_frame.translated_local(case_position))
	plan.idle(maxf(.7, 30. - plan.duration), plan.end_frame * Vector3(-.55, rig.height * .87, -.9))
	return plan
