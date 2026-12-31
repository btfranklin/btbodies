extends RefCounted
## A sampled moving world in public start coordinates. Footprints are laid
## out on the first sample and travel in the local frame of each patch.
const Motion := preload("motion.gd")
const Steps := preload("steps.gd")
const BalanceSteps := preload("balance_steps.gd")
const FLIP := Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD)
const UP := Vector3.UP
const RATE := 30.
const LIMIT := .00001

var error := ""
var rig: Motion
var patches := {}
var stops := INF
var duration := 0.
var _last := 0
var _tracks := []
var _stances: Array[BalanceSteps] = []
var events: Array[Dictionary] = []


func _fail(reason: String) -> bool:
	error = reason
	return false


func _record(rows: Variant, tick: int) -> bool:
	if not rows is Array:
		return _fail("Missing support sample at tick %d." % tick)
	var seen := {}
	for row in rows:
		if not row is Dictionary or not row.get("id") is String or row.id.is_empty() or seen.has(row.id):
			return _fail("Expected distinct named supports.")
		seen[row.id] = true
		var f: Variant = row.get("frame")
		if not f is Transform3D or not f.is_finite() or not f.basis.is_equal_approx(f.basis.orthonormalized()) \
				or not is_equal_approx(f.basis.determinant(), 1.) or f.basis.y.y < .70:
			return _fail("Invalid or too steep support frame on " + row.id)
		var brace: Variant = row.get("brace", 0.)
		if not (brace is float or brace is int) or not is_finite(brace) or brace < 0. or brace > 1.:
			return _fail("Brace demand must be between zero and one.")
		if tick == 0:
			var size: Variant = row.get("size")
			if not size is Vector2 or not size.is_finite() or size.x <= 0. or size.y <= 0.:
				return _fail("Expected positive support width and depth.")
			var rail: Variant = row.get("rail", PackedVector3Array())
			if not rail is PackedVector3Array or (not rail.is_empty() and (rail.size() != 2 \
					or not rail[0].is_finite() or not rail[1].is_finite() or rail[0].is_equal_approx(rail[1]))):
				return _fail("Expected two different rail endpoints.")
			var solids: Variant = row.get("obstacles", [])
			if not solids is Array:
				return _fail("Expected local obstacle bounds.")
			for solid in solids:
				if not solid is AABB or not solid.is_finite() or not solid.has_volume():
					return _fail("Invalid obstacle bounds.")
			patches[row.id] = {"id": row.id, "half": size * .5, "rail": rail.duplicate(),
				"solids": solids.duplicate(), "frames": [], "demand": PackedFloat32Array()}
		if not patches.has(row.id) or patches[row.id].frames.size() != tick:
			return _fail("Discontinuous samples for " + row.id)
		patches[row.id].frames.append(f)
		patches[row.id].demand.append(brace)
	return true


func prepare(model: Motion, clips: Array[Dictionary], seconds: float, source: Callable) -> bool:
	rig = model
	duration = seconds
	if not source.is_valid() or seconds <= 0. or not is_finite(seconds):
		return _fail("Supply a finite activity and a support sampler.")
	_last = ceili(seconds * RATE)
	for tick in _last + 1:
		if not _record(source.call(seconds * tick / _last), tick):
			return false
	if patches.is_empty():
		return _fail("No supports at route start.")
	for c in clips:
		if c.kind in [&"seat", &"ladder"]:
			return _fail("Seat and ladder contacts require their own fixed fixtures.")
		var track := [[], []]
		_tracks.append(track)
		var basis: Transform3D = c.frame
		for side in 2:
			var foot := basis.translated_local(Vector3.RIGHT * (side - .5) * rig.track)
			if c.has("path") and c.path.entering:
				foot = basis * c.path.footprint(0, side * 2. - 1.)
			var mark := _plant(foot)
			if mark.is_empty():
				return false
			mark.start = c.start
			track[side].append(mark)
			if not c.has("path"):
				_watch(mark, c.start + c.seconds)
				continue
			var path: Steps = c.path
			for swing in path.swings[side]:
				_watch(mark, c.start + path.clock(swing.start))
				var target := basis * path.footprint(swing.b, side * 2. - 1.)
				var next := _plant(target)
				if next.is_empty() or not _span(mark, next):
					return false
				next.start = c.start + path.clock(swing.end)
				track[side].append(next)
				mark = next
			_watch(mark, c.start + c.seconds)
		if not _stance(track) or not _clearance(c):
			return false
		var stance := BalanceSteps.new()
		_stances.append(stance)
		if c.kind == &"idle":
			stance.plan(rig, [track[0][0], track[1][0]], c.held, c.start,
				minf(c.start + c.seconds, stops), duration / _last, _acceleration, events)
		elif c.has("path") and c.path.pause_length > 0.:
			var start: float = c.start + c.path.pause_at
			var feet := []
			for marks in track:
				for mark in marks:
					if mark.start <= start and start < mark.end:
						feet.append(mark)
			if feet.size() == 2:
				stance.plan(rig, feet, c.held, start + .16, minf(start + c.path.pause_length - .16, stops),
					duration / _last, _acceleration, events)
	return true


