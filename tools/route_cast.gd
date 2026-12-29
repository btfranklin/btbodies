extends "res://tools/cast.gd"
## Fixed-scale activity plates, including a sequence through the fastest
## measured bend on port/20. Supply an empty directory and row 0..4.
const Route := preload("res://examples/route.gd")
const Supports := preload("res://examples/supports.gd")
const STUDIES := [
	[&"idle", .5, .28], [&"travel", .48, 1.18], [&"carry", .40, .82],
	[&"seat", .5, 1.21], [&"stairs", .48, 1.27], [&"ladder", .29, .93]
]
var timing := false
var stages: Array[Supports] = []


func plate(index: int, delta := 0.):
	var study: Array = STUDIES[index]
	caption.text = "%s     /     %d %% of task" % [String(study[0]).capitalize(), roundi(study[1] * 100)]
	for i in models.size():
		var model := models[i]
		var clip: Dictionary
		for action in model.activity.clips:
			if action.kind == study[0]:
				clip = action
				break
		var time: float = clip.start + study[1] * clip.seconds
		if index == 1 and timing:
			time = 9.488 + delta
			caption.text = "Travel     /     %.3f s" % time
		var view := views[i]
		var angle := Basis(Vector3.RIGHT, .075) * Basis(Vector3.UP, study[2])
		var focus := Vector3(0., .97, .09)
		view.camera.size = 2.17
		view.transform = Transform3D(angle, angle * -focus)
		model.seek_time(time)
		model.get_head().sample_at(time)
		stages[i].transform = model.transform * model.displacement.inverse()
		stages[i].update_pose(model)


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[1].to_int() not in range(5):
		quit(1)
		return
	var row := args[1].to_int()
	build(row * 5, "Movement")
	for i in models.size():
		var model := models[i]
		model.follow(Route.build(model.rig))
		model.playing = false
		var stage := Supports.new()
		views[i].add_child(stage)
		stage.setup(model.activity)
		stages.append(stage)
	plate(0)
	for i in 3:
		await process_frame
	for index in STUDIES.size():
		plate(index)
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(args[0] + "/%d-%d.png" % [index, row]) != OK:
			quit(1)
			return
	if row == 4:
		timing = true
		for index in 31:
			plate(1, (index - 15) / 120.)
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png(args[0] + "/knee-%02d.png" % index) != OK:
				quit(1)
				return
	print("Completed route_cast")
	quit()
