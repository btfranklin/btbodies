extends Node3D
## Run this scene with F6. The only add-ons it uses are BTHumanoids and Seedpath.
const SPACING := .665
const Surveyor := preload("surveyor.tscn")
var bodies: Array[BTHumanoids.Body] = []
var titles: Array[Label] = []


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
	var generator := BTHumanoids.new()
	for i in 3:
		var body := generator.generate_body(person, BTHumanoids.Form.ROBOT, BTHumanoids.Build.BALANCED)
		body.position.x = (i - 1) * SPACING
		body.rotation.y = PI + .42
		add_child(body)
		bodies.append(body)
		if i > 0:
			body.attach_head(Surveyor.instantiate(), 1. if i == 1 else 1.25)
		body.walk()
		var title := Label.new()
		title.text = ["Body alone", "Custom head", "Custom head at 125%"][i]
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 23)
		title.add_theme_color_override("font_color", Color("72e1cb"))
		title.anchor_left = .5
		title.anchor_right = .5
		title.offset_left = body.position.x / camera.size * get_viewport().get_visible_rect().size.y - 155
		title.offset_right = title.offset_left + 310
		title.offset_top = 32
		add_child(title)
		titles.append(title)


func _unhandled_key_input(event: InputEvent):
	if event.is_action_pressed("ui_accept"):
		var source := 0 if bodies[0].get_head() else 1
		var target := 1 - source
		bodies[target].attach_head(bodies[source].detach_head())
		titles[source].text = "Body alone"
		titles[target].text = "Custom head"
