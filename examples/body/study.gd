extends "../study.gd"
const Human := preload("body.gd")
const MaterialShader := preload("skin.gdshader")
const Head := preload("head.res")
const Stage := preload("../workshop/stage.gd")
const FloorShader := preload("floor.gdshader")
var model: Human
var props: Array[Stage] = []
var heads: Array[MeshInstance3D] = []
var floors: Array[MeshInstance3D] = []
var zoom := 1.
var offset := Vector3.ZERO
var ground := ShaderMaterial.new()
var head_material := ShaderMaterial.new()


func _init():
	joint = "FULL BODY"
	limit = 120.
	length_seconds = 16.
	scene_times = [0., 4., 8., 12.]
	preview_times = [
		0., .56, 1.12, 1.7, 2.3, 3.2, 4., 5.3, 6.1, 7.3, 8., 9., 10., 11.5, 12., 13., 14., 15.7
	]
	orbit_limit = PI


func _ready():
	model = Human.new(rig)
	head_material.shader = MaterialShader
	head_material.set_shader_parameter("head", true)
	ground.shader = FloorShader
	super()


func build_view(x: int):
	super(x)
	skin_material.shader = MaterialShader
	var camera: Camera3D = cameras.back()
	camera.position.z = 3.
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("dce5ff")
	camera.environment.ambient_light_energy = .57
	var parent := camera.get_parent()
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, -34, 0)
	parent.add_child(light)
	var prop := Stage.new()
	parent.add_child(prop)
	props.append(prop)
	var head := MeshInstance3D.new()
	head.mesh = Head
	head.material_override = head_material
	parent.add_child(head)
	heads.append(head)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(5500., 5500.)
	floor_mesh.mesh = plane
	floor_mesh.material_override = ground
	parent.add_child(floor_mesh)
	floors.append(floor_mesh)


func draw_pose():
	var scene := int(fposmod(clock, length_seconds) / 4.)
	current_angle = manual if manual >= 0. else fposmod(clock, 4.) * 30.
	var phase := current_angle / limit
	var lift := scene >= 2
	for i in ticks.size():
		ticks[i].text = "%d%%" % (25 * i)
	indicator.position.x = 36 + 1198. * phase
	stage.text = [
		"01    /    Walking stride",
		"02    /    Walking pace",
		"03    /    Case lift",
		"04    /    Lift from behind"
	][scene]
	caption.text = [
		"Watch the heel land, the knee straighten and the opposite arm swing forward.",
		"Follow the shirt and waistband as the shoulders turn against the hips.",
		"Both hands hold the case as the hips rise and the knees straighten.",
		"Compare the shoulders, elbows and the backs of the knees through the squat."
	][scene]
	help.text = "Space   Pause     ← →   Step     Drag   Orbit     Wheel   Zoom     G   Grid     S   Slow     1 – 4   Scene     Home   Reset     Drag scale to scrub"
	if shooting:
		help.text = "Same body, pose and camera    /    Corrective shapes on the right."
	var cycle := phase * 4. / rig.period if scene == 1 else phase
	var body := rig.lift(cycle) if lift else rig.walk(cycle)
	readout.text = (
		"Height   %.0f cm" % (body.box.y * 100.)
		if lift
		else "Stride   %.0f%%" % (100. * fposmod(cycle, 1.))
	)
	var orbit: float = [1.27, .57 - .95 * phase, 1.13, -2.45][scene]
	var view := Basis(Vector3.RIGHT, tilt + .102) * Basis(Vector3.UP, orbit + yaw)
	var unit := rig.height / 1.74
	var focus := Vector3(0., .846, .115 if lift else .035) * unit
	var camera_frame := Transform3D(view, view * (-focus) - offset * unit)
	var mm := camera_frame.scaled_local(Vector3.ONE * .001)
	var pitch: float = .16 + body.chest.y.z * .37 if lift else 0.
	var look := Basis(Vector3.RIGHT, pitch)
	var skull: Vector3 = body.skull + look * Vector3(0., .018, .065) * unit
	ground.set_shader_parameter("travel", 0. if lift else cycle * rig.stride * 1000.)
	for i in 2:
		for point in ["heel", "ball", "toe"]:
			ground.set_shader_parameter(
				point + ("" if i == 0 else "2"), body.sides[i][point] * 1000.
			)
	skin_material.set_shader_parameter("show_lines", lines)
	for i in 2:
		cameras[i].size = 1.91 * unit * zoom
		floors[i].transform = mm
		heads[i].transform = (
			camera_frame
			* Transform3D((look * Basis(Vector3.UP, PI)).scaled(Vector3.ONE * .91 * unit), skull)
		)
		objects[i].transform = mm
		model.pose(body, i == 1)
		objects[i].mesh = model.mesh()
		var prop := props[i]
		prop.visible = lift
		if lift:
			prop.transform = camera_frame
			prop.cursor = 0
			prop.scale_unit = unit
			prop.piece(
				"cube", "354c63", Vector3(0, .135, .445) * unit, Vector3(.40, .27, .26) * unit
			)
			prop.draw_case(body.box, unit)


func _input(event):
	if shooting:
		return
	if event is InputEventMouseButton and event.pressed:
		var cursor := get_local_mouse_position()
		if (
			cursor.y >= 124
			and cursor.y < 560
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		):
			var scale_by := .8 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.25
			var next := clampf(zoom * scale_by, .25, 1.)
			var center_x := 334. if cursor.x < 640. else 946.
			offset += (
				Vector3(cursor.x - center_x, 342. - cursor.y, 0.) * (zoom - next) * 1.91 / PANEL.y
			)
			zoom = next
			if zoom == 1.:
				offset = Vector3.ZERO
			draw_pose()
			return
	if (
		event is InputEventKey
		and event.pressed
		and event.keycode in [KEY_HOME, KEY_1, KEY_2, KEY_3, KEY_4]
	):
		offset = Vector3.ZERO
		zoom = 1.
	super(event)
