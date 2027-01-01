extends SceneTree
## Exercise the actual blocks and fitted frames, without a portrait dependency.
const Accessories := preload("res://addons/bthumanoids/wear/accessories.gd")
const Last := Accessories.Last
const Route := preload("res://examples/route.gd")


func tread(mesh: ArrayMesh):
	var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for distance in [0., Last.BALL, Last.LENGTH]:
		var bottom := INF
		var top := false
		for p in points:
			if is_equal_approx(p.z, distance * .001):
				bottom = minf(bottom, p.y)
				top = top or is_equal_approx(p.y, Last.SOLE * .001)
		assert(is_zero_approx(bottom))
		assert(top)


func check_feet(gear: Accessories, pose: Dictionary):
	for side in 2:
		var leg: Dictionary = pose.sides[side]
		var item := gear.feet[side]
		var mat := item.material_override as ShaderMaterial
		var heel := item.position
		var ball := item.transform * (Vector3.BACK * Last.BALL * .001)
		var angle: float = mat.get_shader_parameter("hinge")
		var toe := ball + item.transform.basis * Vector3.BACK.rotated(Vector3.RIGHT, angle) * ((Last.LENGTH - Last.BALL) * .001)
		assert(heel.distance_to(leg.heel) < .00001 and ball.distance_to(leg.ball) < .00001)
		assert(toe.distance_to(leg.toe) < .00001)
		assert((item.transform * (Last.AXLE * .001)).distance_to(leg.ankle) < .00001)
		var shin: Basis = mat.get_shader_parameter("shin")
		assert((item.transform.basis * shin.y).normalized().distance_to((leg.knee - leg.ankle).normalized()) < .00001)


func _initialize():
	var person := Seedpath.create(2857927792).child("person", "port/03")
	for kind in ["shoes", "boots"]:
		for level in range(1, 4):
			tread(Last.pattern(kind, level))
	for build in BTHumanoids.Motion.TYPES.size():
		var rig := BTHumanoids.Motion.new(person, build)
		var gear := Accessories.new(rig)
		var pose := rig.stand()
		var head := Node3D.new()
		var anchor := Marker3D.new()
		anchor.name = "HatAnchor"
		head.add_child(anchor)
		anchor.position = Vector3(.01, .076, .101)
		anchor.set_meta("hat_size", Vector2(.084, .12))
		var route := Route.build(rig)
		for frame in 90:
			pose = rig.walk(frame / 30.) if frame < 30 else route.sample(route.duration * (frame - 30) / 60.)
			head.transform = BTHumanoids.Body.HeadAttachment.eyes(pose, 1.)
			gear.apply(pose, 1 + frame % 3, head, "boots" if frame % 2 else "shoes", true, Color.BROWN, Color.TAN)
			assert(gear.crown.visible)
			assert(gear.crown.position.distance_to(head.transform * anchor.position) < .00001)
			assert(is_equal_approx(gear.crown.basis.x.length() * Accessories.HAT.x, .084))
			check_feet(gear, pose)
		anchor.set_meta("hat_size", Vector2(-.8, .11))
		gear.apply(pose, 1, head, "boots", true, Color.BROWN, Color.TAN)
		assert(not gear.crown.visible and "hat_size" in gear.last_error)
		gear.apply(pose, 1, null, "bare", true, Color.BROWN, Color.TAN)
		assert(not gear.crown.visible and not gear.feet[0].visible and not gear.feet[1].visible)
		head.free()
		gear.free()
	print("Completed check_accessories")
	quit()
