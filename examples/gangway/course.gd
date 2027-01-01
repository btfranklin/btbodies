extends RefCounted
## The host owns geography, timing and the case after handoff.
const Y := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const HOLD := 1.25
const DECK := 4.
const GRADE := .035
const RAMP_WIDTH := 1.48
var plan: BTHumanoids.Activity
var marks := {}
enum Trial { CROSSING, YARD, DRILL, DISTANT_RAIL, LOST_DECK, NARROW, WIDE }
var blocked := ""
var trial: Trial
var moving: bool
var rail: bool
var loaded: bool
var seam_z: float
var _sand: float
var _length: float
var _rise: float
var _unit: float
var _station: float
var _stand: Transform3D
var _case: Transform3D


func _init(rig: BTHumanoids.Motion, motion := true, handrail := true, carry := true, exercise := Trial.CROSSING):
	trial = exercise
	moving = motion
	rail = handrail
	loaded = carry
	_unit = rig.height / 1.74
	plan = BTHumanoids.Activity.new(rig)
	var handle := Vector3(0., .43, -.445) * _unit
	if loaded:
		plan.pick_up(Transform3D(Basis.IDENTITY, handle))
	else:
		plan.idle(2.4 * sqrt(_unit))
	var speeds := PackedFloat32Array()
	speeds.resize(10)
	speeds.fill(clampf(.88 / rig.period, .6, 1.24))
	plan.travel(speeds, 0., 6, HOLD)
	var walk: Dictionary = plan.clips.back()
	var path: BTHumanoids.Activity.Steps = walk.path
	marks.seam = walk.start + path.pause_at + HOLD * .5
	# Split the seam between complete footprints, allowing for a longer toe.
	seam_z = -(path.anchors[6].origin.z + path.anchors[7].origin.z) * .5 - .065
	_sand = -(path.anchors[2].origin.z + path.anchors[3].origin.z) * .5 - .065
	_rise = .23
	_length = Vector2(_rise + GRADE * _sand, _sand - seam_z).length()
	_station = plan.end_frame.origin.z
	marks.brake = plan.duration + .75
	plan.idle(1.65)
	if trial in [Trial.NARROW, Trial.WIDE]:
		plan.turn(PI / 2.)
		plan.turn(-PI / 2.)
	if loaded:
		plan.place(plan.end_frame.translated_local(handle))
		marks.release = plan.events.back().time
	else:
		plan.idle(2.4 * sqrt(_unit))
	plan.turn(PI)
	marks.rail = plan.duration + .95
	plan.idle(10. if trial == Trial.DRILL else 2.)
	speeds.reverse()
	plan.travel(speeds)
	plan.idle(.55)
	_stand = _deck(0.).inverse() * Transform3D(Basis.IDENTITY, Vector3(0., _rise, _station - .445 * _unit))
	_case = _stand.translated_local(Y * .43 * _unit)
	if not plan.ground(surfaces):
		# The host can keep the safe prefix of a refused task. Finish the
		# loaded stop and leave the next destination to the dispatcher.
		if trial == Trial.NARROW and plan.last_error.begins_with("Load obstructed"):
			blocked = plan.last_error
			plan.interrupt(marks.brake)
			if plan.ground(surfaces):
				return
		push_error(plan.last_error)


func _pulse(t: float, center: float) -> float:
	return smoothstep(center - .5, center - .08, t) * smoothstep(center + .68, center + .18, t)


func _deck(t: float) -> Transform3D:
	var phase: float = TAU * (t - marks.seam) / 10.
	var amount := smoothstep(0., 2., t) if moving else 0.
	var roll := deg_to_rad(6.) * cos(phase * 2.) * amount
	var pitch := deg_to_rad(3.) * sin(phase) * amount
	var heave := .12 * sin(phase + .48) * amount
	var slide := 0.
	if moving:
		for stop: float in [marks.brake, marks.rail]:
			var u := clampf((t - stop + .58) / .66, 0., 1.)
			slide += .16 * smoothstep(0., 1., u) * smoothstep(stop + 2., stop + .18, t)
	if trial == Trial.DRILL and moving and t > marks.rail - .8:
		var elapsed: float = t - marks.rail
		var weight := smoothstep(-.8, -.35, elapsed) * smoothstep(8.8, 8.2, elapsed)
		roll = lerpf(roll, deg_to_rad(drill_tilt(elapsed)), weight)
		pitch *= 1. - weight
		heave *= 1. - weight
	var hinge := Vector3(slide, _rise + heave, seam_z)
	return Transform3D(Basis(Z, roll) * Basis(X, pitch), hinge).translated_local(-Z * DECK * .5)


## A first leveling interval of 2.99 seconds is deliberately too short.
## The host keeps the route parked until the next full three seconds.
static func drill_tilt(elapsed: float) -> float:
	var first := smoothstep(-.6, 0., elapsed) * smoothstep(1.5, .9, elapsed)
	var second := smoothstep(4.08, 4.30, elapsed) * smoothstep(4.8, 4.4, elapsed)
	return 18. * first - 18. * second


static func drill_state(elapsed: float) -> String:
	var angle := absf(drill_tilt(elapsed))
	if angle >= 16. or (angle >= 14. and ((elapsed >= 0. and elapsed <= 1.5) or elapsed >= 4.3)):
		return "Braced"
	if angle >= 12. or (elapsed >= 0. and elapsed < 7.6):
		return "Sheltering"
	return "Slow" if angle >= 8. else "Clear"


