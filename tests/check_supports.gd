extends SceneTree
const Course := preload("res://examples/gangway/course.gd")
const Activity := BTHumanoids.Activity
const UP := Vector3.UP
const WORLD := 2857927792
var contacts := []
var losses := []


func flat(t: float) -> Array:
	return [{"id": "plate", "frame": Transform3D(Basis.IDENTITY, Vector3.RIGHT * t * .4), "size": Vector2(8., 16.)}]


func _capture(kind: StringName, side: int, time: float):
	contacts.append([kind, side, time])


func _lost(socket: String, prop: Variant):
	losses.append([socket, prop])


func crossing(b: BTHumanoids.Body):
	var course := Course.new(b.rig)
	var plan := course.plan
	assert(plan.supports, plan.last_error)
	assert(b.follow(plan))
	var seam: float = course.marks.seam
	var center := plan.sample(seam)
	assert(center.sides[0].support == "deck" and center.sides[1].support == "ramp")
	var start := Transform3D(Basis(UP, .67), Vector3(3., 1., -8.))
	var planted := [{}, {}]
	for frame in 121:
		var time := seam - .5 + frame / 120.
		var p := plan.sample(time)
		assert(p.held and p.displacement.is_finite() and p.prop_transform.is_finite())
		var surfaces := course.surfaces(time)
		var deck: Transform3D = surfaces[2].frame
		var parent := start * deck
		var under_deck: Transform3D = parent.inverse() * start * p.displacement
		for i in 2:
			var leg: Dictionary = p.sides[i]
			assert(leg.planted and leg.grip_error < .001 and not leg.rail)
			var pivot: Vector3 = Activity.FLIP * leg.pivot
			var world: Vector3 = start * (p.displacement * pivot)
			assert(world.distance_to(parent * (under_deck * pivot)) < .00001)
			var support: Transform3D = surfaces[2-i].frame
			var point: Vector3 = support.inverse() * (p.displacement * pivot)
			var key := "toe" if leg.pivot == leg.toe else "heel"
			assert(absf(point.y) < .001)
			if planted[i].has(key):
				assert(point.distance_to(planted[i][key]) < .001)
			planted[i][key] = point
	for level in [BTHumanoids.Detail.CLOSE, BTHumanoids.Detail.MEDIUM, BTHumanoids.Detail.FAR]:
		b.set_detail(level)
		b.seek_time(seam)
		assert(b.pose.sides[0].ankle == center.sides[0].ankle)
	assert(plan.sample(course.marks.brake).balance > .99)
	var release: float = course.marks.release
	assert(plan.sample(release - .001).held and not plan.sample(release + .001).held)
	var resting := plan.sample(release)
	assert(not resting.held)
	for event in plan.events:
		if event.kind == &"grasp":
			assert(not plan.sample(event.time - .000001).held and plan.sample(event.time).held)
	assert(course.case_at(release, resting).origin.distance_to(resting.prop_transform.origin) < .001)
	var rail := plan.sample(course.marks.rail)
	assert(rail.sides[1].rail and rail.sides[1].grip_error < .001)
	var expected := []
	for event in plan.events:
		expected.append([event.kind, event.side, event.time])
	b.contact.connect(_capture)
	for intervals in [[1./30.], [1./60.], [1./120.], [.19,.04,.73,1.13]]:
		contacts.clear()
		b.seek_time(0.)
		var k := 0
		while b.elapsed < plan.duration:
			b.advance(intervals[k % intervals.size()])
			k += 1
		assert(contacts == expected)
		b.seek_time(release - .01)
		assert(b.pose.held)
		b.seek_time(release + .01)
		assert(not b.pose.held and contacts == expected)
	b.contact.disconnect(_capture)
	var unloaded := Course.new(b.rig, true, true, false)
	assert(b.set_limb("right_arm", "native", "missing"))
	assert(b.follow(unloaded.plan))
	b.seek_time(unloaded.marks.rail)
	assert(b.pose.sides[1].rail and not b.pose.sides[0].rail)
	assert(not b.follow(plan) and b.activity == unloaded.plan)
	assert(b.set_limb("right_arm", "native"))
	var open := Course.new(b.rig, true, false, false)
	var brace := open.plan.sample(open.marks.rail)
	assert(brace.balance > .99 and not brace.sides[1].rail)


