extends SceneTree
## On a graphical display pass OUTPUT REVISION baseline|movement MODE [frames] [first frame].
const Route := preload("res://tools/movement_route.gd")
const Stage := preload("res://examples/workshop/stage.gd")
const WORLD := 2857927792
const FPS := 24
const DURATION := 30.
const CELL := Vector2(1.68, 2.18)
const GRID := Vector2i(1000, 1298)
const STILL := Vector2i(392, 506)
const MODES := ["stills", "cast", "fixed", "blind", "side", "rear", "directed", "walk-phase", "walk-elapsed"]
var generator := BTHumanoids.new()
var faces := BTFaces.new()
var people := Seedpath.create(WORLD).child("person")
var viewport := SubViewport.new()
var camera := Camera3D.new()
var actors: Array[Actor] = []
var output: String
var revision: String
var baseline: bool
var mode: String
var blind: bool
var first_frame := 0


class Actor:
	var body: BTHumanoids.Body
	var plan: BTHumanoids.Activity
	var stage: Node3D
	var crate: Stage
	var center := Vector3.ZERO
	var preferences := {}


func _initialize():
	run.call_deferred()


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() < 4 or args[2] not in ["baseline", "movement"] or args[3] not in MODES:
		printerr("Pass OUTPUT REVISION baseline|movement MODE [frame count] [first frame] after --.")
		viewport.free()
		camera.free()
		quit(1)
		return
	revision = args[1]
	baseline = args[2] == "baseline"
	mode = args[3]
	blind = mode in ["blind", "side", "rear", "directed"]
	output = args[0].path_join(mode)
	DirAccess.make_dir_recursive_absolute(output)
	var default_frames := 72 if mode.begins_with("walk-") else roundi(DURATION * FPS)
	var frames := clampi(int(args[4]), 1, default_frames) if args.size() > 4 else default_frames
	first_frame = maxi(0, int(args[5])) if args.size() > 5 else 0
	setup_display()
	var success: bool
	if mode == "stills":
		success = await stills(frames)
	else:
		success = await film(frames)
	quit(0 if success else 1)


func setup_display():
	var extent := STILL if mode == "stills" else GRID
	if mode == "directed":
		extent.y = roundi(float(GRID.y) / 5.)
	root.content_scale_size = extent
	root.size = extent
	var background := ColorRect.new()
	background.size = extent
	background.color = Color("1b2a39")
	root.add_child(background)
	viewport.size = extent
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_2X if mode == "stills" else Viewport.MSAA_DISABLED
	root.add_child(viewport)
	viewport.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = CELL.y if mode == "directed" else 5. * CELL.y
	camera.position.z = 12.
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("dce5ff")
	environment.ambient_light_energy = .58
	camera.environment = environment
	lamp(Vector3(-32, -28, 0), Color("fff0dc"), 1.2)
	lamp(Vector3(-15, 139, 0), Color("9cccf5"), .78)
	var screen := TextureRect.new()
	screen.texture = viewport.get_texture()
	screen.size = extent
	if blind:
		var shader := Shader.new()
		shader.code = """shader_type canvas_item;
			void fragment() {
				COLOR = vec4(vec3(0.83, 0.89, 0.94), texture(TEXTURE, UV).a);
			}"""
		var silhouette := ShaderMaterial.new()
		silhouette.shader = shader
		screen.material = silhouette
	root.add_child(screen)


func lamp(angles: Vector3, tone: Color, energy: float):
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = tone
	light.light_energy = energy
	camera.add_child(light)


func create_actor(index: int, fixed: bool, with_route: bool) -> Actor:
	var actor := Actor.new()
	var identity := people.child("port/11" if fixed else "port/%02d" % index)
	var build := BTHumanoids.Build.BALANCED if fixed else BTHumanoids.Build.GENERATED
	if baseline:
		actor.body = generator.generate_body(identity, BTHumanoids.Form.HUMAN, build)
	else:
		var profile = load("res://addons/bthumanoids/movement.gd")
		if mode == "directed":
			actor.preferences = profile.PRESETS[["Neutral", "Military", "Practiced", "Relaxed"][index]]
		else:
			actor.preferences = profile.new(people.child("port/%02d" % index)).values
		# Activity skin uses the same static corrections for all movements.
		# Reuse the fixed body's geometry only in route captures. Cycle captures
		# still bake corrections for the requested walk timing.
		if fixed and with_route:
			actor.body = generator.generate_body(identity, BTHumanoids.Form.HUMAN, build)
			var movement = profile.new(identity, actor.preferences)
			var prior = actor.body.rig.get("movement")
			actor.body.rig.period *= float(movement.tempo) / float(prior.tempo)
			actor.body.rig.set("movement", movement)
		else:
			actor.body = generator.call("generate", identity, BTHumanoids.Form.HUMAN, build,
				BTHumanoids.Pelvis.GENERATED, {}, actor.preferences)
	if not actor.body:
		printerr("Could not generate actor ", index)
		return null
	actor.stage = Node3D.new()
	viewport.add_child(actor.stage)
	actor.stage.add_child(actor.body)
	actor.body.set_detail(BTHumanoids.Detail.CLOSE if mode == "stills" else BTHumanoids.Detail.FAR)
	var head := faces.generate_portrait(identity, null, 1 if mode == "stills" else 2)
	actor.body.skin_color = head.skin_color
	head.set_pose("resting")
	head.sample_at(.16)
	if not actor.body.attach_head(head, .91) or not actor.body.dress("coat"):
		printerr("Could not dress actor ", index, ": ", actor.body.last_error)
		actor.stage.free()
		return null
	actor.body.playing = false
	actor.crate = Stage.new()
	actor.stage.add_child(actor.crate)
	actor.crate.scale_unit = actor.body.rig.height / 1.74
	actor.crate.draw_case(Vector3.ZERO, actor.crate.scale_unit)
	actor.crate.hide()
	if with_route:
		actor.plan = Route.build(actor.body.rig)
		if not actor.body.follow(actor.plan):
			printerr(actor.body.last_error)
			actor.stage.free()
			return null
		actor.body.playing = false
	return actor



