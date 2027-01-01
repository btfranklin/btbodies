extends "res://tools/route_film.gd"
## Repeatable structure and motion studies. See mechanism_review.py for assembly.
const Stage := preload("res://examples/workshop/stage.gd")
const FRAMES := ["hydraulic", "rotary", "linkage"]
const CANVAS := Vector2i(1408, 784)
const TRIALS := {
	"lineup": "Machine profiles",
	"drives": "Hinges under load",
	"heads": "Head and shoulder clearance",
	"mixed": "Limb substitutions",
	"damage": "Component states",
	"shared": "Pick up, carry and set down",
}
const PERSON := "port/11"
const BUILD := BTHumanoids.Build.BALANCED
const MIX := [
	["Human", BTHumanoids.Form.HUMAN, "hydraulic", "left_arm", "mechanical"],
	["Skeleton", BTHumanoids.Form.SKELETON, "rotary", "right_leg", "mechanical"],
	["Machine", BTHumanoids.Form.ROBOT, "linkage", "left_arm", "human"],
	["Machine", BTHumanoids.Form.ROBOT, "hydraulic", "right_leg", "skeletal"],
]
const STATES := [
	["Intact", "left_arm", "intact"],
	["Damaged arm", "left_arm", "damaged"],
	["Locked arm", "left_arm", "locked"],
	["Missing hand", "left_arm", "missing_hand"],
	["Missing leg", "left_leg", "missing"],
]
var panels := []
var cast := []
var floors: Array[Stage] = []


func panel(x: int, y: int, w: int, h: int, title: String, shared: World3D = null) -> SubViewport:
	var rect := Rect2i(x, y, w, h)
	var viewport := camera_panel(rect, shared)
	label(x + 5, y - 27, title, WHITE, 17)
	panels.append({"title": title, "rectangle": [x, y, w, h]})
	return viewport


func canvas(size: Vector2i):
	root.content_scale_size = size
	root.size = size
	var bg := ColorRect.new()
	bg.color = INK
	bg.size = size
	root.add_child(bg)
	label(14, 10, "BTHumanoids    /    " + TRIALS[shot], TEAL, 22)


func views():
	var result := []
	for camera in cameras:
		var tr := camera.transform
		var p := tr.origin
		var angles := tr.basis.get_euler()
		result.append([p.x, p.y, p.z, angles.y, angles.x, angles.z, camera.size])
	return result


func lineup(path: String, preview: bool) -> bool:
	canvas(Vector2i(1408, 552))
	timeline.free()
	var mode := label(556, 11, "", WHITE, 19)
	label(1036, 12, "Bare mount    /    Stride phase 0.10")
	var places: Array[SubViewport] = []
	var names: Array[Label] = []
	for i in 5:
		var x := 8 + 280 * i
		panels.append({"column": i, "rectangle": [x, 44, 272, 456]})
		var viewport := camera_panel(Rect2i(x, 44, 272, 456))
		places.append(viewport)
		names.append(label(x + 3, 507, "", TEAL, 16))
		var ground := Stage.new()
		viewport.add_child(ground)
		ground.rotation.y = PI
		floors.append(ground)
		frame_camera(cameras[i], Transform3D.IDENTITY, Vector3(0., .93, -.04), 2.12, .50, .09)
	for row in (1 if preview else 5):
		for i in 5:
			var id := "port/%02d" % (row * 5 + i)
			var person := Seedpath.create(WORLD).child("person", id)
			var body := generator.generate_body(person, BTHumanoids.Form.ROBOT)
			places[i].add_child(body)
			if not body.seek(.10):
				return false
			body.playing = false
			floors[i].draw_stage(body.pose, .10 * body.rig.stride, body.rig.height / 1.74)
			models.append(body)
		for family in ["generated"] + FRAMES:
			var people := []
			mode.text = family.capitalize() + (" frames" if family == "generated" else "    /    Fixed frame")
			for i in 5:
				var body := models[i]
				var spec := {} if family == "generated" else {"frame": family}
				if not body.configure_machine(spec):
					printerr(body.last_error)
					return false
				var id := "port/%02d" % (row * 5 + i)
				var build_name: String = BTHumanoids.Motion.TYPES[body.rig.type][0]
				var frame_name := String(body.machine.frame).capitalize()
				names[i].text = "%s  ·  %s  ·  %s" % [id, build_name, frame_name]
				people.append({"person": id, "build": build_name, "height_m": body.rig.height,
					"machine": body.machine})
			for warmup in 2:
				await process_frame
			await RenderingServer.frame_post_draw
			var filename := "%s-%d.png" % [family, row]
			if root.get_texture().get_image().save_png(path.path_join(filename)) != OK:
				return false
			samples.append({"file": filename, "family": family, "row": row,
				"phase": .10, "people": people, "cameras": views()})
		for body in models:
			body.free()
		models.clear()
	return true