func obstruction(rig: BTHumanoids.Motion, width: float, loaded: bool) -> bool:
	var plan := Activity.new(rig)
	if loaded:
		assert(plan.pick_up(Transform3D(Basis.IDENTITY, Vector3(0., .43, -.445) * (rig.height / 1.74))))
	assert(plan.turn(PI / 2.))
	return plan.ground(func(_t):
		return [{"id":"landing", "frame": Transform3D.IDENTITY, "size":Vector2(4.,4.),
			"obstacles":[AABB(Vector3(-1., .4, -width - .15), Vector3(2., .9, .15))]}])


func hazards(b: BTHumanoids.Body):
	assert(obstruction(b.rig, .37, false))
	assert(not obstruction(b.rig, .37, true))
	assert(obstruction(b.rig, .80, true))
	for trial in [Course.Trial.NARROW, Course.Trial.WIDE]:
		for carry in [true, false]:
			var turn := Course.new(b.rig, true, true, carry, trial)
			assert(turn.plan.supports, turn.plan.last_error)
			var blocked: bool = carry and trial == Course.Trial.NARROW
			assert(turn.blocked.is_empty() != blocked)
			assert(turn.plan.sample(turn.plan.duration).held == blocked)
	var lost := Course.new(b.rig, true, true, true, Course.Trial.LOST_DECK)
	var last := lost.plan.sample(lost.plan.duration)
	assert(last.held and last.support_lost and lost.plan.holding)
	assert(lost.plan.end_frame.is_equal_approx(last.displacement))
	var distant := Course.new(b.rig, true, true, false, Course.Trial.DISTANT_RAIL)
	var brace := distant.plan.sample(distant.marks.rail)
	assert(brace.balance > .99 and not brace.sides[0].rail and not brace.sides[1].rail)
	var plan := Activity.new(b.rig)
	assert(plan.travel([.8, .8, .8]))
	var before := plan.sample(.8)
	for bad in [
		func(_t): return null,
		func(_t): return [{"id":"bad", "size":Vector2.ONE, "frame":Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*2.), Vector3.ZERO)}],
		func(_t): return [{"id":"short", "size":Vector2(3., .55), "frame":Transform3D.IDENTITY}],
		func(t): return [] if t > .5 and t < .9 else flat(t),
	]:
		assert(not plan.ground(bad))
		assert(plan.sample(.8) == before and not plan.last_error.is_empty())
	assert(plan.ground(flat))
	var p := plan.sample(.8)
	assert(absf(p.displacement.origin.x - before.displacement.origin.x - .32) < .0001)
	assert(p.balance < .01)
	var loss := Activity.new(b.rig)
	assert(loss.pick_up(Transform3D(Basis.IDENTITY, Vector3(0., .43, -.445) * (b.rig.height / 1.74))))
	assert(loss.idle(2.))
	assert(loss.ground(func(t): return flat(t) if t < 3. else []))
	assert(loss.duration < 3. and loss.duration > 2.95)
	b.support_lost.connect(_lost)
	assert(b.follow(loss))
	b.advance(5.)
	b.advance(2.)
	assert(losses.size() == 1 and losses[0] == ["ground", b.prop_transform])
	b.seek_time(loss.duration)
	assert(losses.size() == 1 and b.pose.support_lost)
	b.support_lost.disconnect(_lost)


func terrain(rig: BTHumanoids.Motion):
	var plan := Activity.new(rig)
	assert(plan.stairs(4, .10, .36))
	var steps := []
	for j in 5:
		var pos := Vector3(0., [0., .07, .20, .31, .40][j], -.36 * j - .06)
		steps.append({"id":"riser%d" % j, "size":Vector2(1.,.36), "frame":Transform3D(Basis.IDENTITY, pos)})
	assert(plan.ground(func(_t): return steps), plan.last_error)
	assert(is_equal_approx(plan.sample(plan.duration).displacement.origin.y, .4))
	var walk := Activity.new(rig)
	assert(walk.travel([.9, .9, .9]))
	var curb := AABB(Vector3(-.4, 0., -.48), Vector3(.8, .09, .06))
	var plane := {"id":"road", "size":Vector2(2.,5.), "frame": Transform3D.IDENTITY, "obstacles":[curb]}
	assert(walk.ground(func(_t): return [plane]), walk.last_error)
	var over := 0
	for j in 301:
		var p := walk.sample(walk.duration * j / 300.)
		for l in p.sides:
			for x in [l.heel, l.ball, l.toe]:
				var point: Vector3 = p.displacement * (Activity.FLIP * x)
				if point.z <= curb.end.z and point.z >= curb.position.z:
					over += 1
					assert(point.y > curb.end.y, str(point))
	assert(over > 0)


