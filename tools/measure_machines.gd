extends SceneTree
## godot --headless --script tools/measure_machines.gd -- /absolute/path/machines.json
## Each extreme names a cast member and a phase suitable for Body.seek().
const WORLD := 2857927792
const Structure := BTHumanoids.Structure
const STEPS := 24
const CAST := 25
const TOLERANCES := {
	"grip_mm": 1., "support_mm": 1., "sole_mm": 1., "eye_anchor_mm": 1.,
	"linkage_closure_mm": .001, "bearing_axis_error": .00001,
	"arc_error_mm": .02, "chord_loss_mm": 2.,
}
const CHOICES := ["frame", "spine", "chest", "shoulder", "hip", "arm", "leg",
	"drive", "hand", "foot", "reinforcement", "modules", "redundant"]
var world := Seedpath.create(WORLD)
var report := {"world": WORLD, "steps_per_cycle": STEPS, "purposes": {}, "hinges": 0,
	"drives": {}, "sockets": {}, "layouts": {}, "errors": []}
var readings: Dictionary
var person: String
var action: String
var phase: float


# Distance in construction space is a way to shortlist pairs for visual
# review. It does not measure a pixel silhouette or compare different views.
func nearest(parts: Array, dimensions: Array, count: int) -> Dictionary:
	var best := {"distance": INF}
	for i in count:
		for j in i:
			var distance: float = dimensions[i].distance_to(dimensions[j])
			for k in parts[i].size():
				distance += int(parts[i][k] != parts[j][k])
				if distance >= best.distance:
					break
			if distance < best.distance:
				best = {"distance": distance, "pair": ["port/%02d" % j, "port/%02d" % i]}
	return best


func survey(purpose: String) -> Dictionary:
	var unique := {}
	var parts := []
	var dimensions := []
	for i in 256:
		var id := "port/%02d" % i
		var seed := world.child("person", id).child("body")
		var spec := Structure.resolve(seed, {"purpose": purpose})
		if spec.is_empty():
			report.errors.append("%s %s could not resolve" % [purpose, id])
			return {}
		var row := []
		for key in CHOICES:
			row.append(spec[key])
		if purpose == "salvage":
			row.append(spec.donor)
		parts.append(row)
		unique[row] = true
		dimensions.append(Vector3(spec.gauge, spec.footprint, spec.reach))
	if unique.size() < 2:
		report.errors.append(purpose + " has fewer than two constructions")
	return {"sampled": parts.size(), "distinct": unique.size(),
		"closest_cast": nearest(parts, dimensions, CAST),
		"closest_sweep": nearest(parts, dimensions, parts.size()), "extrema": {}}


func record(key: String, value: float, site := "", minimum := false):
	if not is_finite(value):
		report.errors.append("%s %s %s is not finite" % [person, site, key])
		return
	if not readings.has(key) or (value < readings[key].value if minimum else value > readings[key].value):
		readings[key] = {"value": value, "person": person, "action": action, "phase": phase, "site": site}


