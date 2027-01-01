extends SceneTree
const Foot := preload("res://addons/bthumanoids/human/foot.gd")
const Motion := BTHumanoids.Motion


func verify_surface(patch: Foot, points: PackedVector3Array):
	for p in points:
		assert(p.is_finite() and p.y >= 0.)
	# Both triangles of every strip must keep their winding through the bend.
	for i in range(0, patch.indices.size(), 6):
		var a := points[patch.indices[i]]
		var b := points[patch.indices[i + 1]]
		var c := points[patch.indices[i + 2]]
		var d := points[patch.indices[i + 5]]
		assert((b - a).cross(c - a).dot((c - d).cross(b - d)) > 0.)


func verify_roll(patch: Foot, rig: Motion, side: int, phase: float):
	var limb: Dictionary = rig.walk(phase + .5 * side).sides[side]
	var points := patch.pose(limb, true)
	verify_surface(patch, points)
	var gaps := patch.clearance(points) * (rig.foot * 1000. / Foot.LENGTH)
	if phase <= .35:
		assert(gaps.x < .5)
	if phase == 0.:
		assert(gaps.y > 30. and gaps.z > 45.)
	if phase >= .115 and phase <= .5:
		assert(gaps.y < .5)
	if phase >= .115 and phase <= .60:
		assert(gaps.z < .5)
	if phase >= .45 and phase <= .60:
		assert(gaps.x > 10.)
	if phase >= .56 and phase <= .60:
		assert(gaps.y > 5.)
		# At the end of stance the great toe still supports the foot.
		var start := patch.sole.rings * patch.sole.sides
		var big_toe := INF
		for i in range(start, start + patch.toe.rings * patch.toe.sides):
			big_toe = minf(big_toe, points[i].y)
		assert(big_toe < .5)
	if phase >= .65 and phase <= .94:
		assert(minf(gaps.x, minf(gaps.y, gaps.z)) > 10.)
	if rig.type == 0 and side == 0 and phase in [0., .25, .50, .60, .75]:
		print(
			(
				"Stride %3.0f%% | heel %.2f mm | ball %.2f mm | toes %.2f mm"
				% [phase * 100., gaps.x, gaps.y, gaps.z]
			)
		)


func _initialize():
	for build in Motion.TYPES.size():
		var id := Seedpath.create(2857927792).child("person", "port/%02d" % build)
		var rig := Motion.new(id, build)
		var patch := Foot.new(Foot.STEPS, 64, 35, 32, rig.profile)
		for side in 2:
			var count := 100 if build == 0 and side == 0 else 20
			for i in count:
				verify_roll(patch, rig, side, float(i) / count)
			# Check the sole itself against ground travel during flat stance.
			var first: Dictionary = rig.walk(.15 + .5 * side).sides[side]
			var last: Dictionary = rig.walk(.33 + .5 * side).sides[side]
			var a := patch.pose(first, true)
			var b := patch.pose(last, true)
			var travel: Vector3 = last.heel - first.heel + Vector3.BACK * .18 * rig.stride
			var contacts := 0
			for i in a.size():
				if a[i].y < .1:
					contacts += 1
					var shift := (b[i] - a[i]) * rig.foot / Foot.LENGTH
					assert((shift + travel).length() < .0001)
			assert(contacts > 0)
	print("Completed check_foot")
	quit()
