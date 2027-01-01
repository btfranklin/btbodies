extends "../study.gd"
const Foot := preload("res://addons/bthumanoids/human/foot.gd")
const FloorShader := preload("floor.gdshader")
var meters: Array[Label] = []
var patch: Foot
var ground := ShaderMaterial.new()
var floors: Array[MeshInstance3D] = []
var other: Array[MeshInstance3D] = []
var far_skin := ShaderMaterial.new()


func _init():
	joint = "ANKLE AND FOOT"
	limit = 120.
	length_seconds = 16.
	scene_times = [0., 4., 8., 12.]
	preview_times = [
		.28,
		.9,
		1.85,
		2.9,
		3.55,
		4.4,
		5.6,
		6.5,
		7.,
		7.5,
		8.28,
		9.6,
		11.1,
		11.6,
		12.,
		12.6,
		13.2,
		14.4,
		15.2
	]
	orbit_limit = PI
	ground.shader = FloorShader
	far_skin.shader = SkinShader
	far_skin.set_shader_parameter("foot", true)
	far_skin.set_shader_parameter("far_leg", true)


func build_view(x: int):
	if not patch:
		patch = Foot.new(Foot.STEPS, 64, 35, 32, rig.profile)
	super(x)
	var parent := cameras.back().get_parent() as SubViewport
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(830., 2400.)
	floor_mesh.mesh = plane
	floor_mesh.material_override = ground
	parent.add_child(floor_mesh)
	floors.append(floor_mesh)
	var second := MeshInstance3D.new()
	second.material_override = far_skin
	parent.add_child(second)
	other.append(second)
	for j in 3:
		var meter := text_at(x + j * 196 + 5, 461, 194, "", 19, DIM, HORIZONTAL_ALIGNMENT_CENTER)
		meters.append(meter)


func draw_pose():
	var scene := int(fposmod(clock, length_seconds) / 4.)
	current_angle = manual if manual >= 0. else fposmod(clock, 4.) * 30.
	var progress := current_angle / limit
	for i in ticks.size():
		ticks[i].text = "%d%%" % (25 * i)
	indicator.position.x = 36 + 1198. * progress
	stage.text = [
		"01    /    Heel to toe",
		"02    /    Push-off",
		"03    /    Sole contact",
		"04    /    Walking stride"
	][scene]
	caption.text = [
		"Follow the heel down, then watch the ankle travel over the planted foot.",
		"The heel lifts first. The toes stay down as the foot bends at the ball.",
		"From below    /    Teal marks skin within 0.5 mm of the ground.",
		"Clearance under the nearer foot    /    Teal marks contact within 0.5 mm."
	][scene]
	help.text = "Space   Pause     ← →   Step     Drag   Orbit     G   Grid     S   Slow     1 – 4   Scene     Home   Reset     Drag scale to scrub"
	if shooting:
		help.text = "Same gait, mesh and camera    /    Corrective shapes on the right."
	var phase := lerpf(-.045, .635, progress)
	if scene == 1:
		phase = lerpf(.325, .68, progress)
	elif scene == 3:
		phase = progress
	var body := rig.walk(phase)
	var near: Dictionary = body.sides[0]
	var scale_mm := Foot.LENGTH / rig.foot
	var heel: Vector3 = near.heel * scale_mm
	var ball: Vector3 = near.ball * scale_mm
	var toe: Vector3 = near.toe * scale_mm
	var travel := rig.stride * phase * scale_mm
	var focus := Vector3(heel.x, 81., rig.stride * .216 * scale_mm + 127. - travel)
	var size := .249
	var orbit := PI * .5
	var pitch := .07
	var action := "Swing"
	if phase >= 0. and phase <= .60:
		if phase < .115:
			action = "Heel strike"
		elif phase <= .35:
			action = "Foot flat"
		elif phase <= .50:
			action = "Heel rise"
		else:
			action = "Toe roll"
	readout.text = action
	if scene == 1:
		focus = Vector3(heel.x, 48., toe.z - 72.)
		size = .18
		orbit = -1.04
		pitch = .32
		readout.text = "Toe bend   %.0f°" % rad_to_deg((ball - heel).angle_to(toe - ball))
	elif scene == 2:
		focus = (heel + toe) * .5
		size = .223
		pitch = -PI * .5
	elif scene == 3:
		focus = Vector3(0., 28., 104.)
		size = .788
		pitch = .29
		readout.text = "Stride   %.0f%%" % (100. * phase)
	var view := Basis(Vector3.RIGHT, pitch + tilt) * Basis(Vector3.UP, orbit + yaw)
	var camera_frame := Transform3D(view.scaled(Vector3.ONE * .001), view * (-focus * .001))
	var second: Dictionary = body.sides[1]
	ground.set_shader_parameter("both", scene == 3)
	ground.set_shader_parameter("heel2", second.heel * scale_mm)
	ground.set_shader_parameter("ball2", second.ball * scale_mm)
	ground.set_shader_parameter("toe2", second.toe * scale_mm)
	ground.set_shader_parameter("heel", heel)
	ground.set_shader_parameter("ball", ball)
	ground.set_shader_parameter("toe", toe)
	ground.set_shader_parameter("travel", travel)
	ground.set_shader_parameter("track", heel.x)
	skin_material.set_shader_parameter("foot", true)
	skin_material.set_shader_parameter("foot_scale", 1000. / scale_mm)
	skin_material.set_shader_parameter("show_contact", scene == 2)
	skin_material.set_shader_parameter("show_lines", lines)
	far_skin.set_shader_parameter("show_lines", lines)
	for i in 2:
		cameras[i].size = size
		floors[i].visible = scene != 2
		floors[i].transform = camera_frame
		objects[i].transform = camera_frame.translated_local(Vector3(heel.x, 0., heel.z))
		var points := patch.pose(near, i == 1)
		objects[i].mesh = patch.mesh(points)
		for j in 3:
			meters[3 * i + j].visible = scene == 3
		other[i].visible = scene == 3
		if scene == 3:
			var gaps := patch.clearance(points) * (1000. / scale_mm)
			for j in 3:
				var label := meters[3 * i + j]
				label.text = "%s\n%.1f mm" % [["HEEL", "BALL", "TOES"][j], maxf(0., gaps[j])]
				label.add_theme_color_override(
					"font_color", TEAL if snappedf(gaps[j], .1) <= .5 else DIM
				)
			var far_heel: Vector3 = second.heel * scale_mm
			var frame := Transform3D(Basis.FLIP_X, Vector3(far_heel.x, 0., far_heel.z))
			other[i].transform = camera_frame * frame
			other[i].mesh = patch.mesh(patch.pose(second, i == 1))
