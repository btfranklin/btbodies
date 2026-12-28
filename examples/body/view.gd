extends Node3D
## One moving figure, case and ground in an orthographic viewport.
const Human := preload("body.gd")
const Stage := preload("../workshop/stage.gd")
const FloorShader := preload("floor.gdshader")
const MaterialShader := preload("skin.gdshader")
var head: BTFaces.Portrait
var camera: Camera3D
var skin: MeshInstance3D
var props := Stage.new()
var ground := ShaderMaterial.new()
var floor_mesh := MeshInstance3D.new()


func _init(cam: Camera3D, surface: MeshInstance3D, portrait: BTFaces.Portrait):
	camera = cam
	camera.position.z = 3.
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1b2c3f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dce5ff")
	env.ambient_light_energy = .54
	camera.environment = env
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-36, -33, 0)
	light.light_energy = 1.12
	camera.add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18, 129, 0)
	fill.light_energy = .76
	fill.light_color = Color("cde8ff")
	camera.add_child(fill)
	add_child(props)
	skin = surface
	skin.reparent(self, false)
	skin.scale = Vector3.ONE * .001
	var material := ShaderMaterial.new()
	material.shader = MaterialShader
	skin.material_override = material
	head = portrait
	head.set_pose("resting")
	add_child(head)
	var plane := PlaneMesh.new()
	plane.size = Vector2(5500., 5500.)
	floor_mesh.mesh = plane
	floor_mesh.scale = Vector3.ONE * .001
	ground.shader = FloorShader
	floor_mesh.material_override = ground
	add_child(floor_mesh)


func fit_head(pose: Dictionary, unit: float, seconds: float):
	var pitch: float = .16 + pose.chest.y.z * .37 if pose.has("box") else 0.
	var look := Basis(Vector3.RIGHT, pitch)
	var scale_head := .91 * unit
	var skull: Vector3 = pose.skull + look * Vector3(0., .018, .065) * unit
	head.transform = Transform3D((look * Basis(Vector3.UP, PI)).scaled(Vector3.ONE * scale_head), skull)
	# The rig faces +Z and the portrait faces -Z. Align both the skull
	# and the collar before expressing the opening in local head space.
	var opening := head.transform.affine_inverse() * Human.collar(pose).rotated_local(Vector3.UP, PI)
	head.fit_neck(opening.orthonormalized(), Vector2(.054, .050) * unit / scale_head)
	head.select_detail(head.projected_height(camera))
	head.sample_at(seconds)


func draw(model: Human, pose: Dictionary, correct: bool, seconds: float, travel: float):
	var unit := model.unit
	model.pose(pose, correct)
	skin.mesh = model.mesh()
	fit_head(pose, unit, seconds)
	ground.set_shader_parameter("travel", travel * 1000.)
	for i in 2:
		for point in ["heel", "ball", "toe"]:
			ground.set_shader_parameter(point + ("" if i == 0 else "2"), pose.sides[i][point] * 1000.)
	props.visible = pose.has("box")
	if props.visible:
		props.cursor = 0
		props.scale_unit = unit
		props.piece("cube", "354c63", Vector3(0, .135, .445) * unit, Vector3(.40, .27, .26) * unit)
		props.draw_case(pose.box, unit)
