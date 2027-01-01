extends SceneTree
## Check the cast across the host choices at each handoff. Use
## measure_supports.gd for the independent 120 Hz geometric survey.
const Course := preload("res://examples/gangway/course.gd")
const WORLD := 2857927792


func observations(course: Course, mark: String) -> Dictionary:
	var t: float = course.marks[mark]
	var pose := course.plan.sample(t)
	var entry := {"time_s": t, "balance": pose.balance, "feet": [],
		"owner": "hands" if pose.held else "support" if course.loaded else "none"}
	for side in pose.sides:
		entry.feet.append({"support": side.support, "pivot": "toe" if side.pivot == side.toe else "heel",
			"rail": side.rail, "grip_mm": side.grip_error * 1000. if side.rail or pose.held else null})
		assert(not (pose.held and side.rail))
		assert(side.grip_error < .001)
	return entry


func trial(rig: BTHumanoids.Motion, moving: bool, rail: bool, loaded: bool) -> Dictionary:
	var course := Course.new(rig, moving, rail, loaded)
	assert(course.plan.supports, course.plan.last_error)
	var data := {"moving": moving, "rail": rail, "loaded": loaded, "marks": {}}
	for mark in course.marks:
		data.marks[mark] = observations(course, mark)
	var stop: Dictionary = data.marks.brake
	assert((stop.balance > .99) == moving)
	assert((stop.owner == "hands") == loaded)
	assert(data.marks.rail.feet[1].rail == (moving and rail))
	if loaded:
		assert(data.marks.release.owner == "support")
		var count := 0
		for event in course.plan.events:
			if event.kind == &"release":
				count += 1
		assert(count == 1)
	if moving:
		for frame in 241:
			var time: float = course.marks.brake + frame / 120.
			if course.plan.sample(time).balance < .1:
				data.recovery_s = frame / 120.
				break
		assert(data.has("recovery_s"))
	return data


func _initialize():
	var report := {}
	for i in 25:
		var id := "port/%02d" % i
		var person := Seedpath.create(WORLD).child("person", id)
		var body := BTHumanoids.new().generate_body(person, BTHumanoids.Form.GUIDES)
		var trials := []
		for moving in [false, true]:
			for rail in [false, true]:
				for loaded in [false, true]:
					trials.append(trial(body.rig, moving, rail, loaded))
		report[id] = trials
		body.free()
		print("Checked ", id)
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "  "))
	file.close()
	quit()
