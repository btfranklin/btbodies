extends SceneTree
const Body := preload("res://addons/bthumanoids/human/body.gd")
const Motion := BTHumanoids.Motion


# Each interior edge belongs to two triangles with opposite directions.
# Walk the unique open collar, then flood the surface from it.
func check_seams(model: Body):
	var edges := {}
	var neighbors := {}
	var ids := model.indices
	for i in range(0, ids.size(), 3):
		for j in 3:
			var a := ids[i + j]
			var b := ids[i + (j + 1) % 3]
			var edge := Vector2i(a, b)
			assert(a != b and not edges.has(edge))
			edges[edge] = true
			if not neighbors.has(a):
				neighbors[a] = []
			neighbors[a].append(b)
	var rim := {}
	for edge in edges:
		if not edges.has(Vector2i(edge.y, edge.x)):
			assert(edge.x < Body.CHEST and not rim.has(edge.x))
			rim[edge.x] = edge.y
	var cursor := 0
	for i in Body.CHEST:
		assert(rim.has(cursor))
		var next: int = rim[cursor]
		rim.erase(cursor)
		cursor = next
	assert(cursor == 0 and rim.is_empty())
	var reached := {0: true}
	var queue := [0]
	while not queue.is_empty():
		var a: int = queue.pop_back()
		for b in neighbors[a]:
			if not reached.has(b):
				reached[b] = true
				queue.append(b)
	assert(reached.size() == model.points.size())
	assert(model.digit_roots.size() == 20 and model.digit_tips.size() == 20)
	for tip in model.digit_tips:
		assert(neighbors[tip].size() == 16)
	for loop in model.armholes + model.hips + model.digit_roots:
		for j in loop.size():
			var a: int = loop[j]
			var b: int = loop[(j + 1) % loop.size()]
			assert(edges.has(Vector2i(a, b)) and edges.has(Vector2i(b, a)))


func check_pose(model: Body, pose: Dictionary):
	model.pose(pose, false)
	var standard := model.points.duplicate()
	model.pose(pose, true)
	assert(model.colors.size() == model.points.size() and standard.size() == model.points.size())
	var minimum := INF
	var delta := 0.
	var longest := 0.
	var contacts := [INF, INF]
	var points := model.points
	for i in points.size():
		var p := points[i]
		assert(p.is_finite() and standard[i].is_finite())
		minimum = minf(minimum, p.y)
		delta = maxf(delta, p.distance_to(standard[i]))
		if pose.has("box"):
			var side := int(p.x > 0.)
			var v: Vector3 = (p - pose.sides[side].hand * 1000.) / model.unit
			if absf(v.z) < Body.Grip.HALF_LENGTH:
				contacts[side] = minf(contacts[side], Vector2(v.x, v.y).length())
	for i in range(0, model.indices.size(), 3):
		var a := model.indices[i]
		var ab := points[model.indices[i + 1]] - points[a]
		var ac := points[model.indices[i + 2]] - points[a]
		assert(ab.cross(ac).length_squared() > 1e-12)
		for j in [1, 2]:
			var b := model.indices[i + j]
			longest = maxf(longest, points[a].distance_to(points[b]))
			longest = maxf(longest, standard[a].distance_to(standard[b]))
	assert(minimum >= 0. and minimum < 1.)
	# Keep the neckline above the back panel as the torso leans forward.
	var back := 3 * Body.CHEST / 4
	var rim := points[(Body.TOP - 1) * Body.CHEST + back]
	var shirt := points[Body.TOP * Body.CHEST + back]
	assert((rim - shirt).dot(pose.chest.y) > 0.)
	assert(delta > 1.)
	assert(longest < 90. * model.unit)
	if pose.has("box"):
		for contact in contacts:
			assert(absf(contact - Body.Grip.RADIUS) < .5)


