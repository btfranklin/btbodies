extends SceneTree
## Compare Godot's weighted skeleton and bind-space corrective shapes with the
## human reference. Run on GL Compatibility with -- followed by an output folder.
const Volume := preload("joint_volume.gd")
const Renderer := preload("res://addons/bthumanoids/human/renderer.gd")
const Binding := Renderer.Binding
const Model := Binding.Model
const MM := .001
const SIDE := 512
const WIDTH := 256
const PROBE_HEIGHT := 128
const PHASES := [.0, .033, .115, .212, .308, .337, .423, .529, .611, .674, .788, .892, .967]
const LIFT_PHASES := [.0, .073, .086, .149, .213, .279, .369, .433, .5, .802]
const TONE := Color("cd926e")
var output: String
var rig: Model.Motion
var model: Model
var layout: Binding
var bind_pose: Array[Transform3D]
var parents := PackedInt32Array()
var slots := PackedInt32Array()
var weights := PackedFloat32Array()
var shapes: Array[Array] = []
var rest := []
var skeleton := Skeleton3D.new()
var actor := MeshInstance3D.new()
var probe := MeshInstance3D.new()
var hybrid: Renderer
var reference := MeshInstance3D.new()
var camera := Camera3D.new()
var capture := SubViewport.new()
var probe_material := ShaderMaterial.new()
var active := PackedInt32Array()
var report := {}


func _initialize():
	run.call_deferred()


func bone_name(bone: int) -> String:
	if bone < 3:
		return Binding.NAMES[bone]
	var side := "left " if bone < 3 + Binding.SIDE else "right "
	return side + Binding.NAMES[3 + (bone - 3) % Binding.SIDE]


func build_skeleton():
	var pose := rig.walk(.17)
	model.pose(pose, true)
	layout = Binding.new(model)
	bind_pose = Binding.frames(pose)
	parents = PackedInt32Array([1, 2, -1])
	for side in 2:
		var first := 3 + side * Binding.SIDE
		parents.append_array([2, first, first + 1, first + 2, first + 3, 1, first + 5, first + 6])
	for j in Binding.BONES:
		skeleton.add_bone(bone_name(j))
	for j in Binding.BONES:
		skeleton.set_bone_parent(j, parents[j])
		var local := local_frame(bind_pose, j)
		skeleton.set_bone_rest(j, local)
		skeleton.set_bone_pose(j, local)
	var skin := Skin.new()
	for j in Binding.BONES:
		skin.add_bind(j, bind_pose[j].inverse())
	for node in [actor, probe]:
		skeleton.add_child(node)
		node.skeleton = NodePath("..")
		node.skin = skin
	build_weights()
	rest.resize(Mesh.ARRAY_MAX)
	rest[Mesh.ARRAY_VERTEX] = Transform3D.IDENTITY.scaled(Vector3.ONE * MM) * model.points
	rest[Mesh.ARRAY_NORMAL] = model.surface_normals()
	rest[Mesh.ARRAY_INDEX] = model.indices
	rest[Mesh.ARRAY_BONES] = slots
	rest[Mesh.ARRAY_WEIGHTS] = weights
	rest[Mesh.ARRAY_COLOR] = model.colors
	var uv := PackedVector2Array()
	for j in model.points.size():
		uv.append(Vector2(j % WIDTH, j / WIDTH))
	rest[Mesh.ARRAY_TEX_UV] = uv


func local_frame(frames: Array[Transform3D], j: int) -> Transform3D:
	return frames[parents[j]].inverse() * frames[j] if parents[j] >= 0 else frames[j]


# Spread influence across continuous surface edges. Unrelated regions that
# touch during a squat cannot transfer weight across separate triangles.
func build_weights():
	var count := model.points.size()
	var neighbors: Array[PackedInt32Array] = []
	neighbors.resize(count)
	for t in range(0, model.indices.size(), 3):
		for k in 3:
			var a := model.indices[t + k]
			var b := model.indices[t + (k + 1) % 3]
			neighbors[a].append(b)
	var fields: Array[PackedFloat32Array] = []
	for bone in Binding.BONES:
		var field := PackedFloat32Array()
		field.resize(count)
		for j in range(layout.starts[bone], layout.starts[bone + 1]):
			field[j] = 1.
		for step in 12:
			var next := field.duplicate()
			for j in count:
				var sum := 0.
				for k in neighbors[j]:
					sum += field[k]
				if not neighbors[j].is_empty():
					next[j] = .3 * field[j] + .7 * sum / neighbors[j].size()
			field = next
		fields.append(field)
	slots.resize(count * 4)
	weights.resize(count * 4)
	for j in count:
		var offset := j * 4
		for bone in Binding.BONES:
			var val := fields[bone][j]
			for k in 4:
				if val > weights[offset + k]:
					for slot in range(3, k, -1):
						slots[offset + slot] = slots[offset + slot - 1]
						weights[offset + slot] = weights[offset + slot - 1]
					slots[offset + k] = bone
					weights[offset + k] = val
					break
		var total := 0.
		for k in 4:
			total += weights[offset + k]
		for k in 4:
			weights[offset + k] /= total


