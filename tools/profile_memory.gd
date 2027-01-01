extends SceneTree
## Compare 32 independent actors sharing one shape with 32 unique shapes.
const Lifetime := preload("lifetime.gd")
var report := {}


func _initialize():
	run.call_deferred()


func trial(shared: bool):
	var generator := BTHumanoids.new()
	var actors := Node3D.new()
	root.add_child(actors)
	var name := "shared" if shared else "unique"
	var sizes := {}
	var shapes := {}
	for i in 32:
		var id := "port/%02d" % (0 if shared else i)
		var person := Seedpath.create(Lifetime.WORLD).child("person", id)
		var actor := generator.generate_body(person, BTHumanoids.Form.HUMAN)
		actors.add_child(actor)
		actor.seek(i / 32.)
		shapes[actor.human.data.get_instance_id()] = true
		if i in [0, 7, 24, 31]:
			await RenderingServer.frame_post_draw
			var reading := Lifetime.memory()
			reading.shapes = shapes.size()
			sizes[str(i + 1)] = reading
			print(name, " ", i + 1, " ", JSON.stringify(reading))
	report[name] = sizes
	actors.free()
	generator = null
	for i in 5:
		await process_frame
	report[name + "_released"] = Lifetime.memory()


func run():
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Run on a display and pass -- OUTPUT.json")
		quit(1)
		return
	await trial(true)
	await trial(false)
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if not file:
		quit(1)
		return
	file.store_string(JSON.stringify(report, "  "))
	file.close()
	quit()
