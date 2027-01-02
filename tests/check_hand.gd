extends SceneTree
const Hand := preload("res://addons/bthumanoids/human/hand.gd")
const Grip := Hand.Grip
const Motion := BTHumanoids.Motion


func wrist_area(hand: Hand, angle: float, correct: bool) -> float:
	var arm := Hand.PALM.normalized().rotated(Vector3.BACK, deg_to_rad(angle))
	hand.pose(arm, .12, correct, Vector3.ZERO, false)
	var sides := hand.palm.sides
	var start := Hand.WRIST_RING * sides
	var area := Vector3.ZERO
	for j in sides:
		area += hand.points[start + j].cross(hand.points[start + (j + 1) % sides])
	return .5 * area.length()


func verify_links():
	for i in 5:
		var open := Grip.thumb(0.) if i == 4 else Grip.finger(i, 0.)
		for step in 121:
			var t := step / 120.
			var pose := Grip.thumb(t) if i == 4 else Grip.finger(i, t)
			for j in 3:
				var rest := open[j].distance_to(open[j + 1])
				assert(absf(pose[j].distance_to(pose[j + 1]) - rest) < .0001)
			if step == 120:
				assert(pose[3].x < -Grip.RADIUS)
				if i < 4:
					assert(pose[1].x > Grip.RADIUS and pose[2].y < -Grip.RADIUS)


func check_free_hand():
	for digit in 5:
		var closed := Grip.thumb(1.) if digit == 4 else Grip.finger(digit, 1.)
		var open := Hand.chain(digit, 0.)
		if digit < 4:
			var palm := (Grip.WRIST - open[0]).dot(Hand.PALM.normalized())
			var finger: float = (open[0] - open[3]).length() + Grip.PAD[digit]
			var fraction := palm / (palm + finger)
			assert(fraction > .47 and fraction < .53)
		for step in 41:
			var joints := Hand.chain(digit, step / 40., .8)
			for link in 3:
				var distance := joints[link].distance_to(joints[link + 1])
				assert(absf(distance - closed[link].distance_to(closed[link + 1])) < .0001)
			assert(joints[0].is_equal_approx(open[0]))
	var middle := Hand.chain(1, 0.)[3]
	for digit in [0, 2, 3]:
		assert((Hand.chain(digit, 0.)[3] - middle).dot(Hand.PALM.normalized()) > 6.)
	var previous := 0.
	for digit in 4:
		var relaxed := Hand.chain(digit, .4)
		var bend := (relaxed[1] - relaxed[0]).angle_to(relaxed[2] - relaxed[1])
		assert(bend > previous)
		previous = bend
	var loose := Hand.chain(0, .1)[3].distance_to(Hand.chain(3, .1)[3])
	var fan := Hand.chain(0, .1, 1.)[3].distance_to(Hand.chain(3, .1, 1.)[3])
	assert(fan > loose + 20.)


func check_free_wrist():
	for side in 2:
		var up := Hand.PALM * Vector3(2 * side - 1, 1., 1.)
		var palm := Hand.frame(up, Vector3.RIGHT)
		for angle in [-1.32, -.1, .1, 1.32]:
			var turn := Basis(Vector3.UP, 1.6) * Basis(Vector3.BACK, angle) * Basis(Vector3.RIGHT, angle * .55)
			var basis := turn * palm.transposed()
			var wrist := Vector3(.3, .9, .14)
			var offset := Vector3(.03, .06, -.025)
			var limb := {"hand_basis": basis, "hand": wrist - basis * offset,
				"elbow": wrist + Vector3.UP * .26, "wrist": wrist}
			Hand.fit_wrist(limb, side)
			var actual: Basis = limb.hand_basis
			assert(limb.wrist == wrist and limb.hand.is_equal_approx(wrist - actual * offset))
			var axis := (actual * palm).transposed() * Vector3.UP
			var flex := atan2(axis.x, axis.y)
			var dev := asin(axis.z)
			var radius := Vector2(flex / deg_to_rad(62.), dev / deg_to_rad(22. if dev > 0. else 34.)).length()
			if absf(angle) < .2:
				assert(actual.is_equal_approx(basis))
			else:
				assert(is_equal_approx(radius, 1.))


