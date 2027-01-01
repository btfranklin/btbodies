extends SceneTree
const Structure := BTHumanoids.Structure
const Route := preload("res://examples/route.gd")
const WORLD := 2857927792
var generator := BTHumanoids.new()
var lost := []


func _initialize():
	run.call_deferred()


func run():
	var parent := Node3D.new()
	parent.transform = Transform3D(Basis(Vector3.UP, .91), Vector3(-1., .1, 7.))
	root.add_child(parent)
	var seed := Seedpath.create(WORLD).child("person", "port/11")
	var body := generator.generate_body(seed, BTHumanoids.Form.ROBOT)
	parent.add_child(body)
	body.set_process(false)
	body.position = Vector3(1., 0., 2.)
	body.support_lost.connect(func(socket, prop): lost.append([socket, prop]))
	choices(body)
	machines(body)
	finishes(body)
	contacts(body)
	damage(body)
	attachments(body)
	parent.free()
	print("Completed check_structure")
	quit()


func choices(body: BTHumanoids.Body):
	var initial := body.machine
	assert(initial.is_read_only())
	for request in [{"frame":"linkage", "drive":"hub"}, {"hip":"fork"}, {"foot":3}, {"spare":"cap"}]:
		assert(not body.configure_machine(request) and body.machine == initial and not body.last_error.is_empty())
	assert(body.configure_machine({"drive":"long_piston"}) and body.machine.frame == "hydraulic")
	assert(body.configure_machine({}) and body.machine == initial)
	for frame in Structure.FAMILIES:
		var designs := {}
		var options := {"frame":frame}
		var parts := {}
		for i in 256:
			var seed := Seedpath.create(WORLD).child("person", "port/%02d" % i).child("body")
			var spec := Structure.resolve(seed, options)
			assert(spec.frame == frame and Structure.resolve(seed, spec) == spec)
			var changed := Structure.resolve(seed, {"frame":frame,"foot":Structure.FAMILIES[frame].foot[0]})
			for key in Structure.FAMILIES[frame]:
				assert(spec[key] in Structure.FAMILIES[frame][key])
				assert(key == "foot" or spec[key] == changed[key])
				parts[key + "/" + spec[key]] = true
			designs[spec] = true
		assert(parts.size() == 18 and designs.size() > 160)
		print(frame, " produced ", designs.size(), " structural choices in 256 identities")
	# A second body uses the same immutable meshes and its own choices.
	for i in 12:
		var other := generator.generate_body(body.rig.identity, BTHumanoids.Form.ROBOT)
		assert(other.configure_machine({"frame":Structure.FAMILIES.keys()[i%3]}))
		assert(other.set_limb("left_arm", "skeletal", "missing_hand"))
		assert(other.walk() and not other.lift())
		assert(body.machine == initial and body.supports("lift"))
		other.free()


func finishes(body: BTHumanoids.Body):
	var other := generator.generate_body(body.rig.identity, BTHumanoids.Form.ROBOT)
	var coating := body.figure.finish
	for channel in ["enamel", "indicator", "trim"]:
		var pigment: Vector3 = coating.get_shader_parameter(channel)
		assert(pigment.length() > 0. and pigment == other.figure.finish.get_shader_parameter(channel))
	for family in Structure.FAMILIES:
		for chest in Structure.FAMILIES[family].chest:
			assert(body.configure_machine({"chest":chest}))
			assert(other.configure_machine({"chest":chest}))
			var previous := 0
			for level in [BTHumanoids.Detail.FAR, BTHumanoids.Detail.MEDIUM, BTHumanoids.Detail.CLOSE]:
				assert(body.set_detail(level) and other.set_detail(level))
				var triangles := 0
				var found := false
				for i in body.figure.cursor:
					var node: MeshInstance3D = body.figure.pool[i]
					if node.material_override == coating:
						assert(node.mesh == other.figure.pool[i].mesh)
						assert(node.mesh.get_surface_count() == 1)
						found = found or node.mesh.resource_name.begins_with(chest)
						triangles += node.mesh.surface_get_array_index_len(0) / 3
				assert(found and triangles > previous)
				previous = triangles
	body.set_form(BTHumanoids.Form.SKELETON)
	for i in body.figure.cursor:
		var node: MeshInstance3D = body.figure.pool[i]
		assert(node.get_active_material(0) is StandardMaterial3D)
	body.set_form(BTHumanoids.Form.ROBOT)
	assert(body.configure_machine({}) and body.figure.finish == coating)
	other.free()



