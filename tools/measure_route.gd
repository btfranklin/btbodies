extends SceneTree
## Sample the full cast in route space, independently of rendering cadence.
const Route := preload("res://examples/route.gd")
const Activity := BTHumanoids.Activity
const Grip := BTHumanoids.Motion.Grip
const WORLD := 2857927792
const JOINTS := ["hip", "knee", "ankle", "heel", "toe", "shoulder", "elbow", "wrist"]
const BOUNDARY := .002
var report := {"world": WORLD, "people": [], "maxima": {}, "boundary_interval_s": BOUNDARY}
var identity: String
var hz := 120
var moment: float
var action: StringName


func maximum(key: String, value: float, site := ""):
	var results: Dictionary = report.maxima
	if not results.has(key) or value > results[key].value:
		results[key] = {"value": value, "person": identity, "action": action, "time_s": moment, "site": site}


func locations(pose: Dictionary) -> Dictionary:
	var positions := {"root": pose.displacement.origin}
	var world: Transform3D = pose.displacement * Transform3D(Activity.FLIP, Vector3.ZERO)
	for i in 2:
		for key in JOINTS:
			positions[key + str(i)] = world * pose.sides[i][key]
	if pose.has_prop:
		positions["case"] = pose.prop_transform.origin
	return positions


func boundary(plan: Activity, t: float):
	action = plan.at(t).kind
	moment = t
	var before := locations(plan.sample(t - BOUNDARY))
	var at := locations(plan.sample(t))
	var after := locations(plan.sample(t + BOUNDARY))
	for k in at:
		if not before.has(k) or not after.has(k):
			continue
		var incoming: Vector3 = (at[k] - before[k]) / BOUNDARY
		var outgoing: Vector3 = (after[k] - at[k]) / BOUNDARY
		var kind: String = "joint" if k != "root" and k != "case" else k
		maximum(kind + "_velocity_change_mps", incoming.distance_to(outgoing), k)
		maximum(kind + "_boundary_step_mm", 1000. * maxf(at[k].distance_to(before[k]), at[k].distance_to(after[k])), k)


func review(rig: BTHumanoids.Motion, plan: Activity):
	var active := [{}, {}]
	var flights := 0
	var flight_height := 0.
	var toe := false
	var heel := false
	var samples := ceili(plan.duration * hz) + 1
	for c in plan.clips:
		if c.start > 0.:
			boundary(plan, c.start)
		if c.has("path"):
			for center in c.path.times:
				boundary(plan, c.start + center)
	for event in plan.events:
		boundary(plan, event.time)
	for frame in samples:
		moment = minf(float(frame) / hz, plan.duration)
		var c := plan.at(moment)
		var p := plan.sample(moment)
		action = p.action
		var world: Transform3D = p.displacement * Transform3D(Activity.FLIP, Vector3.ZERO)
		var low := INF
		for i in 2:
			var l: Dictionary = p.sides[i]
			for segment in [[l.hip, l.knee, rig.thigh], [l.knee, l.ankle, rig.shin],
					[l.shoulder, l.elbow, rig.arm * .535], [l.elbow, l.wrist, rig.arm * .465]]:
				var length: float = segment[0].distance_to(segment[1])
				maximum("length_mm", absf(length - segment[2]) * 1000.)
			var side := i * 2. - 1.
			if p.held:
				var aim: Vector3 = p.prop_transform * (Activity.FLIP * Grip.center(side, rig.height / 1.74))
				maximum("handle_mm", aim.distance_to(world * l.hand) * 1000.)
			if p.seated:
				var support: Vector3 = p.pelvis - Vector3.UP * (.108 * rig.height / 1.74)
				maximum("seat_mm", support.distance_to(c.target) * 1000.)
			if l.rung >= 0:
				var goal: Vector3 = c.bars[l.rung] + Vector3.RIGHT * side * rig.span * .54
				maximum("hand_rung_mm", goal.distance_to(p.root * l.hand) * 1000.)
			if c.kind == &"ladder":
				maximum("knee_plane_mm", 1000. * (l.knee.z - c.bars[0].z))
				if l.planted and (p.root * l.ball).y > .01:
					var error := INF
					var ball: Vector3 = p.root * l.ball
					for bar in c.bars:
						var d := Vector2(ball.y - bar.y - Grip.RADIUS * rig.height / 1740., ball.z - bar.z)
						error = minf(error, d.length())
					maximum("foot_rung_mm", error * 1000.)
			var previous: Dictionary = active[i]
			var contacts := {}
			for key in ["heel", "ball", "toe"]:
				var point: Vector3 = p.root * l[key]
				var floor_y := 0.
				if c.kind == &"stairs":
					var z := point.z - rig.foot * (.5 - rig.ANKLE_OFFSET)
					var depth: float = c.path.anchors[1].origin.z
					var step := clampi(roundi(z / depth), 0, c.path.anchors.size() - 1)
					floor_y = c.path.anchors[step].origin.y
				low = minf(low, point.y - floor_y)
				maximum("penetration_mm", maxf(0., floor_y - point.y) * 1000., key)
				if l.planted and absf(l[key].y - l.support_y) < .000001:
					var position: Vector3 = world * l[key]
					contacts[key] = previous.get(key, position)
					maximum("plant_drift_mm", contacts[key].distance_to(position) * 1000., key)
			if l.planted:
				assert(not contacts.is_empty())
				if action == &"walk":
					heel = heel or (contacts.has("heel") and not contacts.has("toe"))
					toe = toe or (contacts.has("toe") and not contacts.has("heel"))
			active[i] = contacts
		if not p.sides[0].planted and not p.sides[1].planted:
			flights += 1
			flight_height = maxf(flight_height, low)
		assert(p.displacement.is_finite())
	var item := {"identity": identity, "build": rig.type, "samples": samples,
		"duration_s": plan.duration, "events": plan.events.size(), "flight_samples": flights,
		"flight_clearance_mm": flight_height * 1000., "heel": heel, "toe": toe}
	report.people.append(item)
	print(JSON.stringify(item))


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("Pass -- OUTPUT.json [HZ]")
		quit(1)
		return
	if args.size() > 1:
		hz = maxi(24, args[1].to_int())
	report.hz = hz
	var generator := BTHumanoids.new()
	for i in 25:
		identity = "port/%02d" % i
		var body := generator.generate_body(Seedpath.create(WORLD).child("person", identity), BTHumanoids.Form.GUIDES)
		review(body.rig, Route.build(body.rig))
		body.free()
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	output.store_string(JSON.stringify(report, "  "))
	output.close()
	print("Completed measure_route ", JSON.stringify(report.maxima))
	quit()