func build_shapes():
	for index in Binding.WALK + Binding.LIFT:
		var pose := Binding.sample_pose(rig, index)
		var transforms := Binding.frames(pose)
		for j in Binding.BONES:
			transforms[j] = transforms[j] * bind_pose[j].inverse()
		model.pose(pose, true)
		var normals := model.surface_normals()
		var positions := PackedVector3Array()
		var vectors := PackedVector3Array()
		for j in model.points.size():
			var offset := j * 4
			var blended := transforms[slots[offset]] * weights[offset]
			for k in range(1, 4):
				var w := weights[offset + k]
				if w == 0.:
					break
				var other := transforms[slots[offset + k]]
				blended.basis.x += other.basis.x * w
				blended.basis.y += other.basis.y * w
				blended.basis.z += other.basis.z * w
				blended.origin += other.origin * w
			var inverse := blended.affine_inverse()
			positions.append(inverse * (model.points[j] * .001))
			vectors.append((inverse.basis * normals[j]).normalized())
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = positions
		shape[Mesh.ARRAY_NORMAL] = vectors
		shapes.append(shape)


func make_mesh(points: bool) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for i in shapes.size():
		mesh.add_blend_shape("key_%02d" % i)
	var arrays := rest.duplicate()
	if points:
		arrays[Mesh.ARRAY_INDEX] = null
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS if points else Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
	return mesh


func set_pose(phase: float, lift: bool, correct := true):
	var pose := rig.lift(phase) if lift else rig.walk(phase)
	var frames := Binding.frames(pose)
	for j in frames.size():
		skeleton.set_bone_pose(j, local_frame(frames, j))
	var at := Binding.coordinates(phase, lift)
	var keys := Binding.keys(at)
	var blend := Binding.weights(at)
	for j in active:
		actor.set_blend_shape_value(j, 0.)
		if probe.visible:
			probe.set_blend_shape_value(j, 0.)
	active.clear()
	if correct:
		var merged := {}
		for i in 4:
			merged[keys[i]] = merged.get(keys[i], 0.) + blend[i]
		for j in merged:
			actor.set_blend_shape_value(j, merged[j])
			if probe.visible:
				probe.set_blend_shape_value(j, merged[j])
			active.append(j)


func stage():
	root.content_scale_size = Vector2i(SIDE, SIDE)
	root.size = root.content_scale_size
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("1b2c3f")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("dce5ff")
	environment.ambient_light_energy = .54
	camera.environment = environment
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.08
	camera.position = Vector3(1.7, 1.1, 2.6)
	camera.look_at_from_position(camera.position, Vector3(0,.86,0))
	root.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-36, -33, 0)
	light.light_energy = 1.12
	root.add_child(light)
	root.add_child(skeleton)
	root.add_child(reference)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = .74
	actor.material_override = material
	reference.material_override = material
	reference.scale = Vector3.ONE * .001
	reference.hide()
	# One point per vertex and one texel per point. The point-cloud draw uses
	# the actual renderer's blend and skin state. Read positions at 16-bit
	# precision over a 4 m interval in three axis passes.
	capture.size = Vector2i(WIDTH, PROBE_HEIGHT)
	capture.msaa_3d = Viewport.MSAA_DISABLED
	capture.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(capture)
	var reader := Camera3D.new()
	reader.transform = camera.transform
	reader.projection = camera.projection
	reader.size = camera.size
	reader.cull_mask = 2
	capture.add_child(reader)
	camera.cull_mask = 1
	probe.layers = 2
	probe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec3 axis;
