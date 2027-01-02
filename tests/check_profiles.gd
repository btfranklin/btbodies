extends SceneTree
const Motion := BTHumanoids.Motion
const Pelvis := BTHumanoids.Pelvis
const Profile := BTHumanoids.Profile
const WORLD := 2857927792
var worst := 0.
var sample := ""
var smallest_gap := INF


func measure(rig: Motion, phase: float):
	for pose in [rig.walk(phase), rig.lift(phase), rig.stand()]:
		for i in 2:
			var s: Dictionary = pose.sides[i]
			assert(s.elbow.is_finite() and s.knee.is_finite() and s.scapula.is_finite())
			var error := maxf(
				maxf(absf(s.hip.distance_to(s.knee) - rig.thigh), absf(s.ankle.distance_to(s.knee) - rig.shin)),
				maxf(absf(s.shoulder.distance_to(s.elbow) - rig.arm * .535), absf(s.elbow.distance_to(s.wrist) - rig.arm * .465))
			)
			if error > worst:
				worst = error
				sample = "%s build %d phase %.4f %s" % [rig.identity.hex, rig.type, phase, rig.profile.values]
			if not pose.has("box"):
				var gap: float = (s.wrist.x - s.hip.x) * (2 * i - 1) / rig.height
				smallest_gap = minf(smallest_gap, gap)
			else:
				assert(absf(s.hand.distance_to(s.wrist) - rig.profile.measurements.wrist_reach) < .00001)


func replay():
	var faces := BTFaces.new()
	var saved := []
	for i in 25:
		var person := Seedpath.create(WORLD).child("person", "port/%02d" % i)
		var rig := Motion.new(person, i % 6, i % 3)
		assert(rig.profile.values.age_years == faces.get_traits(person).age_years)
		saved.append([person.hex, rig.profile.values, rig.stand(), rig.walk(.23), rig.lift(.15)])
	for i in range(24, -1, -1):
		var person := Seedpath.from_hash(saved[i][0])
		var rig := Motion.new(person, i % 6, i % 3)
		assert([person.hex, rig.profile.values, rig.stand(), rig.walk(.23), rig.lift(.15)] == saved[i])
		var before := faces.get_traits(person)
		for key in Profile.KEYS:
			var value := 60. if key == "age_years" else 1.
			var edited := Motion.new(person, i % 6, i % 3, {key: value})
			var expected := rig.profile.values.duplicate()
			expected[key] = value
			if edited.profile.limited.has("stride"):
				assert(edited.profile.values.stride < expected.stride)
				expected.stride = edited.profile.values.stride
			assert(edited.profile.values == expected)
		assert(faces.get_traits(person) == before)


func overrides():
	var person := Seedpath.create(WORLD).child("person", "port/05")
	var generator := BTHumanoids.new()
	for invalid in [{"unknown": 1}, {"arch": "high"}, {"cadence": NAN}, {"posture": INF}]:
		assert(generator.generate_body(person, BTHumanoids.Form.GUIDES, 0, 0, invalid) == null)
	var long_step := Motion.new(person, BTHumanoids.Build.LONG_TORSO, 0, {
		"age_years": 18., "stride": 1., "foot_length": 1.
	})
	assert(long_step.profile.limited.stride == 1.)
	assert(is_equal_approx(long_step.stride * .384 + long_step.foot * Motion.ANKLE_OFFSET, long_step.legs * .72))
	var changes := {"age_years": 110., "calf": -2., "shoulder_breadth": 1., "foot_length": 1.}
	var rig := Motion.new(person, 0, Pelvis.FEMALE, changes)
	assert(rig.profile.limited == {"age_years": 110., "calf": -2.})
	assert(rig.profile.values.calf == -1. and rig.profile.values.age_years == 85.)
	var other := Motion.new(person, 0, Pelvis.MALE, changes)
	assert(rig.width > other.width and rig.track > other.track and rig.roll_amplitude > other.roll_amplitude)
	assert(rig.span < other.span and rig.profile.upper_arm < other.profile.upper_arm)
	assert(rig.stride == other.stride and rig.period == other.period)
	# An individually broad frame can be wider than the opposite preset.
	var narrow := Motion.new(person, 0, Pelvis.MALE, changes.merged({"shoulder_breadth": -1.}, true))
	assert(rig.span > narrow.span)
	var slim := Motion.new(person, 0, Pelvis.FEMALE, {"shoulder_breadth": -1., "foot_length": -1.})
	assert(rig.span > slim.span and rig.foot > slim.foot)
	assert(rig.profile.measurements.shoulder_span == rig.span)
	assert(generator.prepare_human(person, 0, Pelvis.FEMALE, changes))
	var copy := generator.generate_body(person, BTHumanoids.Form.HUMAN, 0, Pelvis.FEMALE, rig.profile.values)
	changes.calf = 1.
	var varied := generator.generate_body(person, BTHumanoids.Form.HUMAN, 0, Pelvis.FEMALE, changes)
	assert(generator.human_cache.hits == 1 and copy.human.data != varied.human.data)
	assert(copy.rig.profile.calf < varied.rig.profile.calf)
	copy.free()
	varied.free()


func growth():
	var world := Seedpath.create(WORLD)
	for build in Motion.TYPES.size():
		for pelvis in [Pelvis.MALE, Pelvis.FEMALE]:
			var person := world.child("person", "growth/%d/%d" % [build, pelvis])
			var adult := Motion.new(person, build, pelvis, {"age_years": 18.})
			var previous := 0.
			for years in [6., 9., 12., 13., 15., 17., 17.99]:
				var child := Motion.new(person, build, pelvis, {"age_years": years})
				assert(child.profile.values.age_years == years)
				assert(previous < child.height and child.height < adult.height)
				assert(child.stride < adult.stride and child.period < adult.period)
				assert(child.profile.values.muscle == adult.profile.values.muscle)
				assert(child.profile.head_scale > 1.)
				if years == 6.:
					assert(child.height > 1. and child.height < 1.3)
					assert(child.legs / child.height < adult.legs / adult.height)
				if years <= 13.:
					var neutral := Motion.new(person, build, Pelvis.GENERATED, {"age_years": years})
					assert(child.profile.chest == 0. and child.profile.hips == 0.)
					assert(child.walk(.32) == neutral.walk(.32))
				if years == 17.99:
					assert(adult.height - child.height < .001)
				for j in 12:
					measure(child, j / 12.)
				previous = child.height
			assert(BTHumanoids.Condition.refit(adult, {"age_years": 6.}).walk(.25)
				== Motion.new(person, build, pelvis, {"age_years": 6.}).walk(.25))


func _initialize():
	growth()
	replay()
	overrides()
	var world := Seedpath.create(WORLD)
	for i in 360:
		var person := world.child("person", "sweep/%03d" % i)
		var traits := {}
		if i < 36:
			for key in Profile.KEYS:
				var upper := i >= 18
				traits[key] = (85. if upper else 18.) if key == "age_years" else (1. if upper else -1.)
		var rig := Motion.new(person, i % 6, (i / 6) % 3, traits)
		for j in 24:
			measure(rig, j / 24.)
	print("Worst segment error %.5f mm. Minimum normalized wrist gap %.5f" % [worst * 1000., smallest_gap])
	if worst > .00001 or smallest_gap < .073:
		printerr(sample)
		quit(1)
		return
	print("Completed check_profiles")
	quit()
