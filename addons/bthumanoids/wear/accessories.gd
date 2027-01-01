extends Node3D
## Independent footwear and headwear. All transforms are local to the +Z figure.
const Headwear := preload("headwear.gd")
const Last := preload("last.gd")
const SURFACE := preload("accessories.gdshader")
const Motion := preload("../motion.gd")
const HAT := Vector2(.100, .117)
var feet: Array[MeshInstance3D] = []
var crown: MeshInstance3D
var last_error := ""
var foot_scale: float
var _leather := Color.TRANSPARENT
var _fabric := Color.TRANSPARENT
var _size := HAT
var _head_id := 0


func _init(rig: Motion):
	foot_scale = rig.foot / (Last.LENGTH * .001)
	for i in 2:
		var shoe := piece()
		var material := shoe.material_override as ShaderMaterial
		material.set_shader_parameter("shoe", true)
		material.set_shader_parameter("ankle", Last.AXLE * .001)
		material.set_shader_parameter("ball", Last.BALL * .001)
		material.set_shader_parameter("breadth", rig.profile.foot_breadth / rig.profile.foot_length)
		material.set_shader_parameter("calf", (.23 + .85 * rig.profile.calf) / rig.profile.foot_length)
		material.set_shader_parameter("height_scale", rig.shin / (.40 * foot_scale))
		# The toe can roll out of the original block's axis-aligned bounds.
		shoe.custom_aabb = AABB(Vector3(-.12, -.1, -.25), Vector3(.24, .52, .65))
		feet.append(shoe)
	crown = piece()


func piece() -> MeshInstance3D:
	var result := MeshInstance3D.new()
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	result.material_override = material
	add_child(result)
	return result


func apply(pose: Dictionary, level: int, head: Node3D, shoes: String, hat: bool, leather: Color, fabric: Color):
	if leather != _leather or fabric != _fabric:
		for part in [feet[0], feet[1], crown]:
			part.material_override.set_shader_parameter("leather", leather)
			part.material_override.set_shader_parameter("felt", fabric)
		_leather = leather
		_fabric = fabric
	for i in 2:
		var item := feet[i]
		item.visible = shoes in ["shoes", "boots"]
		if item.visible:
			var block := Last.pattern(shoes, level)
			if item.mesh != block:
				item.mesh = block
			fit_foot(item, pose.sides[i])
	last_error = ""
	crown.visible = hat and is_instance_valid(head) and fit_hat(head)
	if crown.visible and not crown.get_child_count():
		var block := Last.pattern("hat", level)
		if crown.mesh != block:
			crown.mesh = block


func fit_foot(item: MeshInstance3D, leg: Dictionary):
	var forward: Vector3 = (leg.ball - leg.heel).normalized()
	var toe: Vector3 = (leg.toe - leg.ball).normalized()
	var across: Vector3 = leg.get("foot_across", Vector3.RIGHT.rotated(Vector3.UP, leg.get("foot_yaw", 0.)))
	var axes := Basis(across, forward.cross(across), forward)
	var shin: Vector3 = axes.transposed() * (leg.knee - leg.ankle).normalized()
	item.transform = Transform3D(axes.scaled(Vector3.ONE * foot_scale), leg.heel)
	var material := item.material_override as ShaderMaterial
	material.set_shader_parameter("shin", Basis(Quaternion(Vector3.UP, shin)))
	material.set_shader_parameter("hinge", forward.signed_angle_to(toe, across))
	var plane := Vector4.ZERO
	if leg.get("planted", false) and leg.has("support_normal"):
		var normal: Vector3 = leg.support_normal
		var local := axes.transposed() * normal
		var distance := normal.dot(leg.pivot - leg.heel) / foot_scale
		plane = Vector4(local.x, local.y, local.z, distance)
	material.set_shader_parameter("sole_plane", plane)


# The marker is the center of the hat band, in the head's own -Z frame.
# Its optional hat_size metadata supplies the inner X and Z radii in metres.
static func hat_error(head: Node3D) -> String:
	var anchor := head.get_node_or_null("HatAnchor")
	if not anchor:
		return ""
	if not anchor is Marker3D or anchor.top_level:
		return "HatAnchor must be a local Marker3D."
	var frame: Transform3D = anchor.transform
	if not frame.is_finite() or frame.basis.determinant() <= 0. or not frame.basis.is_equal_approx(frame.basis.orthonormalized()):
		return "HatAnchor needs a finite right-handed rigid transform."
	var size = anchor.get_meta("hat_size", HAT)
	if not size is Vector2 or not size.is_finite() or size.x <= 0. or size.y <= 0.:
		return "HatAnchor.hat_size must supply two positive finite radii."
	return ""


func fit_hat(head: Node3D) -> bool:
	last_error = hat_error(head)
	if not last_error.is_empty():
		return false
	var anchor := head.get_node_or_null("HatAnchor") as Marker3D
	var mount := Transform3D.IDENTITY
	if anchor:
		mount = anchor.transform
		_size = anchor.get_meta("hat_size", HAT)
		_head_id = 0
	else:
		var eyes := head.get_node_or_null("HeadAnchor") as Marker3D
		if eyes:
			mount = eyes.transform
		mount = mount.translated_local(Vector3(0., .049, .078))
		if _head_id != head.get_instance_id():
			_head_id = head.get_instance_id()
			_size = HAT
			if head is MeshInstance3D and head.mesh:
				var span: Vector3 = head.mesh.get_aabb().size
				_size = Vector2(clampf(span.x * .4, .104, .113), clampf(span.z * .54, .121, .129))
	if crown.get_child_count():
		crown.transform = head.transform * mount
		return true
	var scale := _size / HAT
	crown.transform = head.transform * mount.scaled_local(Vector3(scale.x, 1., scale.y))
	return true


func fit_layers(head: Node3D, result: Dictionary):
	for layer in crown.get_children():
		layer.free()
	crown.mesh = null
	if result:
		Headwear.build(crown, head.call("get_head_fit"), result)