func more_trials(b: BTHumanoids.Body):
	for carry in [true, false]:
		var yard := Course.new(b.rig, true, true, carry, Course.Trial.YARD)
		assert(yard.plan.supports, yard.plan.last_error)
		var seen := {}
		for j in 300:
			var p := yard.plan.sample(j * yard.plan.duration / 300.)
			assert(p.displacement.is_finite())
			for foot in p.sides:
				seen[foot.support] = true
		for name in ["step_1", "step_2", "step_3", "step_4", "step_5", "deck"]:
			assert(seen.has(name))
	var drill := Course.new(b.rig, true, true, true, Course.Trial.DRILL)
	assert(drill.plan.supports)
	assert(drill.plan.sample(drill.marks.rail).balance > .99)
	assert(Course.drill_state(0.) == "Braced")
	assert(Course.drill_state(4.18) == "Sheltering")
	assert(Course.drill_state(4.3) == "Braced")
	assert(Course.drill_state(7.59) == "Sheltering" and Course.drill_state(7.61) == "Clear")


func split_stance(rig: BTHumanoids.Motion):
	var plan := Activity.new(rig)
	assert(plan.idle(2.))
	var floor_tiles := func(t: float):
		var shift := Vector3.RIGHT * (t + .5)
		return [{"id":"west", "size":Vector2(1., 2.), "frame":Transform3D(Basis.IDENTITY, Vector3.LEFT * .5)},
			{"id":"east", "size":Vector2(1., 2.), "frame":Transform3D(Basis.IDENTITY, shift)}]
	assert(not plan.ground(floor_tiles) and plan.last_error.contains("reach"))
	assert(plan.ground(flat))


func profiles():
	for i in 6:
		var person := Seedpath.create(WORLD).child("person", "port/%02d" % i)
		for preset in [1, 2]:
			var edits := preload("profile_limits.gd").sample(-1. if preset == 1 else 1.)
			var rig := BTHumanoids.Motion.new(person, i, preset, edits)
			var route := Course.new(rig)
			assert(route.plan.supports, route.plan.last_error)
			assert(route.plan.sample(route.marks.seam).held)
			assert(not route.plan.sample(route.marks.release).held)
			for t in route.marks.values():
				var p := route.plan.sample(t)
				for leg in p.sides:
					assert(leg.knee.is_finite() and leg.elbow.is_finite())
					assert(absf(leg.hip.distance_to(leg.knee) - rig.thigh) < .001)


func brace_pose(rig: BTHumanoids.Motion, acceleration: Vector3, cue: float) -> Dictionary:
	var plan := Activity.new(rig)
	assert(plan.idle(2.))
	var deck := func(t: float):
		var frame := Transform3D(Basis.IDENTITY, acceleration * (.5 * t * t))
		return [{"id": "deck", "size": Vector2(3., 4.), "frame": frame, "brace": cue}]
	assert(plan.ground(deck), plan.last_error)
	return plan.sample(1.)


func directional_brace(rig: BTHumanoids.Motion):
	var rest := brace_pose(rig, Vector3.ZERO, 0.)
	var ready := brace_pose(rig, Vector3.ZERO, 1.)
	assert(ready.balance > .99 and ready.pelvis.y < rest.pelvis.y)
	assert(ready.pelvis.slide(UP).is_equal_approx(rest.pelvis.slide(UP)))
	for axis in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var p := brace_pose(rig, axis * 2., 1.)
		# Measure the reaction over the new base of support.
		var center: Vector3 = (p.sides[0].ankle + p.sides[1].ankle) * .5
		var offset := center.slide(UP)
		var shift: Vector3 = Activity.FLIP * (p.pelvis - rest.pelvis - offset)
		var lean: Vector3 = Activity.FLIP * (p.skull - rest.skull - offset)
		assert(shift.dot(axis) > absf(shift.y) and lean.dot(axis) > shift.dot(axis))
		assert(p.sides[0].planted and p.sides[1].planted)
		if axis.x != 0.:
			var counter := int(axis.x > 0.)
			var hand: Vector3 = p.sides[counter].hand - p.sides[counter].shoulder
			var other: Vector3 = p.sides[1 - counter].hand - p.sides[1 - counter].shoulder
			assert(absf(hand.x) > absf(other.x))


