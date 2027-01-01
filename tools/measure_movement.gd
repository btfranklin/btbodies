extends SceneTree
## Sample the movement film's route independently of its rendering cadence.
## Pass -- OUTPUT.json to write the measurements.
const Route := preload("res://tools/movement_route.gd")
const Activity := BTHumanoids.Activity
const Motion := BTHumanoids.Motion
const Movement := BTHumanoids.Movement
const Grip := Motion.Grip
const WORLD := 2857927792
const HZ := 120.
const PHASE_SAMPLES := 64
const FEET := [&"heel", &"ball", &"toe"]
const POSE_POINTS := [&"shoulder", &"elbow", &"wrist", &"knee", &"heel", &"toe"]
const METRICS := ["idle_shift_interval_s", "mean_plant_interval_s", "start_toe_off_s",
	"left_right_plant_delta_s", "turn_gaze_peak_s", "idle_pelvis_excursion_mm", "wrist_excursion_mm",
	"trunk_turn_excursion_deg", "turn_gaze_peak_deg", "wrist_peak_phase_delta", "opposed_limb_peak_phase"]

var people := Seedpath.create(WORLD).child("person")
var generator := BTHumanoids.new()
var report := {"world": WORLD, "sample_hz": HZ,
	"fixed_body": "port/11 / Balanced / generated pelvis", "contacts": {},
	"fixed": [], "generated": [], "directed": {}, "closest_pairs": []}
var label: String
var group: String


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("Pass -- OUTPUT.json")
		quit(1)
		return
	var fixed := people.child("port/11")
	var signatures := []
	for i in 25:
		label = "port/%02d" % i
		var source := people.child(label)
		group = "fixed"
		var rig := Motion.new(fixed, BTHumanoids.Build.BALANCED, BTHumanoids.Pelvis.GENERATED, {}, Movement.new(source).values)
		signatures.append(collect(rig, report.fixed))
		group = "generated"
		var body := generator.generate_body(source, BTHumanoids.Form.GUIDES)
		collect(body.rig, report.generated)
		body.free()
	report.closest_pairs = closest(signatures)
	group = "directed"
	for name in Movement.PRESETS:
		label = name
		var rig := Motion.new(fixed, BTHumanoids.Build.BALANCED, BTHumanoids.Pelvis.GENERATED, {}, Movement.PRESETS[name])
		var entries := []
		collect(rig, entries)
		report.directed[name] = entries[0]
	report.directed_deltas = contrast(report.directed)
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	if output == null:
		printerr("Cannot write ", args[0])
		quit(1)
		return
	output.store_string(JSON.stringify(report, "  "))
	output.close()
	print("Movement measurements saved to ", args[0])
	print("Maxima ", JSON.stringify(report.contacts))
	quit()


func collect(rig: Motion, entries: Array) -> PackedFloat64Array:
	var route := Route.build(rig)
	var review := {"person": label, "resolved_profile": rig.movement.values, "preferred_hand": rig.movement.preferred_hand(),
		"height_m": rig.height, "base_cycle_s": 120. / rig.profile.measurements.cadence,
		"effective_cycle_s": rig.period, "planned_idle_shift_s": rig.movement.idle_interval}
	var points := PackedFloat64Array()
	var pose: Dictionary
	var wrists: Array[PackedFloat64Array] = [PackedFloat64Array(), PackedFloat64Array()]
	var trunk := PackedFloat64Array()
	var right_foot := PackedFloat64Array()
	for i in PHASE_SAMPLES:
		pose = rig.walk(float(i) / PHASE_SAMPLES)
		for side in 2:
			wrists[side].append((pose.sides[side].wrist - pose.sides[side].shoulder).z)
		right_foot.append((pose.sides[0].ankle - pose.pelvis).z)
		var forward: Vector3 = pose.chest.z
		trunk.append(rad_to_deg(atan2(forward.x, forward.z)))
	review.wrist_excursion_mm = 500. * (excursion(wrists[0]) + excursion(wrists[1]))
	review.trunk_turn_excursion_deg = excursion(trunk)
	var peaks := absf(peak_phase(wrists[0]) - peak_phase(wrists[1]))
	review.wrist_peak_phase_delta = minf(peaks, 1. - peaks)
	review.opposed_limb_peak_phase = fposmod(peak_phase(wrists[1]) - peak_phase(right_foot) + .5, 1.) - .5
	var walk: Dictionary = route.clips[1]
	review.merge(plant_timing(walk.path))
	var idle := PackedFloat64Array()
	var turn: Dictionary = route.clips[2]
	var gaze := PackedFloat64Array()
	for i in ceili(turn.seconds * HZ):
		pose = route.sample(turn.start + i / HZ)
		var forward: Vector3 = pose.get("look", Basis.IDENTITY).z
		gaze.append(absf(rad_to_deg(atan2(forward.x, forward.z))))
	var peak := peak_phase(gaze)
	review.turn_gaze_peak_s = peak * gaze.size() / HZ
	review.turn_gaze_peak_deg = gaze[roundi(peak * gaze.size())]
	var idle_seconds: float = route.clips[0].seconds
	for i in int(idle_seconds * HZ):
		pose = route.sample(i / HZ)
		idle.append(pose.pelvis.x)
	review.idle_pelvis_excursion_mm = 1000. * excursion(idle)
	var shifts := PackedFloat64Array()
	for i in range(ceili(.65 * HZ), idle.size() - ceili(.65 * HZ)):
		if (idle[i] - idle[i - 1]) * (idle[i + 1] - idle[i]) < 0.:
			shifts.append(i / HZ)
	review.idle_shift_times_s = shifts
	review.idle_shift_interval_s = interval_mean(shifts)
	for clip in route.clips:
		for i in PHASE_SAMPLES:
			pose = route.sample(clip.start + clip.seconds * (i + .5) / PHASE_SAMPLES)
			for side in 2:
				for joint in POSE_POINTS:
					var p: Vector3 = pose.sides[side][joint] - pose.pelvis
					points.append_array([p.x, p.y, p.z])
	review.contacts = measure_contacts(route)
	entries.append(review)
	return points


