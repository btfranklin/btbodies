extends SceneTree
## Capture one motion study in Godot. See route_review.py for assembly.
const Route := preload("res://examples/route.gd")
const Supports := preload("res://examples/supports.gd")
const WORLD := 2857927792
const FPS := 24
const TEAL := Color("81ead6")
const AMBER := Color("ffc17f")
const INK := Color("0e1825")
const WHITE := Color("ebf3fc")
const SHOTS := {
	"full": ["Full route", "port/11", BTHumanoids.Build.BALANCED],
	"steps": ["Walk and run", "port/03", BTHumanoids.Build.LONG_LEGS],
	"turn": ["Turn", "port/05", BTHumanoids.Build.COMPACT],
	"case": ["Carry case", "port/05", BTHumanoids.Build.COMPACT],
	"seat": ["Sit and stand", "port/00", BTHumanoids.Build.BROAD],
	"stairs": ["Stairs", "port/05", BTHumanoids.Build.COMPACT],
	"ladder": ["Ladder", "port/03", BTHumanoids.Build.LONG_LEGS],
	"look": ["Idle and look", "port/11", BTHumanoids.Build.BALANCED],
	"forms": ["Carry case", "port/11", BTHumanoids.Build.BALANCED],
}
const SIZE := Vector2i(960, 624)
const KEY := Vector3(-36, -33, 0)
const FILL := Vector3(-18, 129, 0)
var shot: String
var models: Array[BTHumanoids.Body] = []
var stages: Array[Supports] = []
var cameras: Array[Camera3D] = []
var generator := BTHumanoids.new()
var faces := BTFaces.new()
var duration := 0.
var clock: Label
var caption: Label
var trails: Trails
var timeline := ColorRect.new()
var samples := []
var events: Array


# Each pair of tracks is sampled in route coordinates before projection.
# A dot is a planted foot. The rings show a swinging heel and toe.
class Trails extends Control:
	var paths := [[], []]
	var pixels_per_metre := 135.
	var spacing := .25
	var center: Vector3
	var camera: Camera3D

	func record(model: BTHumanoids.Body, time: float):
		center = model.displacement.origin
		for side in 2:
			var limb: Dictionary = model.pose.sides[side]
			var history: Array = paths[side]
			while not history.is_empty() and time - history.front().time > 1.25:
				history.pop_front()
			history.append({
				"time": time, "planted": limb.planted,
				"heel": model.figure.to_global(limb.heel), "toe": model.figure.to_global(limb.toe)
			})
		queue_redraw()

	func project(point: Vector3, above: bool) -> Vector2:
		if not above:
			return camera.unproject_position(point)
		return Vector2(752., 264.) + pixels_per_metre * Vector2(point.x - center.x, point.z - center.z)

	func _draw():
		draw_rect(Rect2(556, 0, 388, 526), Color("192a3e"))
		for axis in 2:
			var interval := pixels_per_metre * spacing
			var offset := 752. - pixels_per_metre * center.x if axis == 0 else 264. - pixels_per_metre * center.z
			var start := 556. if axis == 0 else 0.
			var n := start + fposmod(offset - start, interval)
			while n < (944. if axis == 0 else 526.):
				var a := Vector2(n, 0.) if axis == 0 else Vector2(556., n)
				var b := Vector2(n, 526.) if axis == 0 else Vector2(944., n)
				draw_line(a, b, Color("293e53"))
				n += interval
		for above in [false, true]:
			var bounds := Rect2(556, 0, 388, 526) if above else Rect2(0, 0, 548, 526)
			for side in 2:
				var history: Array = paths[side]
				if history.is_empty():
					continue
				var color := TEAL if side == 0 else AMBER
				var previous: Vector2
				for j in history.size():
					var item: Dictionary = history[j]
					var point := project(item.heel, above)
					if j and bounds.has_point(point) and bounds.has_point(previous):
						draw_line(previous, point, Color(color, .17 + .66 * j / history.size()), 2., true)
					previous = point
				var heel := project(history.back().heel, above)
				var toe := project(history.back().toe, above)
				draw_line(heel, toe, color, 2., true)
				var current: Dictionary = history.back()
				for tip in ["heel", "toe"]:
					var point: Vector3 = current[tip]
					var touching: bool = current.planted and point.y < .002
					draw_circle(project(point, above), 4., color, touching, -1. if touching else 1.5, true)


func label(x: int, y: int, words: String, hue := WHITE, pt := 18) -> Label:
	var l := Label.new()
	l.position = Vector2(x, y)
	l.text = words
	l.add_theme_color_override("font_color", hue)
	l.add_theme_font_size_override("font_size", pt)
	root.add_child(l)
	return l


