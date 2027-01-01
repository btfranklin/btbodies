extends SceneTree
const Route := preload("res://examples/route.gd")
const Motion := BTHumanoids.Motion
const Activity := BTHumanoids.Activity
const Grip := Motion.Grip
var received := []


func remember(kind: StringName, side: int, time: float):
	received.append({"kind": kind, "side": side, "time": time})


func check_replay(body: BTHumanoids.Body):
	var plan := Route.build(body.rig)
	assert(plan.clips.size() == 10)
	var parent := Node3D.new()
	parent.transform = Transform3D(Basis(Vector3.UP, -.52), Vector3(3., 1., -7.))
	parent.add_child(body)
	var start := parent.transform
	body.contact.connect(remember)
	for steps in [[1./30.], [.021, .043, .078, .11, .009]]:
		received.clear()
		assert(body.follow(plan))
		var index := 0
		for checkpoint in [1., 4., 7.5, 14., 17., 23., 28., 31., 36., plan.duration]:
			var t := minf(checkpoint, plan.duration)
			while body.elapsed < t:
				body.advance(minf(t - body.elapsed, steps[index % steps.size()]))
				index += 1
			var sample := plan.sample(t)
			assert(body.pose == sample)
			assert(body.transform == Transform3D.IDENTITY)
			var frame := start * body.displacement * body.figure.transform
			var hand: Vector3 = body.pose.sides[1].hand
			if sample.held:
				var grip := Grip.center(1., body.rig.height / 1.74)
				var goal := start * body.prop_transform * (Activity.FLIP * grip)
				assert((frame * hand).distance_to(goal) < .00001)
		assert(received == plan.events and not body.playing)
		body.seek_time(0.)
		body.seek_time(plan.duration)
		assert(received == plan.events and body.displacement.is_equal_approx(plan.end_frame))
	var owned := false
	var grips := 0
	var last := -1.
	for e in plan.events:
		assert(e.time >= last and e.time <= plan.duration)
		last = e.time
		if e.kind == &"grasp":
			assert(not owned)
			owned = true
			grips += 1
		elif e.kind == &"release":
			assert(owned)
			owned = false
	assert(grips == 1 and not owned)
	body.contact.disconnect(remember)
	parent.remove_child(body)
	parent.free()


func check_interrupt(rig: Motion):
	for task in ["Sit and stand", "Walk and run", "Ladder", "Stairs", "Carry case"]:
		for fraction in [.03, .27, .46, .71]:
			var plan := Route.build(rig, task)
			var t: float = plan.duration * fraction
			var pose := plan.sample(t)
			var earlier := plan.sample(t * .83)
			assert(plan.interrupt(t))
			for pair in [[earlier, plan.sample(t * .83)], [pose, plan.sample(t)]]:
				assert(pair[0].displacement.is_equal_approx(pair[1].displacement))
				for i in 2:
					for key in ["heel", "knee", "elbow", "wrist"]:
						assert(pair[0].sides[i][key].distance_to(pair[1].sides[i][key]) < .00002)
			var final := plan.sample(plan.duration)
			assert(final.sides[0].planted and final.sides[1].planted)
			assert(final.held == plan.holding)
			if plan.holding:
				var placed := plan.end_frame.translated_local(Vector3(0., .43, -.445) * (rig.height / 1.74))
				assert(plan.place(placed))
				assert(plan.events[-1].kind == &"release" and not plan.sample(plan.duration).held)
	for fraction in [.16, .43, .52]:
		var plan := Route.build(rig, "Carry case")
		var when: float = plan.clips[0].seconds * fraction
		assert(plan.interrupt(when, true))
		assert(plan.events.is_empty() and not plan.holding)
		for frame in 31:
			var sample := plan.sample(lerpf(when, plan.duration, frame / 30.))
			assert(not sample.held and not sample.has_prop)
		assert(plan.sample(plan.duration).sides[0].wrist.distance_to(plan.sample(0.).sides[0].wrist) < .00001)