# Check the cleft from both sides as pads approach, spread and release.
func check_digits(model: Body):
	var widest := 0.
	var relaxed := 0.
	for sample in 13:
		var t := sample / 12.
		var pose := model.rig.lift(.5)
		for side in pose.sides:
			side.curl = Body.Hand.closure_at(t)
			side.spread = sin(PI * t)
			side.toe_spread = sin(PI * t)
		model.pose(pose, true)
		var normals := model.surface_normals()
		for normal in normals:
			assert(normal.is_finite() and normal.is_normalized())
		for first in [0, 5, 10, 15]:
			var count := 5 if first % 10 == 0 else 4
			for d in range(first, first + count - 1):
				var left := model.digit_roots[d]
				var right := model.digit_roots[d + 1]
				for j in range(2, 7):
					assert(left[j] == right[16 - j])
					if j > 2:
						var gap := model.points[left[j]].distance_to(model.points[left[j - 1]])
						assert(gap > .1 and gap < 14. * model.unit)
		var span := model.points[model.digit_tips[0]].distance_to(model.points[model.digit_tips[4]])
		if sample == 0:
			relaxed = span
		widest = maxf(widest, span)
	assert(widest > relaxed + 5. * model.unit)


# Compare the same skeleton in two fitted jerseys. Sample the side and
# front of the chest in the local frame, clear of the armhole seams.
func check_torso(person: Seedpath.Seed):
	var spans := []
	for fullness in [-1., 1.]:
		var traits := {"chest_fullness": fullness, "waist": -.65, "stance": 0.}
		var rig := Motion.new(person, 0, 2, traits)
		var model := Body.new(rig, Color.WHITE)
		var pose := rig.stand()
		model.pose(pose, true)
		var chest := Vector2.ZERO
		var waist := 0.
		for i in BTHumanoids.Body.Human.Binding.new(model).starts[3]:
			var p: Vector3 = pose.chest.inverse() * (model.points[i] - 1000. * pose.collar)
			if model.uv[i].y == 16.:
				chest = chest.max(Vector2(absf(p.x), p.z))
			if model.uv[i].y == 21.:
				waist = maxf(waist, absf(p.x))
		spans.append(chest)
		if fullness > 0.:
			assert(waist > 0. and chest.x > waist)
	assert(spans[1].x > spans[0].x and spans[1].y > spans[0].y)


# Measure the visible surface in a standing pose, independently of the
# collar's tilt in world space. Check both sides on all six builds.
func check_contours(model: Body):
	var pose := model.rig.stand()
	model.pose(pose, true)
	var points := model.points
	var starts := BTHumanoids.Body.Human.Binding.new(model).starts
	for side in 2:
		var arm := starts[8 + side * BTHumanoids.Body.Human.Binding.SIDE]
		var cap := arm + (Body.Sleeve.ROWS / 2 - 1) * Body.N
		var slope := (points[cap] - points[arm]) / model.unit
		assert(slope.dot(pose.chest.y) < -30.)
		assert(slope.dot(pose.chest.x) * (2 * side - 1) > 25.)
		# Track the surface tangent through the join with the upper arm.
		var cuff := arm + (Body.Sleeve.ROWS - 1) * Body.N
		for k in range(cuff - Body.N, cuff + 3 * Body.N):
			var entry := points[k] - points[k - Body.N]
			var exit := points[k + Body.N] - points[k]
			assert(entry.angle_to(exit) < deg_to_rad(16.))
		# The lower calf tapers toward the ankle on both legs.
		var knee := starts[4 + side * BTHumanoids.Body.Human.Binding.SIDE]
		var diameter := INF
		for row in range(16, model.leg.rings - model.leg.knee_ring, 4):
			var k := knee + row * Body.N
			var width := points[k].distance_to(points[k + Body.N / 2])
			assert(width < diameter)
			diameter = width


func _initialize():
	var person := Seedpath.create(2857927792).child("person", "port/00")
	check_torso(person)
	for build in Motion.TYPES.size():
		var rig := Motion.new(person, build)
		var model := Body.new(rig, Color("ce8862"))
		check_contours(model)
		for phase in [0., .25, .5, .75]:
			check_pose(model, rig.walk(phase))
			check_pose(model, rig.lift(phase))
		if build == 0:
			check_seams(model)
			check_digits(model)
	for side in [-1., 1.]:
		var traits := preload("profile_limits.gd").sample(side)
		var model := Body.new(Motion.new(person, 1 if side > 0. else 3, 2, traits), Color.WHITE)
		check_pose(model, model.rig.stand())
		check_pose(model, model.rig.walk(.61))
		check_pose(model, model.rig.lift(.1))
		check_seams(model)
	print("Completed check_body")
	quit()
