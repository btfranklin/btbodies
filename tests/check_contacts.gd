extends SceneTree
## Sample the final assembled vertices. Report the seed, side and phase for
## the worst contact on each support in the same units as the skin studies.
const Human := preload("res://addons/bthumanoids/human/body.gd")
var worst := {}


func record(metric: String, value: float, id: String, phase: float, side: int):
	if not worst.has(metric) or value > worst[metric].mm:
		worst[metric] = {"mm": value, "id": id, "phase": phase, "side": side}


func hands(model: Human, body: Dictionary, id: String, phase: float):
	model.pose(body, true)
	for side in 2:
		var grip: Vector3 = body.sides[side].hand * 1000.
		var distance := INF
		var bounds := model.palms[side]
		for i in range(bounds.x, bounds.y):
			var p := (model.points[i] - grip) / model.unit
			if absf(p.z) < Human.Grip.HALF_LENGTH:
				distance = minf(distance, Vector2(p.x, p.y).length())
		record("grip error", absf(distance - Human.Grip.RADIUS), id, phase, side)


func feet(model: Human, id: String, phase: float):
	model.pose(model.rig.walk(phase), true)
	for side in 2:
		var lowest := INF
		var bounds := model.soles[side]
		for i in range(bounds.x, bounds.y):
			lowest = minf(lowest, model.points[i].y)
		record("penetration", maxf(0., -lowest), id, phase, side)
		if fposmod(phase + side * .5, 1.) <= .60001:
			record("planted clearance", lowest, id, phase, side)


# Measure the taper in the moving shin frame. The muscle broadens below
# the knee, then narrows into the Achilles tendon above the ankle bones.
func check_taper(model: Human, pose: Dictionary, side: int):
	var limb: Dictionary = pose.sides[side]
	var up: Vector3 = (limb.knee - limb.ankle).normalized()
	var rear := Vector3.FORWARD.slide(up).normalized()
	var across := rear.cross(up)
	var rings := model.leg.rings - model.leg.knee_ring
	var knee := model.soles[side].x - rings * Human.N
	var previous := Vector2.ZERO
	var peak := Vector2.ZERO
	for i in range(12, rings + 1):
		var start := knee + i * Human.N
		var depth := -INF
		var lo := INF
		var hi := -INF
		for point in model.points.slice(start, start + Human.N):
			var v: Vector3 = (point - limb.knee * 1000.) / model.unit
			depth = maxf(depth, v.dot(rear))
			lo = minf(lo, v.dot(across))
			hi = maxf(hi, v.dot(across))
		var span := Vector2(depth, hi - lo)
		peak = peak.max(span)
		if i >= 18:
			assert(span.x <= previous.x + .5 and span.y <= previous.y + .5)
		previous = span
	assert(peak.y > 1.4 * previous.y and peak.x > previous.x + 6.)


func _initialize():
	for i in 25:
		var id := "port/%02d" % i
		var person := Seedpath.create(2857927792).child("person", id)
		var build := person.child("body", "build").random().below(BTHumanoids.Motion.TYPES.size())
		var model := Human.new(BTHumanoids.Motion.new(person, build), Color.WHITE)
		for phase in [0., .055, .10, .115, .32, .46, .50, .55, .60, .615, .82, .96]:
			feet(model, id, phase)
		for phase in [.0, .14, .27, .38, .5, .72, .91]:
			var pose := model.rig.lift(phase)
			hands(model, pose, id, phase)
			if phase == .5:
				for side in 2:
					check_taper(model, pose, side)
	print(JSON.stringify(worst))
	if worst["grip error"].mm >= .5 or worst["planted clearance"].mm >= 1. or worst["penetration"].mm > 0.:
		quit(1)
		return
	print("Completed check_contacts")
	quit()
