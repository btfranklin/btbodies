extends RefCounted
## Places a Godot head under a parent in BTHumanoids pose space (+Z forward).
## The optional HeadAnchor marker locates the eyes and facing in the model.
const RADII := Vector2(.054, .050)
const EYES := Vector3(0., .018, .065)
var node: Node3D
var _from_anchor: Transform3D
var _size: float
var _original: Transform3D


static func create(head: Node3D, size := 1.):
	if not is_instance_valid(head) or head.is_queued_for_deletion() or head.top_level:
		return null
	if not is_finite(size) or size <= 0.:
		return null
	var anchor := Transform3D.IDENTITY
	var marker := head.get_node_or_null("HeadAnchor")
	if marker:
		if not marker is Marker3D or marker.top_level:
			return null
		anchor = marker.transform
		var axes := anchor.basis
		if not anchor.is_finite() or axes.determinant() <= 0.:
			return null
		if not axes.is_equal_approx(axes.orthonormalized()):
			return null
	var result := new()
	result.node = head
	result._original = head.transform
	result._from_anchor = anchor.inverse()
	result._size = size
	return result


static func collar(pose: Dictionary) -> Transform3D:
	var chest: Basis = pose.chest
	# Keep the rear rim above the rising back of the shirt in a deep squat.
	var lean := smoothstep(.15, .73, chest.y.z)
	var neck: Vector3 = pose.neck - pose.collar
	var rise := neck.lerp(chest.y * neck.length(), .4 * lean)
	var frame := chest.slerp(Basis.IDENTITY, lerpf(.57, .30, lean))
	return Transform3D(frame, pose.collar + rise * lerpf(.90, .97, lean))


static func eyes(pose: Dictionary, unit: float) -> Transform3D:
	var pitch: float = .16 + pose.chest.y.z * .37 if pose.has("box") else 0.
	var look: Basis = pose.get("look", Basis(Vector3.RIGHT, pitch))
	var scale := unit * float(pose.get("head_scale", 1.))
	return Transform3D(look * Basis(Vector3.UP, PI), pose.skull + look * EYES * scale)


func skin_color(fallback: Color) -> Color:
	var color = node.get("skin_color")
	return color if color is Color else fallback


## Returns true when the head supplies the upper neck for this pose.
func apply(pose: Dictionary, unit: float, depth := .0) -> bool:
	var size := _size * float(pose.get("head_scale", 1.))
	var scale := size * unit
	var target := eyes(pose, unit).scaled_local(Vector3.ONE * scale)
	node.transform = target * _from_anchor
	if depth > 0. and node.has_method("fit_back"):
		var chest := Transform3D(pose.chest, pose.collar).rotated_local(Vector3.UP, PI)
		var local := node.transform.affine_inverse() * chest
		node.call("fit_back", local.orthonormalized(), depth / size)
	if node.has_method("fit_neck"):
		# The collar and eyes face -Z in model space. Remove the model scale
		# from the axes and express the two radii in local metres instead.
		var rim := collar(pose).rotated_local(Vector3.UP, PI)
		var opening := node.transform.affine_inverse() * rim
		return node.call("fit_neck", opening.orthonormalized(), RADII * float(pose.get("neck_scale", 1.)) / size)
	return false


func release():
	if node.has_method("clear_back"):
		node.call("clear_back")
	if node.has_method("clear_collar"):
		node.call("clear_collar")
	node.transform = _original
