extends SceneTree
## Follow one clothed actor with two cameras. Both viewports share the same pose.
const Supports := preload("res://examples/supports.gd")
const FRAMES := 96
const POSES := ["neutral", "smile", "suspicion", "concern"]
const SIZE := Vector2i(320, 540)
var generator := BTHumanoids.new()
var faces := BTFaces.new()
var person := Seedpath.create(2857927792).child("person", "port/09")
var worst := 0.


func _initialize() -> void:
	run.call_deferred()


func camera(world: World3D) -> Camera3D:
	var view := SubViewport.new()
	view.size = SIZE
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.world_3d = world
	view.msaa_3d = Viewport.MSAA_2X
	root.add_child(view)
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color("202b38")
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color("dce5ff")
	cam.environment.ambient_light_energy = .52
	return cam


func actor(age: int, out: String, preview: bool, expressions: bool) -> void:
	var world := World3D.new()
	var far := camera(world)
	var near := camera(world)
	var stage := Supports.new()
	var body := generator.generate_body(person, BTHumanoids.Form.HUMAN, BTHumanoids.Build.GENERATED,
			BTHumanoids.Pelvis.GENERATED, {"age_years": float(age)})
	var edits := BTFaces.Controls.new()
	edits.age_years = age
	var head := faces.generate_portrait(person, edits)
	var scene := far.get_viewport()
	# The close camera determines portrait detail in both views.
	near.get_viewport().add_child(body)
	scene.add_child(stage)
	for main in [true, false]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-35, 135, 0) if main else Vector3(-20, -42, 0)
		light.light_energy = 1.05 if main else .65
		scene.add_child(light)
	body.set_detail(BTHumanoids.Detail.CLOSE)
	body.skin_color = head.skin_color
	assert(body.dress("fitted"))
	assert(body.attach_head(head, .91))
	var unit := body.rig.height / 1.74
	var action := BTHumanoids.Activity.new(body.rig)
	assert(action.turn(deg_to_rad(76.)))
	var pivot := action.duration
	var target := action.end_frame.translated_local(Vector3(0., .43, -.445) * unit)
	assert(action.pick_up(target))
	assert(action.place(target))
	assert(body.follow(action))
	body.playing = false
	stage.setup(action)
	# Keep the stand and the case in place during the approach.
	body.seek_time(pivot + .001)
	stage.update_pose(body)
	for i in (POSES.size() if expressions else FRAMES):
		var t := pivot * i / 24. if i < 24 else lerpf(pivot, action.duration, (i - 24.) / (FRAMES - 25.))
		body.seek_time(0. if expressions else t)
		body.transform = body.displacement
		if expressions:
			assert(head.set_detail(0))
			assert(head.set_pose(POSES[i]))
		else:
			head.sample_at(t)
		if body.pose.has_prop:
			stage.crate.transform = body.prop_transform.rotated_local(Vector3.UP, PI)
		assert(not body.figure.show_upper_neck)
		var join := BTHumanoids.HeadAttachment.collar(body.pose)
		var expected := join.rotated_local(Vector3.UP, PI)
		var actual := head.transform * head._collar
		var radii := BTHumanoids.HeadAttachment.RADII * unit * float(body.pose.get("neck_scale", 1.))
		for j in 12:
			var a := TAU * j / 12.
			var local := Vector3(cos(a), 0., sin(a))
			var edge := actual * (local * Vector3(head._radii.x, 0., head._radii.y))
			var rim := expected * (local * Vector3(radii.x, 0., radii.y))
			worst = maxf(worst, 1000. * edge.distance_to(rim))
		if preview and not expressions and i not in [0, 23, 38, 60, 95]:
			continue
		var frame := Basis(Vector3.UP, PI + .16) * Basis(Vector3.RIGHT, -.065)
		far.size = 2.14
		far.transform = Transform3D(frame, Vector3(-.127, .964, 0.) + frame.z * 4.)
		near.size = .36 if expressions else .72
		var focus := head.global_position + Vector3.DOWN * (.04 if expressions else .095)
		near.transform = Transform3D(frame, focus + frame.z * 4.)
		await RenderingServer.frame_post_draw
		var image := Image.create_empty(SIZE.x * 2, SIZE.y, false, Image.FORMAT_RGB8)
		for j in 2:
			var snapshot: Image = [far, near][j].get_viewport().get_texture().get_image()
			snapshot.convert(Image.FORMAT_RGB8)
			image.blit_rect(snapshot, Rect2i(Vector2i.ZERO, SIZE), Vector2i(j * SIZE.x, 0))
		assert(image.save_png(out.path_join("%02d-%03d.png" % [age, i])) == OK)
	scene.free()
	near.get_viewport().free()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	assert(DirAccess.make_dir_recursive_absolute(args[0]) == OK)
	var expressions := "--expressions" in args
	for age in ([70] if expressions else [25, 85]):
		await actor(age, args[0], "--preview" in args, expressions)
	print("Maximum collar rim separation %.6f mm" % worst)
	assert(worst < .01)
	quit()
