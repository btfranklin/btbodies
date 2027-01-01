extends "measure_route.gd"
## Measure contacts against the independent course geometry, including
## interpolation between the runtime's recorded 30 Hz support samples.
const Course := preload("res://examples/gangway/course.gd")


func survey(course: Course, rig: BTHumanoids.Motion):
	var plan := course.plan
	assert(plan.supports != null, plan.last_error)
	var active := [{}, {}]
	var samples := ceili(plan.duration * hz) + 1
	var rails := 0
	var both := 0
	var previous := Transform3D.IDENTITY
	var previous_case := Transform3D.IDENTITY
	for event in plan.events:
		boundary(plan, event.time)
	for frame in samples:
		moment = minf(float(frame) / hz, plan.duration)
		var p := plan.sample(moment)
		action = p.action
		assert(p.displacement.is_finite())
		var world: Transform3D = p.displacement * Transform3D(Activity.FLIP, Vector3.ZERO)
		var rows := course.surfaces(moment)
		var tile := {}
		for patch in rows:
			tile[patch.id] = patch.frame.inverse()
		var box := course.case_at(moment, p)
		if frame:
			maximum("root_speed_mps", previous.origin.distance_to(world.origin) * hz)
			maximum("case_speed_mps", previous_case.origin.distance_to(box.origin) * hz)
		previous_case = box
		previous = world
		if p.sides[0].planted and p.sides[1].planted and p.sides[0].support != p.sides[1].support:
			both += 1
		for i in 2:
			var l: Dictionary = p.sides[i]
			var label := "right" if i == 0 else "left"
			var held := {}
			for segment in [[l.hip, l.knee, rig.thigh], [l.knee, l.ankle, rig.shin],
					[l.shoulder, l.elbow, rig.arm * .535], [l.elbow, l.wrist, rig.arm * .465]]:
				maximum("length_mm", absf(segment[0].distance_to(segment[1]) - segment[2]) * 1000., label)
			if p.held:
				var handle: Vector3 = box * (Activity.FLIP * Grip.center(i * 2. - 1., rig.height / 1.74))
				maximum("handle_mm", handle.distance_to(world * l.hand) * 1000., label)
			if l.rail:
				rails += 1
				var local: Vector3 = tile.deck * (world * l.hand)
				var line: PackedVector3Array = rows[2].rail
				var point := Geometry3D.get_closest_point_to_segment(local, line[0], line[1])
				maximum("rail_mm", point.distance_to(local) * 1000., label)
				held.rail = active[i].get("rail", local)
				maximum("rail_drift_mm", local.distance_to(held.rail) * 1000., label)
			for key in ["heel", "ball", "toe"]:
				var at: Vector3 = world * l[key]
				for patch in rows:
					var foot: Vector3 = tile[patch.id] * at
					if absf(foot.x) > patch.size.x * .5 or absf(foot.z) > patch.size.y * .5:
						continue
					maximum("penetration_mm", maxf(0., -foot.y * 1000.), label + " " + key + " on " + patch.id)
				if l.planted:
					var q: Vector3 = tile[l.support] * at
					if absf(l.support_normal.dot(l[key] - l.pivot)) < .000001:
						var name: String = l.support + key
						held[name] = active[i].get(name, q)
						maximum("drift_mm", q.distance_to(held[name]) * 1000., label + " " + name)
						maximum("contact_mm", absf(q.y) * 1000., label + " " + name)
			active[i] = held
	report.people.append({"id": identity, "samples": samples, "rail_samples": rails,
		"split_support_samples": both, "marks": course.marks, "duration": plan.duration})
	print(identity, "  ", samples, " samples  ", both, " split  ", rails, " rail")


func _initialize():
	var args := OS.get_cmdline_user_args()
	var count := int(args[1]) if args.size() > 1 else 25
	for i in count:
		identity = "port/%02d" % i
		var person := Seedpath.create(WORLD).child("person", identity)
		var body := BTHumanoids.new().generate_body(person, BTHumanoids.Form.GUIDES)
		survey(Course.new(body.rig), body.rig)
		body.free()
	report.hz = hz
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "  "))
	file.close()
	print(report.maxima)
	quit()