func plant_timing(path: Activity.Steps) -> Dictionary:
	var times := PackedFloat64Array()
	var phases: Array[PackedFloat64Array] = [PackedFloat64Array(), PackedFloat64Array()]
	var previous: Dictionary = {}
	var plants := path.events.filter(func(event): return event.kind == &"plant")
	plants.sort_custom(func(a, b): return a.time < b.time)
	for event in plants:
		times.append(event.time)
		if not previous.is_empty() and previous.side != event.side:
			phases[previous.side].append(event.time - previous.time)
		previous = event
	return {"mean_plant_interval_s": interval_mean(times), "start_toe_off_s": path.events.front().time,
		"left_right_plant_delta_s": mean(phases[0]) - mean(phases[1]), "plant_times_s": times}


func measure_contacts(route: Activity) -> Dictionary:
	var maxima := {}
	var marks: Array[float] = [route.duration]
	for clip in route.clips:
		marks.append(clip.start)
		if clip.has("path"):
			for time in clip.path.times:
				marks.append(clip.start + time)
	for event in route.events:
		marks.append(event.time)
	for i in ceili(route.duration * HZ):
		marks.append(i / HZ)
	marks.sort()
	var planted := [{}, {}]
	var rig := route.rig
	for time in marks:
		var pose := route.sample(time)
		assert(pose.displacement.is_finite())
		var frame: Transform3D = pose.displacement * Transform3D(Activity.FLIP, Vector3.ZERO)
		for side in 2:
			var limb: Dictionary = pose.sides[side]
			var where := {"time_s": time, "side": side, "action": pose.action, "frame": "route"}
			var active := {}
			for key in FEET:
				var point: Vector3 = frame * limb[key]
				where.site = key
				record(maxima, "sole_marker_penetration_mm", maxf(0., -point.y * 1000.), where)
				if limb.planted and absf(limb[key].y - limb.support_y) < .000001:
					active[key] = planted[side].get(key, point)
					record(maxima, "plant_drift_mm", 1000. * point.distance_to(active[key]), where)
			assert(not limb.planted or not active.is_empty())
			planted[side] = active
			for span in [["hip", "knee", rig.thigh], ["knee", "ankle", rig.shin],
					["shoulder", "elbow", .535 * rig.arm], ["elbow", "wrist", .465 * rig.arm]]:
				var actual: float = limb[span[0]].distance_to(limb[span[1]])
				where.site = span[0] + "/" + span[1]
				record(maxima, "segment_error_mm", 1000. * absf(actual - span[2]), where)
			if pose.held:
				var goal: Vector3 = pose.prop_transform * (Activity.FLIP * Grip.center(2. * side - 1., rig.height / 1.74))
				where.site = "handle"
				record(maxima, "grip_error_mm", 1000. * goal.distance_to(frame * limb.hand), where)
	return maxima


func record(maxima: Dictionary, key: String, value: float, location: Dictionary):
	if maxima.has(key) and maxima[key].value >= value:
		return
	var result := location.duplicate()
	result.merge({"value": value, "person": label, "group": group})
	maxima[key] = result
	if not report.contacts.has(key) or value > report.contacts[key].value:
		report.contacts[key] = result


func closest(signatures: Array) -> Array:
	var pairs := []
	for i in signatures.size():
		var a: PackedFloat64Array = signatures[i]
		for j in range(i + 1, signatures.size()):
			var b: PackedFloat64Array = signatures[j]
			var sum := 0.
			for k in a.size():
				sum += (a[k] - b[k]) ** 2
			var distance := 1000. * sqrt(3. * sum / a.size())
			pairs.append({"first": "port/%02d" % i, "second": "port/%02d" % j, "rms_mm": distance})
	pairs.sort_custom(func(a, b): return a.rms_mm < b.rms_mm)
	return pairs.slice(0, 5)


func contrast(directed: Dictionary) -> Array:
	var differences := []
	var names := directed.keys()
	for i in names.size():
		for j in range(i + 1, names.size()):
			var a: Dictionary = directed[names[i]]
			var b: Dictionary = directed[names[j]]
			var delta := {}
			for key in METRICS:
				if a[key] != null and b[key] != null:
					delta[key] = b[key] - a[key]
			differences.append({"first": names[i], "second": names[j], "deltas": delta})
	return differences


func excursion(values: PackedFloat64Array) -> float:
	var low := INF
	var high := -INF
	for value in values:
		low = minf(low, value)
		high = maxf(high, value)
	return high - low


func peak_phase(values: PackedFloat64Array) -> float:
	var peak := 0
	for i in values.size():
		if values[i] > values[peak]:
			peak = i
	return float(peak) / values.size()


func interval_mean(times: PackedFloat64Array) -> Variant:
	if times.size() < 2:
		return null
	return (times[-1] - times[0]) / (times.size() - 1)


func mean(values: PackedFloat64Array) -> float:
	var sum := 0.
	for value in values:
		sum += value
	return sum / maxi(1, values.size())
