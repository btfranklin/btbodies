extends SceneTree
const Detail := BTHumanoids.Detail
const Form := BTHumanoids.Form
const Binding := BTHumanoids.Body.Human.Binding
var camera := Camera3D.new()
var parent := Node3D.new()


func _initialize():
	run.call_deferred()


func run():
	root.add_child(parent)
	root.add_child(camera)
	parent.position = Vector3(3., 1., -4.)
	parent.rotation.y = .6
	parent.scale = Vector3.ONE * 1.4
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.make_current()
	var person := Seedpath.create(2857927792).child("person", "port/04")
	var generator := BTHumanoids.new()
	assert(not generator.prepare_human(null))
	assert(generator.prepare_human(person))
	var body := generator.generate_body(person, Form.HUMAN)
	parent.add_child(body)
	assert(generator.human_cache.hits == 1)
	var other := generator.generate_body(person, Form.HUMAN)
	assert(other.human.data == body.human.data)
	assert(other.human.material != body.human.material)
	other.skin_color = Color.CHOCOLATE
	other.lift()
	other.seek(.35)
	assert(other.human.pigment.albedo_color == Color.CHOCOLATE)
	assert(body.phase == 0. and body.human.pigment.albedo_color == body.skin_color)
	assert(other.human.material.get_shader_parameter("keys").y >= Binding.WALK)
	var wide := generator.generate_body(person, Form.HUMAN, body.rig.type, BTHumanoids.Pelvis.FEMALE)
	assert(wide.rig.width > body.rig.width and wide.human.data != body.human.data)
	wide.free()
	other.free()
	var previous := 100000
	for surface in body.human.data.meshes:
		var size := surface.surface_get_array_len(0)
		assert(size > 0 and size < previous)
		assert(surface.surface_get_array_index_len(0) % 3 == 0)
		previous = size
	body.lift()
	body.playing = false
	body.seek(.22)
	camera.position = body.to_global(Vector3.UP * body.rig.height * .5) + Vector3.BACK * 4.
	var fixed: Vector3 = body.figure.to_global(body.pose.sides[0].hand)
	for sample in [[400., Detail.CLOSE], [300., Detail.CLOSE], [280., Detail.MEDIUM],
			[340., Detail.MEDIUM], [360., Detail.CLOSE], [80., Detail.FAR],
			[105., Detail.FAR], [115., Detail.MEDIUM], [95., Detail.MEDIUM],
			[75., Detail.FAR], [500., Detail.CLOSE]]:
		camera.size = root.get_visible_rect().size.y * body.rig.height * parent.scale.y / sample[0]
		await process_frame
		body.seek(.22)
		assert(absf(body.projected_height(camera) - sample[0]) < .02)
		assert(body.active_detail == sample[1] and body.human.level == sample[1])
		assert(body.human.mesh == body.human.data.meshes[sample[1] - 1])
		assert(body.figure.to_global(body.pose.sides[0].hand).is_equal_approx(fixed))
	var here := camera.position
	camera.position.x += 20.
	body.seek(.415)
	assert(not body._onscreen)
	camera.position = here
	body.detail = Detail.FAR
	assert(body.human.level == Detail.FAR and body.phase == .415)
	assert(body.human.material.get_shader_parameter("keys") == Binding.keys(Binding.coordinates(.415, true)))
	body.set_form(Form.ROBOT)
	assert(body.figure.cursor > 0 and body.lifting)
	body.set_form(Form.HUMAN)
	assert(body.human.visible and body.human.level == Detail.FAR and body.phase == .415)
	camera.free()
	assert(body.set_detail(Detail.AUTO))
	assert(body.active_detail == Detail.CLOSE)
	var reference: WeakRef = weakref(body.human.data)
	generator = null
	assert(reference.get_ref() == body.human.data)
	parent.free()
	assert(reference.get_ref() == null)
	print("Completed check_human")
	quit()
