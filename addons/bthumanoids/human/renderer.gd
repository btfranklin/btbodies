extends MeshInstance3D
## GPU resources shared only between exact rig matches. Materials contain
## instance animation state, so each body owns its own shader parameters.
const ActionSkin := preload("action_skin.gd")
const Bake := preload("bake.gd")
const Binding := Bake.Binding
const Motion := Binding.Model.Motion
const SHADER := preload("skin.gdshader")
enum Detail { AUTO, CLOSE, MEDIUM, FAR }
const THRESHOLDS := [320., 100.]
var level := Detail.AUTO
var material := ShaderMaterial.new()
var neck := MeshInstance3D.new()
var pigment := StandardMaterial3D.new()
var data: Geometry
var hands: Array[ActionSkin.HandPose] = [ActionSkin.HandPose.new(), ActionSkin.HandPose.new()]


class Geometry extends RefCounted:
	var action: ActionSkin
	var meshes: Array[ArrayMesh]
	var corrections: ImageTexture
	var rows: int
	var sections: Dictionary

	func _init(baked: Bake):
		action = baked.action
		meshes = baked.meshes()
		rows = baked.rows
		sections = baked.sections
		corrections = ImageTexture.create_from_image(baked.image)


func _init(geometry: Geometry, unit: float):
	data = geometry
	material.shader = SHADER
	material.set_shader_parameter("corrections", data.corrections)
	material.set_shader_parameter("rows", data.rows)
	material_override = material
	custom_aabb = AABB(Vector3(-1., -.12, -1.) * unit, Vector3(2., 2.22, 2.) * unit)
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 24
	cylinder.rings = 1
	cylinder.height = 1.
	cylinder.top_radius = .045
	cylinder.bottom_radius = .054
	neck.mesh = cylinder
	neck.material_override = pigment
	add_child(neck)
	set_level(Detail.CLOSE)


func set_tone(color: Color):
	material.set_shader_parameter("tone", Vector3(color.r, color.g, color.b))
	pigment.albedo_color = color


func set_level(value: Detail):
	if level != value:
		level = value
		mesh = data.meshes[level - 1]


func apply(pose: Dictionary, phase: float, show_neck: bool, unit: float):
	var joints := Binding.frames(pose)
	if pose.has("action"):
		material.set_shader_parameter("action_row", ActionSkin.ROW * data.rows)
		data.action.apply(material, joints, pose, hands)
	else:
		material.set_shader_parameter("action_row", 0)
		material.set_shader_parameter("cycle_breath", pose.get("breath", 0.))
		var at := Binding.coordinates(phase, pose.has("box"))
		material.set_shader_parameter("keys", Binding.keys(at))
		material.set_shader_parameter("weights", Binding.weights(at))
		var frames := PackedVector4Array()
		for joint in joints:
			var axes := joint.basis
			frames.append(Vector4(axes.x.x, axes.x.y, axes.x.z, joint.origin.x))
			frames.append(Vector4(axes.y.x, axes.y.y, axes.y.z, joint.origin.y))
			frames.append(Vector4(axes.z.x, axes.z.y, axes.z.z, joint.origin.z))
		frames.resize(ActionSkin.PALETTE_SIZE)
		material.set_shader_parameter("frames", frames)
	neck.visible = show_neck
	if show_neck:
		var base := joints[0].origin - joints[0].basis.y * .024 * unit
		var delta: Vector3 = pose.skull - base
		var basis := Basis(Quaternion(Vector3.UP, delta.normalized()))
		var width: float = unit * pose.neck_scale
		neck.transform = Transform3D(basis.scaled_local(Vector3(width, delta.length(), .93 * width)), base + .5 * delta)
