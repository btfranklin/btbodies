extends SceneTree
const Condition := BTHumanoids.Condition
const Course := preload("res://examples/gangway/course.gd")
var generator := BTHumanoids.new()
var person := Seedpath.create(2857927792).child("person", "port/11")


func _initialize():
	check_timeline()
	check_profiles()
	check_service()
	check_machine_refit()
	check_route()
	check_refit()
	print("Completed check_condition")
	quit()


func check_timeline():
	var initial := {"age_years": 15., "fatigue": .2}
	var events := [
		{"time": 1., "duration": 4., "fatigue": 1., "effort": .8, "age_years": 92.},
		{"time": 3., "duration": 2., "fatigue": 0., "limbs": {"left_arm": {"injury": .9}}},
		{"time": 3., "age_years": 70., "limbs": {"left_arm": {"joint": "hand"}}},
		{"time": 3., "age_years": 71.},
	]
	var track := Condition.new(initial, events)
	assert(track.error == "")
	events.clear()
	initial.clear()
	var result := track.sample(4.)
	assert(is_equal_approx(result.fatigue, .3) and is_equal_approx(result.effort, .6))
	assert(result.limbs.left_arm == {"joint": "hand", "injury": .45})
	assert(track.sample(3.).age_years == 71. and track.sample(2.).age_years == 85.)
	assert(track.sample(0.).age_years == 15.)
	assert(Condition.new({"age_years": 4.}).sample(0.).age_years == 6.)
	for hz in [30, 60, 120]:
		for i in 4 * hz:
			track.sample(float(i) / hz)
		assert(track.sample(4.) == result)
	assert(track.sample(9.).fatigue == 0.)
	result.limbs.clear()
	assert(track.sample(4.).limbs.left_arm.injury == .45)
	for bad in [[{"time": 2.}, {"time": 1.}], [{"time": INF}], [{"time": 2., "duration": -1.}],
			[{"time": 0., "limbs": {"left_arm": {"joint": "foot"}}}], [{"time": 0., "training": NAN}]]:
		assert(not Condition.new({}, bad).error.is_empty())


func check_profiles():
	for build in 6:
		for pelvis in [BTHumanoids.Pelvis.MALE, BTHumanoids.Pelvis.FEMALE]:
			var body := generator.generate_body(person, BTHumanoids.Form.GUIDES, build, pelvis, {"age_years": 31., "stride": 1.})
			var base := body.rig
			var pose := body.pose
			assert(body.set_condition({"age_years": 31.}) and body.pose == pose)
			assert(body.set_condition({"age_years": 85., "weight": 1., "training": -1.}))
			assert(body.rig.profile.age == 1. and body.rig.period > base.period)
			assert(body.rig.thigh == base.thigh and body.rig.shin == base.shin and body.rig.width == base.width)
			assert(body.rig.arm == base.arm and body.rig.foot == base.foot)
			assert(body.set_condition({}) and body.rig == base and body.pose == pose)
			var limits := body.condition_limits()
			assert(body.set_condition({"fatigue": .7, "endurance": .1}))
			var low := body.condition_limits()
			assert(low.speed < limits.speed and low.capacity_kg < limits.capacity_kg)
			assert(body.set_condition({"fatigue": .7, "endurance": .9}))
			assert(body.condition_limits().speed > low.speed)
			assert(body.set_condition({"fatigue": .7, "recovery": .7}) and body.pose == pose)
			assert(not body.set_condition({"limbs": {"right": {"injury": 1.}}}))
			assert(body.set_limb("left_arm", "native", "missing_hand"))
			assert(not body.set_condition({"limbs": {"left_arm": {"joint": "hand", "injury": .3}}}))
			assert(body.set_condition({"limbs": {"left_arm": {"kind": "mechanical", "state": "intact", "coordination": .1}}}))
			assert(body.supports("lift") and body.condition_limits().capacity_kg < limits.capacity_kg)
			body.free()


func check_service():
	var body := generator.generate_body(person, BTHumanoids.Form.ROBOT)
	assert(body.configure_machine({"purpose": "industrial"}))
	var parts := body.machine
	var initial := body.machine_limits()
	var timeline := Condition.new({}, [
		{"time": 1., "limbs": {"left_arm": {"wear": .8}}},
		{"time": 2., "limbs": {"left_arm": {"state": "damaged"}}},
		{"time": 3., "limbs": {"left_arm": {"state": "intact", "wear": 0.}}},
		{"time": 4., "limbs": {"left_arm": {"replacement": "spring-14", "coordination": .2}}},
		{"time": 5., "duration": 3., "limbs": {"left_arm": {"coordination": 1.}}},
	])
	assert(body.set_condition(timeline.sample(1.)))
	var worn := body.machine_limits()
	assert(worn.speed < initial.speed and not body.lift(initial.capacity_kg))
	assert(body.set_condition(timeline.sample(2.)) and body.machine_limits().speed < worn.speed)
	assert(body.set_condition(timeline.sample(3.)) and body.machine_limits() == initial)
	assert(body.set_condition(timeline.sample(4.)))
	var paint := body.figure.service_finish("left_arm")
	assert(paint and not body.figure.service_finish("right_arm"))
	assert(body.set_condition(timeline.sample(8.)) and body.machine_limits() == initial)
	assert(body.figure.service_finish("left_arm") == paint and body.machine == parts)
	assert(body.condition.limbs.left_arm.replacement == "spring-14")
	body.free()


