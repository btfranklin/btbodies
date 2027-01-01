extends RefCounted
## A neutral binding for poses that are free to change support height,
## foot yaw, reach and hand closure independently of the two sampled cycles.
const Binding := preload("binding.gd")
const Model := Binding.Model
const ROW := 2 * (Binding.WALK + Binding.LIFT)
const PAIR_STRIDE := 32
var inverse_bind: Array[Transform3D] = []
var chest_height: float


# Two neighbouring frames and the weight of the second. The sleeve and
# thigh start on the shared torso rim, then ease out to the moving limb.
static func influence(skin: Model, binding: Binding, bone: int, id: int, rest: Dictionary) -> Vector3:
	if bone == 0:
		return Vector3(0, 1, smoothstep(0., Model.TOP, skin.uv[id].y))
	if bone <= 2:
		return Vector3(1, 2, smoothstep(13., 29., skin.uv[id].y))
	var section := (bone - 3) % Binding.SIDE
	var first := bone - section
	var side := (first - 3) / Binding.SIDE
	var offset := id - binding.starts[bone]
	var ring := offset / Model.N
	if section <= 1:
		if section == 0 and ring < 16:
			return Vector3(2, first, smoothstep(-1., 15., ring))
		var knee := float(id - binding.starts[first + 1]) / Model.N
		return Vector3(first, first + 1, smoothstep(-10., 10., floorf(knee)))
	if section <= 4:
		# Carry the calf to the ankle, then let the heel follow the sole.
		# The toes pivot at the ball even when the foot turns across a tread.
		if section == 2:
			return Vector3(first + 1, first + 3, smoothstep(-1., 7., ring))
		var distance: float = skin.points[id].z - rest.sides[side].heel.z * 1000.
		var foot_length := skin.rig.foot * 1000.
		var along := distance / foot_length
		return Vector3(first + 3, first + 4, smoothstep(.67, .845, along))
	if section < 7:
		if section == 5 and ring < 12:
			return Vector3(1, bone, smoothstep(-1., 11., ring))
		var elbow := float(id - binding.starts[first + 6]) / Model.N
		return Vector3(first + 5, first + 6, smoothstep(-7., 7., floorf(elbow)))
	# Center flexion on the wrist. The first palm rows still belong
	# to the forearm. The thumb socket moves rigidly with the hand.
	if ring < 14:
		var distance := Model.Hand.wrist_distance(Model.PALM_START + ring * Model.PALM_STEP)
		return Vector3(bone - 1, bone, smoothstep(-29., 26., distance))
	# Beyond the wrist, use the actual palm-local shapes. Keep the
	# webbing on the palm, with separate controls on each digit.
	var tips := 10 * side + 5
	var base := skin.digit_tips[tips] - 16 * ((Model.Hand.DIGIT_RINGS - 6) / 2 - 1)
	var digit := 5
	if id >= base:
		digit = 0
		for i in 4:
			if id <= skin.digit_tips[tips + i]:
				digit = i + 1
				break
	return Vector3(bone, bone, 2 + digit)


func bake(skin: Model, binding: Binding, width: int, rows: int) -> Image:
	var rest := skin.rig.stand()
	for limb in rest.sides:
		limb.curl = 0.
	skin.pose(rest, true)
	var joints := Binding.frames(rest)
	var normals := skin.surface_normals()
	var pixels := PackedColorArray()
	pixels.resize(width * rows * 2)
	var middle := Transform3D(Basis.IDENTITY, rest.pelvis)
	chest_height = rest.collar.y - rest.pelvis.y
	for bone in Binding.BONES:
		var inverse := joints[bone].inverse()
		inverse_bind.append(inverse * middle)
		for id in range(binding.starts[bone], binding.starts[bone + 1]):
			var blend := influence(skin, binding, bone, id, rest)
			var p := skin.points[id] * .001
			var n := normals[id]
			if blend.z >= 2.:
				p = inverse * p
				n = inverse.basis * n
			else:
				# Centre on the pelvis for submillimetre half-float precision.
				p -= middle.origin
			pixels[id] = Color(p.x, p.y, p.z, blend.x * PAIR_STRIDE + blend.y)
			pixels[id + width * rows] = Color(n.x, n.y, n.z, blend.z)
	var result := Image.create_from_data(width, 2 * rows, false, Image.FORMAT_RGBAF, pixels.to_byte_array())
	result.convert(Image.FORMAT_RGBAH)
	return result


# The shader blends dual quaternions to preserve volume around bending
# joints. The last two pairs are absolute wrist frames for finger shapes.
static func append_frame(values: PackedVector4Array, transform: Transform3D):
	var q := transform.basis.get_rotation_quaternion()
	var t := transform.origin
	var dual := Quaternion(t.x, t.y, t.z, 0.) * q * .5
	values.append(Vector4(q.x, q.y, q.z, q.w))
	values.append(Vector4(dual.x, dual.y, dual.z, dual.w))


func apply(material: ShaderMaterial, joints: Array[Transform3D], pose: Dictionary):
	var frames := PackedVector4Array()
	for i in Binding.BONES:
		append_frame(frames, joints[i] * inverse_bind[i])
	var controls := PackedVector4Array()
	var sole_normals := PackedVector3Array()
	for side in 2:
		append_frame(frames, joints[2 + (side + 1) * Binding.SIDE])
		var limb: Dictionary = pose.sides[side]
		var curl: float = limb.curl
		var digits: PackedFloat32Array = limb.get("closure", PackedFloat32Array())
		var tips := Vector4.ONE * curl
		if digits.size() == 5:
			tips = Vector4(digits[1], digits[2], digits[3], digits[4])
		# Flatten only the unloaded curvature of the heel or toe pad. The
		# same moving sole plane follows the foot through toe-off and flight.
		var normal: Vector3 = limb.get("support_normal", Vector3.UP)
		var heel := normal.dot(limb.heel)
		var ball := normal.dot(limb.ball)
		var toe := normal.dot(limb.toe)
		var low := minf(heel, minf(ball, toe))
		var high := maxf(heel, maxf(ball, toe))
		var plane := maxf(limb.support_y, low)
		if limb.has("support_normal"):
			plane = normal.dot(limb.pivot) if limb.planted and limb.has("pivot") else low
		var pad := lerpf(.0004, .004, smoothstep(0., .04, high - low))
		var thumb := digits[0] if digits.size() == 5 else curl
		sole_normals.append(normal)
		controls.append(Vector4(plane, curl, thumb, pad))
		controls.append(tips)
	var seat: Vector3 = pose.get("seat", Vector3.DOWN)
	controls.append(Vector4(seat.y, seat.z, pose.get("breath", 0.), chest_height))
	frames.resize(Binding.BONES * 3)
	material.set_shader_parameter("frames", frames)
	material.set_shader_parameter("controls", controls)
	material.set_shader_parameter("sole_normals", sole_normals)