func _watch(mark: Dictionary, end: float):
	mark.end = end
	var count: int = mark.patch.frames.size()
	if count <= _last and end >= duration * count / _last:
		stops = minf(stops, duration * (count - 1) / _last)


## Surfaces can separate during a committed transfer or a long hold.
## Walk the two ordered stance lists once. Only split stances need
## rechecking at each support sample.
func _stance(track: Array) -> bool:
	var j := 0
	for a in track[0]:
		while j < track[1].size() and track[1][j].end < a.start:
			j += 1
		for k in range(j, track[1].size()):
			var b: Dictionary = track[1][k]
			if b.start > a.end:
				break
			if a.patch.id == b.patch.id:
				continue
			var first := floori(maxf(a.start, b.start) * _last / duration)
			var last := ceili(minf(a.end, b.end) * _last / duration)
			last = mini(last, mini(a.patch.frames.size(), b.patch.frames.size()) - 1)
			for i in range(first, last + 1):
				var p: Vector3 = a.patch.frames[i] * a.local.origin
				var q: Vector3 = b.patch.frames[i] * b.local.origin
				if absf(p.y - q.y) > rig.legs * .45 or p.distance_to(q) > rig.legs * 1.2:
					return _fail("Supports separate beyond leg reach.")
	return true


## Search short fore/aft and lateral corrections before refusing a step.
func _plant(foot: Transform3D) -> Dictionary:
	var wanted := FLIP * foot.origin
	var forward := FLIP * foot.basis.z
	var side := FLIP * foot.basis.x
	var best := {}
	var score := INF
	for move in [Vector2.ZERO, Vector2(0,.04), Vector2(0,-.04), Vector2(.045,0),
			Vector2(-.045,0), Vector2(0,.08), Vector2(0,-.08), Vector2(0,.125), Vector2(0,-.125)]:
		var p: Vector3 = wanted + forward * move.y + side * move.x
		for patch in patches.values():
			var frame: Transform3D = patch.frames[0]
			var n := frame.basis.y
			var lift := n.dot(frame.origin - p) / n.y
			var rank: float = move.length() + absf(lift) * .12
			if rank >= score:
				continue
			var point := frame.inverse() * (p + UP * lift)
			var z := frame.basis.transposed() * forward.slide(n).normalized()
			var x := UP.cross(z)
			var heel := point - z * rig.foot * Motion.ANKLE_OFFSET
			var toe := heel + z * rig.foot
			var fits := true
			for probe: Vector3 in [heel, point, heel.lerp(toe, Motion.BALL_OFFSET), toe]:
				if absf(probe.x) + .045 * absf(x.x) > patch.half.x + LIMIT \
						or absf(probe.z) + .045 * absf(x.z) > patch.half.y + LIMIT:
					fits = false
					break
				for box: AABB in patch.solids:
					if box.grow(.045).has_point(probe):
						fits = false
			if fits:
				best = {"patch": patch, "local": Transform3D(Basis(x, UP, z), point), "lift": 0.}
				score = rank
		if score < .04:
			break
	if best.is_empty():
		_fail("No usable footprint near " + str(wanted))
	return best