func check_speed_limits(rig: Motion):
	var plan := Activity.new(rig)
	assert(not plan.travel([.099999994]) and not plan.travel([3.4000003]))
	assert(plan.travel([.1, 3.4]))
	var crate := plan.end_frame.translated_local(Vector3(0., .43, -.445) * (rig.height / 1.74))
	assert(plan.pick_up(crate))
	assert(not plan.travel([1.5000001]) and plan.travel([1.5]))


func check_targets(rig: Motion):
	var plan := Activity.new(rig)
	assert(not plan.travel([NAN]) and not plan.travel([6.]))
	assert(not plan.turn(INF) and not plan.idle(0.))
	assert(not plan.pick_up(Transform3D(Basis.IDENTITY, Vector3(0., .2, -2.))))
	assert(not plan.stairs(4, .38, .42) and not plan.sit(Transform3D.IDENTITY))
	assert(not plan.ladder([], 3) and plan.clips.is_empty())
	var f := Vector3(0., .43, -.445) * (rig.height / 1.74)
	assert(plan.pick_up(Transform3D(Basis.IDENTITY, f)))
	assert(not plan.pick_up(Transform3D(Basis.IDENTITY, f)))
	assert(plan.stairs(4, .16, .35))
	assert(plan.place(plan.end_frame.translated_local(f)))
	for i in 61:
		var c: Dictionary = plan.clips[1]
		var p := plan.sample(c.start + c.seconds * i / 60.)
		for side in 2:
			var goal: Vector3 = p.box + Grip.center(side * 2. - 1., rig.height / 1.74)
			assert(goal.distance_to(p.sides[side].hand) < .00001)


func check_supports(rig: Motion):
	var plan := Route.build(rig, "Full route", {
		"speed": 2.72, "turn": -86., "seat": .41, "rise": .18, "depth": .39, "rung": .285
	})
	var stance := [{}, {}]
	var airborne := false
	var planted_seat := false
	var on_ladder := false
	var roll := [false, false]
	for frame in ceili(plan.duration * 40.):
		var seconds := frame / 40.
		var c := plan.at(seconds)
		var p := plan.sample(seconds)
		var world: Transform3D = p.displacement * Transform3D(Activity.FLIP, Vector3.ZERO)
		if p.seated:
			assert(absf(p.pelvis.y - .108 * rig.height / 1.74 - .41) < .00001)
			planted_seat = true
		if p.action == &"run" and not p.sides[0].planted and not p.sides[1].planted:
			airborne = true
		for i in 2:
			var l: Dictionary = p.sides[i]
			var next := {}
			for key in ["heel", "ball", "toe"]:
				var point: Vector3 = p.root * l[key]
				if c.kind == &"stairs":
					var tread := roundi((point.z - rig.foot * (.5 - Motion.ANKLE_OFFSET)) / .39)
					var surface: float = c.path.anchors[clampi(tread, 0, 3)].origin.y
					assert(point.y >= surface - .00001)
				else:
					assert(point.y >= -.00001)
				if l.planted and absf(l[key].y - l.support_y) < .000001:
					var position: Vector3 = world * l[key]
					next[key] = stance[i].get(key, position)
					assert(next[key].distance_to(position) < .00002)
			stance[i] = next
			if l.planted:
				assert(not next.is_empty())
				roll[0] = roll[0] or (next.has("heel") and not next.has("toe"))
				roll[1] = roll[1] or (next.has("toe") and not next.has("heel"))
			if l.rung >= 0:
				var rung: Vector3 = c.bars[l.rung]
				var goal := rung + Vector3.RIGHT * (2 * i - 1) * rig.span * .54
				assert(goal.distance_to(p.root * l.hand) < .00001)
				assert(l.knee.z < rung.z)
				on_ladder = true
	assert(airborne and planted_seat and on_ladder and roll[0] and roll[1])


