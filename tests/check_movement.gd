extends SceneTree
const Activity := BTHumanoids.Activity
const Movement := BTHumanoids.Movement
const Motion := BTHumanoids.Motion
const Grip := Motion.Grip

var generator := BTHumanoids.new()
var world := Seedpath.create(2857927792)
var person := world.child("person", "port/11")


func _initialize():
	check_identity()
	check_contacts()
	check_transitions()
	check_pivot_stride()
	check_replay()
	check_interruption()
	check_handedness()
	print("Completed check_movement")
	quit()


func check_identity():
	var native := Movement.new(person)
	var other := world.child("person", "port/12")
	var copied := Movement.new(other, native.values)
	assert(Movement.valid(native.values) and Movement.valid({"bias": -1., "assurance": 1}))
	for bad in [{"bias": NAN}, {"stiffness": INF}, {"assurance": 1.01}, {"transfer": true}, {"unknown": 0.}]:
		assert(not Movement.valid(bad))
		assert(generator.generate_body(person, BTHumanoids.Form.GUIDES, BTHumanoids.Build.BALANCED,
			BTHumanoids.Pelvis.GENERATED, {}, bad) == null)
	assert(copied.values == native.values)
	assert(Movement.new(person).values == native.values)
	assert(Movement.new(other).values != native.values)
	assert(Movement.new(person, {"handedness": -1.}).preferred_hand() == "left")
	assert(Movement.new(person, {"handedness": 1.}).preferred_hand() == "right")
	var neutral := generator.generate_body(person, BTHumanoids.Form.GUIDES, BTHumanoids.Build.BALANCED,
		BTHumanoids.Pelvis.MALE, {}, Movement.PRESETS.Neutral)
	var directed := generator.generate_body(person, BTHumanoids.Form.GUIDES, BTHumanoids.Build.BALANCED,
		BTHumanoids.Pelvis.MALE, {}, Movement.PRESETS.Military)
	assert(neutral.rig.profile.measurements == directed.rig.profile.measurements)
	assert(neutral.rig.profile.values == directed.rig.profile.values)
	assert(neutral.rig.stride == directed.rig.stride and directed.rig.period < neutral.rig.period)
	var arm_change := 0.
	var chest_change := 0.
	for i in 30:
		var a := neutral.rig.walk(i / 30.)
		var b := directed.rig.walk(i / 30.)
		arm_change = maxf(arm_change, wrist_vector(a, 0).distance_to(wrist_vector(b, 0)))
		chest_change = maxf(chest_change, a.chest.z.distance_to(b.chest.z))
	assert(arm_change > .01 and chest_change > .01, "Directed carriage must differ at fixed anatomy")
	var restored := directed.rig.movement.values.duplicate()
	assert(directed.set_condition({"age_years": 69., "fatigue": .6}))
	assert(directed.rig.movement.values == restored)
	assert(directed.set_condition({}) and directed.rig.movement.values == restored)
	neutral.free()
	directed.free()


func task(rig: Motion) -> Activity:
	var plan := Activity.new(rig)
	assert(plan.idle(2.7, Vector3(.8, .87 * rig.height, -.68)))
	assert(plan.travel([.72, 1.12, 1.34, 1.08, .76], .27))
	assert(plan.turn(1.01))
	var target := Vector3(0., .43, -.445) * rig.height / 1.74
	assert(plan.pick_up(plan.end_frame.translated_local(target)))
	assert(plan.travel([.66, .85, .89, .65], -.23))
	assert(plan.place(plan.end_frame.translated_local(target)))
	assert(plan.idle(1.))
	return plan


func check_contacts():
	for build in Motion.TYPES.size():
		for pelvis in [BTHumanoids.Pelvis.MALE, BTHumanoids.Pelvis.FEMALE]:
			var edits := {}
			var sign := 1. if (build + pelvis) % 2 else -1.
			for key in Movement.KEYS:
				edits[key] = sign
			var rig := Motion.new(person, build, pelvis, {}, edits)
			var plan := task(rig)
			var held := false
			var marks: Array[float] = [0., plan.duration]
			for c in plan.clips:
				marks.append(c.start)
			for event in plan.events:
				marks.append(event.time)
			for i in ceili(plan.duration * 120.):
				marks.append(i / 120.)
			marks.sort()
			var planted := [{}, {}]
			for time in marks:
				var pose := plan.sample(time)
				check_pose(rig, pose, planted, time)
				held = held or pose.held
			assert(held and not plan.sample(plan.duration).held)
			assert(plan.sample(plan.duration).displacement.is_equal_approx(plan.end_frame))


