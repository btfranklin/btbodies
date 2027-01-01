extends SceneTree
## Measure the actual triangles of the assembled sleeve in its moving frame.
const Body := preload("res://addons/bthumanoids/human/body.gd")
const Reach := preload("res://examples/body/reach_pose.gd")
const Shoulder := preload("res://addons/bthumanoids/human/shoulder_surface.gd")
var least_area := INF
var least_alignment := INF
var least_collar := INF
var observations := {}


func centroid(ring: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for p in ring:
		sum += p
	return sum / ring.size()


func check_section(
	previous: PackedVector3Array, row: PackedVector3Array, sign_x: float, unit: float
) -> Vector2:
	var prior := centroid(previous)
	var center := centroid(row)
	var local_area := INF
	var local_alignment := INF
	for j in row.size():
		var k := (j + 1) % row.size()
		var a := previous[j]
		var b := row[j]
		var c := previous[k]
		var d := row[k]
		# Match the indexed triangulation, including the mirrored arm.
		var first := sign_x * (c - a).cross(b - a)
		var second := sign_x * (d - c).cross(b - c)
		var radial1 := ((a + c - prior * 2.) + (b - center)).normalized()
		var radial2 := ((b + d - center * 2.) + (c - prior)).normalized()
		local_area = minf(local_area, minf(first.length(), second.length()) * .5 / (unit * unit))
		local_alignment = minf(local_alignment, minf(
			first.normalized().dot(radial1), second.normalized().dot(radial2)
		))
	return Vector2(local_area, local_alignment)


func inspect(model: Body, pose: Dictionary, side: int, description: String):
	model.begin()
	model.torso(pose)
	var opening := BTHumanoids.HeadAttachment.collar(pose)
	for j in Body.CHEST:
		var rim := (opening.inverse() * (model.points[j] * .001)) / model.unit
		var reach := Vector2(rim.x, rim.z) / (BTHumanoids.HeadAttachment.RADII * model.rig.profile.neck)
		# The fitted neck covers this edge all the way around the collar.
		assert(reach.length() > .92 and reach.length() < .97 and absf(rim.y) < .0001)
	var rear := 3 * Body.CHEST / 4
	var gap := model.points[(Body.TOP - 1) * Body.CHEST + rear] - model.points[Body.TOP * Body.CHEST + rear]
	var clearance := gap.dot(pose.chest.y) / model.unit
	if clearance < least_collar:
		least_collar = clearance
		observations.collar = description
	var ac := Reach.Girdle.AC * .001
	var limb: Dictionary = pose.sides[side]
	var joint: Vector3 = limb.clavicle * ac
	assert(joint.distance_to(limb.scapula * ac) < .00001)
	var root_ring := model.armholes[side]
	var previous := PackedVector3Array()
	for index in root_ring:
		previous.append(model.points[index])
	var start := model.points.size()
	var sign_x := float(2 * side - 1)
	model.upper_limb(pose, pose.sides[side], Vector3(sign_x, 1., 1.), root_ring, true)
	for i in Shoulder.ROWS:
		var row := model.points.slice(start + i * Body.N, start + (i + 1) * Body.N)
		var metrics := check_section(previous, row, sign_x, model.unit)
		if metrics.x < least_area:
			least_area = metrics.x
			observations.area = "%s, side %d, shoulder row %d" % [description, side, i]
		if metrics.y < least_alignment:
			least_alignment = metrics.y
			observations.alignment = "%s, side %d, shoulder row %d" % [description, side, i]
		previous = row


func _initialize():
	for build in BTHumanoids.Motion.TYPES.size():
		var id := "port/%02d" % build
		var person := Seedpath.create(2857927792).child("person", id)
		var rig := BTHumanoids.Motion.new(person, build)
		var model := Body.new(rig, Color("ce8862"))
		for i in 17:
			var phase := float(i) / 16.
			for side in 2:
				for angles in [
					Vector3(150. * phase, 0., 0.),
					Vector3(0., 120. * phase, 60. * sin(TAU * phase)),
					Vector3(0., 60., lerpf(-60., 60., phase)),
					Vector3(40. * sin(PI * phase), 90. * phase, 25. * sin(TAU * phase))
				]:
					var pose := Reach.sample(rig, angles.x, angles.y, angles.z, side)
					inspect(model, pose, side, "%s build %d, degrees/travel %s" % [id, build, angles])
				inspect(model, rig.walk(phase), side, "%s build %d, walk %.4f" % [id, build, phase])
				inspect(model, rig.lift(phase), side, "%s build %d, lift %.4f" % [id, build, phase])
	print("Shoulder minimum triangle area %.2f mm² at %s" % [least_area, observations.area])
	print("Shoulder minimum outward alignment %.3f at %s" % [least_alignment, observations.alignment])
	print("Rear collar clearance %.2f mm at %s" % [least_collar, observations.collar])
	if least_area <= .5 or least_alignment <= 0. or least_collar <= 0.:
		quit(1)
		return
	print("Completed check_reach")
	quit()
