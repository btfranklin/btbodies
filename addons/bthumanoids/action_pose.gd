extends RefCounted
## Resolve targets in metres in the solver's +Z frame. Timing controls
## intentions first, followed by the support, trunk and two-link solves.
const Motion := preload("motion.gd")
const Supports := preload("supports.gd")
const Steps := preload("steps.gd")
const Grip := Motion.Grip
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var r: Motion
var unit: float


func _init(rig: Motion):
	r = rig
	unit = r.height / 1.74


func climb(bars: PackedVector3Array, count: int) -> Array[Dictionary]:
	var schedule: Array[Dictionary] = []
	var hands := [-1, -1]
	var feet := [-1, -1]
	var t := 0.
	var h := 0.
	for j in range(-2, count + 1):
		var i := posmod(j, 2)
		# The trailing leg still carries weight. Base the next reach on
		# the last foothold rather than the height about to be climbed.
		var goal := h + r.height * .864
		var bar := 0
		while bar + 1 < bars.size() and absf(bars[bar+1].y - goal) < absf(bars[bar].y - goal):
			bar += 1
		if absf(bars[bar].y - goal) > .16:
			return []
		# A high pitch can put the nearest bar beyond a short arm while
		# the trailing foot is still loaded. Keep that hand one rung lower.
		if j >= 1 and bars[bar].y - h > r.height * .887:
			bar -= 1
		if hands[i] != bar:
			var seconds := .80 if hands[i] < 0 else .68
			schedule.append({"hand": true, "side": i, "a": hands[i], "b": bar,
				"start": t, "end": t + seconds, "base": h, "height": h})
			hands[i] = bar
			t += seconds
		if j >= 0:
			var next := mini(j, count - 1)
			var y := bars[next].y
			schedule.append({"hand": false, "side": i, "a": feet[i], "b": next,
				"start": t, "end": t + .68, "base": h, "height": y})
			feet[i] = next
			h = y
			t += .68
	return schedule


func _ladder(c: Dictionary, time: float, state: Dictionary):
	var t := minf(time, c.seconds - time)
	var feet := [Vector3.ZERO, Vector3.ZERO]
	var grips := [{}, {}]
	var height := 0.
	var hands := [-1, -1]
	var plants := [true, true]
	var sway := 0.
	for i in 2:
		feet[i] = X * (i - .5) * r.track
	for s in c.schedule:
		if t < s.start:
			break
		var i: int = s.side
		var side := i * 2. - 1.
		var u := clampf((t - s.start) / (s.end - s.start), 0., 1.)
		var arc := sin(u * PI) ** 2
		if s.hand:
			var p: Vector3 = c.bars[s.b] + X * side * r.span * .54
			var curl := smoothstep(.76, 1., u)
			var w := smoothstep(0., .76, u)
			if s.a >= 0:
				p = (c.bars[s.a] + X * side * r.span * .54).lerp(p, smoothstep(.16, .76, u))
				curl += smoothstep(.16, 0., u)
				w = 1.
			p.z -= .075 * arc
			grips[i] = {"point": p, "basis": Basis(X, -1.59) * Basis(Y, side * PI / 2.), "amount": w, "curl": curl}
			hands[i] = s.b if u >= 1. else -1
		else:
			var dest: Vector3 = c.bars[s.b] + X * side * .61 * r.width
			dest.y += Grip.RADIUS * .001 * unit
			dest.z -= r.foot * (Motion.BALL_OFFSET - Motion.ANKLE_OFFSET)
			feet[i] = feet[i].lerp(dest, smoothstep(.05, .95, u))
			feet[i].z -= .13 * arc
			feet[i].y += .06 * arc
			plants[i] = u >= 1.
			height = lerpf(s.base, s.height, smoothstep(.20, 1., u))
			sway = -side * arc * .042
	state.root.origin.y = height
	state.sway = sway
	state.grips = grips
	state.hands = hands
	state.effort = smoothstep(0., 1.5, t)
	for i in 2:
		state.feet[i] = Steps.sole(r, feet[i] - Y * height, 0., 0., 0., plants[i])
		if not grips[i].is_empty():
			grips[i].point.y -= height


