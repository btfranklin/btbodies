extends SceneTree
## Time the CPU work of one assembled body with no scene draws or capture.
## Use GL Compatibility for mesh submission costs. Headless is a smoke test.
const WORLD := 2857927792
const PERSON := "port/00"
const SAMPLE_RATE := 60.
const STAGES := ["pose", "deformation", "normals", "mesh_submission", "total"]


class ProfiledBody extends "res://addons/bthumanoids/human/body.gd":
	var collect_regions := true
	var regions := {}
	var normal_us := 0
	var submission_us := 0

	func torso(body: Dictionary):
		var first_vertex := points.size()
		var first_index := indices.size()
		super(body)
		record_region("Torso", first_vertex, first_index)

	func lower_limb(
		body: Dictionary, limb: Dictionary, mirror: Vector3, last: PackedInt32Array, correct: bool
	):
		var first_vertex := points.size()
		var first_index := indices.size()
		super(body, limb, mirror, last, correct)
		record_region(
			"Left leg and foot" if mirror.x < 0. else "Right leg and foot",
			first_vertex, first_index
		)

	func upper_limb(
		body: Dictionary, limb: Dictionary, mirror: Vector3, last: PackedInt32Array, correct: bool
	):
		var first_vertex := points.size()
		var first_index := indices.size()
		super(body, limb, mirror, last, correct)
		record_region(
			"Left arm and hand" if mirror.x < 0. else "Right arm and hand",
			first_vertex, first_index
		)

	func record_region(region: String, first_vertex: int, first_index: int):
		if collect_regions:
			regions[region] = {
				"vertices": points.size() - first_vertex,
				"triangles": (indices.size() - first_index) / 3,
			}

	# Match Skin.mesh() and bracket the normal pass and mesh submission.
	# verify_mesh() compares the result with the ordinary study path.
	func mesh() -> ArrayMesh:
		var start := Time.get_ticks_usec()
		var normals := PackedVector3Array()
		normals.resize(points.size())
		for i in range(0, indices.size(), 3):
			var a := indices[i]
			var b := indices[i + 1]
			var c := indices[i + 2]
			var normal := (points[c] - points[a]).cross(points[b] - points[a])
			normals[a] += normal
			normals[b] += normal
			normals[c] += normal
		for i in points.size():
			normals[i] = normals[i].normalized()
		var submit := Time.get_ticks_usec()
		normal_us = submit - start
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = indices
		var result := ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		submission_us = Time.get_ticks_usec() - submit
		return result

	func verify_mesh() -> bool:
		return super.mesh().surface_get_arrays(0) == mesh().surface_get_arrays(0)


func _initialize():
	run.call_deferred()


func time_frame(
	model: ProfiledBody, target: MeshInstance3D, action: String, phase: float, correct: bool
) -> Array[int]:
	var start := Time.get_ticks_usec()
	var pose := model.rig.walk(phase) if action == "walk" else model.rig.lift(phase)
	var solved := Time.get_ticks_usec()
	model.pose(pose, correct)
	var deformed := Time.get_ticks_usec()
	target.mesh = model.mesh()
	var end := Time.get_ticks_usec()
	return [solved - start, deformed - solved, model.normal_us, model.submission_us, end - start]


func summarize(samples: Array, period: float) -> Dictionary:
	var summary := {}
	for i in STAGES.size():
		var measurements := PackedInt64Array()
		var worst_frame := 0
		for frame in samples.size():
			measurements.append(samples[frame][i])
			if measurements[frame] > measurements[worst_frame]:
				worst_frame = frame
		measurements.sort()
		var midpoint := measurements.size() / 2
		var median_us := float(measurements[midpoint])
		if measurements.size() % 2 == 0:
			median_us = 0.5 * (measurements[midpoint - 1] + measurements[midpoint])
		var seconds := worst_frame / SAMPLE_RATE
		summary[STAGES[i]] = {
			"median_us": median_us,
			"p95_us": measurements[ceili(0.95 * measurements.size()) - 1],
			"worst_us": measurements[-1],
			"worst_frame": {
				"sample": worst_frame, "seconds": seconds, "phase": fposmod(seconds / period, 1.)
			},
		}
	return summary


func stage_values(values: Array[int]) -> Dictionary:
	var result := {}
	for i in STAGES.size():
		result[STAGES[i] + "_us"] = values[i]
	return result


func options() -> Dictionary:
	var config := {"runs": 3, "frames": 600, "warmup": 60, "correct": true}
	var args := OS.get_cmdline_user_args()
	var index := 0
	while index < args.size():
		var arg := args[index]
		index += 1
		if arg == "--standard":
			config.correct = false
		elif arg in ["--runs", "--frames", "--warmup"]:
			if index >= args.size() or not args[index].is_valid_int() or int(args[index]) < 1:
				return {}
			config[arg.trim_prefix("--")] = int(args[index])
			index += 1
		else:
			return {}
	return config


func run():
	var config := options()
	if config.is_empty():
		printerr("Usage: profile_body.gd -- [--runs N] [--frames N] [--warmup N] [--standard]")
		quit(1)
		return
	var dummy := DisplayServer.get_name() == "headless"
	var target := MeshInstance3D.new()
	var report := {
		"engine": Engine.get_version_info().string,
		"system": OS.get_name(),
		"processor": OS.get_processor_name(),
		"logical_processors": OS.get_processor_count(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"display": DisplayServer.get_name(),
		"world": WORLD,
		"person": PERSON,
		"build": "Balanced",
		"pelvis": "Generated",
		"config": config,
		"sample_rate": SAMPLE_RATE,
		"runs": [],
	}
	for i in config.runs:
		target.mesh = null
		var start := Time.get_ticks_usec()
		var person := Seedpath.create(WORLD).child("person", PERSON)
		var rig := BTHumanoids.Motion.new(person, BTHumanoids.Build.BALANCED)
		var model := ProfiledBody.new(rig, Color("ce8862"))
		var generation_us := Time.get_ticks_usec() - start
		var first_walk := time_frame(model, target, "walk", 0., config.correct)
		var counts := {
			"vertices": model.points.size(),
			"triangles": model.indices.size() / 3,
			"regions": model.regions,
		}
		model.collect_regions = false
		var run_result := {
			"generation_us": generation_us,
			"first_walk": stage_values(first_walk),
			"mesh": counts,
		}
		for action in ["walk", "lift"]:
			if action == "lift":
				run_result.first_lift = stage_values(time_frame(model, target, action, 0., config.correct))
			var period := rig.period if action == "walk" else 4.
			for frame in config.warmup:
				time_frame(model, target, action, frame / SAMPLE_RATE / period, config.correct)
			var samples := []
			for frame in config.frames:
				samples.append(time_frame(model, target, action, frame / SAMPLE_RATE / period, config.correct))
			run_result[action] = summarize(samples, period)
		# Dummy rendering cannot read back mesh arrays.
		if not dummy and not model.verify_mesh():
			target.free()
			printerr("Profiled mesh differs from the body study")
			quit(1)
			return
		report.runs.append(run_result)
	target.free()
	print(JSON.stringify(report, "  ", false))
	quit()