func check_pose(rig: Motion, pose: Dictionary, planted: Array, time: float):
	var where := "%s / %s / %.4f s" % [rig.type, pose.action, time]
	assert(pose.displacement.is_finite() and pose.chest.is_finite(), where)
	var frame: Transform3D = pose.displacement * Transform3D(Activity.FLIP, Vector3.ZERO)
	for i in 2:
		var limb: Dictionary = pose.sides[i]
		assert(limb.scapula.is_finite() and limb.clavicle.is_finite() and limb.hand_basis.is_finite(), where)
		for span in [[limb.hip, limb.knee, rig.thigh], [limb.knee, limb.ankle, rig.shin],
				[limb.shoulder, limb.elbow, rig.arm * .535], [limb.elbow, limb.wrist, rig.arm * .465]]:
			assert(absf(span[0].distance_to(span[1]) - span[2]) < .0015, where)
		var active := {}
		for key in [&"heel", &"ball", &"toe"]:
			assert((pose.root * limb[key]).y >= -.002, where)
			if limb.planted and absf(limb[key].y - limb.support_y) < .000001:
				var point: Vector3 = frame * limb[key]
				active[key] = planted[i].get(key, point)
				assert(point.distance_to(active[key]) < .001, where + " / " + str(key))
		assert(not limb.planted or not active.is_empty(), where)
		planted[i] = active
		if pose.held:
			assert(limb.gesture == 0., where)
			var center := Activity.FLIP * Grip.center(i * 2. - 1., rig.height / 1.74)
			var goal: Vector3 = pose.prop_transform * center
			assert(goal.distance_to(frame * limb.hand) < .001, where)


func check_transitions():
	for build in Motion.TYPES.size():
		var preset: Dictionary = Movement.PRESETS.values()[build % Movement.PRESETS.size()]
		var rig := Motion.new(person, build, BTHumanoids.Pelvis.GENERATED, {}, preset)
		var target := Vector3(0., .43, -.445) * rig.height / 1.74
		var plan := Activity.new(rig)
		var direction := 1. if build % 2 else -1.
		assert(plan.pick_up(Transform3D(Basis.IDENTITY, target)))
		var turn := plan.duration
		assert(plan.turn(direction * PI))
		var walk := plan.duration
		assert(plan.travel([.78, .97, .83]))
		var lower := plan.duration
		assert(plan.place(plan.end_frame.translated_local(target)))
		assert(plan.turn(-direction * PI * .5))
		assert(plan.travel([.9, 1.1, .85]))
		# Eyes find the destination during the rise. Push off as the
		# trailing foot takes the weight, then sight the landing early.
		var lift := plan.sample(turn - .18)
		assert(lift.held and lift.look.z.x * direction > .25)
		assert(lift.chest.z.x * direction > .025)
		assert(plan.sample(turn + .22).pelvis.y > lift.pelvis.y)
		var midway := plan.sample(walk - .52)
		assert(plan.sample(walk - .10).chest.y.z > midway.chest.y.z + .025)
		assert(not plan.sample(walk + .06).sides[int(direction > 0.)].planted)
		assert(plan.sample(lower - .13).look.z.y < -.12)
		for i in range(1, plan.clips.size()):
			var seam: float = plan.clips[i].start
			var feet := [{}, {}]
			for frame in range(-48, 49):
				var t := seam + frame / 120.
				var pose := plan.sample(t)
				check_pose(rig, pose, feet, t)
				assert(pose.pelvis.is_equal_approx(plan.sample_legs(t).pelvis))
			var before := plan.sample(seam - .00001)
			var after := plan.sample(seam + .00001)
			assert(before.look.z.distance_to(after.look.z) < .001)
			for side in 2:
				for key in ["knee", "ankle", "elbow", "hand"]:
					assert(before.sides[side][key].distance_to(after.sides[side][key]) < .001)
		var cancel := turn - .18
		assert(plan.interrupt(cancel))
		assert(plan.sample(cancel) == lift)
		var resting := plan.sample(plan.duration)
		assert(resting.held and resting.look.z.is_equal_approx(Vector3.BACK))


func check_pivot_stride():
	var rig := Motion.new(person, BTHumanoids.Build.BALANCED)
	for angle in [PI, -1.25, PI * 1.5]:
		var plan := Activity.new(rig)
		assert(plan.turn(angle))
		var seam := plan.duration
		var heading := plan.end_frame.basis
		var land: Dictionary = plan.events.back()
		assert(plan.travel([2.6, 2., .82], .48))
		# The forward foot takes the weight before rotation finishes.
		var loaded := plan.sample(seam - .025)
		var foot: int = land.side
		var local: Vector3 = Activity.FLIP * loaded.sides[foot].ankle
		var point: Vector3 = loaded.displacement * local
		assert(loaded.sides[foot].planted and land.time < seam)
		assert(point.dot(-heading.z) > .12)
		assert(loaded.displacement.origin.dot(-heading.z) > .02)
		var walking := plan.sample(seam + .04)
		assert(walking.sides[foot].planted and not walking.sides[1-foot].planted)
		assert((walking.displacement * (Activity.FLIP * walking.sides[foot].ankle)).distance_to(point) < .001)
		var before := plan.sample(seam - .00001)
		var after := plan.sample(seam + .00001)
		assert(before.skull.distance_to(after.skull) < .001)
		for side in 2:
			assert(before.sides[side].wrist.distance_to(after.sides[side].wrist) < .001)
		assert(plan.interrupt(seam - .025))
		assert(plan.sample(seam - .025).displacement.is_equal_approx(loaded.displacement))
		var end := plan.sample(plan.duration)
		assert(end.displacement.is_equal_approx(plan.end_frame))
		assert(end.sides[0].planted and end.sides[1].planted)