func _span(a: Dictionary, b: Dictionary) -> bool:
	var start: Vector3 = a.patch.frames[0] * a.local.origin
	var end: Vector3 = b.patch.frames[0] * b.local.origin
	if absf(end.y - start.y) > .45 * rig.legs or start.distance_to(end) > rig.legs * 1.96:
		return _fail("Step exceeds leg reach.")
	var high := 0.
	for patch in patches.values():
		var inv: Transform3D = patch.frames[0].inverse()
		for box: AABB in patch.solids:
			var area := box.grow(.055)
			area.position.y = -1.
			area.end = Vector3(box.end.x + .055, 2., box.end.z + .055)
			if area.intersects_segment(inv * start, inv * end) != null:
				high = maxf(high, box.end.y + .04)
	if high > .32 * rig.legs:
		return _fail("Obstacle exceeds swing clearance.")
	b.lift = high
	return true


func _clearance(c: Dictionary) -> bool:
	# Sweep the torso and the two side handles through the arc of each turn.
	var intervals := 1
	if c.has("path"):
		intervals = (c.path.times.size() - 1) * 16
	for patch in patches.values():
		if patch.solids.is_empty():
			continue
		var inv: Transform3D = patch.frames[0].inverse()
		for i in intervals + 1:
			var root: Transform3D = c.frame
			if c.has("path"):
				root *= c.path.sample(c.path.duration * i / intervals).root
			var point := inv * (FLIP * root.origin)
			point.y = 0.
			var forward := inv.basis * (FLIP * root.basis.z)
			var across := inv.basis * (FLIP * root.basis.x)
			for box: AABB in patch.solids:
				if box.end.y <= .32 * rig.legs:
					continue
				var radius := rig.span * .56
				if box.grow(radius).intersects_segment(point + UP * radius, point + UP * (rig.height - radius)) != null:
					return _fail("Body obstructed by " + patch.id)
				if c.held:
					var unit := rig.height / 1.74
					var center := point + (forward * .321 + UP * .985) * unit
					var extent := (.26 * across.abs() + .16 * forward.abs() + .23 * UP) * unit
					if box.intersects(AABB(center - extent, 2. * extent)):
						return _fail("Load obstructed by " + patch.id)
	return true


func _sample(mark: Dictionary, tick: float) -> Dictionary:
	var patch: Dictionary = mark.patch
	var frames: Array = patch.frames
	var i := mini(floori(tick), frames.size() - 1)
	var j := mini(i + 1, frames.size() - 1)
	var u := tick - i
	var f: Transform3D = frames[i].interpolate_with(frames[j], u)
	var demand := lerpf(patch.demand[i], patch.demand[j], u)
	# Measure the same point on the deck through translation and rotation.
	# Interpolate adjacent estimates so a weight shift stays smooth between
	# recording ticks, even when seeking directly into a stop.
	var acceleration := Vector3.ZERO
	if frames.size() >= 7:
		var local: Vector3 = mark.local.origin
		var a := _acceleration(frames, local, i)
		var b := _acceleration(frames, local, j)
		acceleration = a.lerp(b, u)
	return {"foot": f * mark.local, "frame": f, "patch": patch, "local": mark.local,
		"demand": demand, "accel": acceleration}


func _acceleration(frames: Array, point: Vector3, index: int) -> Vector3:
	var span := mini(6, floori((frames.size() - 1) * .5))
	var k := clampi(index, span, frames.size() - span - 1)
	var center: Vector3 = frames[k] * point
	return ((frames[k + span] * point - center) - (center - frames[k - span] * point)) \
		* (_last / (span * duration)) ** 2


