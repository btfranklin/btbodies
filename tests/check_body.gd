extends SceneTree
const Body := preload("res://examples/body/body.gd")
const Motion := BTBodies.Motion


# Each interior edge belongs to two triangles with opposite directions.
# The only open rings are at the neck, palms, forefeet and digit ends.
func check_seams(model: Body):
	var edges := {}
	var used := {}
	var ids := model.indices
	for i in range(0, ids.size(), 3):
		for j in 3:
			var a := ids[i + j]
			var b := ids[i + (j + 1) % 3]
			var edge := Vector2i(a, b)
			assert(a != b and not edges.has(edge))
			edges[edge] = true
			used[a] = true
	assert(used.size() == model.points.size())
	var boundary := 0
	for edge in edges:
		if not edges.has(Vector2i(edge.y, edge.x)):
			boundary += 1
	assert(
		(
			boundary
			== Body.CHEST + 4 * Body.N + 20 * (model.foot.toe.sides + model.hand.finger.sides / 2)
		)
	)
	for loop in model.armholes + model.hips:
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


func _initialize():
	var person := Seedpath.create(2857927792).child("person", "port/00")
	for build in Motion.TYPES.size():
		var rig := Motion.new(person, build)
		var model := Body.new(rig, Color("ce8862"))
		for phase in [0., .25, .5, .75]:
			check_pose(model, rig.walk(phase))
			check_pose(model, rig.lift(phase))
		if build == 0:
			check_seams(model)
	print("Completed check_body")
	quit()
