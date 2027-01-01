extends Node3D
const Surveyor := preload("res://examples/heads/surveyor.tscn")


func _ready():
	var person := Seedpath.create(2857927792).child("person", "port/00")
	var bodies := BTHumanoids.new()
	var traits := {"hand_span": .82, "cadence": -.34, "shoulder_breadth": .24}
	var build := BTHumanoids.Build.GENERATED
	var pelvis := BTHumanoids.Pelvis.GENERATED
	if not bodies.prepare_human(person, build, pelvis, traits):
		get_tree().quit(1)
		return
	var data := PackedVector3Array()
	for form in BTHumanoids.Form.values():
		var body := bodies.generate(person, form, build, pelvis, traits)
		if not body or body.rig.profile.values.cadence != traits.cadence:
			get_tree().quit(1)
			return
		add_child(body)
		if form != BTHumanoids.Form.GUIDES:
			if not body.get_head() or body.identity.type != BTHumanoids.HEAD_TYPES[form]:
				get_tree().quit(1)
				return
			if form == BTHumanoids.Form.HUMAN:
				var portrait := body.get_head() as BTFaces.Portrait
				if (not portrait or not body.dress("fitted") or not body.walk() or not body.seek(.24)
						or not body.set_detail(BTHumanoids.Detail.FAR) or not portrait.set_detail(3)
						or not portrait.sample_at(.5) or not body.seek(.56) or not body.wardrobe.visible
						or body.active_detail != BTHumanoids.Detail.FAR or portrait.detail_level != 3):
					get_tree().quit(1)
					return
				data.append(portrait.position)
				body.free()
				if is_instance_valid(portrait):
					get_tree().quit(1)
					return
				body = bodies.generate_body(person, form, build, pelvis, traits)
				add_child(body)
			else:
				body.detach_head().free()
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
		if form == BTHumanoids.Form.HUMAN:
			var walker := bodies.generate_body(person, BTHumanoids.Form.HUMAN, build, pelvis, traits)
			add_child(walker)
			walker.skin_color = Color.SIENNA
			walker.walk()
			walker.seek(.125)
			walker.set_detail(BTHumanoids.Detail.FAR)
			body.set_detail(BTHumanoids.Detail.CLOSE)
			if (not walker.attach_head(head) or body.attach_head(head)
					or walker.human.data != body.human.data or walker.human.mesh == body.human.mesh
					or walker.human.material == body.human.material or body.skin_color == walker.skin_color
					or body.phase != .5 or walker.phase != .125 or not body.lifting or walker.lifting):
				get_tree().quit(1)
				return
			walker.set_form(BTHumanoids.Form.SKELETON)
			walker.set_form(BTHumanoids.Form.HUMAN)
			if walker.get_head() != head or not walker.human.visible or not walker.human.mesh:
				get_tree().quit(1)
				return
			data.append(walker.pose.pelvis)
			data.append(Vector3(walker.human.mesh.surface_get_array_len(0),
				body.human.mesh.surface_get_array_len(0), walker.active_detail))
			walker.set_detail(BTHumanoids.Detail.CLOSE)
			if not walker.dress("coat") or not walker.wardrobe.accessories.crown.visible:
				get_tree().quit(1)
				return
			var tails := walker.wardrobe.tails
			var start := tails.points.duplicate()
			walker.seek(.43)
			if not tails.visible or not tails.mesh or tails.points == start or walker.get_head() != head:
				get_tree().quit(1)
				return
			data.append(tails.points[47])
			walker.free()
			if is_instance_valid(head):
				get_tree().quit(1)
				return
		else:
			head.free()
		if form == BTHumanoids.Form.ROBOT:
			for frame in BTHumanoids.Structure.FAMILIES:
				if not body.configure_machine({"frame":frame}) or not body.set_limb("left_arm","skeletal"):
					get_tree().quit(1)
					return
				if body.figure.actuators.size() != 3 or not body.lift() or not body.seek(.38):
					get_tree().quit(1)
					return
				data.append(body.limb_frame("left_arm","tip").origin)
				data.append(body.figure.actuators[0].cable.points[6])
			if not body.set_limb("right_arm", "mechanical", "missing_hand") or body.lift():
				get_tree().quit(1)
				return
		var activity := BTHumanoids.Activity.new(body.rig)
		if not activity.travel([.85, 1.6, 2.28, 1.12], .43) or not body.follow(activity):
			get_tree().quit(1)
			return
		body.seek_time(.74 * activity.duration)
		data.append(body.displacement.origin)
		data.append(body.pose.sides[0].toe)
		var crossing := BTHumanoids.Activity.new(body.rig)
		crossing.travel([.72, .89, .70])
		if not crossing.ground(platform) or not body.follow(crossing):
			get_tree().quit(1)
			return
		body.seek_time(1.2)
		data.append(body.displacement.origin)
		data.append(body.pose.sides[0].support_normal)
		data.append(body.pose.sides[1].pivot)
		body.free()
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(data.to_byte_array())
	print("BTHumanoids pose ", context.finish().hex_encode())
	get_tree().quit()



func platform(time: float) -> Array:
	var frame := Transform3D(Basis(Vector3.BACK, sin(time) * .15), Vector3.UP * sin(time) * .12)
	return [{"id": "platform", "frame": frame, "size": Vector2(4., 8.)}]
