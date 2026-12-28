extends SceneTree
const Attachment := BTBodies.HeadAttachment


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
	var generator := BTBodies.new()
	for build in BTBodies.Build.values():
		var body := generator.generate(person, BTBodies.Form.ROBOT, build)
		check_attachment(body)
		body.free()
	var body := generator.generate(person)
	check_ownership(body)
	check_portrait(body)
	body.free()
	print("Completed check_heads")
	quit()


func check_attachment(body: BTBodies.Body):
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
	for form in BTBodies.Form.values():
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
				assert((head.radii * size).is_equal_approx(Vector2(.054, .05)))
				assert(not body.figure.show_upper_neck)
	assert(body.detach_head() == head)
	assert(head.transform == original and head.radii == Vector2.ZERO)
	assert(head.get_parent() == null and body.figure.show_upper_neck)
	head.free()


func check_ownership(body: BTBodies.Body):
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
	var count := body.figure.cursor
	assert(body.detach_head() == null)
	assert(body.figure.cursor < count)
	assert(body.attach_head(head))
	assert(not body.restore_head())
	var eyes := body.figure.transform * head.transform
	assert(eyes.basis.orthonormalized().is_equal_approx(Basis.IDENTITY))
	assert(body.figure.show_upper_neck)
	assert(body.detach_head() == head)
	assert(body.restore_head() and body.figure.cursor == count)
	assert(body.attach_head(head))
	head.free()
	assert(body.restore_head())


func check_portrait(body: BTBodies.Body):
	var face := BTFaces.new().generate_portrait(body.rig.identity)
	assert(body.attach_head(face, .91))
	body.lift()
	body.seek(.47)
	var material: ShaderMaterial = face.get_active_material(0)
	var rim: Transform3D = face.transform * material.get_shader_parameter("collar")
	assert(rim.origin.is_equal_approx(Attachment.collar(body.pose).origin))
	assert(body.detach_head() == face)
	assert(material.get_shader_parameter("collar_radii") == Vector2.ZERO)
	face.free()