func hinge(g: Dictionary, socket: String, travel: float):
	report.hinges += 1
	report.sockets[socket] = report.sockets.get(socket, 0) + 1
	report.drives[g.drive] = report.drives.get(g.drive, 0) + 1
	var arm := socket.ends_with("arm")
	record("elbow_deg" if arm else "knee_deg", rad_to_deg(g.angle), socket)
	record("min_stop_margin_deg", travel - rad_to_deg(g.angle), socket, true)
	record("bearing_axis_error", g.top.x.distance_to(g.bottom.x), socket)
	if g.drive in ["long_piston", "piston"]:
		var stroke: float = g.a.distance_to(g.b)
		var axis: Vector3 = (g.b - g.a).normalized()
		var lever: float = (g.cap - g.pivot).cross(axis).dot(g.top.x)
		record("min_lever_mm", lever * (1000. if arm else -1000.), socket, true)
		record("min_engagement_mm", 1000. * (g.rod + g.barrel - stroke), socket, true)
		record("min_reserve_mm", 1000. * (stroke - maxf(g.rod, g.barrel)), socket, true)
	if g.has("pins"):
		var pins: PackedVector3Array = g.pins
		var error := (pins[1] - pins[0]) - (pins[2] - pins[3])
		record("linkage_closure_mm", error.length() * 1000., socket)
	feed(g, g.cable, socket)
	if g.has("secondary"):
		feed(g, g.secondary, socket + " secondary")
		var a: PackedVector3Array = g.cable.points
		var b: PackedVector3Array = g.secondary.points
		var separation := INF
		for i in range(1, a.size()):
			for j in range(1, b.size()):
				var pair := Geometry3D.get_closest_points_between_segments(a[i-1], a[i], b[j-1], b[j])
				separation = minf(separation, pair[0].distance_to(pair[1]))
		record("min_feed_gap_mm", 1000. * (separation - g.cable.tube - g.secondary.tube), socket, true)


func feed(g: Dictionary, hose: Dictionary, socket: String):
	var points: PackedVector3Array = hose.points
	var length := 0.
	var gap := INF
	for j in points.size():
		gap = minf(gap, (points[j] - g.pivot).dot(g.axis) - hose.envelope - hose.tube)
		if j:
			length += points[j].distance_to(points[j-1])
	record("min_clearance_mm", 1000. * gap, socket, true)
	record("min_bend_radius_mm", 1000. * hose.radius, socket, true)
	record("arc_error_mm", 1000. * absf(hose.radius * 2. * hose.angle - hose.length), socket)
	record("chord_loss_mm", 1000. * absf(length - hose.length), socket)


func measure(body: BTHumanoids.Body):
	var u := body.rig.height / 1.74
	var limits := body.machine_limits()
	action = "assembly"
	phase = 0.
	for key in ["mass_kg", "capacity_kg", "speed"]:
		record("min_" + key, limits[key], "", true)
		record("max_" + key, limits[key])
	for lifting in [false, true]:
		action = "lift" if lifting else "walk"
		body.lifting = lifting
		for frame in STEPS:
			phase = frame / float(STEPS)
			if not body.seek(phase):
				report.errors.append("%s %s %s" % [person, action, body.last_error])
				return
			var support := INF
			for side in 2:
				var limb: Dictionary = body.pose.sides[side]
				var low := minf(limb.heel.y, minf(limb.ball.y, limb.toe.y))
				support = minf(support, low)
				if lifting:
					var target: Vector3 = body.pose.box + BTHumanoids.Motion.Grip.center(side * 2. - 1., u)
					record("grip_mm", 1000. * target.distance_to(limb.hand), Structure.SOCKETS[side])
					record("sole_mm", 1000. * absf(low), Structure.SOCKETS[side + 2])
				for arm in [false, true]:
					var g: Dictionary = body.figure.actuators[2 * side + int(arm)]
					hinge(g, Structure.SOCKETS[side if arm else side + 2], limits.travel_deg)
			record("support_mm", 1000. * absf(support))


# The head is rigid per bone. Enclose each group of vertices separately
# so an extended sensor does not inflate the bounds of the entire casing.
func bounds(head: MeshInstance3D) -> Dictionary:
	var boxes := {}
	for i in head.mesh.get_surface_count():
		var arrays := head.mesh.surface_get_arrays(i)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		for j in vertices.size():
			var id := bones[4 * j]
			if not boxes.has(id):
				boxes[id] = AABB(vertices[j], Vector3.ZERO)
			boxes[id] = boxes[id].expand(vertices[j])
	return boxes