func stop_trial(rig: BTHumanoids.Motion, direction: Vector3, speed: float, load: bool,
		width := 3., obstacles := [], warning := false) -> float:
	var plan := Activity.new(rig)
	if load:
		assert(plan.pick_up(Transform3D(Basis.IDENTITY, Vector3(0., .43, -.445) * (rig.height / 1.74))))
	var start := plan.duration
	assert(plan.idle(2.7))
	var deck := func(t: float):
		# Brake uniformly from 0.8 to 1.2 seconds, then hold position.
		var time := minf(t - start, 1.2)
		var delta := speed * (start + time - maxf(0., time - .8) ** 2 / .8)
		var frame := Transform3D(Basis.IDENTITY, direction * delta)
		return [{"id":"deck", "size":Vector2(width, 4.), "frame":frame, "obstacles":obstacles,
			"brace":1. if warning and time >= .55 and time < 1.2 else 0.}]
	assert(plan.ground(deck), plan.last_error)
	var steps := plan.events.filter(func(e): return e.time >= start)
	if steps.is_empty():
		for j in 81:
			var pose := plan.sample(start + j / 30.)
			assert(pose.sides[0].planted and pose.sides[1].planted)
		return 0.
	assert(steps.size() == 4)
	var side: int = steps[0].side
	for j in 4:
		var e: Dictionary = steps[j]
		assert(e.side == side and e.kind == (&"toe_off" if j % 2 == 0 else &"plant"))
		assert(j == 0 or e.time > steps[j-1].time)
		assert(plan.sample(e.time).sides[side].planted == (j % 2 == 1))
	assert((steps[1].time < start + .8) if warning else (steps[0].time >= start + .8))
	var rest := plan.sample(start)
	var landed := plan.sample(steps[1].time)
	var offset: Vector3 = Activity.FLIP * (landed.sides[side].heel - rest.sides[side].heel)
	assert(offset.dot(direction) > .06)
	if direction.x != 0.:
		assert(side == int(direction.x < 0.))
	var high := 0.
	for j in 325:
		var t := start + j / 120.
		var pose := plan.sample(t)
		var foot: Dictionary = pose.sides[side]
		var fixed: Dictionary = pose.sides[1-side]
		assert(fixed.planted and fixed.heel.distance_to(rest.sides[1-side].heel) < .0001)
		assert(foot.heel.y > -.0001 and foot.toe.y > -.0001)
		if foot.planted:
			var target := landed if t >= steps[1].time and t < steps[2].time else rest
			assert(foot.heel.distance_to(target.sides[side].heel) < .0001)
		else:
			high = maxf(high, minf(foot.heel.y, foot.toe.y))
		if load:
			assert(pose.held and fixed.grip_error < .001 and foot.grip_error < .001)
	assert(high > .025)
	assert(plan.sample(steps[1].time).sides[side].ankle == landed.sides[side].ankle)
	return offset.dot(direction)


func recovery_steps(rig: BTHumanoids.Motion):
	var normal := stop_trial(rig, Vector3.RIGHT, .85, false)
	var loaded := stop_trial(rig, Vector3.RIGHT, .85, true)
	assert(loaded > normal and normal > .12)
	assert(stop_trial(rig, Vector3.LEFT, 1.6, false) > normal)
	assert(stop_trial(rig, Vector3.FORWARD, 1.6, true) > loaded)
	assert(stop_trial(rig, Vector3.BACK, .85, false, 3., [], true) > .12)
	assert(stop_trial(rig, Vector3.RIGHT, .14, false) == 0.)
	assert(stop_trial(rig, Vector3.RIGHT, .85, false, rig.track + .14) == 0.)
	var shortened := stop_trial(rig, Vector3.RIGHT, .85, false, rig.track + .09 + 1.2 * normal)
	assert(shortened > .06 and shortened < normal)
	var beam := AABB(Vector3(rig.track * .5 + .075, 0., -.4), Vector3(.015, .08, .8))
	assert(stop_trial(rig, Vector3.RIGHT, .85, true, 3., [beam]) == 0.)


