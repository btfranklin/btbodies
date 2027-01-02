extends SceneTree
## Exercise the live action palette without requiring a graphics device.
const Renderer := BTHumanoids.Body.Human
const Binding := Renderer.Binding
const Model := Binding.Model


static func transform_at(palette: PackedVector4Array, joint: int) -> Transform3D:
	var a := palette[joint * 2]
	var b := palette[joint * 2 + 1]
	var q := Quaternion(a.x, a.y, a.z, a.w)
	var t := Quaternion(b.x, b.y, b.z, b.w) * q.inverse()
	return Transform3D(Basis(q), 2. * Vector3(t.x, t.y, t.z))


# Check the baked flexion across both wrists in physical space. The
# forearm must keep its axis until the joint and the palm must follow
# the handle by the base of the thumb.
func check_wrist(baked: Renderer.Bake, skin: Model, side: int, row: int):
	var previous := 0.
	for ring in 14:
		var offset := Model.Hand.wrist_distance(Model.PALM_START + ring * Model.PALM_STEP)
		var first := skin.palms[side].x + ring * Model.N
		var weight := baked.image.get_pixel(first % baked.WIDTH, row + first / baked.WIDTH).a
		assert(weight >= previous and weight <= 1.)
		if offset <= -30.:
			assert(is_zero_approx(weight))
		elif absf(offset) < 4.:
			assert(absf(weight - .5) < .15)
		elif offset >= 20.:
			assert(weight > .9)
		previous = weight


# A combined swing and roll must rotate skin around the shaft without
# pulling any point on the forearm axis away from the actual bones.
func check_roll(renderer: Renderer, rig: Model.Motion):
	var rest := rig.stand()
	var sample := rig.walk(.21)
	sample.action = &"gesture"
	for step in range(-4, 5):
		for side in 2:
			var limb: Dictionary = sample.sides[side]
			var axis: Vector3 = limb.wrist.direction_to(limb.elbow)
			var palm := Model.Hand.PALM * Vector3(2 * side - 1, 1., 1.)
			var flat := Basis(Quaternion(palm.normalized(), axis))
			var turn := Basis(axis, step * .41) * flat
			limb.hand_basis = Basis(turn.z.slide(axis).normalized(), .64) * turn
			limb.curl = .35
			limb.support_y = 0.
		renderer.apply(sample, 0., false, 1.)
		var palette: PackedVector4Array = renderer.material.get_shader_parameter("frames")
		for side in 2:
			var before: Dictionary = rest.sides[side]
			var after: Dictionary = sample.sides[side]
			var roll := transform_at(palette, Renderer.ActionSkin.ROLL + side)
			var hand := transform_at(palette, 10 + side * Binding.SIDE)
			for t in [0., .5, 1.]:
				var p: Vector3 = before.elbow.lerp(before.wrist, t) - rest.pelvis
				var target: Vector3 = after.elbow.lerp(after.wrist, t)
				assert((roll * p).distance_to(target) < .00001)
			assert(absf(roll.basis.get_rotation_quaternion().angle_to(hand.basis.get_rotation_quaternion()) - .64) < .0001)


func check_digit_links(palette: PackedVector4Array, skin: Model, side: int, closure: PackedFloat32Array):
	var mirror := Vector3(side * 2. - 1., 1., 1.)
	var hand := skin.hand
	for digit in 5:
		var curl := closure[(digit + 1) % 5]
		var bind := Model.Hand.chain(digit, 0., 0., hand.length, hand.taper)
		var pose := Model.Hand.chain(digit, curl, 0., hand.length, hand.taper)
		for link in 3:
			var bone := Renderer.ActionSkin.DIGITS + 15 * side + 3 * digit + link
			var frame := transform_at(palette, bone)
			var root := Vector3.BACK * bind[0].z * (hand.palm_span - 1.)
			var source := (bind[link] + root - hand.wrist_origin) * mirror * skin.unit * .001
			var target := (pose[link] + root - hand.wrist_origin) * mirror * skin.unit * .001
			assert((frame * source).distance_to(target) < .00001)
			var axis := frame.basis * ((bind[link + 1] - bind[link]) * mirror)
			assert(axis.distance_to((pose[link + 1] - pose[link]) * mirror) < .0001)


