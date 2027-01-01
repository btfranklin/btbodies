extends SceneTree
const Leg := preload("res://addons/bthumanoids/human/leg.gd")
const Motion := BTHumanoids.Motion


func section(points: PackedVector3Array, ring: int) -> float:
	var first := ring * Leg.SIDES
	var area := Vector3.ZERO
	for j in Leg.SIDES:
		area += points[first + j].cross(points[first + (j + 1) % Leg.SIDES])
	return area.length() * .5


func verify_pose(mesh: Leg, bones: Dictionary, report: bool):
	var points := mesh.pose(bones, true)
	var ratio := mesh.volume(points) / mesh.rest_volume
	assert(absf(ratio - 1.) < .001)
	for ring in [Leg.HIP, Leg.KNEE]:
		var rest := section(mesh.rest, ring)
		var area := section(points, ring) / rest
		assert(area > .9 and area < 1.1)
		if report:
			var raw := mesh.pose(bones, false)
			print(
				(
					"%s | section %.2f%% -> %.2f%% | volume %.2f%% -> %.2f%%"
					% [
						"Hip" if ring == Leg.HIP else "Knee",
						100. * section(raw, ring) / rest,
						100. * area,
						100. * mesh.volume(raw) / mesh.rest_volume,
						100. * ratio
					]
				)
			)
	# Verify the actual boundaries against rigid motion, independently of weights.
	for j in Leg.SIDES:
		var last := points.size() - Leg.SIDES + j
		var calf: Vector3 = bones.knee + bones.lower * (mesh.rest[last] + Vector3.UP * mesh.thigh)
		assert(points[j].distance_to(bones.waist * mesh.rest[j]) < .001)
		assert(points[last].distance_to(calf) < .001)
	# Adjacent strips must face consistently through the compressed fold.
	var normals := mesh.normals(points)
	for i in range(Leg.SIDES, points.size()):
		assert(normals[i].dot(normals[i - Leg.SIDES]) > 0.)
	# Both triangles in a quad must keep the same winding.
	for i in range(0, mesh.indices.size(), 6):
		var a := points[mesh.indices[i]]
		var b := points[mesh.indices[i + 1]]
		var c := points[mesh.indices[i + 2]]
		var d := points[mesh.indices[i + 5]]
		assert((b - a).cross(c - a).dot((c - d).cross(b - d)) > 0.)


func verify_gait(rig: Motion):
	var stance := rig.walk(0.).sides[0] as Dictionary
	for i in 101:
		var phase := i / 100.
		var body := rig.walk(phase)
		assert(absf(body.sides[0].hip.distance_to(body.sides[1].hip) - rig.width) < .00001)
		for leg in body.sides:
			assert(absf(leg.hip.distance_to(leg.knee) - rig.thigh) < .00001)
			assert(absf(leg.knee.distance_to(leg.ankle) - rig.shin) < .00001)
		if phase <= .35:
			var heel: Vector3 = body.sides[0].heel + Vector3.BACK * phase * rig.stride
			assert(heel.distance_to(stance.heel) < .0001)


func _initialize():
	for build in Motion.TYPES.size():
		var person := Seedpath.create(2857927792).child("person", "port/%02d" % build)
		var male := Motion.new(person, build, Motion.Pelvis.MALE)
		var female := Motion.new(person, build, Motion.Pelvis.FEMALE)
		assert(male.period == female.period and male.stride == female.stride)
		assert(male.width < female.width and male.roll_amplitude < female.roll_amplitude)
		assert(female.track - male.track < female.width - male.width)
		for rig in [male, female]:
			verify_gait(rig)
		var model := Motion.new(person, build)
		var mesh := Leg.new(model)
		var samples := 40 if build == 0 else 8
		for i in samples:
			var phase := float(i) / samples
			verify_pose(mesh, mesh.frames(model.walk(phase)), false)
			verify_pose(mesh, mesh.frames(model.lift(phase)), i == 0)
		for rig in [male, female]:
			var patch := Leg.new(rig)
			verify_pose(patch, patch.frames(rig.lift(0.)), false)
			verify_pose(patch, patch.frames(rig.walk(.2)), false)
	print("Completed check_leg")
	quit()