## Express the planned swivel relative to the planted footprint. During
## transfer, map the same arc through both moving frames and blend them.
func _turn_contact(path: Steps, side: int, time: float, tick: float, marks: Array, state: Dictionary) -> Dictionary:
	var foot: Dictionary = state.feet[side]
	var planned: Transform3D = state.root * Transform3D(Basis(UP, foot.foot_yaw), foot.print_origin)
	var k := clampi(path.times.bsearch(time) - 1, 0, marks.size() - 2)
	var swing: Dictionary = path.swings[side][k]
	var u := smoothstep(swing.start, swing.end, time)
	var i := k + int(time >= swing.end)
	var result := _sample(marks[i], tick)
	result.foot *= path.footprint(i, side * 2. - 1.).inverse() * planned
	result.air = planned.origin.y
	if time > swing.start and time < swing.end:
		var next := _sample(marks[k + 1], tick)
		next.foot *= path.footprint(k + 1, side * 2. - 1.).inverse() * planned
		result.foot = result.foot.interpolate_with(next.foot, u)
		result.accel = result.accel.lerp(next.accel, u)
		result.demand = lerpf(result.demand, next.demand, u)
		var extra: float = marks[k + 1].lift * 4. * u * (1. - u)
		result.foot.origin.y += extra
		result.air += extra
	return result


func _swing(c: Dictionary, side: int, time: float, tick: float, marks: Array, state: Dictionary) -> Dictionary:
	if c.kind == &"turn":
		return _turn_contact(c.path, side, time, tick, marks, state)
	var index := 0
	if c.has("path"):
		for s in c.path.swings[side]:
			if time < s.start:
				break
			if time < s.end:
				var u: float = (time - s.start) / (s.end - s.start)
				var a := _sample(marks[index], tick)
				var b := _sample(marks[index + 1], tick)
				var first: Transform3D = a.foot
				var last: Transform3D = b.foot
				var dy := last.origin.y - first.origin.y
				var rise := smoothstep(.025, .12, dy)
				var fall := smoothstep(.025, .12, -dy)
				# Clear the obstacle with the whole sole before advancing the toe
				# or lowering the heel. Faster strides can land near either edge.
				var lift: float = marks[index + 1].lift
				var margin := .19 if lift > 0. else 0.
				var w := smoothstep(maxf(margin, .22 * rise), 1. - maxf(margin, .22 * fall), u)
				var foot := first.interpolate_with(last, w)
				foot.origin.y = lerpf(first.origin.y, last.origin.y,
					smoothstep(.55 * fall, 1. - .55 * rise, u))
				var arc := sin(PI * u) ** 2
				var height: float = rig.height * (.042 + .048 * s.run) * arc
				height += lift * smoothstep(0., .24, u) * smoothstep(1., .76, u)
				foot.origin += UP * height + foot.basis.x * (side * 2. - 1.) * .018 * arc
				var result := a if u < .5 else b
				result.foot = foot
				result.demand = lerpf(a.demand, b.demand, w)
				result.accel = a.accel.lerp(b.accel, w)
				result.air = height
				return result
			index += 1
	return _sample(marks[index], tick)


func _rail(s: Dictionary, root: Transform3D, side: int, strength: float) -> Dictionary:
	var rail: PackedVector3Array = s.patch.rail
	if rail.is_empty():
		return {}
	var sign_x := side * 2. - 1.
	# Choose a material point once in stance coordinates. Reprojecting
	# the palm each frame would slide the grip as the deck rolls.
	var reach := Vector3(sign_x * .28, 1.07, .15) * (rig.height / 1.74)
	var target: Vector3 = s.local * (reach - Vector3.RIGHT * sign_x * rig.track * .5)
	var anchor := Geometry3D.get_closest_point_to_segment(target, rail[0], rail[1])
	var start: Vector3 = root.inverse() * (FLIP * (s.frame * rail[0]))
	var end: Vector3 = root.inverse() * (FLIP * (s.frame * rail[1]))
	var point: Vector3 = root.inverse() * (FLIP * (s.frame * anchor))
	var amount := strength * smoothstep(.32, .20, anchor.distance_to(target))
	if amount <= .001 or point.x * sign_x < .10:
		return {}
	var z := (end - start).normalized()
	if z.z < 0.:
		z = -z
	var x := UP.cross(z).normalized()
	if x.length_squared() < .9:
		return {}
	return {"point": point, "basis": Basis(x, z.cross(x), z), "amount": amount, "curl": amount}


