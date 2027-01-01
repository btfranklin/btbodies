extends RefCounted
## A finite plan. Times are seconds. Public targets and displacement are
## Godot transforms relative to the caller's starting frame.
const Supports := preload("supports.gd")
const Motion := preload("motion.gd")
const Steps := preload("steps.gd")
const Transition := preload("transition.gd")
const Solver := preload("action_pose.gd")
const FLIP := Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD)
const REST := Transform3D.IDENTITY
# Round the inclusive limits to the same precision as the route samples.
static var _speed_range := PackedFloat32Array([.1, 3.4])
var rig: Motion
var duration := 0.
var clips: Array[Dictionary] = []
var events: Array[Dictionary] = []
var end_frame := REST
var holding := false
var _solver: Solver
var supports: Supports
var last_error := ""


func _editable() -> bool:
	if supports:
		last_error = "Construct a new plan before changing a grounded route."
		return false
	return true


## Record a caller-owned world once, after constructing the route.
## A rejected fit leaves the original plan and its events untouched.
func ground(source: Callable) -> bool:
	if not _editable():
		return false
	var candidate := Supports.new()
	if not candidate.prepare(rig, clips, duration, source) or candidate.stops <= 0.:
		last_error = candidate.error if candidate.error else "Initial support lost."
		return false
	last_error = ""
	supports = candidate
	events.append_array(supports.events)
	events.sort_custom(func(a, b): return a.time < b.time)
	if supports.stops <= duration:
		duration = supports.stops
		var final := sample(duration)
		holding = final.held
		end_frame = final.displacement
		events = events.filter(func(e): return e.time <= duration)
		events.append({"time": duration, "kind": &"support_lost", "side": -1})
	return true


func _init(model: Motion):
	rig = model
	_solver = Solver.new(model)


static func convert_frame(target: Transform3D) -> Transform3D:
	return Transform3D(FLIP * target.basis * FLIP, FLIP * target.origin)


func _add(kind: StringName, seconds: float, data := {}, travel := REST):
	data.kind = kind
	data.start = duration
	data.seconds = seconds
	data.frame = convert_frame(end_frame)
	data.held = holding
	if not clips.is_empty():
		Transition.connect_clips(clips.back(), data, rig)
	clips.append(data)
	duration += seconds
	end_frame *= convert_frame(travel)


func _event(offset: float, kind: StringName, side := -1):
	events.append({"time": duration + offset, "kind": kind, "side": side})


func idle(seconds: float, look_at: Variant = null) -> bool:
	if not _editable():
		return false
	if not is_finite(seconds) or seconds <= 0.:
		return false
	# Brief pauses between tasks leave little time to settle onto one
	# leg. Keep this scale fixed when interrupting a longer idle.
	var data := {"settle": smoothstep(.65, 1.8, seconds)}
	if look_at != null:
		if not look_at is Vector3 or not look_at.is_finite():
			return false
		data.look = FLIP * (end_frame.inverse() * look_at)
	_add(&"idle", seconds, data)
	return true


func _steps(kind: StringName, path: Steps):
	for event in path.events:
		_event(event.time, event.kind, event.side)
	events.sort_custom(func(a, b): return a.time < b.time)
	_add(kind, path.duration, {"path": path}, path.anchors[-1])


## One target speed per intermediate foot plant. A preceding turn can
## supply the first step. The final stance is at rest.
func travel(speeds: PackedFloat32Array, radians := 0., pause_step := -1, hold := 0.) -> bool:
	if not _editable():
		return false
	if speeds.is_empty() or not is_finite(radians) or absf(radians) > .50 * (speeds.size() + 1):
		return false
	for speed in speeds:
		if not is_finite(speed) or speed < _speed_range[0] or speed > (1.5 if holding else _speed_range[1]):
			return false
	# Step out with the inside foot as the trailing foot takes the weight.
	var pivot := -1
	if not clips.is_empty() and clips.back().kind == &"turn" and not clips.back().has("cancel_exit"):
		pivot = clips.back().path.first
	var path := Steps.new(rig, speeds, radians, 0., 0., false, pivot)
	if not is_finite(hold) or hold < 0. or (hold > 0. and not path.pause_after(pause_step, hold)):
		return false
	if path.entering:
		clips.back().path.exit_walk = path
	_steps(&"carry" if holding else &"travel", path)
	return true