func solve(c: Dictionary, t: float, brace_legs := false, supports: Supports = null,
		index := 0, hands := 3, legs_only := false) -> Dictionary:
	var kind: StringName = c.kind
	var state := {"root": Transform3D.IDENTITY, "feet": [], "swing": 0., "lateral": 0.,
		"weight": 0., "run": 0., "bob": 0., "speed": 0.}
	if c.has("path"):
		state = c.path.sample(t)
	else:
		for i in 2:
			state.feet.append(Steps.sole(r, X * (i - .5) * r.track, 0., 0., 0., true))
	if kind == &"ladder":
		_ladder(c, t, state)
	if supports:
		supports.ground(c, index, t, state, hands)
	if c.has("arrival") and t < c.arrival.after:
		var strength := smoothstep(c.seconds, c.withdraw, t) if c.has("withdraw") else 1.
		c.arrival.shape(state, t, strength)
	if c.has("departure") and t > c.seconds - c.departure.before and not c.has("withdraw"):
		var strength := 1.
		if c.has("cancel_exit"):
			strength = smoothstep(c.seconds, c.cancel_exit, t)
		c.departure.shape(state, t - c.seconds, strength)
	var style := r.movement
	var run: float = state.run
	var weight: float = state.weight
	var swing: float = state.swing
	var w: float = state.lateral
	var pace := clampf(state.speed * r.period / r.stride, 0., 1.)
	var shift := w * r.width * r.transfer
	var stand := r.legs * .976 + Motion.ANKLE_HEIGHT * r.foot
	var pelvis := Vector3(shift, stand, 0.)
	var yaw := -.145 * swing * pace
	var twist := .13 * swing * pace * style.twist
	if kind == &"turn":
		twist = state.lead * .35
	var roll := -.024 * w
	var lean := r.forward_lean + style.lean + run * .16
	var crouch := 0.
	var grip := 1. if c.held else 0.
	var curl := grip
	var load := grip
	var handling := kind == &"pick" or kind == &"place"
	var resting := Vector3.ZERO
	var box_basis := Basis.IDENTITY
	var tilt := r.roll_amplitude * w
	var breathing := 0.
	var gesture := Vector2.ZERO
	var look := 0.
	pelvis.y += unit * ((.013 - .043 * run) * weight + (.098 * run - .029) * state.bob)
	if kind == &"idle":
		var envelope: float = c.settle * smoothstep(0., .65, t) * smoothstep(c.seconds, c.seconds - .65, t)
		var cycle := TAU * t / (r.period * 3.45)
		breathing = sin(cycle) * envelope
		var shift_wave := sin(PI * t / style.idle_interval)
		var bias: float = (.33 * r.profile.values.stance + shift_wave * (1. + .42 * style.values.restlessness)) * envelope
		if not legs_only and not c.held and hands:
			var i := style.dominant
			var free := Vector2(float(hands & 1), float((hands >> 1) & 1))
			if supports:
				for j in 2:
					free[j] *= 1. - state.grips[j].get("amount", 0.)
			var effort := style.gesture(t) * envelope
			gesture[i] = effort * free[i]
			gesture[1-i] = effort * (1. - free[i]) * free[1-i]
		if not brace_legs:
			pelvis.x += .038 * unit * bias
			pelvis.y += .004 * breathing
			tilt += .031 * bias
		roll -= .04 * bias
		lean -= .023 * breathing
		look = smoothstep(0., .58, t) * smoothstep(c.seconds, c.seconds - .72, t)
	if kind == &"seat":
		var sitting := minf(t, c.seconds - t)
		crouch = smoothstep(.08, c.move, sitting)
		var seat: Vector3 = c.target + Y * (.108 * unit)
		pelvis = pelvis.lerp(seat, crouch)
		lean += .56 * sin(crouch * PI) + .035 * crouch
		swing = 0.
	if kind == &"ladder":
		pelvis.x += state.sway
		pelvis.z -= .075 * unit * state.effort
		lean += .16 * state.effort
	if handling:
		# Only the hands and squat retrace a withdrawn reach. Anticipation
		# keeps advancing on the plan clock as the character straightens.
		var phase := t / float(c.get("original", c.seconds))
		if c.has("withdraw") and t > c.withdraw:
			var u: float = (t - c.withdraw) / (c.seconds - c.withdraw)
			var reach: float = c.withdraw * (1. - smoothstep(0., 1., u)) + (t - c.withdraw) * (1. - u) ** 2
			phase = minf(reach / c.original, .54)
		if kind == &"place":
			phase = 1. - phase
		load = smoothstep(.54, .985, phase)
		resting = c.target
		if state.has("case_frame"):
			resting = state.case_frame * resting
			box_basis = state.case_frame.basis.slerp(Basis.IDENTITY, load)
		crouch = smoothstep(.0, .40, phase) * (1. - load)
		pelvis.y -= .34 * unit * crouch
		pelvis.z -= .19 * unit * crouch
		lean = lerpf(lean, .83, crouch)
		grip = smoothstep(.12, .405, phase)
		curl = smoothstep(.405, .54, phase)
	if c.held or handling:
		twist *= .25
		pelvis.z -= .023 * unit * load
		lean += .025 * load
	var transfer: Vector3 = state.get("transfer", Vector3.ZERO)
	pelvis += transfer
	var reaction := Vector3.ZERO
	if supports:
		reaction = state.lean * (1. - crouch)
		pelvis.y -= .022 * unit * state.balance * (1. - crouch)
		pelvis += reaction * .38 * unit
		lean += reaction.z
		roll -= reaction.x
	# Apply the intention before solving either chain. The feet keep
	# their planned pivots and both hands follow one rigid load.
	var rotation: float = state.get("rotate", 0.)
	var drive: float = state.get("drive", 0.)
	var flex: float = state.get("flex", 0.) * (1. - crouch)
	yaw += .43 * rotation
	twist += rotation
	pelvis.x += unit * state.get("shift", 0.)
	pelvis.z += unit * (.047 * drive - state.get("setback", 0.) * (1. - crouch))
	pelvis.y -= unit * (.017 * drive + .34 * flex)
	lean += .108 * drive + .61 * flex
	crouch += flex
	var hips := Basis(Y, yaw) * Basis(Z, tilt)
	for i in 2:
		var limb: Dictionary = state.feet[i]
		limb.offset = hips.x * (i - .5) * r.width
		var d: Vector3 = limb.ankle - limb.offset - pelvis
		var high := sqrt(maxf(.001, (r.legs * .995) ** 2 - d.x ** 2 - d.z ** 2))
		pelvis.y = Motion.soft_min(pelvis.y, limb.ankle.y + high - limb.offset.y, .024)
	for i in 2:
		var limb: Dictionary = state.feet[i]
		var side := i * 2. - 1.
		limb.hip = pelvis + limb.offset
		# Let the thigh turn in the hip socket so the knee tracks
		# the boot as the pelvis rotates over the standing leg.
		var alignment := lerpf(.56, .84, state.bob) if kind == &"turn" else .56
		var forward := Basis(Y, limb.foot_yaw * alignment).z
		var pole := forward + side * X * (.06 + .20 * crouch)
		if kind == &"ladder":
			# Open the knee outward on high steps to pass between the rails.
			var lift: float = smoothstep(-.83, -.44, (limb.ankle.y - limb.hip.y) / r.legs)
			pole += X * side * state.effort * (.33 + 1.6 * lift)
		limb.knee = Motion.hinge(limb.hip, limb.ankle, pole, r.thigh, r.shin)
	if legs_only:
		return {"pelvis": pelvis, "sides": state.feet, "root": state.root}
	var pose := r.spine(pelvis, yaw, twist, lean, roll)
	pose.sides = state.feet
	if supports:
		pose.balance = state.balance
		pose.box_basis = box_basis
	pose.root = state.root
	pose.action = kind
	if kind == &"seat":
		pose.seat = c.target
	pose.seated = kind == &"seat" and crouch >= 1.
	pose.held = c.held
	pose.breath = breathing
	if kind == &"travel":
		pose.action = &"run" if run > .5 else &"walk"
	pose.look = Basis(X, .21 * crouch if handling else .21 * flex)
	if kind == &"turn":
		pose.look = Basis(Y, state.lead) * pose.look
	elif c.has("look"):
		var dir: Vector3 = pose.chest.inverse() * (c.look - pose.skull)
		var pan := clampf(atan2(dir.x, dir.z), -1.18, 1.18)
		var pitch := clampf(-atan2(dir.y, Vector2(dir.x, dir.z).length()), -.51, .61)
		pose.look = Basis.IDENTITY.slerp(pose.chest * Basis(Y, pan) * Basis(X, pitch), look)
	if state.has("pan"):
		pose.look = Basis(Y, state.pan) * pose.look
	if state.has("scan"):
		pose.look = pose.look * Basis(X, state.scan)
	if handling or c.held:
		# Bring the load closer during a backward lean so both grips stay in reach.
		var reach := (.321 + .063 * drive) * unit + transfer.z + minf(0., reaction.z) * unit * .44
		var carried := Vector3(pelvis.x * .55 + unit * .20 * rotation, .965 * unit + .68 * (pelvis.y - stand), reach)
		pose.box = resting.lerp(carried, load)
	for i in 2:
		var limb: Dictionary = pose.sides[i]
		var side := i * 2. - 1.
		var arm_wave := swing
		if state.has("phase"):
			arm_wave = sin(state.phase + style.arm_phase[i]) * weight
		var a: float = side * (arm_wave * lerpf(.28, 1., pace) + state.get("reach", 0.)) * style.arm_gain[i]
		limb.gesture = gesture[i]
		var target := {}
		if pose.has("box"):
			# Lead with the preferred hand. Both arrive before the fingers close.
			var reach := grip - side * style.handedness * .38 * grip * (1. - grip)
			target = {"point": pose.box + box_basis * Grip.center(side, unit), "basis": box_basis, "amount": reach, "curl": curl}
		elif kind == &"ladder" or supports:
			target = state.grips[i]
		limb.rung = state.hands[i] if kind == &"ladder" else -1
		_arm(pose, limb, side, a, run, crouch, target, reaction)
		if supports and target.get("amount", 0.) >= .99999:
			limb.grip_error = limb.hand.distance_to(target.point)
			limb.rail = not pose.has("box") and limb.grip_error < .001
	return pose


