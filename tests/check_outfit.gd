extends SceneTree
const Route := preload("res://examples/route.gd")


func _initialize():
	run.call_deferred()


func check_patterns(body: BTHumanoids.Body):
	var meshes := body.human.data.meshes
	var full: PackedByteArray = meshes[0].surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
	for mesh in meshes:
		var arrays := mesh.surface_get_arrays(0)
		var pattern: PackedByteArray = arrays[Mesh.ARRAY_CUSTOM0]
		var addresses: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		assert(pattern.size() == addresses.size() * 4)
		for i in addresses.size():
			assert(pattern.decode_u32(i * 4) == full.decode_u32(roundi(addresses[i].x) * 4))


func check_drape():
	var seed := Seedpath.create(2857927792).child("person", "port/03")
	var overrides := preload("profile_limits.gd").sample(1.)
	var rig := BTHumanoids.Motion.new(seed, BTHumanoids.Build.LONG_LEGS, BTHumanoids.Pelvis.FEMALE, overrides)
	var wear := BTHumanoids.Body.Wardrobe.new(rig, {})
	var cloth := wear.tails
	var plan := Route.build(rig, "Sit and stand")
	for frame in 32:
		var phase := (frame + .45) / 32.
		var lifting := frame % 2 == 0
		var t := phase * plan.duration
		var pose := rig.lift(phase) if lifting else plan.sample(t)
		for level in [1, 2, 3]:
			cloth.apply(pose, wear.mount("belt", pose), level, true, false, wear.history(pose, null if lifting else plan, t, phase))
			var size := cloth.rows * cloth.columns
			assert(cloth.points[0] == cloth.points[size])
			for side in 2:
				var leg: Dictionary = pose.sides[side]
				var axis: Vector3 = (leg.knee - leg.hip).normalized()
				for j in range(cloth.columns, size):
					var index := side * size + j
					var point := cloth.points[index]
					var limit := cloth.lengths[side * cloth.columns + j % cloth.columns]
					assert(point.distance_to(cloth.points[index - cloth.columns]) <= limit + .00001)
					var along := clampf((point - Vector3(leg.hip)).dot(axis), 0., rig.thigh)
					var room := cloth.radius * lerpf(1.22, .87, smoothstep(0., .31 * wear.unit, along))
					assert(point.distance_to(leg.hip + axis * along) >= room - .0005)
					if not lifting and absf(point.x) < .252 and point.z >= pose.seat.z - .196:
						assert(point.y >= pose.seat.y)
	wear.free()


func run():
	check_drape()
	var seed := Seedpath.create(2857927792).child("person", "port/11")
	var actors := BTHumanoids.new()
	var body := actors.generate_body(seed, BTHumanoids.Form.HUMAN)
	root.add_child(body)
	body.transform = Transform3D(Basis(Vector3.UP, .74), Vector3(-5., 1., 3.))
	var rig := body.rig
	var plan := Route.build(rig, "Carry case")
	assert(body.follow(plan))
	body.advance(.35 * plan.duration)
	var t := body.elapsed
	var prop := body.prop_transform
	assert(body.dress("coat"))
	var wear := body.wardrobe
	assert(wear.measurements.is_read_only() and wear.measurements.waist > .3)
	assert(wear.measurements.hips > .4 and wear.measurements.chest > .4)
	assert(not wear.accessories.crown.visible)
	var head := Node3D.new()
	assert(body.attach_head(head))
	assert(wear.accessories.crown.visible)
	check_patterns(body)
	var twin := actors.generate_body(seed, BTHumanoids.Form.HUMAN)
	root.add_child(twin)
	assert(twin.dress("coat") and twin.wardrobe.tails.mesh == wear.tails.mesh)
	assert(twin.wardrobe.tails.material != wear.tails.material)
	for slot in ["pack", "holster"]:
		var socket: Transform3D = body.equipment_frame(slot)
		var piece: Node3D = wear.kit.get(slot)
		assert((body.global_transform * socket).origin.distance_to(piece.global_position) < .00001)
	assert(body.equipment_frame("blade") == null)
	var saved := body.outfit
	assert(not body.equip("belt", false) and not body.equip("shirt", false))
	assert(not body.equip("strap", false) and not body.equip("hat", 2))
	assert(not body.equip("footwear", "felt") and not body.dress("bad"))
	assert(saved == body.outfit and saved.is_read_only())
	assert(body.equip("footwear", "shoes") and body.equip("hat", false))
	assert(not wear.accessories.crown.visible and wear.kit.pack.visible)
	assert(twin.outfit.hat and twin.outfit.footwear == "boots")
	body.cutaway = true
	assert(not wear.kit.pack.visible and wear.kit.holster.visible)
	body.cutaway = false
	assert(body.equip("outer", "jacket") and not wear.tails.visible)
	assert(body.dress("base") and not wear.kit.pack.visible)
	assert(body.dress("fitted", seed))
	assert(body.equip("belt", true) and body.equip("holster", true))
	assert(body.equip("outer", "coat") and body.tailor({"roll": .4}))
	assert(twin.dress("fitted", seed, {"holster": true, "outer": "coat", "belt": true}, {"roll": .4}))
	assert(twin.outfit == body.outfit and twin.tailoring == body.tailoring)
	assert(not twin.dress("fitted", seed, {"holster": true}))
	assert(not twin.dress("base", seed, {}, {"roll": 1.1}))
	assert(twin.outfit == body.outfit and twin.tailoring == body.tailoring)
	assert(body.dress("seeded") and twin.dress("seeded"))
	assert(body.outfit == twin.outfit and wear.dye == twin.wardrobe.dye)
	assert(body.rig == rig and body.activity == plan and body.playing and body.elapsed == t)
	assert(body.prop_transform == prop and body.get_head() == head)
	assert(body.dress("coat"))
	body.walk()
	body.seek(.19)
	var moving := wear.tails.points.duplicate()
	body.coat_motion = false
	assert(moving != wear.tails.points)
	body.coat_motion = true
	body.seek(.83)
	body.position += Vector3(45., 0., 85.)
	body.seek(.19)
	assert(moving == wear.tails.points)
	for level in [BTHumanoids.Detail.FAR, BTHumanoids.Detail.MEDIUM, BTHumanoids.Detail.CLOSE]:
		body.set_detail(level)
		assert(wear.tails.columns * wear.tails.rows * 2 == [0, 96, 48, 32][level])
	assert(moving == wear.tails.points)
	var rest := BTHumanoids.Activity.new(rig)
	rest.idle(1.)
	assert(body.follow(rest))
	body.seek_time(.86)
	assert(wear.tails.lag(body.pose, wear.history(body.pose, rest, body.elapsed, body.phase)).length() < .01)
	body.set_form(BTHumanoids.Form.ROBOT)
	assert(not wear.visible and not body.dress("gear"))
	body.set_form(BTHumanoids.Form.HUMAN)
	assert(wear.visible and wear.tails.visible and body.get_head() == head)
	assert(body.detach_head() == head and not wear.accessories.crown.visible)
	head.free()
	twin.free()
	body.free()
	print("Completed check_outfit")
	quit()