func turn(radians: float) -> bool:
	if not _editable():
		return false
	if not is_finite(radians) or absf(radians) > TAU or is_zero_approx(radians):
		return false
	_steps(&"turn", Steps.new(rig, [], radians, 0., 0., holding))
	return true


func stairs(count: int, rise: float, depth: float) -> bool:
	if not _editable():
		return false
	if not is_finite(rise) or not is_finite(depth) or count < 2 or count > 128:
		return false
	if absf(rise) < .04 or absf(rise) > .20 or depth < maxf(.25, rig.foot) or depth > .40:
		return false
	var values := PackedFloat32Array()
	values.resize(count - 1)
	_steps(&"stairs", Steps.new(rig, values, 0., rise, depth))
	return true


func _aligned(frame: Transform3D) -> bool:
	return frame.is_finite() and frame.basis.is_equal_approx(end_frame.basis)


## Supply the center of the case, with the local -Z axis forward.
func pick_up(target: Transform3D) -> bool:
	return _handle(target, false)


func place(target: Transform3D) -> bool:
	return _handle(target, true)


func _handle(target: Transform3D, placing: bool) -> bool:
	if not _editable():
		return false
	if holding != placing or not _aligned(target):
		return false
	var local := FLIP * (end_frame.inverse() * target.origin)
	var p := local * (1.74 / rig.height)
	if absf(p.x) > .012 or absf(p.y - .43) > .026 or absf(p.z - .445) > .031:
		return false
	var seconds := 2.4 * sqrt(rig.height / 1.74)
	_event(seconds * (.46 if placing else .54), &"release" if placing else &"grasp")
	_add(&"place" if placing else &"pick", seconds, {"target": local, "transfer": events.back().time})
	holding = not placing
	return true


## The seat frame marks the surface directly under the hips.
func sit(seat: Transform3D, hold := 1.4) -> bool:
	if not _editable():
		return false
	if holding or not _aligned(seat) or not is_finite(hold) or hold < 0.:
		return false
	var p := FLIP * (end_frame.inverse() * seat.origin)
	if absf(p.x) > .025 or p.y < .36 or p.y > .53 or -p.z < .32 * rig.legs or -p.z > .53 * rig.legs:
		return false
	var move := 1.38 * sqrt(rig.height / 1.74)
	_event(move, &"sit")
	_event(move + hold, &"stand")
	_add(&"seat", move * 2. + hold, {"target": p, "move": move})
	return true


## Rungs run along each frame's X axis. The ascent, pause and descent
## form one supported excursion. Include the higher rungs used by the hands.
func ladder(rungs: Array[Transform3D], count: int, hold := .65) -> bool:
	if not _editable():
		return false
	if holding or count < 2 or count >= rungs.size() or not is_finite(hold) or hold < 0.:
		return false
	var bars := PackedVector3Array()
	var previous := 0.
	for rung in rungs:
		if not _aligned(rung):
			return false
		var p := FLIP * (end_frame.inverse() * rung.origin)
		if absf(p.x) > .01 or absf(p.z / rig.height - .224) > .018:
			return false
		if p.y - previous < .214 or p.y - previous > .306:
			return false
		bars.append(p)
		previous = p.y
	var schedule := _solver.climb(bars, count)
	if schedule.is_empty():
		return false
	return _excursion(bars, schedule, hold)


func _excursion(bars: PackedVector3Array, schedule: Array[Dictionary], hold: float) -> bool:
	var top: float = schedule[-1].end
	var seconds := 2. * top + hold
	for s in schedule:
		var grip: bool = s.hand
		var take := &"grip" if grip else &"plant"
		var leave := &"ungrip" if grip else &"toe_off"
		if not grip or s.a >= 0:
			_event(s.start, leave, s.side)
			_event(seconds - s.start, take, s.side)
		_event(s.end, take, s.side)
		_event(seconds - s.end, leave, s.side)
	events.sort_custom(func(a, b): return a.time < b.time)
	_add(&"ladder", seconds, {"bars": bars, "schedule": schedule, "top": top})
	return true


func at(seconds: float) -> Dictionary:
	var time := clampf(seconds, 0., duration)
	for c in clips:
		if time < c.start + c.seconds:
			return c
	return clips.back() if not clips.is_empty() else {}


func sample(seconds: float, brace_legs := false, hands := 3) -> Dictionary:
	return _sample(seconds, brace_legs, hands, false)


## A history sample needs hips, knees and displacement. Keep support
## and load corrections but stop before solving the upper body.
func sample_legs(seconds: float) -> Dictionary:
	return _sample(seconds, false, 3, true)


