extends SceneTree


func _initialize():
	run.call_deferred()


func run():
	var seed := Seedpath.create(2857927792).child("person", "port/11")
	var actors := BTHumanoids.new()
	assert(not actors.generate(null, BTHumanoids.Form.GUIDES) and actors.last_error)
	var guide := actors.generate_body(seed, BTHumanoids.Form.GUIDES)
	assert(guide and actors.last_error.is_empty())
	guide.free()
	var edits := BTFaces.Controls.new()
	edits.age_years = 12.5
	edits.skin_tone = .4
	edits.history = {"weight": -.35, "training": .2, "sun": .75}
	var resolved := actors.faces.resolve(seed, edits)
	actors.portrait_cache = BTFaces.PortraitCache.new(1)
	assert(actors.prepare_identity(resolved))
	var actor := actors.from_identity(resolved)
	assert(actors.human_cache.misses == 1 and actors.human_cache.hits == 1)
	assert(actors.portrait_cache.misses == 1 and actors.portrait_cache.hits == 1)
	var twin := actors.from_identity(resolved)
	assert(actor.human.data == twin.human.data and actor.human.material != twin.human.material)
	var portrait := actor.get_head() as BTFaces.Portrait
	var copy := twin.get_head() as BTFaces.Portrait
	assert(portrait.mesh == copy.mesh and portrait != copy)
	assert(portrait.get_surface_override_material(0) != copy.get_surface_override_material(0))
	var original := copy.get_pose()
	assert(portrait.set_pose("smile") and portrait.get_pose() != original and copy.get_pose() == original)
	actors.portrait_cache.evict_oldest()
	assert(portrait.sample_at(.6) and copy.mesh == portrait.mesh)
	twin.free()
	assert(actor.identity == resolved and actor.rig.identity.equals(seed))
	assert(actor.rig.profile.values.age_years == 12.5)
	assert(actor.get_head() is BTFaces.Portrait and actor.skin_color == actor.get_head().skin_color)
	assert(actor.condition.weight == -.35 and actor.condition.training == .2)
	assert(actor.set_condition({"fatigue": .1}) and actor.condition.weight == -.35)
	assert(actor.dress("fitted") and actor.walk() and actor.seek(.25))
	assert(actor.is_ancestor_of(actor.get_head()))
	var other := actors.from_identity(resolved, BTHumanoids.Build.BROAD)
	assert(other.get_head() != actor.get_head() and other.rig.profile.values.age_years == resolved.age_years)
	other.free()
	actor.free()
	var adult := actors.generate(seed)
	assert(adult.identity.age_years == BTFaces.seeded_age(seed))
	assert(adult.get_head() is BTFaces.Portrait)
	check_culling(actors, adult)
	adult.free()
	for form in [BTHumanoids.Form.SKELETON, BTHumanoids.Form.ROBOT]:
		var model := actors.generate(seed, form)
		assert(model.get_head() is BTFaces.Articulated)
		assert(model.identity.type == BTHumanoids.HEAD_TYPES[form])
		assert(model.identity.age_years == model.rig.profile.values.age_years)
		assert(model.walk() and model.seek(.32))
		model.free()
	check_finishes(actors)
	print("Completed check_humanoids")
	quit()


func check_culling(actors: BTHumanoids, body: BTHumanoids.Body):
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var portrait := body.get_head() as BTFaces.Portrait
	var plan := BTHumanoids.Activity.new(body.rig)
	assert(plan.travel([.9, 1., 1.2, 1.]))
	var events := []
	body.contact.connect(func(kind, side, time): events.append({"kind":kind, "side":side, "time":time}))
	var misses := actors.portrait_cache.misses
	body.position.z = 5.
	root.add_child(body)
	assert(body.follow(plan))
	body.advance(plan.duration)
	assert(not body.figure.visible and portrait.detail_level == 1 and actors.portrait_cache.misses == misses)
	assert(not events.is_empty() and events == plan.events)
	var reference := actors.from_identity(body.identity)
	reference.position.z = -5.
	root.add_child(reference)
	var replay := BTHumanoids.Activity.new(reference.rig)
	assert(replay.travel([.9, 1., 1.2, 1.]) and reference.follow(replay))
	reference.advance(replay.duration)
	body.position = reference.position
	body.set_detail(BTHumanoids.Detail.AUTO)
	assert(body.figure.visible and body.pose == reference.pose)
	assert(portrait.transform.is_equal_approx(reference.get_head().transform))
	assert(portrait.detail_level == reference.get_head().detail_level)
	reference.free()
	camera.free()


func check_finishes(actors: BTHumanoids):
	var world := Seedpath.create(2857927792)
	for i in 25:
		var robot := actors.generate(world.child("person", "port/%02d" % i), BTHumanoids.Form.ROBOT)
		var paint: Vector3 = robot.figure.finish.get_shader_parameter("enamel")
		var head := robot.get_head() as MeshInstance3D
		var surface := (head.mesh as ArrayMesh).surface_find_by_name("Enamel")
		assert(surface >= 0)
		var colors: PackedColorArray = head.mesh.surface_get_arrays(surface)[Mesh.ARRAY_COLOR]
		var matched := false
		for color in colors:
			if Vector3(color.r, color.g, color.b).distance_to(paint) < .007:
				matched = true
				break
		assert(matched, "Head and body enamel mismatch on port/%02d" % i)
		robot.free()