varying float value;
void vertex(){
	value = clamp(dot(VERTEX, axis) / 4. + .5, 0., 1.);
	vec2 uv = (UV + vec2(.5)) / vec2(256., 128.);
	POSITION = vec4(uv * 2. - 1., 0., 1.);
	POINT_SIZE = 1.;
}
void fragment(){
	float q = floor(value * 65535. + .5);
	ALBEDO = vec3(floor(q / 256.), mod(q, 256.), 217.) / 255.;
}
"""
	probe_material.shader = shader
	probe.material_override = probe_material


func read_vertices() -> PackedVector3Array:
	var points := PackedVector3Array()
	points.resize(model.points.size())
	for axis in 3:
		var direction := Vector3.ZERO
		direction[axis] = 1.
		probe_material.set_shader_parameter("axis", direction)
		capture.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var image := capture.get_texture().get_image()
		var inverted := image.get_pixel(0, 0).b8 != 217
		if inverted and image.get_pixel(0, PROBE_HEIGHT - 1).b8 != 217:
			return PackedVector3Array()
		for i in points.size():
			var row := i / WIDTH
			if inverted:
				row = PROBE_HEIGHT - 1 - row
			var pixel := image.get_pixel(i % WIDTH, row)
			if absi(pixel.b8 - 217) > 1:
				return PackedVector3Array()
			points[i][axis] = (float(pixel.r8 * 256 + pixel.g8) / 65535. - .5) * 4000.
	return points


func assess(correct: bool) -> Dictionary:
	var volume := {}
	var regions := {}
	var contact := {"grip error": 0., "planted clearance": 0., "floor penetration": 0.}
	for lift in [false, true]:
		for phase in (LIFT_PHASES if lift else PHASES):
			var pose := rig.lift(phase) if lift else rig.walk(phase)
			model.pose(pose, true)
			set_pose(phase, lift, correct)
			var actual := await read_vertices()
			if actual.is_empty():
				push_error("Could not decode skeletal vertex positions.")
				return {}
			for side in 2:
				var thigh := 3 + side * Binding.SIDE
				for joint in ["knee", "elbow"]:
					var ring := layout.starts[thigh + (1 if joint == "knee" else 6)]
					var expected := Volume.measure(model.points, ring)
					var measured := Volume.measure(actual, ring)
					var error := 100. * absf(measured - expected) / expected
					var key: String = ("lift " if lift else "walk ") + joint
					if not volume.has(key) or error > volume[key].percent:
						volume[key] = {"percent": error, "side": side, "phase": phase,
							"reference_ml": expected / 1000., "measured_ml": measured / 1000.}
				var lowest := INF
				for id in range(model.soles[side].x, model.soles[side].y):
					lowest = minf(lowest, actual[id].y)
				register_worst(contact, "floor penetration", -lowest, lift, side, phase)
				if lift or fposmod(phase + side * .5, 1.) <= .6:
					register_worst(contact, "planted clearance", lowest, lift, side, phase)
				if lift:
					var distance := INF
					for id in range(model.palms[side].x, model.palms[side].y):
						var local: Vector3 = (actual[id] - pose.sides[side].hand * 1000.) / model.unit
						if absf(local.z) < Model.Grip.HALF_LENGTH:
							distance = minf(distance, Vector2(local.x, local.y).length())
					register_worst(contact, "grip error", absf(distance - Model.Grip.RADIUS), lift, side, phase)
			for bone in Binding.BONES:
				var key := ("lift " if lift else "walk ") + bone_name(bone)
				var metric: Dictionary = regions.get(key, {"samples":0, "sum_squared":0., "max_mm":0.})
				for id in range(layout.starts[bone], layout.starts[bone+1]):
					var delta := actual[id].distance_to(model.points[id])
					metric.samples += 1
					metric.sum_squared += delta * delta
					if delta > metric.max_mm:
						metric.max_mm = delta
						metric.worst = [phase, id]
				regions[key] = metric
	for metric in regions.values():
		metric.rms_mm = sqrt(metric.sum_squared / metric.samples)
		metric.erase("sum_squared")
	return {"regions": regions, "contacts_mm": contact, "joint_volume": volume}


func register_worst(metrics: Dictionary, key: String, value: float, lift: bool, side: int, phase: float):
	if value > metrics[key]:
		metrics[key] = value
		metrics[key + " pose"] = ["lift" if lift else "walk", side, phase]


func benchmark(use_hybrid: bool, frames: int) -> Dictionary:
	hybrid.visible = use_hybrid
	actor.visible = not use_hybrid
	probe.visible = false
	var action := []
	var wall := []
	var times := []
	var last := Time.get_ticks_usec()
	for i in frames + 60:
		var seconds := float(i) / 60.
		var lift := (i / 120) % 2 == 1
		var phase := fposmod(seconds / (4. if lift else rig.period), 1.)
		var start := Time.get_ticks_usec()
		if use_hybrid:
			hybrid.apply(rig.lift(phase) if lift else rig.walk(phase), phase, false, 1.)
		else:
			set_pose(phase, lift)
		var submit := Time.get_ticks_usec() - start
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i >= 60:
			wall.append(now - last)
			action.append(submit)
			times.append([i, lift, phase])
		last = now
	return {"wall_us": statistics(wall,times), "update_us":statistics(action,times)}


func statistics(samples: Array, times: Array) -> Dictionary:
	var ordered := samples.duplicate()
	ordered.sort()
	return {"median":ordered[ordered.size()/2], "p95":ordered[ceili(.95*ordered.size())-1],
		"worst":ordered[-1], "worst_sample":times[samples.find(ordered[-1])]}


func render_examples() -> bool:
	probe.hide()
	for lift in [false, true]:
		var phase := .18 if lift else .32
		var pose := rig.lift(phase) if lift else rig.walk(phase)
		model.pose(pose, true)
		reference.mesh = model.mesh()
		hybrid.apply(pose, phase, false, 1.)
		for view in ["cpu", "linear", "corrected", "hybrid"]:
			reference.visible = view == "cpu"
			actor.visible = view in ["linear", "corrected"]
			hybrid.visible = view == "hybrid"
			set_pose(phase, lift, view != "linear")
			await RenderingServer.frame_post_draw
			var name: String = ("lift-" if lift else "walk-") + view + ".png"
			if root.get_texture().get_image().save_png(output.path_join(name)) != OK:
				return false
	reference.hide()
	return true


func run():
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Pass an output directory on a graphical display.")
		quit(1)
		return
	output = args[0]
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		printerr("Cannot create ", output)
		quit(1)
		return
	if args.size() > 2 or (args.size() == 2 and (not args[1].is_valid_int() or args[1].to_int() < 1)):
		printerr("Pass an output directory and optionally the number of timed frames per run.")
		quit(1)
		return
	var frames := args[1].to_int() if args.size() > 1 else 600
	var runs := 1 if frames < 600 else 3
	rig = Model.Motion.new(Seedpath.create(2857927792).child("person","port/00"),0)
	stage()
	var start := Time.get_ticks_usec()
	model = Model.new(rig, TONE)
	build_skeleton()
	build_shapes()
	actor.mesh = make_mesh(false)
	var skeleton_us := Time.get_ticks_usec() - start
	probe.mesh = make_mesh(true)
	var counts := [model.points.size(), model.indices.size()/3]

	await RenderingServer.frame_post_draw
	start = Time.get_ticks_usec()
	hybrid = Renderer.new(Renderer.Geometry.new(Renderer.Bake.new(rig)),1.)
	root.add_child(hybrid)
	hybrid.set_tone(TONE)
	hybrid.neck.hide()
	var hybrid_us := Time.get_ticks_usec() - start
	hybrid.hide()
	report = {"engine": Engine.get_version_info().string,"renderer":RenderingServer.get_video_adapter_name(),
		"world":2857927792,"identity":"port/00","build":"Balanced","vertices":counts[0],"triangles":counts[1],
		"native_shape_vector_bytes": shapes.size() * counts[0] * 24,
		"native_blend_mode": "normalized", "skin": "19 transforms, four normalized slots, joint hierarchy",
		"timing": "60 Hz fixed simulation. Steady one visible body, walk and lift. Wall includes drawing and shared-machine scheduling.",
		"cpu": OS.get_processor_name(), "threads": OS.get_environment("LP_NUM_THREADS"),
		"display": DisplayServer.get_name(), "vsync": DisplayServer.window_get_vsync_mode(),
		"position_readback_step_mm":4000. / 65535., "walk_keys":Binding.WALK,"lift_keys":Binding.LIFT,"warmup":60,"frames":frames,"resolution":[SIDE,SIDE],
		"native_prepare_us":skeleton_us,"hybrid_prepare_us":hybrid_us, "runs":[], "walk_samples":PHASES, "lift_samples":LIFT_PHASES}
	report.linear = await assess(false)
	report.corrected = await assess(true)
	if not await render_examples() or report.corrected.is_empty() or report.linear.is_empty():
		quit(1)
		return
	for i in runs:
		var result := {}
		for method in (["native","hybrid"] if i%2==0 else ["hybrid","native"]):
			result[method] = await benchmark(method=="hybrid",frames)
		report.runs.append(result)
		print("Completed timing run ", i+1)
	var file := FileAccess.open(output.path_join("skeletal.json"),FileAccess.WRITE)
	if not file:
		printerr("Cannot write skeletal.json")
		quit(1)
		return
	file.store_string(JSON.stringify(report, "  ", false) + "\n")
	file.close()
	print("Completed skeletal trial")
	quit()
