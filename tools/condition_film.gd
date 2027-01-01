extends "res://tools/gangway_film.gd"
## Two simultaneous views of a single identity. Task seconds and the
## recorded deck's plan seconds are separate, just as in a game.
const Floor := preload("res://examples/workshop/stage.gd")
const TRIALS := preload("res://tools/condition_cast.gd").TRIALS
var actors: Array[BTHumanoids.Body] = []
var marks: Array[Floor] = []


func prepare(index: int) -> bool:
	actor = "port/%02d" % index
	var person := Seedpath.create(WORLD).child("person", actor)
	for cam in cameras:
		var model := bodies.generate_body(person, BTHumanoids.Form.HUMAN)
		var head := heads.generate_portrait(person, null, 1)
		model.skin_color = head.skin_color
		if not model.attach_head(head, .91):
			return false
		cam.get_parent().add_child(model)
		model.set_detail(BTHumanoids.Detail.CLOSE)
		actors.append(model)
		var floor_marks := Floor.new()
		marks.append(floor_marks)
		floor_marks.rotation.y = PI
		cam.get_parent().add_child(floor_marks)
	return true


func frame(i: int, target: Vector3, height: float, direction: Vector3):
	var camera := cameras[i]
	camera.size = height
	camera.position = target + 6. * direction.normalized()
	camera.look_at(target)


func save(file: String, text: String):
	caption.text = "%s      /      %s" % [actor, text]
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(out.path_join(file + ".png")) != OK:
		push_error("Could not save " + file)
		quit(1)


func cycles():
	for lift in [false, true]:
		for model in actors:
			model.lifting = lift
			model.seek(0.)
		actors[1].set_condition(TRIALS.tired if lift else TRIALS.guard)
		var count := 96 if lift else 48
		for j in count:
			var time := j / FPS
			for i in 2:
				var model := actors[i]
				var t := time / model.motion_duration()
				model.seek_motion(t)
				model.get_head().call("sample_at", time)
				marks[i].draw_stage(model.pose, 0. if lift else t * model.rig.stride, model.rig.height / 1.74)
				frame(i, Vector3(0., .98, -.1), 2.3, Vector3(-.81, .14, -.78))
			await save("cycle-%03d" % (48 * int(lift) + j),
				"%s      /      Same elapsed time      /      %.2f s" % ["Lift with fatigue" if lift else "Guarded walk", time])


func deck():
	var trial := Course.new(actors[0].rig)
	var seam: float = trial.marks.seam
	var timeline := BTHumanoids.Condition.new({"limbs": {"left_arm": {"kind": "mechanical", "replacement": "M7",
		"coordination": .72}}}, [
		{"time": 0., "duration": 2., "effort": .9, "fatigue": .65},
		{"time": 3., "duration": 3., "effort": .25, "recovery": .6, "limbs": {"left_arm": {"coordination": 1.}}},
	])
	for i in 2:
		marks[i].free()
		var model := actors[i]
		model.park()
		model.set_condition({})
		model.dress("coat")
		model.get_parent().remove_child(model)
		var stage := Stage.new()
		cameras[i].get_parent().add_child(stage)
		stage.setup(model, Course.new(model.rig))
		stages.append(stage)
	var times := [seam - 2., seam - 2.]
	for j in 144:
		var time := j / FPS
		actors[1].set_condition(timeline.sample(time))
		for i in 2:
			stages[i].sample(times[i])
			frame(i, actors[i].position + Vector3(0., 1., -.15), 2.8, Vector3(-.95, .24, -.56))
			times[i] += actors[i].condition_limits().speed / FPS
		await save("deck-%03d" % j,
			"Deck crossing      /      M7 arm      /      %.2f s      /      %.0f%% speed" % [
				time, 100. * actors[1].condition_limits().speed])
	for i in 2:
		stages[i].sample(seam)
		frame(i, actors[i].position + Vector3(0., .23, 0.), 1.36, Vector3(-1., .22, -.16))
	await save("boots", "Matched phase      /      Deck seam")
	for stage in stages:
		stage.show_contacts = true
	await save("contacts", "Matched phase      /      Support pivots and normals")


func run():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	build(["01    Rested", "02    Changing condition"])
	if not prepare(11):
		quit(1)
		return
	await RenderingServer.frame_post_draw
	await cycles()
	await deck()
	quit()
