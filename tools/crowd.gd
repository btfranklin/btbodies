extends SceneTree
## Measure a fixed 1080p scene on GL Compatibility. Use --headless only for smoke tests.
## godot --audio-driver Dummy --script tools/crowd.gd -- --count 32 --output report.json
## Add --heads for BTFaces, --detail close to force high detail, or --cold for first use.
## --gangway samples independently timed loaded crossings in place.
## --shared rotates four cached identities across independently animated actors.
## --condition applies a different absolute workload to each actor at spawn.
## --churn N repeats generation and release after measuring frames.
## --width PX sets the 16:9 viewport width (1920 by default).
## --capture PATH replays the first pan after timing and saves one PNG per sample.
const Route := preload("res://examples/route.gd")
const WORLD := 2857927792
const RATE := 60.
const DEPTHS := [4.8, 7.8, 12., 18., 26., 36., 49., 65.]
const VIEW_HEIGHT := 2.5
const VIEW_PITCH := -.25
const Stage := preload("res://examples/workshop/stage.gd")
const Lifetime := preload("res://tools/lifetime.gd")
const TRACE_COLUMNS := [
	"wall_us", "action_us", "render_cpu_ms", "render_gpu_ms",
	"in_frustum", "close", "medium", "far", "draw_calls", "primitives", "yaw_rad", "camera_z_m"
]
var camera := Camera3D.new()
var actors := Node3D.new()
var bodies: Array[BTHumanoids.Body] = []
var props: Array[Node3D] = []
var heads: Array[Node3D] = []
var courses: Array[RefCounted] = []
var gangway: GDScript
var generator: BTHumanoids
var face_generator: RefCounted
var headless := false
var flags := {
	"count": 32, "runs": 3, "frames": 600, "warmup": 90,
	"outfit": "base", "detail": "auto", "heads": false, "assemblies": false, "machines": false, "mixed": false, "condition": false, "shared": false, "cold": false,
	"output": "", "capture": "", "gangway": false, "churn": 0, "width": 1920
}


func _initialize() -> void:
	run.call_deferred()


func parse_flags() -> bool:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var key := args[i].trim_prefix("--")
		if not args[i].begins_with("--") or not flags.has(key):
			return false
		i += 1
		if flags[key] is bool:
			flags[key] = true
			continue
		if i == args.size() or args[i].begins_with("--"):
			return false
		if flags[key] is int:
			if not args[i].is_valid_int():
				return false
			flags[key] = args[i].to_int()
		else:
			flags[key] = args[i]
		i += 1
	return (
		flags.count in [0, 1, 8, 32, 64]
		and flags.runs >= 1 and flags.frames >= 1 and flags.warmup >= 1 and flags.churn >= 0
		and flags.width >= 320 and flags.width <= 7680 and flags.width % 16 == 0
		and (not flags.gangway or not flags.mixed)
		and (not flags.cold or flags.churn == 0)
		and (not flags.machines or flags.assemblies)
		and (not flags.assemblies or flags.outfit == "base")
		and flags.outfit in BTHumanoids.Outfit.RECIPES
		and flags.detail in ["auto", "close"] and (not flags.cold or flags.capture.is_empty())
	)


