extends SceneTree
## Survey the corrected human surface at one shared phase and hand pose.
## godot --headless --script tools/measure_profiles.gd -- OUTPUT.json REVISION
const Model := preload("res://addons/bthumanoids/human/body.gd")
const Binding := preload("res://addons/bthumanoids/human/binding.gd")
const Sleeve := preload("res://addons/bthumanoids/human/shoulder_surface.gd")
const WORLD := 2857927792
const CAST_SIZE := 25
const PHASE := .25
const DIMENSIONS := [
	"shoulder_breadth", "rib_breadth", "rib_depth", "waist_breadth", "waist_girth", "hip_breadth",
	"upper_arm_girth", "forearm_girth", "thigh_girth", "calf_girth", "hand_span", "hand_length",
	"foot_breadth", "foot_length", "step_width", "stride_length",
]


func perimeter(points: PackedVector3Array) -> float:
	var length := 0.
	for i in points.size():
		length += points[i].distance_to(points[(i + 1) % points.size()])
	return length


func extent(points: PackedVector3Array, direction: Vector3) -> float:
	var low := INF
	var high := -INF
	for point in points:
		var projection := point.dot(direction)
		low = minf(low, projection)
		high = maxf(high, projection)
	return high - low


func torso_ring(skin: Model, limit: int, row: int) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in limit:
		if skin.uv[i].y == row:
			ring.append(skin.points[i])
	return ring


func limb_girth(points: PackedVector3Array, start: int) -> float:
	return perimeter(points.slice(start, start + Model.N))


func measure(rig: BTHumanoids.Motion) -> Dictionary:
	var pose := rig.walk(PHASE)
	for limb in pose.sides:
		limb.curl = 0.
		limb.spread = 1.
	var skin := Model.new(rig, Color.WHITE)
	skin.pose(pose, true)
	var layout := Binding.new(skin)
	var points := skin.points
	var chest: Basis = pose.chest
	var hips: Vector3 = (pose.sides[1].hip - pose.sides[0].hip).normalized()
	var ribs := torso_ring(skin, layout.starts[3], Model.BOTTOM)
	var waist := torso_ring(skin, layout.starts[3], 21)
	var shoulders := PackedVector3Array()
	var hip_surface := torso_ring(skin, layout.starts[3], 29)
	for side in 2:
		var thigh := layout.starts[3 + side * Binding.SIDE]
		var arm := skin.soles[side].y
		hip_surface.append_array(points.slice(thigh, thigh + Model.N * 7))
		shoulders.append_array(points.slice(arm, arm + Model.N * Sleeve.ROWS))
	# Sample a ring on the left arm either side of the elbow and one on
	# the thigh and calf. Rings retain their correspondence through motion.
	var elbow := layout.starts[3 + 6]
	var thigh_row := layout.starts[3] + Model.N * roundi(.42 * (skin.leg.knee_ring - skin.leg.hip_ring))
	var calf_row := layout.starts[4] + Model.N * 11
	var foot := points.slice(skin.soles[0].x, skin.soles[0].y)
	var left: Dictionary = pose.sides[0]
	var toe_axis: Vector3 = (left.ball - left.heel).normalized()
	var width_axis := Vector3.UP.cross(toe_axis).normalized()
	# Digit order on each side is five toes, index to little finger, thumb.
	var thumb := points[skin.digit_tips[9]]
	var little := points[skin.digit_tips[8]]
	var middle := points[skin.digit_tips[6]]
	var other: Dictionary = rig.walk(PHASE + .5).sides[1]
	return {
		"shoulder_breadth": extent(shoulders, chest.x),
		"rib_breadth": extent(ribs, chest.x), "rib_depth": extent(ribs, chest.z),
		"waist_breadth": extent(waist, hips), "waist_girth": perimeter(waist),
		"hip_breadth": extent(hip_surface, hips),
		"upper_arm_girth": limb_girth(points, elbow - 16 * Model.N),
		"forearm_girth": limb_girth(points, elbow + 8 * Model.N),
		"thigh_girth": limb_girth(points, thigh_row), "calf_girth": limb_girth(points, calf_row),
		"hand_span": thumb.distance_to(little),
		"hand_length": middle.distance_to(left.wrist * 1000.),
		"foot_breadth": extent(foot, width_axis), "foot_length": extent(foot, toe_axis),
		"step_width": 1000. * absf(other.heel.x - left.heel.x), "stride_length": 1000. * rig.stride
	}


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[1].is_empty():
		printerr("Pass OUTPUT.json and REVISION after --")
		quit(1)
		return
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if not file:
		printerr("Cannot open ", args[0], " for writing.")
		quit(1)
		return
	var world := Seedpath.create(WORLD)
	var generator := BTHumanoids.new()
	var samples: Array[Dictionary] = []
	for selection in BTHumanoids.Build.values():
		for i in CAST_SIZE:
			var id := "port/%02d" % i
			var person := world.child("person", id)
			var body := generator.generate_body(person, BTHumanoids.Form.GUIDES, selection)
			var rig := body.rig
			var dimensions := measure(rig)
			var stature_mm := 1000. * rig.height
			var relative := {}
			for key in DIMENSIONS:
				var length: float = dimensions[key]
				if not is_finite(length) or length <= 0.:
					printerr("Invalid ", key, " in ", id, " for build ", selection)
					body.free()
					quit(1)
					return
				relative[key] = length / stature_mm
			samples.append({
				"id": id, "seed": person.hex, "selection": BTHumanoids.Build.find_key(selection),
				"build": BTHumanoids.Build.find_key(rig.type), "stature_mm": stature_mm,
				"cadence_steps_min": 120. / rig.period, "mm": dimensions, "ratio": relative,
			})
			body.free()
		print("Measured ", BTHumanoids.Build.find_key(selection))
	file.store_string(JSON.stringify({
		"world": WORLD, "revision": args[1], "engine": Engine.get_version_info().string,
		"phase": PHASE, "pelvis": "GENERATED", "curl": 0., "spread": 1., "samples": samples,
	}, "\t"))
	file.close()
	print("Measured ", samples.size(), " profiles")
	quit()