func ground(c: Dictionary, index: int, t: float, state: Dictionary, hands: int):
	var tick := clampf((c.start + t) * _last / duration, 0., _last)
	var time: float = c.path.phase_at(t) if c.has("path") else t
	var tracks: Array = _tracks[index]
	var world: Transform3D = c.frame * state.root
	var origin := world.origin
	var delta := Vector3.ZERO
	var up := Vector3.ZERO
	var acceleration := Vector3.ZERO
	var strength := 0.
	var contacts := []
	var front := Vector3.ZERO
	for i in 2:
		var s := _swing(c, i, time, tick, tracks[i], state)
		contacts.append(s)
		var foot: Transform3D = s.foot
		var limb: Dictionary = state.feet[i]
		var wanted: Vector3 = world * limb.print_origin
		var travel := FLIP * foot.origin - wanted
		travel.y = foot.origin.y - s.get("air", 0.) - origin.y
		delta += travel * .5
		up += FLIP * foot.basis.y * .5
		acceleration += FLIP * s.accel * .5
		strength += s.demand * .5
		var rotation: Basis = s.frame.basis * s.patch.frames[0].basis.transposed()
		front += FLIP * (rotation * (FLIP * world.basis.z))
	world.origin += delta
	world.basis = Basis(UP, atan2(front.x, front.z))
	var local := world.inverse()
	state.root = c.frame.inverse() * world
	var force := local.basis * acceleration
	var normal := local.basis * up.normalized()
	var balance := maxf(strength, smoothstep(.8, 4., force.length()))
	balance = maxf(balance, smoothstep(.09, .36, normal.angle_to(UP)) * .68)
	state.balance = balance
	# Lean into horizontal acceleration and uphill. A brace cue can
	# strengthen the response without inventing a direction on level ground.
	var reaction := (force / 9.81 - normal * .45).slide(UP)
	state.lean = (reaction * lerpf(.50, 1.15, balance)).limit_length(.18)
	_stances[index].apply(c.start + t, contacts, state, local.basis * FLIP, rig.track)
	state.grips = [{}, {}]
	for i in 2:
		var s: Dictionary = contacts[i]
		var f: Transform3D = s.foot
		var basis := local.basis * FLIP * f.basis
		var point := local * (FLIP * f.origin)
		var raw: Dictionary = state.feet[i]
		var leg := Steps.sole(rig, Vector3.ZERO, 0., raw.pitch, raw.bend, raw.planted)
		for key in ["ankle", "heel", "toe", "ball"]:
			leg[key] = point + basis * leg[key]
		leg.foot_yaw = atan2(basis.z.x, basis.z.z)
		leg.foot_across = basis.x
		leg.support_normal = basis.y
		leg.support = s.patch.id if raw.planted else ""
		leg.pivot = leg.toe if raw.pitch < 0. else leg.heel
		leg.support_y = leg.pivot.y if raw.planted else -3.
		leg.rail = false
		var rail: PackedVector3Array = s.patch.rail
		if not rail.is_empty():
			leg.rail_segment = local * Transform3D(FLIP, Vector3.ZERO) * s.frame * rail
		leg.grip_error = 0.
		state.feet[i] = leg
		if not c.held and c.kind == &"idle" and (hands & (1 << i)):
			var envelope := smoothstep(0., .38, t) * smoothstep(c.seconds, c.seconds - .38, t)
			state.grips[i] = _rail(s, world, i, envelope * balance)
	if c.kind in [&"place", &"pick"]:
		# The resting case follows the same rigid support as the stance.
		var s: Dictionary = contacts[0]
		var frame: Transform3D = s.frame
		var rest: Transform3D = s.patch.frames[0]
		var p: Vector3 = FLIP * c.frame.origin
		p.y += rest.basis.y.dot(rest.origin - p) / rest.basis.y.y
		var z: Vector3 = (FLIP * c.frame.basis.z).slide(rest.basis.y).normalized()
		var target := Transform3D(Basis(rest.basis.y.cross(z), rest.basis.y, z), p)
		var mapped: Transform3D = frame * rest.inverse() * target
		state.case_frame = local * Transform3D(FLIP * mapped.basis, FLIP * mapped.origin)