func build_scene() -> void:
	headless = DisplayServer.get_name() == "headless"
	if not headless:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		root.size = Vector2i(flags.width, flags.width * 9 / 16)
		root.content_scale_size = root.size
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	root.msaa_3d = Viewport.MSAA_DISABLED
	Engine.max_fps = 0
	OS.low_processor_usage_mode = false
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1b2c3b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dce5ff")
	env.ambient_light_energy = .54
	camera.environment = env
	camera.fov = 49.
	camera.far = 145.
	root.add_child(camera)
	camera.make_current()
	move_camera(0., false)
	for angles in [Vector3(-39, -24, 0), Vector3(-25, 148, 0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angles
		light.light_energy = .92
		root.add_child(light)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(260, 260)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("304154")
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.roughness = .91
	plane.material = material
	ground.mesh = plane
	ground.position.y = -.002
	root.add_child(ground)
	root.add_child(actors)


func move_camera(progress: float, pan: bool) -> void:
	var angle := 0.
	var travel := 0.
	if pan:
		angle = (smoothstep(.14, .42, progress) - smoothstep(.59, .88, progress)) * 1.86
		travel = (smoothstep(0., .2, progress) - smoothstep(.81, 1., progress)) * 1.4
	camera.position = Vector3(0., VIEW_HEIGHT, -travel)
	camera.rotation = Vector3(VIEW_PITCH - travel * .035, angle, 0.)


func action_is_lift(index: int, count: int) -> bool:
	# A single actor walks. In crowds every fourth person operates a case.
	return count >= 4 and index % 4 == 3


func detail_setting() -> int:
	return BTHumanoids.Detail.AUTO if flags.detail == "auto" else BTHumanoids.Detail.CLOSE


func spawn(count: int) -> Dictionary:
	var world := Seedpath.create(WORLD)
	var example_case := Stage.new()
	# Keep the prototype offscreen and share its part meshes across copies.
	actors.add_child(example_case)
	example_case.hide()
	if count >= 4 or flags.mixed or flags.gangway:
		example_case.draw_case(Vector3.ZERO, 1.)
	var times := {
		"generate_bodies_us": 0, "enter_tree_us": 0, "generate_heads_us": 0,
		"prewarm_heads_us": 0, "attach_heads_us": 0, "select_action_us": 0, "dress_us": 0
	}
	for i in count:
		var person := world.child("person", "port/%02d" % (i % 4 if flags.shared else i))
		var start := Time.get_ticks_usec()
		var form := BTHumanoids.Form.HUMAN
		if flags.assemblies and i % 4 != 3:
			form = BTHumanoids.Form.SKELETON if i % 4 == 1 else BTHumanoids.Form.ROBOT
		var body := generator.generate_body(person, form)
		if flags.machines and form == BTHumanoids.Form.ROBOT:
			var jobs := BTHumanoids.Structure.PURPOSES.keys()
			if not body.configure_machine({"purpose": jobs[(i / 2) % jobs.size()]}):
				fail(body.last_error)
				return {}
		if flags.condition and body:
			var amount := float((i * 7 + 4) % 10) / 10.
			var state := {"limbs": {"left_arm": {"wear": amount}}} if form == BTHumanoids.Form.ROBOT else {"fatigue": amount, "effort": .52}
			if not body.call("set_condition", state):
				fail(body.last_error)
				return {}
		times.generate_bodies_us += Time.get_ticks_usec() - start
		if not body:
			fail("Could not generate person %d" % i)
			return {}
		# Fill depth bands before adding columns. A small stagger exposes
		# distant silhouettes in the gaps between the closest figures.
		var column := i / DEPTHS.size()
		var band := (i % DEPTHS.size() + column * 3) % DEPTHS.size()
		var depth: float = DEPTHS[band]
		var columns := ceili(float(count) / DEPTHS.size())
		var x := (column - (columns - 1.) * .5) * .182 + (band % 3 - 1) * .044
		if count == 8:
			x = ((i * 3) % 8 - 3.5) * .182
		if count == 1:
			x = 0.
		body.position = Vector3(depth * x, 0., -depth)
		body.rotation.y = PI + .19 * sin(float(i) * 1.73)
		start = Time.get_ticks_usec()
		actors.add_child(body)
		body.set_detail(detail_setting())
		# sample() advances the pose and camera selection once per frame.
		body.set_process(false)
		times.enter_tree_us += Time.get_ticks_usec() - start
		bodies.append(body)
		var head: Node3D
		if face_generator:
			start = Time.get_ticks_usec()
			if form == BTHumanoids.Form.HUMAN:
				head = face_generator.generate_portrait(person)
			else:
				head = face_generator.generate_head(person, form)
			times.generate_heads_us += Time.get_ticks_usec() - start
			if not head:
				fail("Could not generate portrait %d" % i)
				return {}
			if not head.has_method("pause") or not head.has_method("sample_at"):
				head.free()
				fail("Use the workshop's pinned BTFaces revision when measuring animated heads.")
				return {}
			# Loading a previously unseen portrait mesh can stall a camera pan.
			# Keep that cost in the loading report, outside steady playback.
			if not flags.cold and head.has_method("prewarm_levels"):
				start = Time.get_ticks_usec()
				head.prewarm_levels()
				times.prewarm_heads_us += Time.get_ticks_usec() - start
			start = Time.get_ticks_usec()
			if not body.attach_head(head, .91 if form == BTHumanoids.Form.HUMAN else 1.):
				head.free()
				fail("Could not attach portrait %d" % i)
				return {}
			head.pause()
			if form == BTHumanoids.Form.HUMAN:
				body.skin_color = head.get("skin_color")
			times.attach_heads_us += Time.get_ticks_usec() - start
		if flags.outfit != "base":
			start = Time.get_ticks_usec()
			body.dress(flags.outfit)
			times.dress_us += Time.get_ticks_usec() - start
		heads.append(head)
		var prop: Node3D
		start = Time.get_ticks_usec()
		if flags.gangway:
			var course: RefCounted = gangway.new(body.rig, true, true, true)
			if not course.plan.supports or not body.follow(course.plan):
				example_case.free()
				var reason: String = body.last_error if course.plan.supports else course.plan.last_error
				fail("Could not attach a gangway plan to person %d. %s" % [i, reason])
				return {}
			courses.append(course)
		elif flags.mixed:
			# Stagger a shared repertoire across depth bands. Root motion
			# stays in place so framing matches the two-cycle benchmark.
			body.follow(Route.build(body.rig))
		if action_is_lift(i, count) or flags.mixed or flags.gangway:
			if not body.activity:
				body.lift()
			prop = example_case.duplicate() as Node3D
			prop.scale = Vector3.ONE * (body.rig.height / 1.74)
			prop.rotation = body.rotation + Vector3.UP * PI
			actors.add_child(prop)
			prop.show()
		else:
			body.walk()
		body.playing = false
		times.select_action_us += Time.get_ticks_usec() - start
		props.append(prop)
	example_case.free()
	return times


func sample(t: float) -> void:
	for i in bodies.size():
		var body := bodies[i]
		var period := body.activity.duration if body.activity else (4. if props[i] else body.rig.period)
		var time := t + fposmod(.618033988749895 * i, 1.) * period
		if flags.gangway:
			var course := courses[i]
			# Short trials still sample the split stance for the first actor.
			var elapsed := fposmod(time + maxf(0., course.marks.get("seam", 0.) - .15), period)
			body.seek_time(elapsed)
			var case_frame: Transform3D = course.case_at(elapsed, body.pose)
			case_frame = body.transform * body.displacement.affine_inverse() * case_frame
			var unit := body.rig.height / 1.74
			props[i].transform = case_frame.scaled_local(Vector3.ONE * unit)
		elif flags.mixed:
			body.seek_time(fposmod(time, period))
			props[i].visible = body.pose.has_prop
		else:
			body.seek(time / period)
		if heads[i]:
			heads[i].sample_at(time)
		if not flags.gangway and props[i] and props[i].visible:
			props[i].position = body.figure.to_global(body.pose.box)


func draw() -> void:
	if headless:
		await process_frame
	else:
		await RenderingServer.frame_post_draw


func statistics(values: Array, frame_info: Array) -> Dictionary:
	var sorted := values.duplicate()
	sorted.sort()
	var center := sorted.size() / 2
	var worst := values.find(sorted.back())
	return {
		"median": (sorted[center] + sorted[center - 1]) * .5 if sorted.size() % 2 == 0 else sorted[center],
		"p95": sorted[ceili(sorted.size() * .95) - 1],
		"worst": sorted.back(),
		"worst_frame": worst,
		"worst_frame_values": frame_info[worst]
	}


func view_state() -> Array:
	var info := [0, 0, 0, 0]
	for body in bodies:
		if camera.is_position_in_frustum(body.global_position + Vector3.UP * body.rig.height * .5):
			info[0] += 1
			match body.active_detail:
				BTHumanoids.Detail.CLOSE:
					info[1] += 1
				BTHumanoids.Detail.MEDIUM:
					info[2] += 1
				BTHumanoids.Detail.FAR:
					info[3] += 1
	return info


func render_info() -> Array:
	if headless:
		return [null, null, null, null]
	var rid := root.get_viewport_rid()
	var cpu := RenderingServer.viewport_get_measured_render_time_cpu(rid)
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(rid)
	return [
		cpu if cpu > 0. else null,
		gpu if gpu > 0. else null,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	]


func measure(pan: bool) -> Dictionary:
	var trace := []
	var frame_times := []
	var action_times := []
	var render_cpu := []
	var render_gpu := []
	# Reset pose and camera before each pass, then let the scene settle.
	move_camera(0., false)
	for frame in flags.warmup:
		sample(float(frame) / RATE)
		await draw()
	var last := Time.get_ticks_usec()
	for frame in flags.frames:
		move_camera(float(frame) / maxi(1, flags.frames - 1), pan)
		var start := Time.get_ticks_usec()
		sample(float(frame) / RATE)
		var action := Time.get_ticks_usec() - start
		await draw()
		var stop := Time.get_ticks_usec()
		var wall := stop - last
		last = stop
		var render := render_info()
		trace.append(
			[wall, action, render[0], render[1]] + view_state() + render.slice(2)
			+ [camera.rotation.y, camera.position.z]
		)
		frame_times.append(wall)
		action_times.append(action)
		if render[0] != null:
			render_cpu.append(render[0])
		if render[1] != null:
			render_gpu.append(render[1])
	return {
		"wall_us": statistics(frame_times, trace), "action_us": statistics(action_times, trace),
		# A renderer that returns zero or omits samples may lack timing support.
		"render_cpu_ms": statistics(render_cpu, trace) if render_cpu.size() == trace.size() else null,
		"render_gpu_ms": statistics(render_gpu, trace) if render_gpu.size() == trace.size() else null,
		"trace": trace
	}


func release_crowd() -> void:
	for child in actors.get_children():
		child.free()
	bodies.clear()
	props.clear()
	heads.clear()
	courses.clear()


func settle_memory() -> Dictionary:
	for frame in 5:
		await draw()
	return Lifetime.memory()


func measure_churn() -> Array[Dictionary]:
	var samples: Array[Dictionary] = []
	release_crowd()
	samples.append({"after_release": await settle_memory()})
	for _pass_index in flags.churn:
		var start := Time.get_ticks_usec()
		var timing := spawn(flags.count)
		if timing.is_empty():
			return []
		var spawned := Time.get_ticks_usec()
		sample(0.)
		await draw()
		var first_frame := Time.get_ticks_usec() - spawned
		var live := Lifetime.memory()
		release_crowd()
		samples.append({
			"spawn_us": spawned - start, "spawn_stages_us": timing,
			"first_visible_frame_us": first_frame, "live": live,
			"after_release": await settle_memory()
		})
	return samples


func measure_first_use() -> Dictionary:
	var start := Time.get_ticks_usec()
	var phases := spawn(1)
	if phases.is_empty():
		return {}
	var spawned_at := Time.get_ticks_usec()
	sample(0.)
	var first_pose_at := Time.get_ticks_usec()
	await draw()
	var first_draw := Time.get_ticks_usec() - first_pose_at
	var body := bodies[0]
	var events := []
	for detail in [BTHumanoids.Detail.CLOSE, BTHumanoids.Detail.MEDIUM, BTHumanoids.Detail.FAR]:
		for action: String in (["gangway"] if flags.gangway else ["walk", "lift"]):
			var before := Time.get_ticks_usec()
			body.set_detail(detail)
			match action:
				"gangway":
					sample(.37)
				"lift":
					body.lift()
					body.seek(.37)
				_:
					body.walk()
					body.seek(.37)
			body.playing = false
			var queued := Time.get_ticks_usec()
			await draw()
			events.append({
				"detail": detail, "action": action,
				"update_us": queued - before, "draw_wait_us": Time.get_ticks_usec() - queued
			})
	return {
		"spawn_us": spawned_at - start, "stages_us": phases,
		"first_pose_us": first_pose_at - spawned_at,
		"first_visible_draw_wait_us": first_draw, "events": events
	}


func capture(path: String, trace: Array) -> bool:
	if DirAccess.make_dir_recursive_absolute(path) != OK and not DirAccess.dir_exists_absolute(path):
		return false
	# Same camera, time and phases as the timed pan. File I/O comes after
	# measurement, so one trace index matches one image filename.
	# A completed pan can leave figures in the hysteresis band at a finer
	# level. Recreate the first run's initial selection before replaying it.
	move_camera(0., false)
	for i in bodies.size():
		if heads[i] and heads[i].has_method("set_auto_detail"):
			heads[i].set_auto_detail(null)
		bodies[i].set_detail(detail_setting())
	for frame in flags.warmup:
		sample(float(frame) / RATE)
		await draw()
	for frame in flags.frames:
		move_camera(float(frame) / maxi(1, flags.frames - 1), true)
		sample(float(frame) / RATE)
		await draw()
		if view_state() != trace[frame].slice(4, 8):
			printerr("Replay detail mismatch at frame ", frame)
			return false
		var path_name := path.path_join("%04d.png" % frame)
		if root.get_texture().get_image().save_png(path_name) != OK:
			printerr("Could not save ", path_name)
			return false
	return true


func fail(message: String) -> void:
	printerr(message)
	quit(1)


func run() -> void:
	if not parse_flags():
		fail("Usage: crowd.gd -- [--count 0|1|8|32|64] [--detail auto|close] [--heads] [--mixed|--gangway] [--assemblies [--machines]] "
			+ "[--shared] [--condition] [--outfit NAME] [--width PX] [--runs N] [--frames N] [--warmup N] [--cold|--churn N] [--output FILE] [--capture DIR]")
		return
	build_scene()
	if headless and not flags.capture.is_empty():
		fail("Image capture requires a graphical renderer.")
		return
	if flags.gangway:
		gangway = load("res://examples/gangway/course.gd") as GDScript
		if not gangway or not gangway.can_instantiate():
			fail("The gangway course is unavailable.")
			return
	await draw()
	var loading := Time.get_ticks_usec()
	generator = BTHumanoids.new()
	if flags.heads:
		var faces := load("res://addons/btfaces/bt_faces.gd") as GDScript
		if not faces or not faces.can_instantiate():
			fail("Install BTFaces with tools/setup.py before using --heads.")
			return
		face_generator = faces.new()
	var report := {
		"config": flags.duplicate(),
		"engine": Engine.get_version_info().string, "build": "debug" if OS.is_debug_build() else "release",
		"system": OS.get_name(), "processor": OS.get_processor_name(), "logical_processors": OS.get_processor_count(),
		"display": DisplayServer.get_name(), "headless": headless,
		"render_method": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"vsync_requested": "disabled", "vsync_reported": DisplayServer.window_get_vsync_mode(),
		"camera": {"fov": camera.fov, "height_m": VIEW_HEIGHT, "pitch_rad": VIEW_PITCH,
			"depth_bands_m": DEPTHS, "pan_max_yaw_rad": 1.86, "pan_max_travel_m": 1.4},
		"resolution": [root.size.x, root.size.y] if not headless else null,
		"simulation_hz": RATE, "world": WORLD, "trace_columns": TRACE_COLUMNS,
		"renderer_timing": "Renderer counters can arrive asynchronously. Wall and action times are taken on the main thread.",
		"frustum_count": "Body midpoints in the camera frustum. Some may be overlapped by other bodies.",
		"detail_values": {"close": BTHumanoids.Detail.CLOSE, "medium": BTHumanoids.Detail.MEDIUM, "far": BTHumanoids.Detail.FAR},
		"construct_generators_us": Time.get_ticks_usec() - loading,
	}
	report.initial_memory = Lifetime.memory()
	if flags.cold:
		report.first_use = await measure_first_use()
		if report.first_use.is_empty():
			return
	else:
		if flags.gangway:
			report.route = "Loaded gangway crossing. Terrain meshes are excluded. Each actor follows its own clock."
		elif flags.mixed:
			report.route = Route.TASKS
		else:
			report.walking = flags.count - flags.count / 4
			report.lifting = flags.count / 4
		var started := Time.get_ticks_usec()
		var initial := spawn(flags.count)
		if initial.is_empty():
			return
		report.spawn_us = Time.get_ticks_usec() - started
		report.spawn_stages_us = initial
		var first_frame := Time.get_ticks_usec()
		sample(0.)
		await draw()
		report.first_visible_frame_us = Time.get_ticks_usec() - first_frame
		report.live_memory = Lifetime.memory()
		report.runs = []
		for run_index in flags.runs:
			var all_visible := await measure(false)
			var panning := await measure(true)
			report.runs.append({"all_visible": all_visible, "pan": panning})
			print("Completed crowd run %d/%d" % [run_index + 1, flags.runs])
		if not flags.capture.is_empty() and not await capture(flags.capture, report.runs[0].pan.trace):
			fail("Could not capture the crowd to " + flags.capture)
			return
		if flags.churn:
			report.churn = await measure_churn()
			if report.churn.is_empty():
				return
	release_crowd()
	generator = null
	face_generator = null
	report.after_generator_release = await settle_memory()
	report.peak_static_bytes = OS.get_static_memory_peak_usage()
	var output := JSON.stringify(report, "  ", false)
	if flags.output.is_empty():
		print(output)
	else:
		var file := FileAccess.open(flags.output, FileAccess.WRITE)
		if not file:
			fail("Could not write " + flags.output)
			return
		file.store_string(output + "\n")
		file.close()
	print("Completed crowd")
	quit()