func contacts(body: BTHumanoids.Body):
	var reference := generator.generate_body(body.rig.identity, BTHumanoids.Form.GUIDES)
	for family in Structure.FAMILIES:
		assert(body.configure_machine({"frame":family}))
		for lifting in [false,true]:
			if lifting:
				assert(body.lift() and reference.lift())
			else:
				assert(body.walk() and reference.walk())
			for phase in [0., .28, .5, .81]:
				assert(body.seek(phase) and reference.seek(phase))
				assert(body.pose == reference.pose and body.figure.actuators.size() == 4)
				for socket in Structure.SOCKETS:
					var side := 0 if socket.begins_with("right") else 1
					var l: Dictionary = body.pose.sides[side]
					var point: Vector3 = l.hand if socket.ends_with("arm") else l.ball
					var tip: Transform3D = body.limb_frame(socket, "tip")
					assert(body.to_global(tip.origin).distance_to(body.figure.to_global(point)) < .00001)
					for site in ["mount","hinge","tip"]:
						var expected: Transform3D = reference.limb_frame(socket,site)
						assert(expected.is_equal_approx(body.limb_frame(socket, site)))
					assert(body.set_limb(socket, "skeletal", "damaged"))
					assert(body.pose == reference.pose and body.figure.actuators.size() == 3)
					assert(body.set_limb(socket, "native"))
	reference.free()


func damage(body: BTHumanoids.Body):
	assert(not body.set_limb("back", "human") and body.limb_frame("back") == null)
	assert(not body.set_limb("left_arm","native","missing_foot"))
	assert(not body.set_limb("right_leg","spare"))
	for socket in Structure.SOCKETS:
		var arm: bool = socket.ends_with("_arm")
		var terminal := "missing_hand" if arm else "missing_foot"
		assert(body.lift() and body.seek(.33))
		var held := body.prop_transform
		assert(body.set_limb(socket,"mechanical",terminal))
		assert(lost.pop_back() == [socket,held])
		assert(not body.playing and not body.pose.has_prop and not body.lifting)
		assert(body.limb_frame(socket, "hinge") and body.limb_frame(socket, "tip") == null)
		assert(not body.lift() and not body.follow(Route.build(body.rig)))
		assert(not body.supports("ladder") and body.walk() == arm)
		assert(body.set_limb(socket,"native","missing"))
		assert(body.limb_frame(socket) and body.limb_frame(socket, "hinge") == null)
		assert(body.figure.actuators.size() == 3)
		assert(body.set_limb(socket,"native","locked"))
		var idle := Route.build(body.rig, "Idle and look")
		assert(body.follow(idle) and arm != body.supported_only)
		var knee: Transform3D = body.limb_frame(socket,"hinge")
		for time in [0., .6, 1.7, 2.8]:
			body.seek_time(time)
			if arm:
				var l: Dictionary = body.pose.sides[Structure.SOCKETS.find(socket)]
				var angle: float = (l.elbow-l.shoulder).angle_to(l.wrist-l.elbow)
				assert(absf(rad_to_deg(angle) - 52.) < .001)
			else:
				assert(knee.is_equal_approx(body.limb_frame(socket,"hinge")))
		assert(body.set_limb(socket,"native","damaged"))
		var drive: Dictionary = body.figure.actuators[Structure.SOCKETS.find(socket)%2*2 + int(arm)]
		assert(drive.cable.envelope >= (.07 if arm else .089) * body.rig.height / 1.74 - .000001)
		var route := Route.build(body.rig)
		assert(body.follow(route))
		var carried := false
		for clip in route.clips:
			if clip.kind == &"carry":
				body.seek_time(clip.start + clip.seconds*.5)
				carried = true
				held = body.prop_transform
				var frame := body.displacement
				assert(body.pose.held and body.set_limb(socket,"native","missing"))
				assert(lost.pop_back() == [socket,held])
				assert(body.displacement == frame and not body.activity and not body.pose.has_prop)
				break
		assert(carried)
		assert(body.set_limb(socket,"native"))
	assert(lost.is_empty())


