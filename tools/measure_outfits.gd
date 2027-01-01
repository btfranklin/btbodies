extends SceneTree
## Fixed-time clothing fit survey. Distances in metres internally, millimetres in JSON.
const Wear := BTHumanoids.Body.Wardrobe
const Last := Wear.Accessories.Last
const Route := preload("res://examples/route.gd")
const Limits := preload("res://tests/profile_limits.gd")
var worst := {}
var samples := 0
var subject := ""


func record(name: String, value: float, frame: String):
	if not worst.has(name) or value * 1000. > worst[name].mm:
		worst[name] = {"mm": value * 1000., "id": subject, "sample": frame}


func inspect(wear: Wear, pose: Dictionary, plan, t: float, level: int, label: String, head: Node3D):
	var belt := wear.mount("belt", pose)
	var cloth := wear.tails
	cloth.apply(pose, belt, level, true, false, wear.history(pose, plan, t, t))
	head.transform = BTHumanoids.HeadAttachment.eyes(pose, 1.)
	wear.accessories.apply(pose, level, head, "boots", true, Color.BROWN, Color.TAN)
	var pin := Vector3.ZERO
	var depth := 0.
	var stretch := 0.
	var seat := 0.
	var sole := 0.
	var step := cloth.columns * cloth.rows
	for side in 2:
		var leg: Dictionary = pose.sides[side]
		var shoe := wear.accessories.feet[side]
		var ball := shoe.transform * Vector3(0., 0., Last.BALL * .001)
		var angle: float = shoe.material_override.get_shader_parameter("hinge")
		var toe := ball + shoe.basis * Vector3.BACK.rotated(Vector3.RIGHT, angle) * (.001 * (Last.LENGTH - Last.BALL))
		sole = maxf(sole, maxf(shoe.position.distance_to(leg.heel), maxf(ball.distance_to(leg.ball), toe.distance_to(leg.toe))))
		var axis: Vector3 = (leg.knee - leg.hip).normalized()
		for j in range(cloth.columns, step):
			var i := side * step + j
			var p := cloth.points[i]
			var length := cloth.lengths[side * cloth.columns + j % cloth.columns]
			stretch = maxf(stretch, p.distance_to(cloth.points[i - cloth.columns]) - length)
			var along := clampf((p - Vector3(leg.hip)).dot(axis), 0., wear.rig.thigh)
			var radius := cloth.radius * lerpf(1.22, .87, smoothstep(0., .31 * wear.unit, along))
			depth = maxf(depth, radius - p.distance_to(leg.hip + axis * along))
			if pose.has("seat") and absf(p.x) < .252 and p.z >= pose.seat.z - .196:
				seat = maxf(seat, pose.seat.y - p.y)
	pin = cloth.points[0] - cloth.points[step]
	record("back pins", pin.length(), label)
	record("boot support", sole, label)
	record("hat mount", wear.accessories.crown.position.distance_to(head.transform * head.get_child(0).position), label)
	record("seat", seat, label)
	record("extension", stretch, label)
	record("thigh level %d" % level, depth, label)
	samples += 1


func survey(rig: BTHumanoids.Motion):
	var wear := Wear.new(rig, {})
	var head := Node3D.new()
	var anchor := Marker3D.new()
	anchor.name = "HatAnchor"
	anchor.position = Vector3(.003, .054, .078)
	head.add_child(anchor)
	var plan := Route.build(rig)
	for frame in 96:
		var phase := (frame + .375) / 96.
		inspect(wear, rig.walk(phase), null, phase, 1, "walk %.5f" % phase, head)
		inspect(wear, rig.lift(phase), null, phase, 1, "lift %.5f" % phase, head)
	for frame in ceili(plan.duration * 12.):
		var t := (frame + .5) / 12.
		var pose := plan.sample(t)
		for level in [1, 2, 3]:
			inspect(wear, pose, plan, t, level, "%s %.4f" % [pose.action, t], head)
	wear.free()
	head.free()


func _initialize():
	for index in 37:
		subject = "port/%02d" % (index % 25)
		var seed := Seedpath.create(2857927792).child("person", subject)
		if index < 25:
			survey(BTHumanoids.Motion.new(seed, seed.child("body", "build").random().below(6)))
		else:
			var build := (index - 25) / 2
			var high := index % 2 == 0
			subject += " build %d %s" % [build, "high" if high else "low"]
			var pelvis := BTHumanoids.Pelvis.FEMALE if high else BTHumanoids.Pelvis.MALE
			survey(BTHumanoids.Motion.new(seed, build, pelvis, Limits.sample(1. if high else -1.)))
	print(JSON.stringify({"samples": samples, "worst": worst}))
	quit()
