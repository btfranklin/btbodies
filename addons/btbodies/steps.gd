extends RefCounted
## Footprints are fixed in route space. The root passes through the center
## of each supporting step. Heel strike and toe-off straddle this instant.
const Motion := preload("motion.gd")
const F := Vector3.BACK
const UP := Vector3.UP
const X := Vector3.RIGHT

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
var pause_step := -1
var pause_at := INF
var pause_length := 0.


func _init(model: Motion, values: PackedFloat32Array, angle: float, height := 0., depth := 0.):
	rig = model
	rise = height
	turn = angle
	first = int(turn > 0.)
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
	var lead := (times[1] - times[0]) * .65
	for j in times.size():
		times[j] += lead
	duration = times[-1] + .65 * (times[-1] - times[-2])
	for j in times.size():
		var i := (j + first) % 2
		var a := maxi(0, j - 1)
		var b := mini(intervals, j + 1)
		var half := lerpf(.388, .595, flights[j])
		var start := times[j] - half * (times[j] - times[j - 1] if j else times[1] - times[0])
		var end := times[j] + half * (times[b] - times[j] if j < intervals else times[j] - times[a])
		swings[i].append({"start": start, "end": end, "a": a, "b": b, "run": flights[j]})
		events.append({"time": start, "kind": &"toe_off", "side": i})
		events.append({"time": end, "kind": &"plant", "side": i})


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


func sample(t: float) -> Dictionary:
	var clock_time := t
	t = phase_at(t)
	var j := clampi(times.bsearch(t) - 1, 0, times.size() - 2)
	var dt := times[j + 1] - times[j]
	var u := clampf((t - times[j]) / dt, 0., 1.)
	var blend := smoothstep(0., 1., u)
	var p := anchors[j].origin.lerp(anchors[j + 1].origin, blend)
	p += u * (1. - u) * dt * ((1. - u) * tangent(j) - u * tangent(j + 1))
	var heading := turn / (times.size() - 1)
	var v0 := 0. if j == 0 else 2. * dt / (times[j + 1] - times[j - 1])
	var v1 := 0. if j + 2 == times.size() else 2. * dt / (times[j+2] - times[j])
	var yaw := heading * (j + blend + u * (1. - u) * ((1. - u) * v0 - u * v1))
	var root := Transform3D(Basis(UP, yaw), p)
	var envelope := smoothstep(0., times[1], t) * smoothstep(duration - pause_length, times[-2], t)
	var phase := PI * (j + blend + u * (1. - u) * ((1. - u) * v0 - u * v1) + first)
	var run := lerpf(flights[j], flights[j + 1], blend)
	var lateral := cos(phase) * envelope
	var swing := sin(phase) * envelope
	var walk := lerpf(speeds[j], speeds[j+1], blend)
	var feet := [foot(0, t, root), foot(1, t, root)]
	if pause_length > 0. and clock_time > pause_at and clock_time < pause_at + pause_length:
		var settle := smoothstep(0., .16, minf(clock_time - pause_at, pause_at + pause_length - clock_time))
		for i in 2:
			var f: Dictionary = feet[i]
			feet[i] = sole(rig, f.print_origin, f.foot_yaw, f.pitch * (1. - settle), f.bend * (1. - settle), true)
	return {"root": root, "feet": feet, "swing": swing, "lateral": lateral, "run": run,
		"speed": walk, "weight": envelope, "bob": sin(phase) ** 2 * envelope}


func footprint(k: int, side: float) -> Transform3D:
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