func camera_panel(rect: Rect2i, shared: World3D = null) -> SubViewport:
	var panel := SubViewportContainer.new()
	panel.position = rect.position
	root.add_child(panel)
	var viewport := SubViewport.new()
	viewport.size = rect.size
	if shared:
		viewport.world_3d = shared
	else:
		viewport.own_world_3d = true
	panel.add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	viewport.add_child(camera)
	cameras.append(camera)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1b2c3f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dce5ff")
	env.ambient_light_energy = .54
	camera.environment = env
	if shared == null:
		for light_key in [true, false]:
			var light := DirectionalLight3D.new()
			light.rotation_degrees = KEY if light_key else FILL
			light.light_energy = 1.12 if light_key else .76
			light.light_color = Color.WHITE if light_key else Color("cde8ff")
			camera.add_child(light)
	return viewport


func actor(viewport: SubViewport, form: BTHumanoids.Form, head_type: BTFaces.HeadType):
	var spec: Array = SHOTS[shot]
	var person := Seedpath.create(WORLD).child("person", spec[1])
	var body := generator.generate_body(person, form, spec[2])
	viewport.add_child(body)
	var head := faces.generate_head(person, head_type)
	if form == BTHumanoids.Form.HUMAN:
		body.skin_color = head.get("skin_color")
		body.set_detail(BTHumanoids.Detail.CLOSE)
		head.call("set_pose", "resting")
	var plan := Route.build(body.rig, spec[0])
	if not body.attach_head(head, .91) or not body.follow(plan):
		return
	events = plan.events
	body.playing = false
	duration = plan.duration
	var stage := Supports.new()
	viewport.add_child(stage)
	stage.setup(plan)
	models.append(body)
	stages.append(stage)


func build():
	root.content_scale_size = SIZE
	root.size = SIZE
	var bg := ColorRect.new()
	bg.color = INK
	bg.size = SIZE
	root.add_child(bg)
	var spec: Array = SHOTS[shot]
	label(14, 10, "BTHumanoids    /    " + spec[0], TEAL, 21)
	label(396, 12, "%s    ·    %s" % [spec[1], BTHumanoids.Motion.TYPES[spec[2]][0]])
	clock = label(736, 12, "")
	caption = label(12, 578, "", TEAL)
	if shot == "forms":
		var forms := [BTHumanoids.Form.HUMAN, BTHumanoids.Form.SKELETON, BTHumanoids.Form.ROBOT]
		var heads := [BTFaces.HeadType.HUMAN, BTFaces.HeadType.SKULL, BTFaces.HeadType.ROBOT]
		for i in 3:
			var x := 8 + i * 318
			actor(camera_panel(Rect2i(x, 44, 308, 526)), forms[i], heads[i])
			label(x + 12, 54, ["Human", "Skeleton", "Robot"][i])
	else:
		var width := 944
		if shot in ["case", "seat", "stairs", "ladder"]:
			width = 496
		elif shot in ["steps", "turn"]:
			width = 548
		var main := camera_panel(Rect2i(8, 44, width, 526))
		actor(main, BTHumanoids.Form.HUMAN, BTFaces.HeadType.HUMAN)
		if shot in ["case", "ladder"]:
			var names := ["Right grip", "Left grip"] if shot == "case" else ["Hands", "Feet"]
			for i in 2:
				camera_panel(Rect2i(512, 70 + i * 266, 440, 234), main.find_world_3d())
				label(514, 44 + i * 266, names[i], WHITE, 16)
		elif shot in ["seat", "stairs"]:
			camera_panel(Rect2i(512, 70, 440, 500), main.find_world_3d())
			label(514, 44, "Seat contact" if shot == "seat" else "Tread clearance", WHITE, 16)
		elif shot in ["steps", "turn"]:
			trails = Trails.new()
			trails.position = Vector2(8, 44)
			trails.camera = cameras[0]
			root.add_child(trails)
			if shot == "turn":
				trails.pixels_per_metre = 630.
				trails.spacing = .1
			label(576, 54, "Overhead    /    %d cm grid" % roundi(trails.spacing * 100.), WHITE, 16)
			label(374, 578, "Right", TEAL)
			label(437, 578, "Left", AMBER)
			label(565, 578, "Solid marks indicate contact")
	timeline.color = TEAL
	timeline.position = Vector2(8, 613)
	root.add_child(timeline)


func frame_camera(camera: Camera3D, pivot: Transform3D, target: Vector3, size: float, yaw: float, pitch: float):
	var orientation := pivot.basis * Basis(Vector3.UP, PI + yaw) * Basis(Vector3.RIGHT, -pitch)
	camera.size = size
	camera.transform = Transform3D(orientation, target + orientation.z * 4.)


