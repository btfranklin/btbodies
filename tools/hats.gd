extends "res://tools/collar.gd"
## Capture the field hat during a turn and a separate portrait seek.
const STEPS := 48


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0]
	assert(DirAccess.make_dir_recursive_absolute(folder) == OK)
	var preview := "--preview" in args
	var long_view := "--long" in args
	var age := 35
	var body := generator.generate_body(person, BTHumanoids.Form.HUMAN, BTHumanoids.Build.GENERATED,
			BTHumanoids.Pelvis.GENERATED, {"age_years": float(age)})
	var edits := BTFaces.Controls.new()
	edits.age_years = age
	edits.hair_style = "crop"
	if long_view and BTFaces.STYLES.hair_style.has("wavy"):
		edits.hair_style = "wavy"
		edits.set("hair_length", 1.13)
		edits.set("hair_drop", 1.)
		edits.thinning = 0.
	var head := faces.generate_portrait(person, edits)
	var cam := camera(World3D.new())
	var stage := cam.get_viewport()
	stage.size = Vector2i(460, 860) if long_view else Vector2i(520, 520)
	stage.add_child(body)
	for main in [true, false]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-35, 135, 0) if main else Vector3(-20, -42, 0)
		light.light_energy = 1.05 if main else .65
		stage.add_child(light)
	body.set_detail(BTHumanoids.Detail.CLOSE)
	body.skin_color = head.skin_color
	assert(body.dress("fitted") and body.equip("hat", not long_view))
	assert(body.attach_head(head, .91))
	if long_view:
		body.playing = false
		body.seek(0.)
		cam.size = 2.18
		for index in 4:
			var look := Basis(Vector3.UP, index * PI * .5 + .3)
			cam.transform = Transform3D(look, Vector3.UP * .97 + look.z * 4.)
			await RenderingServer.frame_post_draw
			assert(stage.get_texture().get_image().save_png(folder.path_join("long-%d.png" % index)) == OK)
		stage.free()
		quit()
		return
	var action := BTHumanoids.Activity.new(body.rig)
	assert(action.turn(deg_to_rad(110.)))
	assert(body.follow(action))
	body.playing = false
	var gear := body.wardrobe.accessories
	var marker := head.get_node_or_null("HatAnchor") as Marker3D
	var frame := Basis(Vector3.UP, PI + .15) * Basis(Vector3.RIGHT, -.05)
	for i in STEPS:
		var phase := clampf((i - 6.) / (STEPS - 13.), 0., 1.)
		body.seek_time(phase * action.duration)
		body.transform = body.displacement
		head.sample_at(i * .125)
		assert(gear.crown.visible)
		if marker:
			var expected := head.global_transform * marker.transform
			var offset := expected.origin.distance_to(gear.crown.global_position)
			worst = maxf(worst, 1000. * offset)
			assert(expected.basis.orthonormalized().is_equal_approx(gear.crown.global_basis.orthonormalized()))
		if preview and i not in [0, 17, 27, 47]:
			continue
		cam.size = .57
		cam.transform = Transform3D(frame, head.global_position + Vector3.DOWN * .068 + frame.z * 4.)
		await RenderingServer.frame_post_draw
		var image := stage.get_texture().get_image()
		assert(image.save_png(folder.path_join("turn-%02d.png" % i)) == OK)
	if marker:
		print("Maximum live hat marker drift %.6f mm" % worst)
		assert(worst <= 1.)
	stage.free()
	quit()
