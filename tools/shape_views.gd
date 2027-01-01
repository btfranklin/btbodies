extends SceneTree
## godot --script tools/shape_views.gd -- OUTPUT REVISION [SELECTION.json]
## Selection accepts title, pose (matched or rest) and an array of people.
## Each person has an id and optional label, build, pelvis and profile overrides.
const View := preload("res://examples/body/view.gd")
const Human := preload("res://addons/bthumanoids/human/body.gd")
const Reach := preload("res://examples/body/reach_pose.gd")
const WORLD := 2857927792
const PIXELS := Vector2i(368, 704)
const METRES := 2.14
const FOCUS := Vector3(0., .99, 0.)
const ANGLES := {"front": 0., "side": -PI / 2., "back": PI}
const KIT := {
	Human.SHIRT: Color("8b949d"), Human.HEM: Color("5a6672"),
	Human.SHORTS: Color("697581"), Human.TRIM: Color("acb2b8")
}
var generator := BTFaces.new()
var world := Seedpath.create(WORLD)
var output := ""
var title := "Generated cast"
var pose_name := "matched"
var records: Array[Dictionary] = []


func _initialize():
	run.call_deferred()


func selection(args: PackedStringArray) -> Array:
	if args.size() == 2:
		var people := []
		for i in 25:
			people.append({"id": "port/%02d" % i})
		return people
	var spec = JSON.parse_string(FileAccess.get_file_as_string(args[2]))
	if not spec is Dictionary or not spec.get("people") is Array:
		printerr("Selection needs an array named people.")
		return []
	title = spec.get("title", title)
	pose_name = spec.get("pose", pose_name)
	if pose_name not in ["matched", "rest"]:
		printerr("Choose matched or rest for the pose.")
		return []
	return spec.people


func make_motion(person: Seedpath.Seed, entry: Dictionary) -> BTHumanoids.Motion:
	var build_name: String = entry.get("build", "GENERATED")
	var pelvis_name: String = entry.get("pelvis", "GENERATED")
	if build_name not in BTHumanoids.Build or pelvis_name not in BTHumanoids.Pelvis:
		printerr("Unknown build or pelvis selection for ", entry.id)
		return null
	var build_index: int = BTHumanoids.Build[build_name]
	if build_index == BTHumanoids.Build.GENERATED:
		build_index = person.child("body", "build").random().below(BTHumanoids.Motion.TYPES.size())
	var pelvis: int = BTHumanoids.Pelvis[pelvis_name]
	var overrides = entry.get("overrides", {})
	if not overrides is Dictionary:
		printerr("Profile overrides must be a dictionary for ", entry.id)
		return null
	if overrides.is_empty():
		return BTHumanoids.Motion.new(person, build_index, pelvis)
	var motion_script: GDScript = BTHumanoids.Motion
	var profile_script: GDScript = motion_script.get_script_constant_map().get("Profile")
	if not profile_script or not profile_script.call("valid", overrides):
		printerr("Invalid profile overrides for ", entry.id, " on the selected revision.")
		return null
	return motion_script.call("new", person, build_index, pelvis, overrides)


func take_pose(rig: BTHumanoids.Motion) -> Dictionary:
	if pose_name == "rest":
		if rig.has_method("stand"):
			return rig.call("stand")
		printerr("The selected revision does not supply the resting stance.")
		return {}
	var pose := Reach.sample(rig, 12., 0., 0.)
	pose.sides[0] = Reach.sample(rig, 12., 0., 0., 0).sides[0]
	return pose


func capture(index: int, entry: Dictionary) -> bool:
	var id: String = entry.get("id", "")
	if id.is_empty():
		printerr("Person ", index, " is missing an id.")
		return false
	var person := world.child("person", id)
	var rig := make_motion(person, entry)
	if not rig:
		return false
	var body_pose := take_pose(rig)
	if body_pose.is_empty():
		return false
	var controls := BTFaces.Controls.new()
	var overrides: Dictionary = entry.get("overrides", {})
	if overrides.has("age_years"):
		var profile = rig.get("profile")
		controls.age_years = profile.values.age_years
	var head := generator.generate_portrait(person, controls)
	var scene := Node3D.new()
	root.add_child(scene)
	var camera := Camera3D.new()
	var surface := MeshInstance3D.new()
	scene.add_child(camera)
	scene.add_child(surface)
	var view := View.new(camera, surface, head, .91)
	scene.add_child(view)
	camera.size = METRES
	var model := Human.new(rig, head.skin_color)
	view.draw(model, body_pose, true, 0., 0.)
	var complete := surface.mesh
	# Keep the sewn edges and uniform cloth contrast, and remove skin color cues.
	for i in model.colors.size():
		model.colors[i] = KIT.get(model.colors[i], Color("bcc2c7"))
	var neutral := model.mesh()
	var prefix := "%02d" % index
	for style in ["neutral", "complete"]:
		head.visible = style == "complete"
		surface.mesh = complete if head.visible else neutral
		for side in ANGLES:
			var turn := Basis(Vector3.UP, ANGLES[side])
			view.transform = Transform3D(turn, turn * -FOCUS)
			await RenderingServer.frame_post_draw
			var filename := "%s-%s-%s.png" % [prefix, style, side]
			if root.get_texture().get_image().save_png(output.path_join(filename)) != OK:
				scene.free()
				return false
	records.append({
		"slot": prefix, "id": id, "label": entry.get("label", id), "seed": person.hex,
		"build": BTHumanoids.Motion.TYPES[rig.type][0], "pelvis": entry.get("pelvis", "GENERATED"),
		"height_m": rig.height, "shoulder_m": rig.span, "hip_m": rig.width,
		"overrides": overrides
	})
	scene.free()
	print("Captured ", prefix, " ", id)
	return true


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or args.size() > 3 or DisplayServer.get_name() == "headless":
		printerr("Use a graphical renderer and pass -- OUTPUT REVISION [SELECTION.json]")
		quit(1)
		return
	output = args[0]
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(1)
		return
	var people := selection(args)
	if people.is_empty():
		quit(1)
		return
	root.content_scale_size = PIXELS
	root.size = PIXELS
	root.msaa_3d = Viewport.MSAA_2X
	for i in people.size():
		if not people[i] is Dictionary or not await capture(i, people[i]):
			quit(1)
			return
	var manifest := {
		"title": title, "pose": pose_name, "revision": args[1], "world": WORLD, "people": records,
		"pixel_size": [PIXELS.x, PIXELS.y], "ortho_height_m": METRES,
		"focus_m": [FOCUS.x, FOCUS.y, FOCUS.z], "yaw_radians": ANGLES, "head_scale": .91,
		"lighting": "View defaults, ambient 0.54, key 1.12, fill 0.76",
		"renderer": RenderingServer.get_video_adapter_name(), "engine": Engine.get_version_info().string
	}
	var file := FileAccess.open(output.path_join("manifest.json"), FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_string(JSON.stringify(manifest, "  "))
	file.close()
	print("Captured ", people.size(), " profiles in six views")
	quit()
