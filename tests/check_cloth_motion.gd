extends SceneTree
const Tails := preload("res://addons/bthumanoids/wear/tails.gd")
const Scarf := preload("res://addons/bthumanoids/wear/scarf.gd")
const Cloth := preload("res://addons/bthumanoids/wear/cloth.gd")
const Patterns := preload("res://addons/bthumanoids/wear/patterns.gd")
const Wardrobe := preload("res://addons/bthumanoids/wear/wardrobe.gd")


func _initialize():
	var person := Seedpath.create(2857927792).child("person", "port/00")
	var rig := BTHumanoids.Motion.new(person, BTHumanoids.Build.BALANCED)
	var pose := rig.stand()
	pose.displacement = Transform3D.IDENTITY
	var measures := rig.profile.measurements.duplicate()
	measures.merge({"thigh_scale": rig.profile.thigh, "waist_scale": rig.profile.waist,
		"hip_scale": rig.profile.hips, "chest_fullness": rig.profile.chest})
	var belt := Wardrobe.belt_frame(pose, 1.)
	var coat := Tails.new(measures, Color.WHITE)
	var scarf := Scarf.new(measures, Color.WHITE)
	for cloth in [coat, scarf]:
		check_motion(cloth, pose, belt)
		check_rail(cloth, pose, belt)
	check_pack(coat, pose, belt)
	check_hands()
	check_history(rig)
	assert(scarf.wrap.mesh.get_surface_count() == 1)
	assert(scarf.wrap.transform.origin == pose.collar)
	coat.free()
	scarf.free()
	print("Completed check_cloth_motion")
	quit()


# Move the deck at one metre per second, then stop it 80 ms ago.
func deck(pose: Dictionary, stop: float) -> Callable:
	return func(ago: float):
		var past := pose.duplicate()
		past.displacement = Transform3D(Basis.IDENTITY, Vector3.LEFT * maxf(0., ago - stop))
		return past


func check_motion(cloth: Cloth, pose: Dictionary, belt: Transform3D):
	var previous := INF
	for fabric in ["light", "canvas", "leather"]:
		var properties: Dictionary = Patterns.FABRICS[fabric]
		cloth.configure(properties, {"ease": .5, "view": "clearance", "wear": .75})
		assert(cloth.lag(pose, deck(pose, 0.)).length() < .00001)
		assert(cloth.lag(pose, deck(pose, .16)) == Vector3.ZERO)
		var braking := deck(pose, .08)
		var pin := Vector3.ZERO
		for level in [1, 2, 3, 1]:
			cloth.apply(pose, belt, level, true, false)
			var rest := cloth.points.duplicate()
			if pin != Vector3.ZERO:
				assert(rest[cloth.columns - 1] == pin)
			pin = rest[cloth.columns - 1]
			var lengths := cloth.lengths.duplicate()
			cloth.apply(pose, belt, level, true, false, braking)
			var moving := cloth.points.duplicate()
			assert(cloth.material.get_shader_parameter("clearance") == cloth.clearances)
			assert(moving != rest)
			assert(cloth.material.get_shader_parameter("panels") == moving)
			for side in 2:
				for col in cloth.columns:
					var top: int = side * cloth.rows * cloth.columns + col
					assert(moving[top] == rest[top])
					var step := lengths[side * cloth.columns + col]
					for row in range(1, cloth.rows):
						var i := top + row * cloth.columns
						assert(moving[i].is_finite())
						assert(moving[i].distance_to(moving[i - cloth.columns]) <= step * (1. + properties.stretch) + .00001)
			cloth.apply(pose, belt, level, true, false, deck(pose, .16))
			assert(cloth.points == rest)
			# A discontinuous path has no usable velocity.
			cloth.apply(pose, belt, level, true, false, func(_ago):
				var past := pose.duplicate()
				past.displacement = Transform3D(Basis.IDENTITY, Vector3.LEFT * 60.)
				return past)
			assert(cloth.points == rest)
			cloth.apply(pose, belt, level, true, false, braking)
			assert(cloth.points == moving)
		var swing := absf(cloth.lag(pose, braking).z)
		assert(swing > 0. and swing < previous)
		previous = swing


