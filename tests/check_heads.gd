extends SceneTree
const Attachment := BTHumanoids.HeadAttachment


class FlexibleHead extends Node3D:
	var skin_color := Color("a76e54")
	var frame: Transform3D
	var radii: Vector2

	func fit_neck(collar: Transform3D, opening: Vector2) -> bool:
		frame = collar
		radii = opening
		return true

	func clear_collar():
		radii = Vector2.ZERO


func _initialize():
	var person := Seedpath.create(2857927792).child("person", "port/00")
	var generator := BTHumanoids.new()
	check_hat(person)
	for build in BTHumanoids.Build.values():
		var body := generator.generate_body(person, BTHumanoids.Form.ROBOT, build)
		check_attachment(body)
		body.free()
	for side in [-1., 1.]:
		var traits := preload("profile_limits.gd").sample(side)
		var extreme := generator.generate_body(person, BTHumanoids.Form.GUIDES, 5, 2, traits)
		check_attachment(extreme)
		check_portrait(extreme)
		extreme.free()
	for years in [6., 13., 15.5, 17.]:
		var child := generator.generate_body(person, BTHumanoids.Form.GUIDES, BTHumanoids.Build.BALANCED,
			BTHumanoids.Pelvis.GENERATED, {"age_years": years})
		check_portrait(child)
		child.free()
	var body := generator.generate_body(person)
	check_ownership(body)
	check_rigid_heads(body)
	check_portrait(body)
	body.free()
	print("Completed check_heads")
	quit()


func check_attachment(body: BTHumanoids.Body):
	var head := FlexibleHead.new()
	head.position = Vector3(1., 2., 3.)
	var original := head.transform
	var marker := Marker3D.new()
	marker.name = "HeadAnchor"
	marker.position = Vector3(.1, .08, -.02)
	marker.rotation = Vector3(.4, 1., -.3)
	head.add_child(marker)
	assert(Attachment.create(head).skin_color(Color.WHITE) == head.skin_color)
	var unit := body.rig.height / 1.74
	var size := .86
	assert(body.attach_head(head, size))
	for form in BTHumanoids.Form.values():
		body.set_form(form)
		for lift in [false, true]:
			if lift:
				body.lift()
			else:
				body.walk()
			for phase in [0., .15, .5, .88]:
				body.seek(phase)
				var eyes := head.transform * marker.transform
				var look := -eyes.basis.z.normalized()
				assert(eyes.basis.get_scale().is_equal_approx(Vector3.ONE * size * unit))
				assert(look.y < 0. if lift else look.is_equal_approx(Vector3.BACK))
				var offset := (eyes.basis.y.normalized() * .018 + look * .065) * unit
				assert(eyes.origin.is_equal_approx(body.pose.skull + offset))
				var rim := Attachment.collar(body.pose).rotated_local(Vector3.UP, PI)
				assert((head.transform * head.frame).orthonormalized().is_equal_approx(rim))
				assert((head.radii * size).is_equal_approx(body.rig.profile.measurements.collar_radii / unit))
				assert(not body.figure.show_upper_neck)
	assert(body.detach_head() == head)
	assert(head.transform == original and head.radii == Vector2.ZERO)
	assert(head.get_parent() == null and body.figure.show_upper_neck)
	head.free()


func check_ownership(body: BTHumanoids.Body):
	var head := Node3D.new()
	assert(Attachment.create(head).skin_color(Color.TAN) == Color.TAN)
	assert(not body.attach_head(head, NAN))
	assert(not body.attach_head(head, 0.))
	var anchor := Marker3D.new()
	anchor.name = "HeadAnchor"
	anchor.scale = Vector3(1., 2., 1.)
	head.add_child(anchor)
	assert(not body.attach_head(head))
	anchor.free()
	assert(body.get_head() == null and body.detach_head() == null)
	assert(body.attach_head(head))
	assert(body.get_head() == head)
	var spare := Node3D.new()
	assert(not body.attach_head(spare))
	assert(spare.get_parent() == null and body.get_head() == head)
	spare.free()
	var eyes := body.figure.transform * head.transform
	assert(eyes.basis.orthonormalized().is_equal_approx(Basis.IDENTITY))
	assert(body.figure.show_upper_neck)
	assert(body.detach_head() == head)
	assert(body.get_head() == null and body.figure.show_upper_neck)
	assert(body.attach_head(head))
	head.free()
	assert(body.get_head() == null)


func check_rigid_heads(body: BTHumanoids.Body):
	var faces := BTFaces.new()
	for kind in [BTFaces.HeadType.SKULL, BTFaces.HeadType.ROBOT]:
		var skull: bool = kind == BTFaces.HeadType.SKULL
		body.set_form(BTHumanoids.Form.SKELETON if skull else BTHumanoids.Form.ROBOT)
		var head := faces.generate_head(body.rig.identity, kind)
		assert(body.attach_head(head))
		assert(head.get_parent() == body.figure)
		assert(head.sample_at(1.1))
		var joint: Transform3D = head.rig.get_bone_pose(1)
		assert(not joint.is_equal_approx(Transform3D.IDENTITY))
		body.walk()
		body.seek(.28)
		var eyes := head.transform
		assert(eyes.origin.is_equal_approx(Attachment.eyes(body.pose, body.rig.height / 1.74).origin))
		body.lift()
		body.seek(.5)
		assert(head.transform.basis.z.y > eyes.basis.z.y)
		assert(head.rig.get_bone_pose(1).is_equal_approx(joint))
		assert(body.detach_head() == head)
		head.free()