func pause_steps(rig: BTHumanoids.Motion):
	var plan := Activity.new(rig)
	assert(plan.travel([.8, .8, .8, .8], 0., 2, 3.))
	var start: float = plan.clips[0].path.pause_at
	var route_end := plan.end_frame
	var count := plan.events.size()
	assert(plan.ground(func(t: float):
		var slide := .34 * smoothstep(start + .75, start + 1.40, t)
		return [{"id":"floor", "frame":Transform3D(Basis.IDENTITY, Vector3.RIGHT * slide),
			"size":Vector2(4., 12.), "brace":smoothstep(start + .36, start + .58, t) * smoothstep(start + 1.65, start + 1.42, t)}]))
	assert(plan.end_frame == route_end and plan.events.size() == count + 4)
	var previous := -1.
	for e in plan.events:
		assert(e.time > previous)
		previous = e.time
		if start < e.time and e.time < start + 3.:
			assert(plan.sample(e.time).sides[e.side].planted == (e.kind == &"plant"))


func pivot_on_deck(rig: BTHumanoids.Motion):
	var plan := Activity.new(rig)
	assert(plan.turn(PI))
	var deck := func(t: float):
		var frame := Transform3D(Basis(Vector3.BACK, .09 * sin(4. * t)), Vector3.RIGHT * .23 * t)
		return [{"id":"deck", "size":Vector2(3., 4.), "frame":frame}]
	assert(plan.ground(deck), plan.last_error)
	var path: Activity.Steps = plan.clips[0].path
	var start := plan.sample(0.)
	var end := plan.sample(plan.duration)
	var toe: Vector3 = start.displacement * (Activity.FLIP * start.sides[0].toe)
	var rear_heel: Vector3 = start.displacement * (Activity.FLIP * start.sides[0].heel)
	var last: Transform3D = deck.call(plan.duration)[0].frame
	var heel: Vector3 = last.inverse() * (end.displacement * (Activity.FLIP * end.sides[1].heel))
	var front_toe: Vector3 = last.inverse() * (end.displacement * (Activity.FLIP * end.sides[1].toe))
	for j in 121:
		var t := plan.duration * j / 120.
		var p := plan.sample(t)
		var frame: Transform3D = deck.call(t)[0].frame
		var local: Transform3D = frame.inverse() * p.displacement * Transform3D(Activity.FLIP, Vector3.ZERO)
		if t <= plan.duration * .25:
			assert(rear_heel.distance_to(local * p.sides[0].heel) < .001)
		if t < path.swings[0][0].start:
			assert(p.sides[0].support == "deck" and toe.distance_to(local * p.sides[0].toe) < .001)
		if t >= path.swings[1][0].end:
			assert(p.sides[1].support == "deck" and heel.distance_to(local * p.sides[1].heel) < .001)
			assert(front_toe.distance_to(local * p.sides[1].toe) < .001)
		assert(p.sides[0].planted or p.sides[1].planted)


func step_out_on_deck(rig: BTHumanoids.Motion):
	var plan := Activity.new(rig)
	assert(plan.turn(-PI * .5))
	var seam := plan.duration
	var side: int = plan.events.back().side
	assert(plan.travel([.86, .94, .82], -.35))
	assert(plan.ground(flat), plan.last_error)
	var anchor := Vector3.ZERO
	for j in range(-6, 19):
		var t := seam + j / 120.
		var p := plan.sample(t)
		var leg: Dictionary = p.sides[side]
		var foot: Vector3 = p.displacement * (Activity.FLIP * leg.heel)
		var local: Vector3 = flat(t)[0].frame.inverse() * foot
		if j == -6:
			anchor = local
		assert(leg.planted and leg.support == "plate")
		assert(anchor.distance_to(local) < .001)


func _initialize():
	var body := BTHumanoids.new().generate_body(Seedpath.create(WORLD).child("person", "port/00"),
		BTHumanoids.Form.GUIDES, BTHumanoids.Build.BALANCED)
	hazards(body)
	split_stance(body.rig)
	directional_brace(body.rig)
	recovery_steps(body.rig)
	pause_steps(body.rig)
	pivot_on_deck(body.rig)
	step_out_on_deck(body.rig)
	profiles()
	terrain(body.rig)
	crossing(body)
	more_trials(body)
	body.free()
	print("Completed check_supports")
	quit()