func check_rail(cloth: Cloth, pose: Dictionary, belt: Transform3D):
	cloth.apply(pose, belt, 1, false, false)
	var hem := cloth.rows * cloth.columns - 1
	var center := cloth.points[hem] + Vector3.RIGHT * .01
	var rail := PackedVector3Array([center + Vector3.FORWARD, center + Vector3.BACK])
	cloth.apply(pose, belt, 1, false, false, Callable(), {"rail": rail})
	var point := cloth.points[hem]
	assert(point.distance_to(Geometry3D.get_closest_point_to_segment(point, rail[0], rail[1])) >= .025)


func check_pack(coat: Tails, pose: Dictionary, belt: Transform3D):
	coat.apply(pose, belt, 1, false, false)
	var pin := coat.points[0]
	var before := coat.points[coat.columns]
	# Lower the bottom of the pack 3 mm into the free cloth.
	var pack := Transform3D(Basis.IDENTITY, before + Vector3(0., .116, .04))
	coat.apply(pose, belt, 1, false, false, Callable(), {"pack": pack})
	assert(coat.points[0] == pin)
	assert(coat.points[coat.columns].y <= pack.origin.y - .119)


func check_hands():
	var seed := Seedpath.create(2857927792).child("person", "port/11")
	var rig := BTHumanoids.Motion.new(seed, seed.child("body", "build").random().below(6))
	var plan := BTHumanoids.Activity.new(rig)
	plan.idle(1.)
	var pose := plan.sample(.5)
	var wear := Wardrobe.new(rig, {})
	var coat := wear.tails
	coat.apply(pose, wear.mount("belt", pose), 1, true, false)
	for side in 2:
		var limb: Dictionary = pose.sides[side]
		var tested := 0
		for row in range(1, coat.rows):
			for col in coat.columns:
				var p := coat.points[(side * coat.rows + row) * coat.columns + col]
				var delta: Vector3 = limb.hand - p
				if Vector2(delta.y, delta.z).length() < .075 * wear.unit:
					assert(delta.x * (2 * side - 1) > .012 * wear.unit)
					tested += 1
		assert(tested > 0)
	wear.free()


# The fabric reads the same landmarks as the full animation, even across
# a cycle boundary or a change of support on the moving deck.
func check_history(rig: BTHumanoids.Motion):
	var wear := Wardrobe.new(rig, {})
	var course := preload("res://examples/gangway/course.gd").new(rig, true, true, true)
	var route := preload("res://examples/route.gd").build(rig)
	for phase in [0., .05, .37, .92, 1.]:
		var walk := wear.history(rig.walk(phase), null, 0., phase)
		var lift := wear.history(rig.lift(phase), null, 0., phase)
		for ago in [.08, .16]:
			check_landmarks(walk.call(ago), rig.walk(fposmod(phase - ago / rig.period, 1.)))
			check_landmarks(lift.call(ago), rig.lift(fposmod(phase - ago / 4., 1.)))
	for plan: BTHumanoids.Activity in [route, course.plan]:
		for clip in plan.clips:
			for offset in [0., .5 * clip.seconds, clip.seconds]:
				var t: float = clip.start + offset
				var sample := wear.history(plan.sample(t), plan, t, 0.)
				for ago in [.08, .16]:
					var expected := plan.sample(maxf(0., t - ago))
					var actual: Dictionary = sample.call(ago)
					assert(actual.displacement == expected.displacement)
					check_landmarks(actual, expected)
	wear.free()


func check_landmarks(actual: Dictionary, expected: Dictionary):
	assert(actual.pelvis == expected.pelvis)
	for side in 2:
		assert(actual.sides[side].hip == expected.sides[side].hip)
		assert(actual.sides[side].knee == expected.sides[side].knee)