func check_contact(hand: Hand, closed: bool):
	var palm_size := hand.palm.sides * hand.palm.rings
	var digit_size := hand.finger.sides * hand.finger.rings
	var pads := PackedFloat32Array([INF, INF, INF, INF, INF])
	for i in hand.points.size():
		var point := hand.points[i]
		assert(point.is_finite() and point.x > .5 * Grip.CASE_WIDTH - Grip.CENTER.x)
		var r := Vector2(point.x, point.y).length()
		assert(r >= Grip.RADIUS)
		var sides := hand.palm.sides if i < palm_size else hand.finger.sides
		var local := i if i < palm_size else (i - palm_size) % digit_size
		if local >= sides:
			assert(hand.normals[i].dot(hand.normals[i - sides]) > 0.)
		if i >= palm_size:
			var digit := (i - palm_size) / digit_size
			pads[digit] = minf(pads[digit], r - Grip.RADIUS)
			if point.x < 0.:
				var mount := Vector2(point.y, absf(point.z) - Grip.HALF_LENGTH)
				assert(mount.length() > Grip.MOUNT_RADIUS)
	if closed:
		for gap in pads:
			assert(gap < .2)
	# Measure the chords between samples as well as the vertices.
	for i in range(0, hand.indices.size(), 3):
		var a := hand.points[hand.indices[i]]
		if Vector2(a.x, a.y).length() > Grip.RADIUS + 6.:
			continue
		for j in 3:
			var p := hand.points[hand.indices[i + j]]
			var q := hand.points[hand.indices[i + (j + 1) % 3]]
			var nearest := Geometry2D.get_closest_point_to_segment(
				Vector2.ZERO, Vector2(p.x, p.y), Vector2(q.x, q.y)
			)
			assert(nearest.length() >= Grip.RADIUS)


func _initialize():
	var hand := Hand.new()
	verify_links()
	check_free_hand()
	check_free_wrist()
	var rest := wrist_area(hand, 0., false)
	for angle in [-67., 67.]:
		var raw := wrist_area(hand, angle, false) / rest
		var area := wrist_area(hand, angle, true) / rest
		print(
			"Wrist at %+.0f degrees | section %.2f%% -> %.2f%%" % [angle, 100. * raw, 100. * area]
		)
		assert(absf(area - 1.) < .03)
	for build in Motion.TYPES.size():
		var rig := Motion.new(Seedpath.create(2857927792).child("person", "port/00"), build)
		hand = Hand.new(rig.profile)
		var unit := rig.height / 1.74
		for step in 61:
			var body := rig.lift(step / 60.)
			for i in 2:
				var limb: Dictionary = body.sides[i]
				var target: Vector3 = (
					body.box + Grip.center(i * 2 - 1, unit)
					+ hand.wrist_origin * Vector3(i * 2 - 1, 1., 1.) * (.001 * unit)
				)
				assert(limb.wrist.distance_to(target) < .00001)
			if step % 30 == 0:
				var arm: Vector3 = body.sides[1].elbow - body.sides[1].wrist
				hand.pose(arm.normalized(), 1., true)
				check_contact(hand, true)
		if build == 0:
			var side: Dictionary = rig.lift(0.).sides[1]
			for step in 31:
				var phase := step / 30.
				var offset := Hand.approach_at(phase)
				var close := Hand.closure_at(phase)
				hand.pose((side.elbow - side.wrist).normalized(), close, true, offset)
				check_contact(hand, close == 1.)
	for side in [-1., 1.]:
		var traits := preload("profile_limits.gd").sample(side)
		var person := Seedpath.create(2857927792).child("person", "port/05")
		var rig := Motion.new(person, 4, 2, traits)
		var patch := Hand.new(rig.profile)
		for phase in [.0, .25, .5]:
			var limb: Dictionary = rig.lift(phase).sides[1]
			patch.pose((limb.elbow - limb.wrist).normalized(), 1., true)
			check_contact(patch, true)
	print("Completed check_hand")
	quit()
