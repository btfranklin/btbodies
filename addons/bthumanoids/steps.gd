extends RefCounted
## Footprints are fixed in route space. The root passes through the center
## of each supporting step. Heel strike and toe-off straddle this instant.
const Motion := preload("motion.gd")
const F := Vector3.BACK
const UP := Vector3.UP
const X := Vector3.RIGHT
const HALF_SWING := .388

var rig: Motion
var times := PackedFloat64Array()
var anchors: Array[Transform3D] = []
var speeds := PackedFloat32Array()
var flights := PackedFloat64Array()
var swings: Array = [[], []]
var events: Array[Dictionary] = []
var duration := 0.
var rise: float
var turn: float
var first: int
var pivoting := false
var entering := false
var exit_walk: RefCounted
var pause_step := -1
var pause_at := INF
var pause_length := 0.


func _init(model: Motion, values: PackedFloat32Array, angle: float, height := 0., depth := 0.,
		loaded := false, pivot := -1):
	rig = model
	rise = height
	turn = angle
	entering = pivot >= 0
	first = 1 - pivot if entering else int(turn > 0.)
	if values.is_empty():
		pivoting = true
		_plan_turn(loaded)
		return
	var intervals := values.size() + 1
	var yaw := angle / intervals
	var natural := rig.stride / rig.period
	var frame := Transform3D.IDENTITY
	anchors.append(frame)
	speeds.append(0.)
	flights.append(0.)
	times.append(0.)
	for i in intervals:
		var speed := float(values[i]) if i < intervals - 1 else 0.
		var run := smoothstep(natural * 1.15, natural * 1.78, speed)
		var seconds := rig.period * lerpf(.5, .32, run)
		var travel := (speeds[i] + speed) * .5
		# Tighter turns and shorter legs reduce the feasible step length.
		if rise:
			seconds = rig.period * .62
		elif travel:
			seconds = minf(seconds, rig.legs * (.91 - .18 * absf(yaw)) / travel)
		var distance := depth if rise else seconds * travel
		frame.origin += Basis(UP, yaw * (i + .5)) * Vector3(0., rise, distance)
		frame.basis = Basis(UP, yaw * (i + 1))
		anchors.append(frame)
		times.append(times[i] + seconds)
		speeds.append(speed)
		flights.append(run)
	var lead := times[1] * (.65 - .14 * float(rig.movement.values.assurance))
	if entering:
		# The last turning swing already delivered footprint 1. Enter the
		# walk during double support, just before the other foot lifts.
		var half := lerpf(HALF_SWING, .595, flights[1])
		lead = -times[1] * (1. - half - .025)
	for j in times.size():
		times[j] += lead
	duration = times[-1] + .65 * (times[-1] - times[-2])
	for j in range(1 if entering else 0, times.size()):
		var i := (j + first) % 2
		var a := maxi(0, j - 1)
		var b := mini(intervals, j + 1)
		var half := lerpf(HALF_SWING, .595, flights[j])
		var start := times[j] - half * (times[j] - times[j - 1] if j else times[1] - times[0])
		var end := times[j] + half * (times[b] - times[j] if j < intervals else times[j] - times[a])
		swings[i].append({"start": start, "end": end, "a": a, "b": b, "run": flights[j]})
		events.append({"time": start, "kind": &"toe_off", "side": i})
		events.append({"time": end, "kind": &"plant", "side": i})


## One transfer opens the stance, the other brings the trailing foot
## through. Split spins longer than a half turn into two such pairs.
func _plan_turn(loaded: bool):
	var pairs := 1 if absf(turn) <= PI or is_equal_approx(absf(turn), PI) else 2
	var angle := turn / pairs
	var period := (.58 + .60 * absf(angle) / PI) * sqrt(rig.period)
	if loaded:
		period *= 1.20
	duration = period * pairs
	for k in pairs + 1:
		anchors.append(Transform3D(Basis(UP, k * angle), Vector3.ZERO))
		times.append(period * k)
		if k == pairs:
			break
		for j in 2:
			var side := first if j == 0 else 1 - first
			var start := period * (k + .13 + .41 * j)
			var end := period * (k + .48 + .39 * j)
			swings[side].append({"start": start, "end": end, "a": k, "b": k + 1})
			events.append({"time": start, "kind": &"toe_off", "side": side})
			events.append({"time": end, "kind": &"plant", "side": side})


