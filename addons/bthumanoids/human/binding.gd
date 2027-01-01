extends RefCounted
## Each contiguous part of the indexed skin has a local corrective field.
## Bind and posed transforms use the solver's +Z frame in metres.
const Model := preload("body.gd")
const WALK := 24
const LIFT := 11
const SIDE := 8
const BONES := 3 + 2 * SIDE
const NAMES := ["collar", "chest", "pelvis", "thigh", "shin", "ankle", "foot", "toes", "upper arm", "forearm", "hand"]
var starts := PackedInt32Array()


func _init(skin: Model):
	var leg_rows := skin.leg.rings - skin.leg.hip_ring
	# The collar and shoulder openings have different numbers of columns.
	var waist := 21 * Model.CHEST - 7 * 14
	starts.append_array([0, Model.TOP * Model.CHEST, waist])
	for side in 2:
		var ankle := skin.soles[side].x
		var knee := ankle - (skin.leg.rings - skin.leg.knee_ring) * Model.N
		var arm := skin.soles[side].y
		var wrist := skin.palms[side].x
		starts.append_array([
			ankle - leg_rows * Model.N, knee, ankle, ankle + 8 * Model.N, ankle + 26 * Model.N,
			arm, wrist - 17 * Model.N, wrist
		])
	starts.append(skin.points.size())


static func frames(pose: Dictionary) -> Array[Transform3D]:
	var across: Vector3 = (pose.sides[1].hip - pose.sides[0].hip).normalized()
	var spine: Vector3 = (pose.back[1] - pose.pelvis).normalized()
	var front := across.cross(Vector3.UP + spine).normalized()
	var hips := Basis(across, front.cross(across), front)
	var result: Array[Transform3D] = [
		Model.HeadAttachment.collar(pose), Transform3D(pose.chest, pose.collar),
		Transform3D(hips, pose.pelvis)
	]
	for side in 2:
		var limb: Dictionary = pose.sides[side]
		var thigh: Vector3 = (limb.knee - limb.hip).normalized()
		var shin: Vector3 = (limb.ankle - limb.knee).normalized()
		var heel: Vector3 = (limb.ball - limb.heel).normalized()
		var toe: Vector3 = (limb.toe - limb.ball).normalized()
		var upper: Vector3 = (limb.elbow - limb.shoulder).normalized()
		var lower: Vector3 = (limb.wrist - limb.elbow).normalized()
		var across_foot: Vector3 = limb.get("foot_across", Vector3.RIGHT.rotated(Vector3.UP, limb.get("foot_yaw", 0.)))
		var foot := Basis(across_foot, heel.cross(across_foot), heel)
		var hand := Basis.IDENTITY
		if limb.has("hand_basis"):
			hand = limb.hand_basis
		elif not pose.has("box"):
			var palm := Model.Hand.PALM.normalized()
			palm.x *= 2 * side - 1
			hand = Basis(Quaternion(palm, -lower))
		result.append(Transform3D(Basis(Quaternion(Vector3.DOWN, thigh)), limb.hip))
		result.append(Transform3D(Basis(Quaternion(Vector3.DOWN, shin)), limb.knee))
		result.append(Transform3D(Basis(Quaternion(foot.y, -shin)) * foot, limb.ankle))
		result.append(Transform3D(foot, limb.heel))
		result.append(Transform3D(Basis(across_foot, toe.cross(across_foot), toe), limb.ball))
		result.append(Transform3D(Basis(Quaternion(Vector3.DOWN, upper)), limb.shoulder))
		result.append(Transform3D(Basis(Quaternion(Vector3.DOWN, lower)), limb.elbow))
		result.append(Transform3D(hand, limb.wrist))
	return result


static func sample_pose(rig: Model.Motion, index: int) -> Dictionary:
	if index < WALK:
		return rig.walk(float(index) / WALK)
	return rig.lift(.06 + .4 * (index - WALK) / (LIFT - 1))


static func coordinates(phase: float, lifting: bool) -> Vector2:
	if lifting:
		# Lift and return use the same joint targets in reverse order.
		var t := clampf((minf(phase, 1. - phase) - .06) / .4, 0., 1.)
		return Vector2(WALK + t * (LIFT - 1), 1.)
	return Vector2(phase * WALK, 0.)


static func keys(at: Vector2) -> Vector4i:
	var k := floori(at.x)
	var ids := Vector4i()
	for i in 4:
		var frame := k + i - 1
		ids[i] = clampi(frame, WALK, WALK + LIFT - 1) if at.y else posmod(frame, WALK)
	return ids


static func weights(at: Vector2) -> Vector4:
	var t := at.x - floorf(at.x)
	return Vector4(-t * (1. - t) ** 2, 2. - 5. * t * t + 3. * t ** 3,
		t + 4. * t * t - 3. * t ** 3, t * t * (t - 1.)) * .5


func localize(points: PackedVector3Array, joints: Array[Transform3D], normals: bool) -> PackedVector3Array:
	var result := PackedVector3Array()
	for bone in BONES:
		var frame := joints[bone].inverse()
		if normals:
			frame.origin = Vector3.ZERO
		else:
			frame.basis = frame.basis.scaled(Vector3.ONE * .001)
		result.append_array(frame * points.slice(starts[bone], starts[bone + 1]))
	return result