func check_machine_refit():
	var robot := generator.generate_body(person, BTHumanoids.Form.ROBOT)
	var small := {"age_years": 6.}
	var reference := generator.generate_body(person, BTHumanoids.Form.ROBOT,
		BTHumanoids.Build.GENERATED, BTHumanoids.Pelvis.GENERATED, small)
	var design := {"purpose": "heavy_labor", "drive": "piston"}
	assert(robot.configure_machine(design) and reference.configure_machine(design))
	var full := robot.machine_limits()
	var reduced := reference.machine_limits()
	assert(reduced.reach_m < full.reach_m and reduced.stroke_m < full.stroke_m)
	var payload: float = .5 * (full.capacity_kg + reduced.capacity_kg)
	assert(robot.lift(payload) and not reference.lift(payload))
	robot.park()
	var stale := robot.prepare_condition(small)
	assert(not stale.is_empty() and robot.configure_machine({"purpose": "precision"}))
	var active := robot.machine_limits()
	var original := robot.rig
	assert(not robot.apply_condition(stale) and robot.rig == original and robot.machine_limits() == active)
	assert(robot.configure_machine(design))
	var fitting := robot.prepare_condition(small)
	assert(robot.machine_limits() == full and robot.apply_condition(fitting))
	assert(robot.machine_limits() == reduced and not robot.lift(payload))
	assert(robot.lift(reduced.capacity_kg))
	robot.park()
	assert(robot.set_condition({}) and robot.machine_limits() == full and robot.lift(payload))
	robot.free()
	reference.free()


func check_route():
	var body := generator.generate_body(person, BTHumanoids.Form.SKELETON)
	var course := Course.new(body.rig)
	var lost := []
	body.support_lost.connect(func(socket, prop): lost.append([socket, prop]))
	assert(body.follow(course.plan, 2.))
	body.playing = false
	var time: float = course.marks.seam - .87
	body.seek_time(time)
	var prop := body.prop_transform
	var root_frame := body.displacement
	var before := body.pose
	var soft := {"limbs": {"right_leg": {"injury": .45}}, "fatigue": .4}
	assert(body.pose.held and body.set_condition(soft))
	assert(body.prop_transform == prop and body.pose.sides == before.sides)
	assert(body.displacement == root_frame and body.elapsed == time)
	var pose := body.pose
	body.visible = false
	body.seek_time(time + .35)
	body.visible = true
	body.seek_time(time)
	assert(body.pose == pose)
	for step in [1./30., 1./60., 1./120., .0317]:
		body.seek_time(0.)
		var interval: float = time / body.condition_limits().speed
		while interval > 0.:
			body.advance(minf(step, interval))
			interval -= step
		assert(is_equal_approx(body.elapsed, time))
		assert(body.prop_transform.is_equal_approx(prop))
	body.seek_time(time)
	var pending := body.prepare_condition({"age_years": 64.})
	assert(not pending.is_empty())
	var failure := {"limbs": {"left_arm": {"joint": "hand", "injury": 1.}}}
	assert(body.set_condition(failure) and not body.activity and body.displacement == root_frame)
	assert(body.set_condition(failure) and not body.supports("carry"))
	assert(not body.apply_condition(pending) and not body.supports("carry"))
	assert(lost == [["left_arm", prop]])
	assert(body.set_condition({}) and body.follow(course.plan))
	body.free()


func check_refit():
	var a := generator.generate_body(person, BTHumanoids.Form.HUMAN)
	var b := generator.generate_body(person, BTHumanoids.Form.HUMAN)
	assert(a.human.data == b.human.data and a.dress("coat") and a.equip("scarf", true))
	assert(a.tailor({"ease": .48, "fabric": "canvas", "pattern": 11}))
	var original := a.rig
	var refit := {"training": 1., "weight": .6, "age_years": 73.}
	var stale := a.prepare_condition(refit)
	assert(a.tailor({"pattern": 12}))
	assert(not a.apply_condition(stale) and a.rig == original)
	var next := a.prepare_condition(refit)
	assert(not b.apply_condition(next))
	assert(a.lift() and a.seek(.3))
	var grip := a.prop_transform
	assert(not a.apply_condition(next) and grip == a.prop_transform)
	assert(a.set_condition({"fatigue": .48}) and a.prop_transform == grip)
	assert(b.condition.is_empty() and b.rig.profile.values == original.profile.values)
	a.park()
	var feet: Vector3 = a.pose.sides[0].ankle
	assert(a.apply_condition(next) and a.rig != original)
	assert(a.pose.sides[0].ankle.is_equal_approx(feet))
	assert(a.wardrobe.rig == a.rig and a.tailoring.pattern == 12 and a.outfit.scarf)
	assert(a.wardrobe.measurements.collar_radii == a.rig.profile.measurements.collar_radii)
	assert(a.set_condition({}) and a.rig == original and a.human.data == b.human.data)
	var head := Node3D.new()
	assert(a.attach_head(head))
	var adult_size := head.scale.x
	var capacity: float = a.condition_limits().capacity_kg
	assert(a.set_condition({"age_years": 6.}))
	assert(a.rig.height < original.height and a.wardrobe.measurements.height == a.rig.height)
	assert(a.human.data != b.human.data and a.outfit.scarf and a.tailoring.pattern == 12)
	assert(head.scale.x < adult_size and head.scale.x / a.rig.height > adult_size / original.height)
	assert(a.condition_limits().capacity_kg < capacity)
	for level in [BTHumanoids.Detail.CLOSE, BTHumanoids.Detail.MEDIUM, BTHumanoids.Detail.FAR]:
		assert(a.set_detail(level) and a.lift(1.) and a.seek(.32))
		assert(a.active_detail == level and head.transform.is_finite())
	a.park()
	assert(a.set_condition({}) and a.rig == original and is_equal_approx(head.scale.x, adult_size))
	a.free()
	b.free()
