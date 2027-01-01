extends SceneTree
## Time preparation separately from generation. Use the GL renderer to see mesh memory.
const Form := BTHumanoids.Form
const WORLD := 2857927792
var report := {"samples": [], "settled": [], "peak": {}}
var generator: BTHumanoids


func _initialize():
	run.call_deferred()


static func memory() -> Dictionary:
	return {
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"static_bytes": OS.get_static_memory_usage(),
		"texture_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
		"buffer_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)
	}


func record_peak():
	var current := memory()
	for key in current:
		report.peak[key] = maxi(report.peak.get(key, 0), current[key])


func settle(label: String):
	for i in 5:
		await process_frame
	var sample := memory()
	sample.label = label
	report.settled.append(sample)
	print(label, " ", JSON.stringify(sample))


func exercise(index: int, pass_id: int):
	var id := "port/%02d" % index
	var person := Seedpath.create(WORLD).child("person", id)
	var start := Time.get_ticks_usec()
	var hit := generator.human_cache.hits
	if not generator.prepare_human(person):
		push_error("Cannot prepare " + id)
		quit(1)
		return
	var ready := Time.get_ticks_usec()
	var before := memory()
	var t := Time.get_ticks_usec()
	var body := generator.generate_body(person, Form.HUMAN)
	root.add_child(body)
	var spawned := Time.get_ticks_usec()
	var after := memory()
	var switching := Time.get_ticks_usec()
	body.walk()
	body.seek(.31)
	body.set_form(Form.ROBOT)
	body.set_form(Form.HUMAN)
	body.lift()
	body.seek(.47)
	var switched := Time.get_ticks_usec()
	record_peak()
	await RenderingServer.frame_post_draw
	var drawn := Time.get_ticks_usec()
	body.free()
	var released := Time.get_ticks_usec()
	report.samples.append({
		"id": id, "pass": pass_id, "cached_preparation": generator.human_cache.hits - hit == 2,
		"prepare_us": ready - start, "generate_and_enter_us": spawned - t,
		"new_objects": after.objects - before.objects, "new_nodes": after.nodes - before.nodes,
		"switch_and_pose_us": switched - switching,
		"free_us": released - drawn, "spawn_through_draw_us": drawn - start
	})
	await process_frame


func run():
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Run on a display and pass -- OUTPUT.json [CAST_SIZE]")
		quit(1)
		return
	var count := args[1].to_int() if args.size() > 1 else 25
	root.content_scale_size = Vector2i(1920, 1080)
	root.size = root.content_scale_size
	root.msaa_3d = Viewport.MSAA_DISABLED
	var camera := Camera3D.new()
	camera.position = Vector3(0., .9, 3.)
	root.add_child(camera)
	await settle("Empty scene")
	for cycle in 2:
		generator = BTHumanoids.new()
		for i in count:
			await exercise(i, cycle)
		await settle("Cast %d" % cycle)
		for i in 16:
			await exercise(count - 1 - i % mini(4, count), cycle)
		await settle("Repeated switches %d" % cycle)
		var cache := generator.human_cache
		report["cache_%d" % cycle] = {"hits": cache.hits, "misses": cache.misses,
			"evictions": cache.evictions, "remaining": cache.entries.size()}
		generator = null
		cache = null
		await settle("After release %d" % cycle)
	report.process_peak_static_bytes = OS.get_static_memory_peak_usage()
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "  "))
	file.close()
	quit()