func attachments(body: BTHumanoids.Body):
	body.set_form(BTHumanoids.Form.HUMAN)
	assert(body.walk() and body.dress("coat"))
	var mount: Transform3D = body.equipment_frame("pack")
	assert(body.set_limb("right_leg","mechanical") and body.set_limb("left_arm","skeletal"))
	for level in [BTHumanoids.Detail.FAR,BTHumanoids.Detail.MEDIUM,BTHumanoids.Detail.CLOSE]:
		assert(body.set_detail(level))
		assert(mount.is_equal_approx(body.equipment_frame("pack")))
		assert(body.human.material.get_shader_parameter("coverage") == Vector4(2.,0.,0.,2.))
		assert(not body.wardrobe.accessories.feet[0].visible)
		assert(body.figure.actuators.size() == 1)
		assert(body.figure.actuators[0].has("cable") == (level != BTHumanoids.Detail.FAR))
	body.set_form(BTHumanoids.Form.ROBOT)
	assert(body.set_limb("right_arm", "human"))
	assert(body.figure.human_coverage() == Vector4(2.,0.,0.,0.) and not body.wardrobe.visible)
	assert(body.set_limb("right_arm","human","missing_hand"))
	assert(body.figure.human_coverage().x == 1.)
	assert(body.set_limb("right_arm","native") and not body.human.visible)
	var faces := BTFaces.new()
	var route := Route.build(body.rig)
	assert(body.follow(route))
	for layout in BTFaces.RobotLayout.values():
		if layout == BTFaces.RobotLayout.GENERATED:
			continue
		assert(body.configure_machine({"frame":Structure.FAMILIES.keys()[layout%3]}))
		var head := faces.generate_robot(body.rig.identity, layout)
		assert(body.attach_head(head,.91))
		for j in 40:
			var t := route.duration*j/40.
			body.seek_time(t)
			assert(head.sample_at(t))
			var expected := BTHumanoids.HeadAttachment.eyes(body.pose, body.rig.height/1.74)
			assert(head.transform.origin.is_equal_approx(expected.origin))
			assert(head.rig.get_bone_pose(1).is_finite())
		assert(body.detach_head() == head)
		head.free()


func machines(body: BTHumanoids.Body):
	var seed := body.rig.seed
	for purpose in Structure.PURPOSES:
		var request := {"purpose": purpose}
		assert(body.configure_machine(request))
		var parts := body.machine
		var limits := body.machine_limits()
		assert(parts.is_read_only() and limits.is_read_only())
		assert(Structure.resolve(seed, parts) == parts)
		assert(parts.purpose == purpose and limits.capacity_kg > 0.)
		assert(body.configure_machine({"purpose": purpose, "drive": parts.drive, "variant": 1}))
		assert(body.machine.drive == parts.drive and body.machine.variant == 1)
		assert(body.configure_machine(request) and body.machine == parts)
		for key in Structure.REQUIREMENTS:
			for bad in [-.01, 1.1, INF, NAN, "auto"]:
				var invalid := request.duplicate()
				invalid[key] = bad
				assert(not body.configure_machine(invalid))
				assert(body.machine == parts and not body.last_error.is_empty())
		assert(not body.lift(limits.capacity_kg + .01))
		assert(body.lift(10.))
		var duration := body.motion_duration()
		for i in 25:
			var t := i / 25.
			assert(body.seek_motion(t))
			var pose := body.pose
			for g in body.figure.actuators:
				assert(rad_to_deg(g.angle) <= limits.travel_deg)
				assert(g.has("secondary") == parts.redundant)
			for j in 2:
				var grip: Vector3 = pose.box + BTHumanoids.Motion.Grip.center(j * 2. - 1., body.rig.height / 1.74)
				assert(grip.distance_to(pose.sides[j].hand) < .00001)
			assert(body.seek(body.phase) and body.pose == pose)
		assert(body.seek_motion(.2))
		var phase := body.phase
		assert(body.seek_motion(0.))
		for i in 12:
			body._process(duration / 60.)
		assert(absf(body.phase - phase) < .00001)
		assert(body.walk())
		var plan := Route.build(body.rig, "Carry case")
		assert(body.follow(plan, 8.))
		body.advance(body.motion_duration() * .24)
		var transfer := body.elapsed
		assert(body.seek_motion(.24) and absf(body.elapsed - transfer) < .00001)
		assert(not body.follow(plan, 2. * limits.capacity_kg) and body.activity == plan)
		assert(body.lift(10.) and is_equal_approx(body.motion_duration(), duration))
		assert(body.walk())
	assert(body.configure_machine({"purpose":"precision"}))
	assert(body.machine.frame == "rotary" and body.machine.hand == "digits")
	var kept := body.machine
	assert(not body.configure_machine({"purpose":"precision", "load":1.}))
	assert(body.machine == kept and "moment" in body.last_error)
	assert(body.configure_machine({"purpose":"heavy_labor","drive":"piston"}))
	var piston := body.motion_duration()
	assert(body.machine_limits().stroke_m > 0.)
	assert(body.configure_machine({"purpose":"heavy_labor","drive":"long_piston"}))
	assert(body.motion_duration() > piston)
	for job in ["expedition", "industrial"]:
		assert(body.configure_machine({"purpose":job}))
		var intact := body.machine_limits()
		assert(body.set_limb("right_arm", "native", "damaged"))
		var fraction: float = body.machine_limits().capacity_kg / intact.capacity_kg
		assert(fraction < 1. and (fraction > .5) == (job == "expedition"))
		assert(body.set_limb("right_arm", "native"))
		assert(body.machine_limits() == intact)
	assert(body.configure_machine({}) and body.walk())
	body.playing = false