func configure_actor(viewport: SubViewport, form: BTHumanoids.Form, family: String, layout := -1) -> bool:
	var i := models.size()
	var person := Seedpath.create(WORLD).child("person", PERSON)
	var body := generator.generate_body(person, form, BUILD)
	viewport.add_child(body)
	if not body.configure_machine({"frame": family}):
		return false
	var head_name := "bare"
	if shot in ["shared", "mixed", "heads"]:
		var head: MeshInstance3D
		if form == BTHumanoids.Form.HUMAN:
			head = faces.generate_portrait(person)
			body.skin_color = head.get("skin_color")
			head.call("set_pose", "resting")
			head_name = "portrait"
		elif form == BTHumanoids.Form.SKELETON:
			head = faces.generate_head(person, BTFaces.HeadType.SKULL)
			head_name = "skull"
		else:
			head = faces.generate_robot(person, layout)
			head_name = head.mesh.resource_name
		if not body.attach_head(head, .91):
			head.free()
			return false
	if shot == "mixed" and not body.set_limb(MIX[i][3], MIX[i][4]):
		printerr(body.last_error)
		return false
	if shot == "damage":
		if not body.set_limb(STATES[i][1], "native", STATES[i][2]):
			printerr(body.last_error)
			return false
		duration = 4.
		var ground := Stage.new()
		viewport.add_child(ground)
		ground.rotation.y = PI
		floors.append(ground)
	else:
		var plan: BTHumanoids.Activity
		if shot == "heads":
			plan = BTHumanoids.Activity.new(body.rig)
			for x in [-.78, .78]:
				plan.idle(3., Vector3(x, .87 * body.rig.height, -.68))
		else:
			plan = Route.build(body.rig, "Carry case")
		if not body.follow(plan):
			printerr(body.last_error)
			return false
		events = plan.events
		duration = plan.duration
		var stage := Supports.new()
		viewport.add_child(stage)
		stage.setup(plan)
		stages.append(stage)
	body.playing = false
	models.append(body)
	cast.append({"form": BTHumanoids.Form.find_key(form), "head": head_name, "machine": body.machine,
		"forced_frame": family, "forced_layout": layout if layout >= 0 else null,
		"limbs": body.limbs, "height_m": body.rig.height, "walk": body.supports("walk"),
		"lift": body.supports("lift"), "supported_only": body.supported_only})
	return true


func compose() -> bool:
	canvas(CANVAS)
	label(648, 12, PERSON + "    ·    Balanced")
	clock = label(1170, 12, "")
	caption = label(14, 733, "", TEAL, 17)
	if shot == "drives":
		for i in 3:
			var x := 8 + i * 466
			var title := String(FRAMES[i]).capitalize()
			var main := panel(x, 78, 458, 304, title + "    /    Elbow")
			if not configure_actor(main, BTHumanoids.Form.ROBOT, FRAMES[i]):
				return false
			panel(x, 418, 458, 304, title + "    /    Knee", main.find_world_3d())
	elif shot == "heads":
		for i in BTFaces.RobotLayout.size() - 1:
			var family: String = FRAMES[i % FRAMES.size()]
			var head_name := String(BTFaces.RobotLayout.find_key(i)).capitalize()
			var viewport := panel(8 + i % 5 * 280, 78 + i / 5 * 340, 272, 304,
				head_name + "    /    " + family.capitalize())
			if not configure_actor(viewport, BTHumanoids.Form.ROBOT, family, i):
				return false
	elif shot == "mixed":
		for i in MIX.size():
			var spec: Array = MIX[i]
			var title := "%s    /    %s %s" % [spec[0], spec[4], String(spec[3]).replace("_", " ")]
			if not configure_actor(panel(8 + i * 350, 78, 342, 644, title), spec[1], spec[2]):
				return false
	elif shot == "damage":
		for i in STATES.size():
			var viewport := panel(8 + i * 280, 78, 272, 606, STATES[i][0])
			if not configure_actor(viewport, BTHumanoids.Form.ROBOT, "hydraulic"):
				return false
			var body := models[i]
			var status := "Support required" if body.supported_only else "Walk available"
			status += "   ·   " + ("Can lift" if body.supports("lift") else "Lift unavailable")
			label(13 + i * 280, 693, status, WHITE, 15)
	else:
		var forms := [BTHumanoids.Form.HUMAN, BTHumanoids.Form.SKELETON, BTHumanoids.Form.ROBOT]
		for i in 3:
			var title := String(BTHumanoids.Form.find_key(forms[i])).capitalize()
			var viewport := panel(8 + i * 466, 78, 458, 644, title)
			if not configure_actor(viewport, forms[i], "hydraulic"):
				return false
	timeline.color = TEAL
	timeline.position = Vector2(10, 770)
	root.add_child(timeline)
	return true