func _ramp(deck: Transform3D, t: float) -> Transform3D:
	var top := deck * (Z * DECK * .5)
	var x := deck.basis.x
	# Seat the lower of the two outside corners on y = -GRADE * z.
	# The foot slides along the incline while the hinge rolls with the deck.
	# Round the change of bearing corner through level so its velocity
	# stays continuous. The lip clears the sand by at most 4.5 mm.
	var slope := absf(x.y)
	if slope < .012 and moving:
		slope = lerpf(slope, .006 + slope * slope / .024, smoothstep(0., 2., t))
	var drop := top.y + GRADE * top.z - slope * RAMP_WIDTH * .5
	var angle := atan2(GRADE, x.x) + asin(drop / (_length * Vector2(x.x, GRADE).length()))
	var z := Z.rotated(x, angle)
	return Transform3D(Basis(x, z.cross(x), z), top + z * _length * .5)


func _ground() -> Transform3D:
	return Transform3D(Basis(X, atan(GRADE)), Vector3.ZERO)


func surfaces(t: float) -> Array:
	var deck := _deck(t)
	var brace := maxf(_pulse(t, marks.brake), _pulse(t, marks.rail)) if moving else 0.
	if trial == Trial.DRILL and moving:
		brace = maxf(brace, smoothstep(8., 16., absf(drill_tilt(t - marks.rail))))
	var landing := {"id": "deck", "frame": deck, "size": Vector2(2.6, DECK), "brace": brace}
	if trial in [Trial.NARROW, Trial.WIDE]:
		var gap := .40 if trial == Trial.NARROW else .76
		var corner := Vector3(-(gap + .10) * _unit, 0., DECK * .5 + _station - seam_z - .48)
		landing.obstacles = [AABB(corner, Vector3(.10 * _unit, 1.25, .96))]
	if rail:
		var p := Vector3(1.15 if trial == Trial.DISTANT_RAIL else .408 * _unit, 1.08 * _unit, DECK * .5 + _station - seam_z)
		landing.rail = PackedVector3Array([p - Z * .5, p + Z * .55])
	if trial == Trial.YARD:
		return _yard(landing)
	var rows := [
		{"id": "sand", "frame": _ground().translated_local(Z * (_sand + 1.52)), "size": Vector2(4., 3.2)},
		{"id": "ramp", "frame": _ramp(deck, t), "size": Vector2(RAMP_WIDTH, _length)},
		landing
	]
	if trial == Trial.LOST_DECK and t >= marks.brake:
		rows.pop_back()
	return rows


## Split the approach into a cross slope, irregular treads and a
## narrow crossing. The first low beam is stepped over in either direction.
func _yard(landing: Dictionary) -> Array:
	var road := {"id": "sand", "frame": _ground().translated_local(Z * .49), "size": Vector2(2., 2.),
		"obstacles": [AABB(Vector3(-.44, 0., -.99), Vector3(.88, .062, .04))]}
	var tiles := [road]
	for j in 5:
		var z := -.72 - j * .44
		var h: float = [.07, .155, .24, .24, .24][j]
		var axis := Basis(Z, .085 if j == 0 else 0.)
		var width := 1.32 if j < 3 else .64
		var depth := .40 if j < 3 else .38
		tiles.append({"id": "step_%d" % (j + 1), "frame": Transform3D(axis, Vector3(0., h, z)),
			"size": Vector2(width, depth)})
	tiles.append(landing)
	return tiles


func case_at(t: float, pose: Dictionary) -> Transform3D:
	if pose.held:
		return pose.prop_transform
	if t >= marks.release:
		return _deck(t) * _case
	return _ground().translated_local(Vector3(0., .43, -.445) * _unit)


func geometry(t: float) -> Array:
	var tiles := surfaces(t)
	var pieces := []
	var colors := [Color("c59661"), Color("566a74"), Color("304655")]
	for i in tiles.size():
		var tile: Dictionary = tiles[i]
		var thickness := .36 if tile.id == "deck" else .22 if tile.id == "sand" else .08
		var color: Color = colors[2] if tile.id == "deck" else colors[0] if tile.id == "sand" else colors[1]
		for box: AABB in tile.get("obstacles", []):
			pieces.append({"id": "beam", "frame": tile.frame.translated_local(box.get_center()),
				"size": box.size, "color": Color("dc9950")})
		pieces.append({"id": tile.id, "frame": tile.frame.translated_local(-Y * thickness * .5),
			"size": Vector3(tile.size.x, thickness, tile.size.y), "color": color})
	if tiles.back().id != "deck":
		return pieces
	var deck: Transform3D = tiles.back().frame
	if loaded:
		var lift := 1. - smoothstep(1.9, 2.35, t / sqrt(_unit))
		var source := _ground().translated_local((-Z * .445 - Y * .28 * (1. - lift)) * _unit)
		for j in 2:
			var pad := source if j == 0 else deck * _stand
			pieces.append({"id": "pedestal%d" % j, "frame": pad.translated_local(Y * .135 * _unit),
				"size": Vector3(.40, .27, .26) * _unit, "color": Color("73503a")})
	if rail:
		var ends: PackedVector3Array = tiles.back().rail
		for j in 2:
			var post := ends[j]
			post.y *= .5
			pieces.append({"id": "post%d" % j, "frame": deck.translated_local(post),
				"size": Vector3(.031, post.y * 2., .031), "color": Color("9d7145")})
		pieces.append({"id": "rail", "frame": deck.translated_local(ends[0].lerp(ends[1], .5)),
			"size": Vector3(.025, .025, 1.05), "color": Color("f3ae5c")})
	return pieces
