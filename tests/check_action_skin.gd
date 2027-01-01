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
		for digit in 5:
			var tip := skin.digit_tips[side * 10 + 5 + digit]
			var channel := baked.image.get_pixel(tip % baked.WIDTH, row + tip / baked.WIDTH).a
			assert(int(channel) == 2 + (digit + 1) % 5)
	pose.action = &"seat"
	pose.seat = Vector3(0., .428, -.33)
	renderer.apply(pose, 0., false, 1.)
	controls = material.get_shader_parameter("controls")
	assert(is_equal_approx(controls[4].x, pose.seat.y))
	assert(is_equal_approx(controls[4].y, pose.seat.z))
	renderer.free()
	print("Completed check_action_skin")
	quit()