func check_portrait(body: BTHumanoids.Body):
	var traits := BTFaces.Controls.new()
	traits.age_years = body.rig.profile.values.age_years
	var faces := BTFaces.new()
	assert(faces.get_traits(body.rig.identity, traits).age_years == traits.age_years)
	var face := faces.generate_portrait(body.rig.identity, traits)
	assert(body.attach_head(face, .91))
	body.lift()
	body.seek(.47)
	var material: ShaderMaterial = face.get_active_material(0)
	var rim: Transform3D = face.transform * material.get_shader_parameter("collar")
	assert(rim.origin.is_equal_approx(Attachment.collar(body.pose).origin))
	var radii: Vector2 = material.get_shader_parameter("collar_radii")
	assert((radii * face.scale.x).is_equal_approx(body.rig.profile.measurements.collar_radii))
	assert(body.walk() and body.seek(.29))
	for level in 4:
		face.set_detail(level)
		material = face.get_active_material(0)
		rim = face.transform * material.get_shader_parameter("collar")
		assert(rim.origin.is_equal_approx(Attachment.collar(body.pose).origin))
	assert(body.detach_head() == face)
	assert(material.get_shader_parameter("collar_radii") == Vector2.ZERO)
	face.free()


func check_hat(person: Seedpath.Seed):
	var body := BTHumanoids.new().generate_body(person, BTHumanoids.Form.HUMAN)
	assert(body.dress("fitted") and body.equip("hat", true))
	var crown := body.wardrobe.accessories.crown
	assert(not crown.visible)
	var custom := Node3D.new()
	var marker := Marker3D.new()
	custom.add_child(marker)
	marker.name = "HatAnchor"
	marker.position = Vector3(.004, .054, .072)
	marker.set_meta("hat_size", Vector2(.09, -1.))
	assert(not body.attach_head(custom) and "hat_size" in body.last_error)
	assert(not custom.get_parent() and not body.get_head())
	marker.remove_meta("hat_size")
	assert(body.attach_head(custom))
	assert(crown.visible and crown.position.is_equal_approx(custom.transform * marker.position))
	assert(body.detach_head() == custom and not crown.visible)
	marker.free()
	assert(body.attach_head(custom) and crown.visible)
	assert(body.detach_head() == custom)
	custom.free()
	var controls := BTFaces.Controls.new()
	controls.hair_length = .97
	controls.hair_style = "high_tail"
	controls.thinning = 0.
	var portrait := BTFaces.new().generate_portrait(person, controls, 2)
	assert(body.attach_head(portrait, .91))
	assert(portrait._depth > 0.)
	assert(body.get_headwear().choice == "desert_hat")
	var cap := portrait.headwear_block("cap", {"rear":.022,"stretch":.003})
	var preview := portrait.inspect_headwear([cap])
	assert(body.equip_headwear("cap").exits == preview.exits)
	assert(body.get_headwear().items == preview.items and portrait.get_headwear() == preview)
	var piece := crown.get_child(0)
	assert(body.equip_headwear("helmet").decision == "incompatible")
	assert(crown.get_child(0) == piece and portrait.get_headwear() == preview)
	var alternate := body.equip_headwear("helmet", false, ["cap"])
	assert(alternate.adjustment == "alternate" and alternate.choice == "cap")
	var helmet := body.equip_headwear("helmet", true)
	assert(helmet.adjustment == "lower_tie" and helmet.items[0].expansion == 0.)
	var planned := BTHumanoids.Headwear.plan(portrait, "hat_over_scarf", true)
	var shells := BTHumanoids.Headwear.prepare(portrait, planned)
	assert(shells)
	while not shells.advance():
		OS.delay_msec(1)
	var layered := body.equip_headwear("hat_over_scarf", true)
	var reference := Node3D.new()
	BTHumanoids.Headwear.build(reference, portrait.get_head_fit(), planned)
	for i in 2:
		var actual: ArrayMesh = crown.get_child(i).mesh
		var direct: ArrayMesh = reference.get_child(i).mesh
		assert(actual.surface_get_arrays(0) == direct.surface_get_arrays(0))
	reference.free()
	assert(layered.items.size() == 2 and crown.get_child_count() == 2)
	assert(layered.items[1].minimum >= layered.items[1].clearance)
	assert(body.equip_headwear("goggles_over_wrap", true).items[1].slot == "eyes")
	var cover := body.equip_headwear("dust_cover")
	assert(cover.conceal_beard)
	var mask: Mesh = crown.get_child(0).mesh
	var points: PackedVector3Array = mask.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	# SurfaceTool can reorder vertices when generating normals.
	var nose: Vector3 = portrait.get_head_fit().landmarks.nose_tip
	var gap := INF
	for point in points:
		var contact: Vector3 = cover.items[0].frame * point
		if contact.z < nose.z and contact.y > nose.y:
			gap = minf(gap, nose.distance_to(contact))
	assert(gap < .01)
	assert(body.equip_headwear("cap").choice == "cap")
	for i in 8:
		body.seek(i * .125)
		portrait.sample_at(i * .57)
		var target: Transform3D = portrait.transform * portrait.get_node("HatAnchor").transform
		assert(crown.position.distance_to(target.origin) < .001)
		assert(crown.basis.orthonormalized().is_equal_approx(target.basis.orthonormalized()))
	body.set_form(BTHumanoids.Form.ROBOT)
	assert(not body.wardrobe.visible and portrait.get_headwear().is_empty())
	body.set_form(BTHumanoids.Form.HUMAN)
	assert(body.wardrobe.visible and crown.visible and portrait.get_headwear() == preview)
	assert(body.detach_head() == portrait and portrait._depth == 0.)
	assert(portrait.get_headwear().is_empty())
	portrait.sample_at(9.)
	assert(not crown.visible and not portrait.get_parent())
	body.free()
	portrait.free()