func _initialize():
	var person := Seedpath.create(2857927792).child("person", "port/03")
	var rig := Model.Motion.new(person, 4)
	var baked := Renderer.Bake.new(rig)
	var renderer := Renderer.new(Renderer.Geometry.new(baked), rig.height / 1.74)
	var pose := rig.stand()
	pose.action = &"stairs"
	for i in 2:
		var limb: Dictionary = pose.sides[i]
		var side := 2. * i - 1.
		limb.foot_yaw = side * .38
		limb.support_y = side * .092
		var step := Basis(Vector3.UP, limb.foot_yaw)
		var heel: Vector3 = limb.heel
		for key in ["heel", "ball", "toe", "ankle"]:
			limb[key] = heel + step * (limb[key] - heel) + Vector3.UP * limb.support_y
		limb.hand_basis = Basis(Vector3.UP, side * PI * .5)
		limb.curl = float(i)
		limb.closure = PackedFloat32Array([.22, .41, .52, .64, .86])
	renderer.apply(pose, 0., false, 1.)
	var material := renderer.material
	var palette: PackedVector4Array = material.get_shader_parameter("frames")
	var controls: PackedVector4Array = material.get_shader_parameter("controls")
	var rest := Binding.frames(rig.stand())
	for i in 2:
		var limb: Dictionary = pose.sides[i]
		var foot := 6 + i * Binding.SIDE
		var bind := rest[foot]
		bind.origin -= pose.pelvis
		var step := transform_at(palette, foot) * bind
		assert(step.origin.is_equal_approx(limb.heel))
		assert(step.basis.z.is_equal_approx((limb.ball - limb.heel).normalized()))
		var wrist := transform_at(palette, Binding.BONES + i)
		assert(wrist.origin.is_equal_approx(limb.wrist))
		assert(wrist.basis.is_equal_approx(limb.hand_basis))
		assert(is_equal_approx(controls[2 * i].x, limb.support_y))
		assert(is_equal_approx(controls[2 * i].z, .22))
		assert(controls[2 * i + 1].is_equal_approx(Vector4(.41, .52, .64, .86)))
	# Every tip in the atlas selects its own channel, with the thumb first.
	var skin := Model.new(rig, Color.WHITE)
	skin.pose(rig.stand(), true)
	var row: int = material.get_shader_parameter("action_row") + baked.rows
	for side in 2:
		check_wrist(baked, skin, side, row)
		check_digit_links(palette, skin, side, pose.sides[side].closure)
		for digit in 5:
			var tip := skin.digit_tips[side * 10 + 5 + digit]
			var channel := baked.image.get_pixel(tip % baked.WIDTH, row + tip / baked.WIDTH).a
			assert(int(channel) == 2 + (digit + 1) % 5)
	# Change only the index finger while both wrists keep their turns.
	pose.sides[1].closure[1] = .1
	renderer.apply(pose, 0., false, 1.)
	palette = material.get_shader_parameter("frames")
	for side in 2:
		check_digit_links(palette, skin, side, pose.sides[side].closure)
	pose.action = &"seat"
	pose.seat = Vector3(0., .428, -.33)
	renderer.apply(pose, 0., false, 1.)
	controls = material.get_shader_parameter("controls")
	assert(is_equal_approx(controls[4].x, pose.seat.y))
	assert(is_equal_approx(controls[4].y, pose.seat.z))
	# A fist in free space and a supported grasp use the same curl.
	# Only the latter cups the palm against a handle.
	for limb in pose.sides:
		limb.curl = 1.
		limb.closure.fill(1.)
	for amount in [0., .5, 1.]:
		pose.sides[1].grip_weight = amount
		renderer.apply(pose, 0., false, 1.)
		controls = material.get_shader_parameter("controls")
		assert(is_zero_approx(controls[0].y) and is_equal_approx(controls[2].y, amount))
	check_roll(renderer, rig)
	renderer.free()
	print("Completed check_action_skin")
	quit()