func _arm(pose: Dictionary, limb: Dictionary, side: float, swing: float, run: float, crouch: float,
		target: Dictionary, reaction: Vector3):
	var amount: float = target.get("amount", 0.)
	var gesture: float = limb.gesture
	var turn := .28 * r.swing * swing * r.movement.shoulder + .13 * gesture
	if amount > 0.:
		var reach: Vector3 = pose.chest.transposed() * (target.point - pose.collar)
		turn = lerpf(turn, smoothstep(0., PI * .5, atan2(reach.z, -reach.y)), amount)
	r.place_shoulder(pose, limb, side, turn)
	var gap: float = (limb.shoulder.x - limb.hip.x) * side
	var spread := maxf(.09, (r.height * r.profile.hand_clearance - gap) / r.arm + .022)
	spread += .12 * gesture
	var angle := -.1 + .18 * gesture + swing * r.swing * (.37 + .25 * run) - .51 * run
	if pose.action == &"seat":
		angle += .12 * crouch + .29 * sin(crouch * PI)
	var reach_out := 0.
	if pose.has("balance") and not pose.has("box"):
		# Open the free arm opposite the weight shift. Fade out as the
		# hand commits to a rail so its anchor stays fixed on the deck.
		reach_out = pose.balance * (1. - amount) * (1. - .21 * side * r.movement.handedness)
		spread += reach_out * (.32 + maxf(0., -side * reaction.x) * 2.)
		angle += reach_out * (.11 - reaction.z * 1.5)
	var upper := Vector3((spread + .042 + .14 * r.arm_clearance) * side, -cos(angle), sin(angle)).normalized()
	angle += .26 + r.movement.flex * (1. - run) + .92 * gesture + 1.05 * run + (.89 if pose.action == &"seat" else .35) * crouch + .53 * reach_out
	var lower := Vector3((spread - .048 - .105 * r.arm_clearance) * side, -cos(angle), sin(angle)).normalized()
	var elbow: Vector3 = limb.shoulder + upper * r.arm * .535
	var wrist: Vector3 = elbow + lower * r.arm * .465
	var palm := Basis(Quaternion(Vector3(side * .27, 1., -.48).normalized(), -lower))
	var offset := r.profile.wrist_offset() * Vector3(side, 1., 1.) * (.001 * unit)
	var curl := .40 + .23 * run - .24 * gesture
	if not target.is_empty():
		curl = lerpf(curl, target.curl, smoothstep(0., .80, amount))
		palm = palm.slerp(target.basis, amount)
		var aim: Vector3 = target.point + target.basis * offset
		var dest := wrist.lerp(aim, amount)
		dest += Vector3(.075 * side, .085, 0.) * sin(amount * PI) ** 2 * unit
		var axis: Vector3 = (dest - limb.shoulder).normalized()
		var length := (dest - Vector3(limb.shoulder)).length()
		wrist = limb.shoulder + axis * clampf(length, .16 * r.arm, .998 * r.arm)
		var natural := (elbow - Vector3(limb.shoulder)).slide(axis).normalized()
		var pole := natural.lerp(Vector3(side * 1.1, -.38, -.82), amount)
		if pose.action == &"ladder":
			# Keep the elbow below the hand throughout an overhead reach.
			var out := X * side
			var down := axis.cross(out) * -side
			pole = natural.lerp(.53 * out + down, smoothstep(0., .62, amount))
		elbow = Motion.hinge(limb.shoulder, wrist, pole, .535 * r.arm, .465 * r.arm)
	limb.wrist = wrist
	limb.elbow = elbow
	limb.hand_basis = palm
	limb.hand = wrist - palm * offset
	limb.grip_weight = amount
	limb.curl = curl
	limb.closure = PackedFloat32Array([smoothstep(.18, 1., curl), smoothstep(.105, 1., curl),
		smoothstep(.07, .98, curl), smoothstep(.035, .945, curl), smoothstep(0., .91, curl)])