func _sample(seconds: float, brace_legs: bool, hands: int, legs_only: bool) -> Dictionary:
	var c := at(seconds)
	if c.is_empty():
		return {}
	var t := clampf(minf(seconds, duration) - c.start, 0., c.seconds)
	var pose := _solver.solve(c, t, brace_legs, supports, clips.find(c) if supports else 0, hands, legs_only)
	pose.displacement = convert_frame(c.frame * pose.root)
	if legs_only:
		return pose
	# Compare in plan time. Subtraction can round the exact transfer
	# instant to the previous side of the boundary in a later clip.
	if c.has("transfer"):
		pose.held = not c.has("withdraw") and (minf(seconds, duration) >= c.transfer) != c.held
	pose.has_prop = pose.has("box") and not (c.get("removed", false) and seconds >= c.start + c.withdraw)
	if pose.has_prop:
		pose.prop_transform = pose.displacement * convert_frame(Transform3D(pose.get("box_basis", Basis.IDENTITY), pose.box))
	if supports and seconds >= supports.stops:
		pose.support_lost = true
	return pose


## Cancel pending tasks at a stable support. Withdrawing a pre-grasp
## target has its own return path and cannot create a pickup event.
func interrupt(seconds: float, removed := false) -> bool:
	if not _editable():
		return false
	if seconds < 0. or seconds >= duration or not is_finite(seconds):
		return false
	var c := at(seconds)
	var i := clips.find(c)
	var t: float = seconds - c.start
	var reaching: bool = c.kind == &"pick" and not c.has("withdraw") and seconds < c.transfer
	if removed and not reaching:
		return false
	if c.kind == &"turn" and c.path.exit_walk:
		# Once the foot is on its way to the forward mark, let the walk
		# take the settling step instead of pulling that foot backwards.
		var swing: Dictionary = c.path.swings[1 - c.path.first].back()
		if t >= minf(swing.start, c.seconds + c.path.exit_walk.times[0]):
			return interrupt(clips[i + 1].start)
		c.path.exit_walk = null
	if reaching:
		c.withdraw = t
		c.removed = removed
		c.original = c.seconds
		c.seconds = maxf(t * 2., .01)
		events = events.filter(func(e): return e.time <= seconds)
	elif c.kind == &"idle":
		# Preserve the current pose and leave room for the gaze, gesture
		# and weight shift to settle before the next action.
		c.seconds = minf(c.seconds, t + .72)
	elif c.kind == &"ladder" and t < c.top:
		# Finish the current transfer and descend on the same supports.
		var ascent: Array[Dictionary] = []
		for step in c.schedule:
			ascent.append(step)
			if step.end >= maxf(t, 1.6):
				break
		_trim(i, c)
		return _excursion(c.bars, ascent, .32)
	elif c.kind == &"travel" or c.kind == &"carry":
		# Preserve the current footprint and its neighbours. Plan the
		# stopping step only beyond the last committed swing.
		var path: Steps = c.path
		var stop := path.times.bsearch(path.phase_at(t)) + 2
		if stop < path.times.size() - 1:
			var speeds: PackedFloat32Array = path.speeds.slice(1, stop)
			_trim(i, c)
			var angle := path.turn * stop / (path.times.size() - 1)
			if t >= path.pause_at:
				return travel(speeds, angle, path.pause_step, path.pause_length)
			return travel(speeds, angle)
	elif c.kind == &"seat" and t < c.seconds - c.move:
		c.seconds = maxf(c.move, t) + .18 + c.move
		events = events.filter(func(e): return e.time <= c.start + c.move)
		events.append({"time": c.start + c.seconds - c.move, "kind": &"stand", "side": -1})
	# Keep already visible anticipation on the way to a cancelled task,
	# then ease back to a stable stop instead of snapping to attention.
	if c.has("departure") and not c.has("cancel_exit"):
		c.cancel_exit = t
	duration = c.start + c.seconds
	end_frame = convert_frame(c.frame * (c.path.anchors[-1] if c.has("path") else REST))
	holding = (c.held and c.kind != &"place") or (c.kind == &"pick" and not c.has("withdraw"))
	events = events.filter(func(e): return e.time <= duration)
	clips.resize(i + 1)
	return true


func _trim(i: int, c: Dictionary):
	duration = c.start
	end_frame = convert_frame(c.frame)
	holding = c.held
	events = events.filter(func(e): return e.time <= duration)
	clips.resize(i)