func sample(frame: int, t: float):
	for i in models.size():
		var body := models[i]
		body.seek_time(t)
		body.transform = body.displacement
		var unit := body.rig.height / 1.74
		var target := body.transform * (Vector3(0., .91, -.06) * unit)
		var yaw := 1.04
		var pitch := .106
		var height := 2.18 * unit
		match shot:
			"look":
				target = body.figure.to_global(body.pose.collar) + Vector3.UP * .054 * unit
				height = .66 * unit
				yaw = .15
			"full", "ladder":
				height = 2.74 * unit
				target.y -= .16 * unit
				if shot == "ladder":
					yaw = 1.77
					pitch = .04
					var a: Dictionary = body.pose.sides[0]
					var b: Dictionary = body.pose.sides[1]
					var hands := body.figure.to_global((a.hand + b.hand) * .5)
					frame_camera(cameras[1], body.transform, hands, 1.10 * unit, .54, .09)
					var soles := body.figure.to_global((a.ball + b.ball) * .5)
					frame_camera(cameras[2], body.transform, soles, .93 * unit, 1.98, .11)
			"seat":
				yaw = 1.49
				pitch = .045
				var seat := body.transform * (Vector3(0., .58, .22) * unit)
				frame_camera(cameras[1], body.transform, seat, 1.06 * unit, 1.86, .045)
			"stairs":
				yaw = 1.49
				pitch = .045
				target.y -= .10 * unit
				height = 2.4 * unit
				var feet := body.transform * (Vector3(0., .12, -.07) * unit)
				frame_camera(cameras[1], body.transform, feet, 1.38 * unit, 1.76, .18)
			"turn", "steps":
				yaw = 1.49
				pitch = .045
			"case":
				yaw = .75
				for hand in 2:
					var grip := Vector3((1. - 2. * hand) * .246, .06, 0.) * unit
					var prop := body.prop_transform
					frame_camera(cameras[hand + 1], prop, prop * grip, .285 * unit, (2. * hand - 1.) * 1.12, .20)
			"forms":
				target = body.transform * (Vector3(0., .91, -.16) * unit)
				yaw = .54
		# Use a fixed axis for the turn so the viewer can see the body rotate.
		var pivot := Transform3D.IDENTITY if shot == "turn" else body.transform
		frame_camera(cameras[i], pivot, target, height, yaw, pitch)
		body.get_head().call("sample_at", t)
		stages[i].update_pose(body)
	var model := models[0]
	if trails:
		trails.record(model, t)
	clock.text = "%05.2f s    /    %05.2f s" % [t, duration]
	caption.text = String(model.pose.action).capitalize()
	timeline.size = Vector2(944. * t / duration, 3.)
	var views := []
	for camera in cameras:
		var tr := camera.transform
		views.append([tr.origin.x, tr.origin.y, tr.origin.z, tr.basis.get_euler().y, tr.basis.get_euler().x, camera.size])
	var left: Dictionary = model.pose.sides[1]
	var right: Dictionary = model.pose.sides[0]
	samples.append({
		"frame": frame, "seconds": t, "action": model.pose.action, "cameras": views,
		"both_airborne": not left.planted and not right.planted,
		"pelvis_height": model.figure.to_global(model.pose.pelvis).y,
		"left_curl": left.curl, "right_curl": right.curl,
	})


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() not in [2, 3] or args[1] not in SHOTS or (args.size() == 3 and args[2] != "preview"):
		printerr("Pass OUTPUT SHOT [preview]. Shots: ", SHOTS.keys())
		quit(1)
		return
	shot = args[1]
	var output := args[0].path_join(shot)
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(1)
		return
	build()
	if models.size() != (3 if shot == "forms" else 1) or duration <= 0.:
		printerr("Could not prepare ", shot)
		quit(1)
		return
	sample(0, 0.)
	for warmup in 3:
		await process_frame
	samples.clear()
	var count := ceili(duration * FPS)
	var preview := args.size() == 3
	for frame in range(0, count + 1, maxi(1, count / 12) if preview else 1):
		sample(frame, minf(frame / float(FPS), duration))
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(output.path_join("%04d.png" % frame)) != OK:
			quit(1)
			return
	var spec: Array = SHOTS[shot]
	var file := FileAccess.open(output.path_join("manifest.json"), FileAccess.WRITE)
	if not file:
		quit(1)
		return
	file.store_string(JSON.stringify({
		"world": WORLD, "person": spec[1], "build": BTHumanoids.Motion.TYPES[spec[2]][0],
		"pelvis": "generated", "overrides": {}, "task": spec[0], "settings": Route.DEFAULTS,
		"events": events, "duration": duration, "fps": FPS, "resolution": [SIZE.x, SIZE.y], "preview": preview,
		"engine": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method(),
		"device": RenderingServer.get_video_adapter_name(),
		"command": "godot --audio-driver Dummy --disable-vsync --script tools/route_film.gd -- FRAMES " + shot,
		"camera": "Orthographic. Each array gives global X, Y, Z in metres, yaw and pitch in radians, vertical size in metres.",
		"lighting": "Camera key (-36,-33,0) 1.12, fill (-18,129,0) 0.76 in degrees. Ambient dce5ff 0.54.",
		"height_m": models[0].rig.height, "head_scale": .91, "samples": samples,
	}, "  "))
	file.close()
	print("Captured ", samples.size(), " frames of ", shot)
	quit()


func _initialize():
	run.call_deferred()
