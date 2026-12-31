extends RefCounted
## Apply temporary exertion and guarding to a freshly sampled pose.
## World displacement, contact points and carried objects stay on the plan.
const Motion := preload("motion.gd")
const ARM := ["right_arm", "left_arm"]
const LEG := ["right_leg", "left_leg"]
const SPINE := ["collar", "neck", "skull"]


static func apply(pose: Dictionary, rig: Motion, limits: Dictionary, phase: float, seconds: float):
	var fatigue: float = limits.fatigue
	var effort: float = limits.effort
	var strain: Dictionary = limits.strain
	var joints: Dictionary = limits.joints
	var breath := maxf(fatigue * .78, effort)
	if breath > 0.:
		# Use the sample clock so a pause, direct seek or offscreen update
		# cannot advance the breath independently of the rest of the pose.
		var cycles := seconds * .66
		if not pose.has("action"):
			# A looping clip must return to the same point in a breath.
			cycles = phase * (3. if pose.has("box") else 1.)
		var breath_phase := TAU * (cycles + .13)
		pose.breath = lerpf(pose.get("breath", 0.), sin(breath_phase), breath)

	var action: StringName = pose.get("action", &"")
	# Preserve the solver's reach, bracing and seat envelopes on these tasks.
	# A support plan can be guiding a hand to a rail before contact begins.
	if pose.has("balance") or action in [&"ladder", &"seat", &"stairs", &"turn"]:
		return
	var holding := pose.has("box")
	var cyclic_walk := action == &"" and not holding
	if cyclic_walk or action in [&"idle", &"walk", &"run"] or (action == &"" and holding):
		_shift_stance(pose, rig, fatigue, strain, phase, cyclic_walk, holding)
	if holding:
		return

	if fatigue > 0.:
		var frame := Transform3D(Basis.IDENTITY, Vector3.ZERO)
		var lean := fatigue * (.060 if action != &"run" else .025)
		frame.basis = Basis(Vector3.RIGHT, lean)
		frame.origin = pose.pelvis - frame.basis * pose.pelvis
		_move_spine(pose, frame)
		pose.look = pose.get("look", Basis.IDENTITY) * Basis(Vector3.RIGHT, .12 * fatigue)
		for limb: Dictionary in pose.sides:
			_move_arm(limb, frame)
	for i in 2:
		var injury: float = strain.get(ARM[i], 0.)
		if maxf(injury, fatigue) > 0.:
			_guard_arm(pose.sides[i], rig, 2. * i - 1., fatigue, injury, joints.get(ARM[i], "elbow"))


static func _shift_stance(pose: Dictionary, rig: Motion, fatigue: float, strain: Dictionary, phase: float,
		cyclic_walk: bool, holding: bool):
	var bias: float = strain.get(LEG[0], 0.) - strain.get(LEG[1], 0.)
	var bearing := 1.
	if cyclic_walk:
		var healthy_side := int(bias > 0.)
		var foot_phase := fposmod(phase + .5 * healthy_side, 1.)
		# Put the deepest shift over the stronger stance. Ask less of the
		# weaker support when the healthier foot is in swing.
		bearing = .35 + .65 * smoothstep(.65, .57, foot_phase) * smoothstep(0., .09, foot_phase)
	elif not holding:
		var healthy: Dictionary = pose.sides[int(bias > 0.)]
		var foot := healthy.get("print_origin", Vector3.ZERO) as Vector3
		bearing = 1. - .65 * smoothstep(0., .04 * rig.height, foot.y)
	var factor := rig.height / 1.74 * (.65 if holding else 1.)
	var shift := Vector3(.039 * bias * bearing, -.011 * fatigue - .008 * absf(bias), 0.) * factor
	if shift == Vector3.ZERO:
		return
	# Back off the adjustment at long strides and near the ends of reach.
	# Use each solved limb's geometry so contact markers stay untouched.
	if not _can_shift(pose, rig, shift, holding):
		if not _can_shift(pose, rig, Vector3.ZERO, holding):
			return
		var lo := 0.
		var hi := 1.
		for i in 10:
			var mid := .5 * (lo + hi)
			if _can_shift(pose, rig, shift * mid, holding):
				lo = mid
			else:
				hi = mid
		shift *= lo
		if shift == Vector3.ZERO:
			return
	_move_spine(pose, Transform3D(Basis.IDENTITY, shift))
	for limb: Dictionary in pose.sides:
		var thigh: Vector3 = limb.knee - limb.hip
		var upper: Vector3 = limb.elbow - limb.shoulder
		limb.hip += shift
		limb.knee = Motion.hinge(limb.hip, limb.ankle, thigh, rig.thigh, rig.shin)
		if holding:
			# Recompute the elbow around the pinned wrist. The grip, hand
			# frame and case are the same ones supplied by the action.
			limb.shoulder += shift
			for key in ["clavicle", "scapula"]:
				limb[key] = limb[key].translated(shift)
			limb.elbow = Motion.hinge(limb.shoulder, limb.wrist, upper, .535 * rig.arm, .465 * rig.arm)
		else:
			_move_arm(limb, Transform3D(Basis.IDENTITY, shift))


static func _can_shift(pose: Dictionary, rig: Motion, shift: Vector3, holding: bool) -> bool:
	for limb: Dictionary in pose.sides:
		var distance: float = (limb.hip + shift).distance_to(limb.ankle)
		if distance >= .9997 * rig.legs or distance <= absf(rig.thigh - rig.shin) + .0003:
			return false
		if holding:
			distance = (limb.shoulder + shift).distance_to(limb.wrist)
			if distance >= .9985 * rig.arm or distance <= .075 * rig.arm:
				return false
	return true


static func _move_spine(pose: Dictionary, frame: Transform3D):
	pose.pelvis = frame * pose.pelvis
	pose.chest = frame.basis * pose.chest
	pose.axis = frame.basis * pose.axis
	for i in pose.back.size():
		pose.back[i] = frame * pose.back[i]
	for key in SPINE:
		pose[key] = frame * pose[key]


static func _move_arm(limb: Dictionary, frame: Transform3D):
	for key in ["clavicle", "scapula", "shoulder", "elbow", "wrist", "hand"]:
		limb[key] = frame * limb[key]
	if limb.has("hand_basis"):
		limb.hand_basis = frame.basis * limb.hand_basis


static func _guard_arm(limb: Dictionary, rig: Motion, side: float, fatigue: float, injury: float, joint: String):
	var upper: Vector3 = (limb.elbow - limb.shoulder).normalized()
	var lower: Vector3 = (limb.wrist - limb.elbow).normalized()
	var clearance := maxf(.12, upper.x * side)
	var rest_upper := Vector3(side * clearance, -1., -.09).normalized()
	var rest_lower := Vector3(lower.x, -1., .18).normalized()
	var supported_forearm := Vector3(side * .10, -.46, .88).normalized()
	var guard := injury * (.84 if joint == "shoulder" else .63)
	var brace := injury * (.55 if joint == "shoulder" else .87)
	var upper_next := upper.slerp(rest_upper, .34 * fatigue).slerp(rest_upper, guard)
	var lower_next := lower.slerp(rest_lower, .27 * fatigue).slerp(supported_forearm, brace)
	var rotation := Basis(Quaternion(lower, lower_next))
	var hand: Vector3 = limb.hand - limb.wrist
	limb.elbow = limb.shoulder + upper_next * rig.arm * .535
	limb.wrist = limb.elbow + lower_next * rig.arm * .465
	limb.hand = limb.wrist + rotation * hand
	if limb.has("hand_basis"):
		limb.hand_basis = rotation * limb.hand_basis