func check_turn(rig: Motion, angle: float, loaded: bool):
	var plan := Activity.new(rig)
	if loaded:
		assert(plan.pick_up(Transform3D(Basis.IDENTITY, Vector3(0., .43, -.445) * (rig.height / 1.74))))
	var start := plan.duration
	assert(plan.turn(angle))
	var expected := plan.end_frame
	assert(expected.is_equal_approx(Transform3D(Basis(Vector3.UP, angle), Vector3.ZERO)))
	var path: Activity.Steps = plan.clips.back().path
	var lead := int(angle > 0.)
	var pairs := 2 if absf(angle) > PI else 1
	assert(path.events.size() == 4 * pairs)
	for i in path.events.size():
		var event: Dictionary = path.events[i]
		assert(event.kind == (&"plant" if i % 2 else &"toe_off"))
		assert(event.side == (lead if i % 4 < 2 else 1 - lead))
		assert(i == 0 or event.time > path.events[i - 1].time)
	var looking := plan.sample(start + .22 * path.duration / pairs)
	assert(looking.look.z.x * angle > 0. and looking.chest.z.x * angle > 0.)
	# The pelvis opens over the standing leg while the lead foot swings.
	for pair in pairs:
		var frame := path.anchors[pair]
		var opening := plan.sample(start + path.duration * (pair + .25) / pairs)
		var arc: Transform3D = frame.inverse() * opening.root
		var rear: Dictionary = opening.sides[1 - lead]
		var front: Dictionary = opening.sides[lead]
		assert(rear.planted and not front.planted)
		assert(arc.basis.z.x * angle > 0. and arc.origin.z < 0.)
		var initial := plan.sample(start + path.duration * pair / pairs)
		var rear_travel: Vector3 = arc * rear.hip - initial.sides[1 - lead].hip
		var front_travel: Vector3 = arc * front.hip - initial.sides[lead].hip
		assert(rear_travel.slide(Vector3.UP).length() < front_travel.slide(Vector3.UP).length())
		for key in ["heel", "toe"]:
			var anchor: Vector3 = initial.root * initial.sides[1 - lead][key]
			assert(anchor.distance_to(opening.root * rear[key]) < .00002)
	var anchors := [{}, {}]
	var previous := 0.
	for j in 121 * pairs:
		var t := path.duration * j / (121 * pairs - 1)
		var p := plan.sample(start + t)
		var heading: float = atan2(p.root.basis.z.x, p.root.basis.z.z)
		var change := angle_difference(previous, heading)
		assert(change * signf(angle) >= -.00001 and absf(change) < .06)
		previous = heading
		assert(p.sides[0].planted or p.sides[1].planted)
		assert(p.sides[0].ankle.distance_to(p.sides[1].ankle) > rig.track * .90)
		for i in 2:
			var leg: Dictionary = p.sides[i]
			assert(leg.heel.y >= -.00001 and leg.toe.y >= -.00001)
			var contact := {}
			for key in ["heel", "toe"]:
				if leg.planted and absf(leg[key].y) < .000001:
					var point: Vector3 = p.root * leg[key]
					contact[key] = anchors[i].get(key, point)
					assert(point.distance_to(contact[key]) < .00002)
			assert(leg.planted == (not contact.is_empty()))
			anchors[i] = contact
			if loaded:
				var grip: Vector3 = p.box + Grip.center(i * 2. - 1., rig.height / 1.74)
				assert(p.held and leg.hand.distance_to(grip) < .00001)
	assert(plan.sample(plan.duration).displacement.is_equal_approx(expected))


func _initialize():
	for build in [4, 5]:
		var person := Seedpath.create(2857927792).child("person", "port/%02d" % build)
		var body := BTHumanoids.new().generate_body(person, BTHumanoids.Form.GUIDES, build)
		check_supports(body.rig)
		check_targets(body.rig)
		check_speed_limits(body.rig)
		for angle in [-TAU, -PI, -.45, PI / 2., PI, TAU]:
			check_turn(body.rig, angle, build == 5)
		check_interrupt(body.rig)
		check_replay(body)
		body.free()
	print("Completed check_activity")
	quit()