func _turn_pose(t: float) -> Dictionary:
	var k := clampi(times.bsearch(t) - 1, 0, times.size() - 2)
	var angle := turn / (times.size() - 1)
	var u := clampf((t - times[k]) / (times[k + 1] - times[k]), 0., 1.)
	# Open from the loaded hip. As the other leg takes the weight,
	# rotate into the final stance around that hip instead.
	var wide := smoothstep(PI * .5, PI, absf(angle))
	var yaw := angle * smoothstep(.055, .91 - .14 * wide, u)
	var hip := X * signf(angle) * rig.width * .5
	var basis := Basis(UP, yaw)
	var end := Basis(UP, angle)
	var from_rear := basis * hip - hip
	var over_lead := end * hip - basis * hip
	var arc := from_rear.lerp(over_lead, smoothstep(.20, .76, u))
	var local := Transform3D(basis, arc)
	# Continue the walk's root curve backwards into the last pivot.
	if exit_walk and k == times.size() - 2:
		var advance: Transform3D = exit_walk._curve(0, t - duration).root
		local.origin += end * advance.origin
		local.basis *= advance.basis
	var root := anchors[k] * local
	var feet := []
	for i in 2:
		feet.append(_turn_foot(k, i, t, u, angle, local))
	var effort := sqrt(absf(angle) / PI)
	var weight := smoothstep(0., .23, u) * smoothstep(1., .77, u) * effort
	var shift := signf(angle) * weight * (2. * smoothstep(.32, .68, u) - 1.)
	# Look into the turn before the trunk follows. Decelerate into
	# the requested heading without looking past it.
	var lead := angle * smoothstep(0., .76 - .14 * wide - .105 * rig.movement.values.assurance, u) - yaw
	var follow := smoothstep(.50, .79, u) * smoothstep(1., .79, u)
	var swing := -1.4 * lead + .55 * signf(angle) * effort * follow
	return {"root": root, "feet": feet, "swing": swing, "lateral": shift,
		"run": 0., "speed": 0., "weight": 0., "bob": weight, "lead": lead}


func _turn_foot(k: int, i: int, t: float, u: float, angle: float, root: Transform3D) -> Dictionary:
	var side := i * 2. - 1.
	var s: Dictionary = swings[i][k]
	var phase := clampf((t - s.start) / (s.end - s.start), 0., 1.)
	var blend := smoothstep(0., 1., phase)
	var arc := sin(PI * phase) ** 2
	var width := X * side * rig.track * .5
	var end := Basis(UP, angle)
	var effort := sqrt(absf(angle) / PI)
	var a := width
	var b := end * width
	var heading := angle * smoothstep(.20, 1., phase)
	var pitch := 0.
	if i != first:
		# Leave the whole rear boot down while the hip opens. Tight
		# reversals need a late forefoot release to clear the landing.
		var release := signf(angle) * maxf(0., absf(angle) - PI / 4.) * .58
		var roll := lerpf(.32, .26, smoothstep(0., PI * .4, absf(release)))
		var swivel := release * smoothstep(roll + .01, .53, u)
		pitch = -.36 * effort * smoothstep(roll, .48, u) * (1. - blend)
		a += (F - Basis(UP, swivel).z) * rig.foot * (1. - Motion.ANKLE_OFFSET)
		var finish := angle
		if exit_walk and k == times.size() - 2:
			b = end * exit_walk.footprint(1, side).origin
			finish += exit_walk.turn / (exit_walk.times.size() - 1)
		heading = lerpf(swivel, finish, blend)
	# Steer while airborne. Once the boot lands the whole sole stays
	# fixed in the ground frame as the other leg comes through.
	var point := root.inverse() * a.lerp(b, blend)
	point += (X * side * (.056 if i == first else .071) + UP * .037) * rig.height * effort * arc
	heading = angle_difference(atan2(root.basis.z.x, root.basis.z.z), heading)
	return sole(rig, point, heading, pitch, -pitch * .55, t < s.start or t >= s.end)


func tangent(k: int) -> Vector3:
	if k == 0 or k == times.size() - 1:
		return Vector3.ZERO
	if rise:
		return (anchors[k+1].origin - anchors[k-1].origin) / (times[k+1] - times[k-1])
	return anchors[k].basis.z * speeds[k]


## Stop the route clock between consecutive swings, with both feet down.
func pause_after(step: int, seconds: float) -> bool:
	var ordered := events.duplicate()
	ordered.sort_custom(func(a, b): return a.time < b.time)
	var k := step * 2 + 1
	if step < 0 or k + 1 >= ordered.size() or ordered[k].kind != &"plant" or ordered[k+1].kind != &"toe_off":
		return false
	pause_step = step
	pause_at = (ordered[k].time + ordered[k+1].time) * .5
	pause_length = seconds
	duration += seconds
	for event in events:
		event.time = clock(event.time)
	return true


func clock(time: float) -> float:
	return time + pause_length if time > pause_at else time


func phase_at(time: float) -> float:
	return time - clampf(time - pause_at, 0., pause_length)


## Use the same cubic for the turn exit and the stride that follows.
func _curve(j: int, t: float) -> Dictionary:
	var dt := times[j + 1] - times[j]
	var u := clampf((t - times[j]) / dt, 0., 1.)
	var blend := smoothstep(0., 1., u)
	var p := anchors[j].origin.lerp(anchors[j + 1].origin, blend)
	p += u * (1. - u) * dt * ((1. - u) * tangent(j) - u * tangent(j + 1))
	var heading := turn / (times.size() - 1)
	var v0 := 0. if j == 0 else 2. * dt / (times[j + 1] - times[j - 1])
	var v1 := 0. if j + 2 == times.size() else 2. * dt / (times[j+2] - times[j])
	var stride := j + blend + u * (1. - u) * ((1. - u) * v0 - u * v1)
	return {"root": Transform3D(Basis(UP, heading * stride), p), "phase": PI * (stride + first), "blend": blend}


