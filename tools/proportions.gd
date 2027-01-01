extends SceneTree
## Review explicit pelvis selections independently of seed and build.
const View := preload("res://examples/body/view.gd")
const Human := preload("res://addons/bthumanoids/human/body.gd")
const Reach := preload("res://examples/body/reach_pose.gd")
const CAST := [5, 11, 3, 18]
const BUILDS := [BTHumanoids.Build.COMPACT, BTHumanoids.Build.BALANCED, BTHumanoids.Build.LONG_LEGS, BTHumanoids.Build.BROAD]
const PANEL := Vector2i(392, 772)
const TEAL := Color("83e4d1")
const WHITE := Color("ebf3fc")
var views: Array[View] = []
var models: Array[Human] = []
var upper := false
var paired := false
var rear := false
var title: Label
var detail: Label


func _initialize():
	run.call_deferred()


func label(x: int, y: int, words: String, color: Color, size: int) -> Label:
	var value := Label.new()
	value.position = Vector2(x, y)
	value.text = words
	value.add_theme_color_override("font_color", color)
	value.add_theme_font_size_override("font_size", size)
	root.add_child(value)
	return value


# Art-directed examples. These dimensions can be used with any pelvis.
func traits(index: int, female: bool, isolated: bool) -> Dictionary:
	var sample := {"age_years": [32., 40., 26., 51.][index]}
	if isolated:
		return sample
	if not female:
		sample.merge({"shoulder_breadth": .54, "muscle": .53, "rib_width": .52,
			"chest_fullness": -.65, "waist": .15, "hip_fullness": -.23, "thigh": .28})
		return sample
	sample.merge({
		"shoulder_breadth": [-.87, -.63, -.49, -.40][index],
		"shoulder_slope": [.23, .15, -.1, .54][index],
		"rib_width": [-.58, -.63, -.31, -.14][index], "rib_depth": -.32,
		"chest_fullness": [.42, .76, .58, .88][index],
		"waist": [-.58, -.73, -.82, -.30][index], "abdomen": -.08,
		"muscle": [-.27, .25, .1, .50][index], "body_fat": [.26, -.15, -.33, .44][index],
		"hip_fullness": [.58, .81, .62, .70][index], "thigh": [.26, .53, .18, .55][index],
		"calf": [.04, .39, .10, .53][index], "taper": .48
	})
	return sample


func build(walking: bool):
	root.content_scale_size = Vector2i(1648, 700 if upper else 960)
	root.size = root.content_scale_size
	var bg := ColorRect.new()
	bg.color = Color("0e1825")
	bg.size = root.size
	root.add_child(bg)
	title = label(26, 14, "", TEAL, 29)
	detail = label(26, 55, "", WHITE, 18)
	var faces := BTFaces.new()
	for i in 4:
		var index := 1 if walking else i
		var female := not walking or i % 2 == 1
		var selection := BTHumanoids.Pelvis.FEMALE if female else BTHumanoids.Pelvis.MALE
		var id := "port/%02d" % CAST[index]
		var person := Seedpath.create(2857927792).child("person", id)
		var overrides := traits(index, female, walking and not paired)
		var rig := BTHumanoids.Motion.new(person, BUILDS[index], selection, overrides)
		var controls := BTFaces.Controls.new()
		controls.beard_style = "clean"
		controls.hair_style = ["parted","swept","curly","crop"][index]
		controls.age_years = overrides.age_years
		controls.thinning = .07
		if female and (not walking or paired):
			controls.jaw = [-.9, -.67, -.95, -.34][index]
			controls.cheek_fullness = .49
			controls.brow = -.4
			controls.brow_density = .42
			controls.lash_length = .74
			controls.lips = .54
		var head := faces.generate_portrait(person, controls)
		var x := 22 + i * 404
		var wrap := SubViewportContainer.new()
		wrap.position = Vector2(x, 96)
		root.add_child(wrap)
		var vp := SubViewport.new()
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_2X
		vp.size = Vector2i(392, 512) if upper else PANEL
		wrap.add_child(vp)
		var c := Camera3D.new()
		var m := MeshInstance3D.new()
		vp.add_child(c)
		vp.add_child(m)
		var view := View.new(c, m, head, .93)
		vp.add_child(view)
		views.append(view)
		models.append(Human.new(rig, head.skin_color))
		var name: String = rig.TYPES[rig.type][0]
		if walking:
			var angle := ("rear" if i < 2 else "oblique") if rear else ("front" if i < 2 else "side")
			name = ("Female" if female else "Male") + "     /     " + angle
		label(x + 6, 619 if upper else 879, name, TEAL, 21)
		label(x + 6, 653 if upper else 913, "%s     %d cm     hip sockets %.1f cm" % [id, roundi(rig.height * 100), rig.width * 100], WHITE, 17)
		print(id, "  ", selection, "  ", rig.span, "  ", rig.width, "  ", rig.track, "  ", rad_to_deg(rig.roll_amplitude), "  ", rig.period)


func pose(walking: bool, frame: int):
	var phase := float(frame) / 30.
	if walking:
		title.text = "BTHumanoids     /     Walk cycle     ·     %02d%%" % roundi(100. * fposmod(phase, 1.))
		detail.text = "Same person, height, speed and phase. Only the pelvis setting differs."
		if paired:
			detail.text = "Two example profiles at the same height, speed and phase. Shoulders, trunk and legs are independently adjustable."
	elif upper:
		title.text = "BTHumanoids     /     Female profiles     ·     " + ["Front", "Three-quarter", "Profile"][frame]
		detail.text = "Fitted jersey     /     shoulder, chest and waist     /     scaled to stature"
	else:
		title.text = "BTHumanoids     /     Female profiles     ·     " + ["Front", "Profile", "Back"][frame]
		detail.text = "Four builds at one scale. The hip measurement is the distance between joint centers."
	for i in views.size():
		var model := models[i]
		var rig := model.rig
		var body := rig.walk(phase) if walking else Reach.sample(rig, 12., 0., 0.)
		if not walking:
			body.sides[0] = Reach.sample(rig, 12., 0., 0., 0).sides[0]
		var view := views[i]
		var yaw: float = (0. if i < 2 else -PI / 2.) if walking else [0., -PI / 2., PI][frame]
		if rear:
			yaw = PI if i < 2 else PI * .76
		if upper:
			yaw = [0., -.74, -PI / 2.][frame]
		var angle := Basis(Vector3.UP, yaw)
		view.camera.size = 2.18 if walking else 2.04
		view.transform = Transform3D(angle, angle * Vector3(0., -.95, -.045 if walking else 0.))
		if upper:
			view.camera.size = .84 * model.unit
			var target: Vector3 = body.collar - Vector3(0., .128, -.034) * model.unit
			view.transform = Transform3D(angle, angle * -target)
		view.draw(model, body, true, phase * rig.period, phase * rig.stride if walking else 0.)


func run():
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DirAccess.make_dir_recursive_absolute(args[0]) != OK:
		printerr("Pass OUTPUT [upper|walk|rear|paired|paired-rear] after --")
		quit(1)
		return
	upper = args.size() > 1 and args[1] == "upper"
	var walking := args.size() > 1 and not upper
	rear = walking and args[1].ends_with("rear")
	paired = walking and args[1].begins_with("paired")
	build(walking)
	pose(walking, 0)
	for i in 3:
		await process_frame
	for frame in (30 if walking else 3):
		pose(walking, frame)
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(args[0] + "/%04d.png" % frame) != OK:
			quit(1)
			return
	print("Captured proportions")
	quit()