func position_actor(actor: Actor, yaw: float, contact := ""):
	var body := actor.body
	var pivot := Basis(Vector3.UP, PI + yaw) * Basis(Vector3.RIGHT, -.095)
	var target := body.position + Vector3(0., body.rig.height * .51, 0.)
	if mode == "stills":
		target = body.position + Vector3(0., .98, 0.)
		camera.size = 2.35
		if contact == "feet":
			target = Vector3(0., .16, 0.)
			camera.size = .70
		elif contact == "hands":
			target = body.prop_transform.origin
			camera.size = .71
	var framing := pivot.inverse()
	actor.stage.transform = Transform3D(framing, actor.center - framing * target)


func pose_route(actor: Actor, time: float):
	actor.body.seek_time(time)
	actor.body.transform = actor.body.displacement
	actor.crate.visible = actor.body.pose.has_prop
	if actor.crate.visible:
		actor.crate.transform = actor.body.prop_transform.rotated_local(Vector3.UP, PI)


func pose_cycle(actor: Actor, lifting: bool, phase: float):
	actor.body.lifting = lifting
	actor.body.seek(phase)
	actor.crate.visible = lifting
	if lifting:
		actor.crate.transform = actor.body.prop_transform.rotated_local(Vector3.UP, PI)


func mark(index: int, column: int, row: int):
	var label := Label.new()
	var ratio := float(GRID.y) / camera.size
	label.position = Vector2((column + .07) * CELL.x * ratio, (row + .015) * CELL.y * ratio)
	label.add_theme_color_override("font_color", Color("a6c6d9"))
	label.add_theme_font_size_override("font_size", 12)
	label.text = "port/%02d" % index
	root.add_child(label)


func frame(path: String) -> bool:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not image or image.is_empty() or image.save_jpg(path, .88) != OK:
		printerr("Could not capture ", path)
		return false
	return true


func stills(count: int) -> bool:
	for i in range(first_frame, mini(25, first_frame + count)):
		var actor := create_actor(i, false, false)
		if not actor:
			return false
		pose_cycle(actor, false, .16)
		position_actor(actor, .78)
		if not await frame(output.path_join("%02d-walk.jpg" % i)):
			return false
		pose_cycle(actor, true, .39)
		position_actor(actor, .7)
		if not await frame(output.path_join("%02d-lift.jpg" % i)):
			return false
		if i in [0, 11, 24]:
			position_actor(actor, .89, "hands")
			if not await frame(output.path_join("%02d-hands.jpg" % i)):
				return false
			pose_cycle(actor, false, .04)
			position_actor(actor, 1.15, "feet")
			if not await frame(output.path_join("%02d-feet.jpg" % i)):
				return false
		actor.stage.free()
		print(mode, " ", i)
	write_record([])
	return true


func film(frames: int) -> bool:
	var with_route := not mode.begins_with("walk-")
	var count := 4 if mode == "directed" else 25
	for i in count:
		var actor := create_actor(i, mode != "cast", with_route)
		if not actor:
			return false
		var col := i % 5
		var row := floori(float(i) / 5.)
		actor.center = Vector3((col - (1.5 if mode == "directed" else 2.)) * CELL.x, (0. if mode == "directed" else 2. - row) * CELL.y, 0.)
		actors.append(actor)
		if not blind:
			mark(i, col, row)
	if not await save_film(frames, with_route):
		return false
	if mode == "walk-phase":
		# Reuse the same cast and camera for the real-time comparison.
		mode = "walk-elapsed"
		output = output.get_base_dir().path_join(mode)
		DirAccess.make_dir_recursive_absolute(output)
		return await save_film(frames, false)
	return true


func save_film(frames: int, with_route: bool) -> bool:
	var yaw := 1.57 if mode == "side" else 2.67 if mode == "rear" else .81
	for i in frames:
		var t := (first_frame + i) / float(FPS)
		for actor in actors:
			if with_route:
				pose_route(actor, t)
			else:
				var period := 1. if mode == "walk-phase" else actor.body.motion_duration()
				pose_cycle(actor, false, t / period)
			position_actor(actor, yaw)
		if not await frame(output.path_join("%04d.jpg" % i)):
			return false
		if i % FPS == 0:
			print(mode, " ", i, "/", frames)
	write_record(actors)
	return true


func write_record(cast: Array):
	var entries := []
	for actor in cast:
		var clips := []
		if actor.plan:
			for clip in actor.plan.clips:
				clips.append({"kind": String(clip.kind), "start": clip.start, "seconds": clip.seconds})
		entries.append({"id": actor.body.rig.identity.hex, "preferences": actor.preferences,
			"height": actor.body.rig.height, "period": actor.body.rig.period,
			"route_duration": actor.plan.duration if actor.plan else 0., "clips": clips})
	var result := FileAccess.open(output.path_join("capture.json"), FileAccess.WRITE)
	result.store_string(JSON.stringify({"mode": mode, "revision": revision, "baseline": baseline,
		"world": WORLD, "fps": FPS, "first_frame": first_frame, "renderer": RenderingServer.get_current_rendering_method(),
		"device": RenderingServer.get_video_adapter_name(), "engine": Engine.get_version_info().string,
		"command": OS.get_cmdline_user_args(), "cast": entries}, "\t"))
