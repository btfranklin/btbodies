extends "res://tools/verify_skin.gd"
## Read the fitted shell back from GL. Hold each pose and compare layers.
const Limits := preload("res://tests/profile_limits.gd")
const Grip := Model.Grip
var records := {}
var factory := BTHumanoids.new()


func scan(body: BTHumanoids.Body, label: String, count: int, recipe: String):
	var material := body.human.material
	var unit := body.rig.height / 1.74
	var hands := PackedVector3Array([body.pose.sides[0].hand, body.pose.sides[1].hand])
	material.set_shader_parameter("grips", hands)
	material.set_shader_parameter("handle", Vector2(Grip.RADIUS, Grip.HALF_LENGTH) * unit * .001)
	var points := await read_points(count)
	var low := PackedFloat32Array([INF, INF, INF, INF, INF, INF])
	var high := PackedFloat32Array([-INF, -INF, -INF, -INF, -INF, -INF])
	var gap := INF
	for v in points:
		var zone := roundi(v.y)
		if zone <= 0:
			continue
		low[zone] = minf(low[zone], v.x)
		high[zone] = maxf(high[zone], v.x)
		if zone == 5 and body.lifting:
			gap = minf(gap, v.z)
	for zone in range(1, 6):
		if zone == 5 and recipe == "fitted":
			continue
		assert(is_finite(low[zone]))
		var key := recipe + " " + str(["", "torso", "leg", "seat", "sleeve", "glove"][zone])
		var result: Dictionary = records.get(key, {"min_mm": INF, "max_mm": -INF})
		if low[zone] < result.min_mm:
			result.min_mm = low[zone]
			result.inward = label
		if high[zone] > result.max_mm:
			result.max_mm = high[zone]
			result.outward = label
		records[key] = result
	if is_finite(gap):
		record("bar intrusion", maxf(0., -gap), label)
		record("bar clearance", maxf(0., gap), label)


func run():
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Run with a display and pass a JSON output file after --")
		quit(1)
		return
	configure()
	var total := 37 if args.size() == 1 else 1
	for index in total:
		var id := "port/%02d" % (index % 25)
		var person := Seedpath.create(2857927792).child("person", id)
		var body: BTHumanoids.Body
		if index < 25:
			body = factory.generate_body(person, BTHumanoids.Form.HUMAN)
		else:
			var build := (index - 25) / 2
			var high := index % 2 == 0
			id += " build %d %s" % [build, "high" if high else "low"]
			var pelvis := BTHumanoids.Pelvis.FEMALE if high else BTHumanoids.Pelvis.MALE
			body = factory.generate_body(person, BTHumanoids.Form.HUMAN, build, pelvis, Limits.sample(1. if high else -1.))
		prepare(body.human, true)
		var count: int = body.human.mesh.surface_get_array_len(0)
		for recipe in ["fitted", "gear", "jacket", "coat"]:
			if not body.dress(recipe):
				body.free()
				quit(1)
				return
			for frame in 8:
				body.lifting = frame >= 4
				body.seek((frame % 4 + .37) / (8. if body.lifting else 4.))
				var label := "%s %s %.5f" % [id, "lift" if body.lifting else "walk", body.phase]
				await scan(body, label, count, recipe)
		body.free()
		print("Read back ", id)
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify({"people": total, "samples": total * 32, "regions": records,
		"grips": contacts, "renderer": RenderingServer.get_video_adapter_name()}, "  "))
	file.close()
	print(JSON.stringify(contacts))
	quit()
