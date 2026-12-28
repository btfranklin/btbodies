extends Node3D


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
		body.lift()
		body.seek(.5)
		data.append(body.pose.box)
		body.free()
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(data.to_byte_array())
	print("BTBodies pose ", context.finish().hex_encode())
	get_tree().quit()
