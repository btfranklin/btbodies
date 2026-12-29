extends SceneTree
const Course := preload("res://examples/gangway/course.gd")
const Activity := BTBodies.Activity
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


func crossing(b: BTBodies.Body):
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
	for level in [BTBodies.Detail.CLOSE, BTBodies.Detail.MEDIUM, BTBodies.Detail.FAR]:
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


func obstruction(rig: BTBodies.Motion, width: float, loaded: bool) -> bool:
	var plan := Activity.new(rig)
	if loaded:
		assert(plan.pick_up(Transform3D(Basis.IDENTITY, Vector3(0., .43, -.445) * (rig.height / 1.74))))
	assert(plan.turn(PI / 2.))
	return plan.ground(func(_t):
		return [{"id":"landing", "frame": Transform3D.IDENTITY, "size":Vector2(4.,4.),
			"obstacles":[AABB(Vector3(-1., .4, -width - .15), Vector3(2., .9, .15))]}])


func hazards(b: BTBodies.Body):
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


func terrain(rig: BTBodies.Motion):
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


func more_trials(b: BTBodies.Body):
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


func split_stance(rig: BTBodies.Motion):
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
			var rig := BTBodies.Motion.new(person, i, preset, edits)
			var route := Course.new(rig)
			assert(route.plan.supports, route.plan.last_error)
			assert(route.plan.sample(route.marks.seam).held)
			assert(not route.plan.sample(route.marks.release).held)
			for t in route.marks.values():
				var p := route.plan.sample(t)
				for leg in p.sides:
					assert(leg.knee.is_finite() and leg.elbow.is_finite())
					assert(absf(leg.hip.distance_to(leg.knee) - rig.thigh) < .001)


func brace_pose(rig: BTBodies.Motion, acceleration: Vector3, cue: float) -> Dictionary:
	var plan := Activity.new(rig)
	assert(plan.idle(2.))
	var deck := func(t: float):
		var frame := Transform3D(Basis.IDENTITY, acceleration * (.5 * t * t))
		return [{"id": "deck", "size": Vector2(3., 4.), "frame": frame, "brace": cue}]
	assert(plan.ground(deck), plan.last_error)
	return plan.sample(1.)


func directional_brace(rig: BTBodies.Motion):
	var rest := brace_pose(rig, Vector3.ZERO, 0.)
	var ready := brace_pose(rig, Vector3.ZERO, 1.)
	assert(ready.balance > .99 and ready.pelvis.y < rest.pelvis.y)
	assert(ready.pelvis.slide(UP).is_equal_approx(rest.pelvis.slide(UP)))
	for axis in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var p := brace_pose(rig, axis * 2., 1.)
		var shift: Vector3 = Activity.FLIP * (p.pelvis - rest.pelvis)
		var lean: Vector3 = Activity.FLIP * (p.skull - rest.skull)
		assert(shift.dot(axis) > absf(shift.y) and lean.dot(axis) > shift.dot(axis))
		assert(p.sides[0].planted and p.sides[1].planted)
		if axis.x != 0.:
			var counter := int(axis.x > 0.)
			var hand: Vector3 = p.sides[counter].hand - p.sides[counter].shoulder
			var other: Vector3 = p.sides[1 - counter].hand - p.sides[1 - counter].shoulder
			assert(absf(hand.x) > absf(other.x))


func pivot_on_deck(rig: BTBodies.Motion):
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
	var last: Transform3D = deck.call(plan.duration)[0].frame
	var heel: Vector3 = last.inverse() * (end.displacement * (Activity.FLIP * end.sides[1].heel))
	for j in 121:
		var t := plan.duration * j / 120.
		var p := plan.sample(t)
		var frame: Transform3D = deck.call(t)[0].frame
		var local: Transform3D = frame.inverse() * p.displacement * Transform3D(Activity.FLIP, Vector3.ZERO)
		if t < path.swings[0][0].start:
			assert(p.sides[0].support == "deck" and toe.distance_to(local * p.sides[0].toe) < .001)
		if t >= path.swings[1][0].end:
			assert(p.sides[1].support == "deck" and heel.distance_to(local * p.sides[1].heel) < .001)
		assert(p.sides[0].planted or p.sides[1].planted)


func _initialize():
	var body := BTBodies.new().generate(Seedpath.create(WORLD).child("person", "port/00"),
		BTBodies.Form.GUIDES, BTBodies.Build.BALANCED)
	hazards(body)
	split_stance(body.rig)
	directional_brace(body.rig)
	pivot_on_deck(body.rig)
	profiles()
	terrain(body.rig)
	crossing(body)
	more_trials(body)
	body.free()
	print("Completed check_supports")
	quit()
