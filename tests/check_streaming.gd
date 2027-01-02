extends SceneTree
## Exercise a staged human with a separate motion solver and host clock.


func _initialize():
	run.call_deferred()


func run():
	var people := BTHumanoids.new()
	var seed := Seedpath.create(2857927792).child("person", "port/11")
	var controls := BTFaces.Controls.new()
	controls.history = {"training": .4, "weight": .3}
	var identity := people.faces.resolve(seed, controls)
	var build := BTHumanoids.Build.COMPACT
	var pelvis := BTHumanoids.Pelvis.FEMALE
	var shape := {"muscle": .3}
	var motion := {"assurance": -.25}
	var cache := people.human_cache
	assert(not people.prepare_skin(null))
	assert(not people.prepare_skin(identity, build, pelvis, {"age_years": 30.}))
	var rig := people.motion_for_identity(identity, build, pelvis, shape, motion)
	assert(rig and cache.entries.is_empty())
	var job := people.prepare_skin(identity, build, pelvis, shape, motion)
	assert(job)
	await process_frame
	job.cancel()
	assert(job.advance() and cache.entries.is_empty())
	job = people.prepare_skin(identity)
	await process_frame
	job.request_cancel()
	while not job.advance():
		await process_frame
	assert(cache.entries.is_empty() and cache.misses == 0)
	job = people.prepare_skin(identity)
	await process_frame
	job = null
	assert(cache.entries.is_empty())

	job = people.prepare_skin(identity, build, pelvis, shape, motion)
	assert(job)
	var head := people.faces.prepare_resolved(people.portrait_cache, identity, 1)
	while not head.advance():
		await process_frame
	while not job.advance():
		await process_frame
	assert(job.advance() and cache.misses == 1)
	assert(people.prepare_skin(identity, build, pelvis, shape, motion).advance())
	var body := people.from_identity(identity, build, pelvis, shape, motion)
	assert(body and cache.misses == 1 and cache.hits == 2)
	assert(body.rig.profile.values == rig.profile.values and body.rig.walk(.23) == rig.walk(.23))
	root.add_child(body)
	assert(body.dress("fitted") and body.equip("footwear", "boots"))
	assert(body.walk())
	var sample := rig.stand()
	sample.look = Basis(Vector3.UP, .28)
	sample.sides[0].curl = .9
	var before := sample.duplicate(true)
	assert(body.apply_pose(sample, 4.2))
	assert(not body.playing and sample == before)
	assert(body.human.material.get_shader_parameter("action_row") > 0)
	assert(is_equal_approx(body.get_air_sample().time, 4.2))
	assert(body.pose.sides[0].curl == .9)
	var head_at := body.get_head().transform
	assert(not body.apply_pose({}, 0.) and not body.apply_pose(sample, NAN))
	await process_frame
	assert(body.get_head().transform == head_at and body.elapsed == 4.2)
	# An extreme host tilt pivots around the wrist and updates the
	# resolved hand point, leaving the host's original pose intact.
	var free: Dictionary = sample.sides[1]
	var offset := rig.profile.wrist_offset() * (rig.height / 1740.)
	var axis: Vector3 = free.wrist.direction_to(free.elbow)
	var palm := BTHumanoids.Body.Hand.PALM.normalized()
	free.hand_basis = Basis(Quaternion(palm, axis)) * Basis(Vector3.RIGHT, 1.2)
	free.hand = free.wrist - free.hand_basis * offset
	var requested: Vector3 = free.hand
	assert(body.apply_pose(sample, 4.5))
	var resolved: Dictionary = body.pose.sides[1]
	assert(free.hand == requested and resolved.wrist == free.wrist)
	assert(resolved.hand.distance_to(requested) > .01)
	assert(resolved.hand.is_equal_approx(resolved.wrist - resolved.hand_basis * offset))
	var stride := rig.walk(.31)
	assert(body.apply_pose(stride, 5.))
	assert(body.pose.sides[0].heel == stride.sides[0].heel)
	assert(body.get_head().transform != head_at)
	assert(body.set_detail(BTHumanoids.Detail.FAR))
	assert(body.elapsed == 5. and body.human.material.get_shader_parameter("action_row") > 0)
	body.free()
	print("Completed check_streaming")
	quit()
