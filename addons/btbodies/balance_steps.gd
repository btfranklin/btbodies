extends RefCounted
## Plan short excursions from a two-foot stance in support coordinates.
## Each excursion ends on the original footprint before the route resumes.
const Motion := preload("motion.gd")
const UP := Vector3.UP

var moves: Array[Dictionary] = []


func plan(rig: Motion, feet: Array, loaded: bool, start: float, end: float,
		dt: float, acceleration: Callable, events: Array[Dictionary]):
	var patch: Dictionary = feet[0].patch
	if patch.id != feet[1].patch.id or end - start < .92:
		return
	var center: Vector3 = (feet[0].local.origin + feet[1].local.origin) * .5
	var stop := mini(floori(end / dt), patch.frames.size() - 1)
	var threshold := 1.30 if loaded else 1.65
	var ready := start
	var i := ceili(start / dt)
	while i <= stop:
		# Group adjacent samples into one disturbance. A sustained tilt or
		# several peaks in a single stop should give one continuous stance.
		var onset := i * dt
		var cue := INF
		var peak := Vector3.ZERO
		var score := 0.
		var last := onset
		while i <= stop:
			var frame: Transform3D = patch.frames[i]
			var accel: Vector3 = acceleration.call(patch.frames, center, i)
			var fall := (frame.basis.transposed() * (Vector3.DOWN * 9.81 - accel)).slide(UP)
			var demand: float = patch.demand[i]
			var at := i * dt
			i += 1
			if demand < .2 and fall.length() < threshold * .8:
				if score == 0. or at - last > .18:
					break
				continue
			last = at
			if demand >= .2:
				cue = minf(cue, at)
			var urgency := fall.length() * (1. + demand)
			if urgency > score:
				peak = fall
				score = urgency
		if score < threshold or peak.length() < .45:
			continue
		var catch := peak.length() >= 2.7
		var swing := (.26 if catch else .29) * sqrt(rig.period)
		var settle := .33 * sqrt(rig.period)
		# Only an explicit warning allows a pre-emptive step. For a surprise
		# allow time for the reaction before releasing the foot.
		var lift := maxf(ready + .14, cue - .12 if cue <= onset + .24 else onset + .11)
		var land := lift + swing
		var recover := minf(maxf(last + .08, land + .42), end - settle - .13)
		if recover < land + .20:
			continue
		var step := _placement(rig, feet, peak.normalized(), loaded, catch)
		if step.is_empty():
			continue
		step.lift = lift
		step.land = land
		step.recover = recover
		step.finish = recover + settle
		step.height = rig.height * (.042 if catch else .031)
		moves.append(step)
		ready = step.finish + .13
		for time: float in [lift, land, recover, step.finish]:
			var kind := &"toe_off" if time == lift or time == recover else &"plant"
			events.append({"time": time, "kind": kind, "side": step.side})


func _placement(rig: Motion, feet: Array, direction: Vector3, loaded: bool, catch: bool) -> Dictionary:
	var basis: Basis = feet[0].local.basis
	var across := direction.dot(basis.x)
	var side := int(across > 0.)
	# A stagger can lead with either foot. Prefer the foot already ahead.
	var span: Vector3 = feet[1].local.origin - feet[0].local.origin
	var stagger := absf(across) < .30
	if stagger:
		side = int(span.dot(direction) > 0.)
	var distance := rig.legs * ((.36 if catch else .23) + (.045 if loaded else 0.))
	for index: int in [side, 1 - side]:
		if index != side and not stagger:
			break
		var mark: Dictionary = feet[index]
		var aim := direction
		if stagger:
			aim = (basis.z * signf(direction.dot(basis.z)) + basis.x * (index * 2. - 1.) * .16).normalized()
		for fraction: float in [1., .75, .5]:
			var offset := aim * distance * fraction
			var separation := span + offset * (index * 2. - 1.)
			if separation.length() <= .86 * rig.legs and _clear(rig, mark, offset):
				return {"side": index, "offset": offset}
	return {}


func _clear(rig: Motion, mark: Dictionary, offset: Vector3) -> bool:
	var patch: Dictionary = mark.patch
	var footprint: Transform3D = mark.local
	var heel := footprint.origin - footprint.basis.z * rig.foot * Motion.ANKLE_OFFSET
	# The deck is convex. Both end corners must fit. Sweep the whole sole
	# against local obstacles, including low obstacles between the prints.
	for edge: float in [-.045, .045]:
		for length: float in [0., rig.foot]:
			var p := heel + offset + footprint.basis.x * edge + footprint.basis.z * length
			if absf(p.x) > patch.half.x or absf(p.z) > patch.half.y:
				return false
	var sweep := AABB(heel, Vector3.ZERO).expand(heel + footprint.basis.z * rig.foot)
	sweep = sweep.merge(AABB(sweep.position + offset, sweep.size)).grow(.05)
	sweep.end += UP * .12
	for post: Vector3 in patch.rail:
		if sweep.has_point(post.slide(UP)):
			return false
	for box: AABB in patch.solids:
		if sweep.intersects(box):
			return false
	return true


func apply(t: float, contacts: Array, state: Dictionary, to_body: Basis, track: float):
	for step in moves:
		if t < step.lift - .14 or t > step.finish + .13:
			continue
		var side: int = step.side
		var foot: Dictionary = contacts[side]
		var out := smoothstep(step.lift, step.land, t)
		var back := smoothstep(step.recover, step.finish, t)
		var offset: Vector3 = foot.frame.basis * step.offset
		foot.foot.origin += offset * (out - back)
		var away: bool = t >= step.lift and t < step.land
		var returning: bool = t >= step.recover and t < step.finish
		if away or returning:
			var u := inverse_lerp(step.lift, step.land, t) if away else inverse_lerp(step.recover, step.finish, t)
			var arc := sin(PI * u) ** 2
			foot.foot.origin += foot.frame.basis.y * step.height * arc
			state.feet[side].planted = false
			state.feet[side].pitch = -.16 * sin(TAU * u) * arc
		# Shift onto the supporting foot before lifting. Let the hips
		# travel with a long stride so the knee can soften on landing.
		var active := smoothstep(step.lift - .14, step.lift + .06, t)
		active *= smoothstep(step.finish + .13, step.finish - .04, t)
		var wide := smoothstep(step.lift + .06, step.land + .10, t)
		wide *= smoothstep(step.recover + .14, step.recover - .17, t)
		var support := Vector3.RIGHT * (.5 - side) * track * .72
		var stride := (to_body * offset).slide(UP)
		state.transfer = support.lerp(stride * .44, wide) * active
		# The wider base absorbs part of the impulse. Avoid applying
		# the entire fixed-stance correction as well as the step.
		state.lean *= 1. - .50 * active
		return