func fit(body: BTHumanoids.Body, head: Node3D, boxes: Dictionary):
	var label: String = head.mesh.resource_name if head is MeshInstance3D else "custom"
	if not body.attach_head(head, .91):
		report.errors.append(person + " cannot fit " + label)
		return
	report.layouts[label] = report.layouts.get(label, 0) + 1
	action = "lift"
	body.lifting = true
	var u := body.rig.height / 1.74
	for j in 8:
		phase = j / 8.
		if not body.seek(phase):
			report.errors.append("%s %s %s" % [person, label, body.last_error])
			break
		var anchor: Transform3D = head.transform
		if boxes.is_empty():
			anchor *= head.get_node("HeadAnchor").transform
		else:
			head.call("sample_at", phase * 6.)
		var eyes := BTHumanoids.HeadAttachment.eyes(body.pose, u)
		record("eye_anchor_mm", eyes.origin.distance_to(anchor.origin) * 1000., label)
		for id in boxes:
			var box: AABB = boxes[id]
			var frame: Transform3D = head.transform * head.get_node("Mechanism").get_bone_global_pose(id)
			for limb in body.pose.sides:
				var p: Vector3 = frame.affine_inverse() * limb.shoulder
				var nearest_point := p.clamp(box.position, box.end)
				# Conservative distance to the shoulder pivot, not to its housing.
				record("min_head_to_pivot_mm", limb.shoulder.distance_to(frame * nearest_point) * 1000., label, true)
	body.detach_head()


func check_results():
	for parts in Structure.FAMILIES.values():
		for drive in parts.drive:
			if not report.drives.has(drive):
				report.errors.append("No samples for " + drive)
	if report.layouts.size() != BTFaces.RobotLayout.size():
		report.errors.append("Expected every mechanical layout and the custom anchor")
	for purpose in report.purposes:
		var results: Dictionary = report.purposes[purpose].extrema
		for key in results:
			var value: float = results[key].value
			if key.begins_with("min_") and value <= 0.:
				report.errors.append("%s %s %s" % [purpose, key, results[key]])
			if key in TOLERANCES and value > TOLERANCES[key]:
				report.errors.append("%s %s %s" % [purpose, key, results[key]])
	if report.hinges != CAST * Structure.PURPOSES.size() * STEPS * 2 * 4:
		report.errors.append("Incomplete hinge coverage")


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("Pass an output path after --")
		quit(1)
		return
	var generator := BTHumanoids.new()
	var faces := BTFaces.new()
	for purpose in Structure.PURPOSES:
		report.purposes[purpose] = survey(purpose)
	if not report.errors.is_empty():
		printerr(report.errors)
		quit(1)
		return
	var custom := Node3D.new()
	var anchor := Marker3D.new()
	anchor.name = "HeadAnchor"
	anchor.position = Vector3(.02, .05, -.08)
	custom.add_child(anchor)
	for i in CAST:
		person = "port/%02d" % i
		var identity := world.child("person", person)
		var body := generator.generate_body(identity, BTHumanoids.Form.ROBOT)
		var head := faces.generate_robot(identity, i % 10)
		var boxes := bounds(head)
		for purpose in Structure.PURPOSES:
			if not body.configure_machine({"purpose": purpose}):
				report.errors.append("%s %s %s" % [person, purpose, body.last_error])
				continue
			var saved := body.machine
			var impossible := {"purpose": purpose, "frame": "linkage", "drive": "hub"}
			if body.configure_machine(impossible) or body.machine != saved:
				report.errors.append("%s %s invalid frame accepted or assembly lost" % [person, purpose])
			readings = report.purposes[purpose].extrema
			measure(body)
			fit(body, head, boxes)
			if i == 11:
				fit(body, custom, {})
		head.free()
		body.free()
	custom.free()
	check_results()
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if not file:
		printerr("Cannot write ", args[0])
		quit(1)
		return
	file.store_string(JSON.stringify(report, "  "))
	file.close()
	print(report.hinges, " hinge samples across ", report.purposes.size(), " purposes")
	if not report.errors.is_empty():
		printerr(report.errors)
	quit(0 if report.errors.is_empty() else 1)
