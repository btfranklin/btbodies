extends Node3D
## Run this scene with F6. The only add-ons it uses are BTBodies and Seedpath.
const SPACING := .665
const Surveyor := preload("surveyor.tscn")


func _ready():
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.25
	camera.position = Vector3(0, 1.41, 3)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("152439")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dce5ff")
	env.ambient_light_energy = .55
	camera.environment = env
	add_child(camera)
	for angle in [Vector3(-35, -29, 0), Vector3(-10, 135, 0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angle
		add_child(light)

	var person := Seedpath.create(2857927792).child("person", "port/00")
	var generator := BTBodies.new()
	for i in 3:
		var body := generator.generate(person, BTBodies.Form.ROBOT, BTBodies.Build.BALANCED)
		body.position.x = (i - 1) * SPACING
		body.rotation.y = PI + .42
		add_child(body)
		if i == 1:
			body.attach_head(Surveyor.instantiate())
		elif i == 2:
			body.detach_head()
		body.walk()
		var title := Label.new()
		title.text = ["Built-in head", "Custom head", "Headless"][i]
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 23)
		title.add_theme_color_override("font_color", Color("72e1cb"))
		title.anchor_left = .5
		title.anchor_right = .5
		title.offset_left = body.position.x / camera.size * get_viewport().get_visible_rect().size.y - 155
		title.offset_right = title.offset_left + 310
		title.offset_top = 32
		add_child(title)
