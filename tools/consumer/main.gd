extends Node3D
const Surveyor := preload("res://examples/heads/surveyor.tscn")


func _ready():
	var person := Seedpath.create(2857927792).child("person", "port/00")
	var bodies := BTBodies.new()
	var data := PackedVector3Array()
	for form in BTBodies.Form.values():
		var body := bodies.generate(person, form)
		add_child(body)
		body.walk()
		body.seek(.34)
		for j in body.figure.cursor:
			var piece: MeshInstance3D = body.figure.pool[j]
			if not piece.mesh or piece.mesh.get_surface_count() == 0:
				get_tree().quit(1)
				return
			data.append(piece.position)
		var head := Surveyor.instantiate() as Node3D
		if not body.attach_head(head):
			head.free()
			get_tree().quit(1)
			return
		var marker := head.get_node("HeadAnchor") as Marker3D
		var eyes := head.transform * marker.transform
		var unit := body.rig.height / 1.74
		if not eyes.origin.is_equal_approx(body.pose.skull + Vector3(0., .018, .065) * unit):
			get_tree().quit(1)
			return
		data.append(eyes.origin)
		body.lift()
		body.seek(.5)
		data.append(body.pose.box)
		eyes = head.transform * marker.transform
		data.append(eyes.origin)
		data.append(eyes.basis.z)
		if eyes.basis.z.y <= 0. or body.get_head() != head or body.detach_head() != head:
			get_tree().quit(1)
			return
		head.free()
		body.free()
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(data.to_byte_array())
	print("BTBodies pose ", context.finish().hex_encode())
	get_tree().quit()