func direct(body: BTHumanoids.Body, i: int, t: float):
	var unit := body.rig.height / 1.74
	var progress := smoothstep(0., duration, t)
	var target := body.transform * (Vector3(0., .94, -.16) * unit)
	var angle := .5 + .26 * sin(TAU * progress)
	if shot == "drives":
		var limb: Dictionary = body.pose.sides[1]
		var arm := body.figure.to_global(lerp(limb.elbow, limb.shoulder, .18))
		var leg := body.figure.to_global(lerp(limb.knee, limb.hip, .15))
		frame_camera(cameras[2 * i], body.transform, arm, .52 * unit, 1.02, .12)
		frame_camera(cameras[2 * i + 1], body.transform, leg, .64 * unit, 2.10, .08)
		return
	if shot == "heads":
		target = body.figure.to_global(body.pose.collar) + Vector3.UP * .087 * unit
		frame_camera(cameras[i], body.transform, target, .76 * unit, lerpf(-.72, .72, progress), .08)
		return
	if shot == "damage":
		target = Vector3(0., .90, 0.)
		angle = lerpf(-.60, .56, progress)
	if shot == "mixed" and MIX[i][3] == "right_leg":
		# Keep the substituted leg on the camera side of the case.
		angle = -angle
	frame_camera(cameras[i], body.transform, target, 2.22 * unit, angle, .105)


func pose_at(frame: int, t: float):
	for i in models.size():
		var body := models[i]
		if shot == "damage":
			# Keep the camera orbiting even if the selected leg requires support.
			var phase := t / body.rig.period
			var travel := 0.
			if body.supports("walk"):
				body.seek(phase)
				travel = phase * body.rig.stride
			floors[i].draw_stage(body.pose, travel, body.rig.height / 1.74, body.limbs)
			if body.supported_only:
				floors[i].draw_support(body.pose.pelvis, body.rig.height / 1.74)
		else:
			body.seek_time(t)
			body.transform = body.displacement
			stages[i].update_pose(body)
			if body.get_head():
				body.get_head().call("sample_at", t)
		direct(body, i, t)
	var action := "Walk or supported stance" if shot == "damage" else String(models[0].pose.action).capitalize()
	clock.text = "%05.2f s    /    %05.2f s" % [t, duration]
	caption.text = "%s    /    frame %03d" % [action, frame]
	timeline.size = Vector2((CANVAS.x - 20.) * t / duration, 3.)
	samples.append({"frame": frame, "seconds": t, "action": action, "cameras": views()})


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() not in [2, 3] or args[1] not in TRIALS or (args.size() == 3 and args[2] != "preview"):
		printerr("Pass OUTPUT SHOT [preview]. Shots: ", TRIALS.keys())
		quit(1)
		return
	shot = args[1]
	var path := args[0].path_join(shot)
	var preview := args.size() == 3
	if DirAccess.make_dir_recursive_absolute(path) != OK:
		quit(1)
		return
	if shot == "lineup":
		if not await lineup(path, preview):
			quit(1)
			return
	else:
		if not compose():
			printerr("Cannot configure ", shot)
			quit(1)
			return
		pose_at(0, 0.)
		for warmup in 3:
			await process_frame
		samples.clear()
		var total := ceili(duration * FPS)
		for frame in range(0, total + 1, maxi(1, total / 8) if preview else 1):
			pose_at(frame, minf(frame / float(FPS), duration))
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png(path.path_join("%04d.png" % frame)) != OK:
				quit(1)
				return
	var file := FileAccess.open(path.path_join("manifest.json"), FileAccess.WRITE)
	if not file:
		quit(1)
		return
	file.store_string(JSON.stringify({
		"world": WORLD, "task": TRIALS[shot], "pelvis": "generated",
		"person": "port/00..24" if shot == "lineup" else PERSON,
		"build": "generated" if shot == "lineup" else BTHumanoids.Motion.TYPES[BUILD][0],
		"panels": panels, "cast": cast, "events": events,
		"head_scale": .91 if shot in ["mixed", "heads", "shared"] else null,
		"duration": duration, "fps": FPS, "resolution": [root.size.x, root.size.y], "preview": preview,
		"engine": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method(),
		"device": RenderingServer.get_video_adapter_name(), "samples": samples,
		"command": "godot --audio-driver Dummy --disable-vsync --script tools/mechanism_film.gd -- FRAMES " + shot,
		"camera": "Orthographic. Global X, Y, Z in metres, Euler yaw, pitch, roll in radians and vertical size in metres.",
		"lighting": "Camera key (-36,-33,0) 1.12, fill (-18,129,0) 0.76 in degrees. Ambient dce5ff 0.54.",
	}, "  "))
	file.close()
	print("Captured ", samples.size(), " samples of ", shot)
	quit()