func sample(t: float) -> Dictionary:
	if pivoting:
		return _turn_pose(t)
	var clock_time := t
	t = phase_at(t)
	var j := clampi(times.bsearch(t) - 1, 0, times.size() - 2)
	var curve := _curve(j, t)
	var root: Transform3D = curve.root
	var blend: float = curve.blend
	var phase: float = curve.phase
	var envelope := smoothstep(0., times[1], t) * smoothstep(duration - pause_length, times[-2], t)
	var run := lerpf(flights[j], flights[j + 1], blend)
	if entering and j == 0:
		run *= envelope
	var lateral := cos(phase - rig.movement.transfer) * envelope
	var swing := sin(phase) * envelope
	var walk := lerpf(speeds[j], speeds[j+1], blend)
	var feet := [foot(0, t, root), foot(1, t, root)]
	if pause_length > 0. and clock_time > pause_at and clock_time < pause_at + pause_length:
		var settle := smoothstep(0., .16, minf(clock_time - pause_at, pause_at + pause_length - clock_time))
		for i in 2:
			var f: Dictionary = feet[i]
			feet[i] = sole(rig, f.print_origin, f.foot_yaw, f.pitch * (1. - settle), f.bend * (1. - settle), true)
	return {"root": root, "feet": feet, "swing": swing, "lateral": lateral, "run": run,
		"phase": phase, "speed": walk, "weight": envelope, "bob": sin(phase) ** 2 * envelope}


func footprint(k: int, side: float) -> Transform3D:
	if entering and k == 0 and side == first * 2 - 1:
		k = 1
	if exit_walk and k == anchors.size() - 1:
		return anchors[k] * exit_walk.footprint(0, side)
	return anchors[k].translated_local(X * side * rig.track * .5)


static func sole(r: Motion, point: Vector3, yaw: float, pitch: float, bend: float, active: bool) -> Dictionary:
	# Point is the ankle projection of the unrolled footprint. The loaded
	# pivot stays fixed as the ankle rotates around heel, ball, then toe.
	var forward := Basis(UP, yaw).z
	var line := forward * cos(pitch) + UP * sin(pitch)
	var tip := forward * cos(pitch + bend) + UP * sin(pitch + bend)
	var heel := point - forward * r.foot * Motion.ANKLE_OFFSET
	if pitch < 0.:
		heel += (forward - line * Motion.BALL_OFFSET - tip * Motion.TOE_LENGTH) * r.foot
	var ball := heel + line * r.foot * Motion.BALL_OFFSET
	var ankle := heel + r.foot * (line * Motion.ANKLE_OFFSET + (UP * cos(pitch) - forward * sin(pitch)) * Motion.ANKLE_HEIGHT)
	return {"heel": heel, "ankle": ankle, "ball": ball, "toe": ball + tip * r.foot * Motion.TOE_LENGTH,
		"print_origin": point, "pitch": pitch, "bend": bend, "foot_yaw": yaw, "planted": active, "support_y": point.y if active else -3.}


func foot(i: int, t: float, root: Transform3D) -> Dictionary:
	var side := i * 2. - 1.
	var target := footprint(0, side)
	var pitch := 0.
	var bend := 0.
	var airborne := false
	var roll := 0. if rise or speeds[1] == 0. else 1.
	for s in swings[i]:
		var a := footprint(s.a, side)
		var b := footprint(s.b, side)
		var toe := -.53 * roll if s.a > 0 else 0.
		var heel := .22 * roll if s.b < anchors.size() - 1 else 0.
		if t < s.start:
			var w := smoothstep(s.start - .14, s.start, t)
			pitch = lerpf(pitch, toe, w)
			bend = -minf(0., pitch) * .65
			break
		if t < s.end:
			airborne = true
			var u: float = (t - s.start) / (s.end - s.start)
			var shift := smoothstep(.22 if rise > 0. else 0., .78 if rise < 0. else 1., u)
			target = a.interpolate_with(b, shift)
			var arc := sin(PI * u) ** 2
			var height: float = rig.height * (.035 + .048 * s.run)
			target.origin.y = lerpf(a.origin.y, b.origin.y,
				smoothstep(.57 if rise < 0. else 0., .43 if rise > 0. else 1., u)) + arc * height
			target.origin += root.basis.x * side * .018 * arc
			pitch = lerpf(toe, heel, smoothstep(.2, .91, u)) - .34 * roll * arc * (1. - u)
			bend = -toe * .65 * smoothstep(.43, 0., u)
			break
		target = b
		pitch = heel * smoothstep(s.end + .115, s.end, t)
	var local := root.inverse() * target
	return sole(rig, local.origin, atan2(local.basis.z.x, local.basis.z.z), pitch, bend, not airborne)