func check_replay():
	# Exercise the same plan on visible assemblies and on a mixed character.
	for form in [BTHumanoids.Form.GUIDES, BTHumanoids.Form.SKELETON, BTHumanoids.Form.ROBOT, BTHumanoids.Form.HUMAN]:
		var body := generator.generate_body(person, form, BTHumanoids.Build.BALANCED, BTHumanoids.Pelvis.MALE,
			{}, Movement.PRESETS.Practiced)
		if form == BTHumanoids.Form.HUMAN:
			assert(body.set_limb("left_arm", "mechanical"))
		var plan := task(body.rig)
		var received := []
		var recorder := func(kind, side, time): received.append({"kind": kind, "side": side, "time": time})
		body.contact.connect(recorder)
		var schedules := [[1./30.], [1./60.], [1./120.], [.061, .019, .11, .007]]
		if form != BTHumanoids.Form.GUIDES:
			schedules = [[.24, .17, .31]]
		for steps in schedules:
			assert(body.follow(plan), body.last_error)
			received.clear()
			var index := 0
			var checkpoint := plan.duration * .83
			for t in [checkpoint, plan.duration]:
				while body.elapsed < t:
					body.advance(minf(t - body.elapsed, steps[index % steps.size()]))
					index += 1
				assert(body.pose == plan.sample(t))
			assert(received == plan.events)
			body.seek_time(checkpoint)
			assert(body.pose == plan.sample(checkpoint) and received == plan.events)
		body.contact.disconnect(recorder)
		body.free()


func check_interruption():
	var body := generator.generate_body(person, BTHumanoids.Form.GUIDES, BTHumanoids.Build.BALANCED,
		BTHumanoids.Pelvis.MALE, {}, Movement.PRESETS.Relaxed)
	var plan := task(body.rig)
	var pickup: Dictionary = plan.clips[3]
	var time: float = pickup.start + pickup.seconds * .30
	var reaching := plan.sample(time)
	assert(plan.interrupt(time, true))
	var interrupted := plan.sample(time)
	for side in 2:
		assert(reaching.sides[side].wrist.distance_to(interrupted.sides[side].wrist) < .00002)
	# An interrupted approach returns to a level gaze even when the
	# pickup started while the character was still turning.
	assert(plan.sample(plan.duration).look.z.is_equal_approx(Vector3.BACK))
	assert(body.follow(plan))
	body.seek_time(plan.duration)
	assert(not body.pose.has_prop and body.pose.sides[0].planted and body.pose.sides[1].planted)
	body.free()


func check_handedness():
	var body := generator.generate_body(person, BTHumanoids.Form.GUIDES, BTHumanoids.Build.BALANCED,
		BTHumanoids.Pelvis.MALE, {}, {"handedness": -1., "restlessness": .65})
	var plan := Activity.new(body.rig)
	assert(plan.idle(5.))
	assert(body.follow(plan))
	var sample_at := 0.
	var lift := 0.
	for i in 250:
		body.seek_time(i / 50.)
		var amount: float = body.pose.sides[1].gesture
		if amount > lift:
			lift = amount
			sample_at = i / 50.
	assert(lift > .4 and body.rig.movement.preferred_hand() == "left")
	body.seek_time(sample_at)
	assert(body.pose.sides[0].gesture == 0.)
	assert(body.set_limb("left_arm", "native", "missing"))
	body.seek_time(sample_at)
	assert(is_equal_approx(body.pose.sides[0].gesture, lift))
	assert(body.pose.sides[1].gesture == 0.)
	var hand: Vector3 = body.pose.sides[0].wrist
	assert(plan.interrupt(sample_at))
	body.seek_time(sample_at)
	assert(hand.distance_to(body.pose.sides[0].wrist) < .00002)
	assert(is_equal_approx(body.pose.sides[0].gesture, lift))
	body.seek_time(plan.duration)
	assert(is_zero_approx(body.pose.sides[0].gesture))
	assert(body.pose.sides[0].planted and body.pose.sides[1].planted)
	body.free()


func wrist_vector(pose: Dictionary, side: int) -> Vector3:
	return pose.sides[side].wrist - pose.sides[side].shoulder
