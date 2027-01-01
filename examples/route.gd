extends RefCounted
## Reproducible route shared by the workshop, films and measurements.
const TASKS := ["Full route", "Idle and look", "Walk and run", "Turn", "Carry case", "Sit and stand", "Stairs", "Ladder"]
const DEFAULTS := {"speed": 2.35, "turn": 72., "gaze": .8, "seat": .44, "rise": .155, "depth": .35, "rung": .26, "reach": 0.}


static func build(rig: BTHumanoids.Motion, task := "Full route", settings := {}) -> BTHumanoids.Activity:
	var v := DEFAULTS.duplicate()
	v.merge(settings, true)
	var route := BTHumanoids.Activity.new(rig)
	var all := task == TASKS[0]
	var unit := rig.height / 1.74
	var speed := rig.stride / rig.period
	var angle := deg_to_rad(v.turn)
	if all or task == TASKS[1]:
		route.idle(3.65, Vector3(v.gaze, .87 * rig.height, -.68))
	if all or task == TASKS[3]:
		if absf(angle) > .001:
			route.turn(angle)
		else:
			route.idle(1.)
	if all or task == TASKS[2]:
		var peak := float(v.speed)
		route.travel([speed * .72, speed, (speed + peak) * .5, peak, peak, peak,
			peak, (speed + peak) * .5, speed, speed * .68], -.72 * angle)
	if all or task == TASKS[4]:
		var target := Vector3(0., .43, -.445 - v.reach) * unit
		route.pick_up(route.end_frame.translated_local(target))
		route.travel([speed * .57, speed * .75, speed * .78, speed * .58], .24)
		route.place(route.end_frame.translated_local(target))
	if all or task == TASKS[5]:
		route.sit(route.end_frame.translated_local(Vector3(0., v.seat, rig.legs * .433)))
	if all or task == TASKS[6]:
		var depth := maxf(v.depth, rig.foot + .005)
		route.stairs(3, v.rise, depth)
		route.stairs(3, -v.rise, depth)
	if all or task == TASKS[7]:
		var bars: Array[Transform3D] = []
		for i in range(1, 13):
			bars.append(route.end_frame.translated_local(Vector3(0., i * v.rung, -rig.height * .224)))
		route.ladder(bars, 3)
	return route
