extends "../study.gd"
const Hand := preload("res://addons/bthumanoids/human/hand.gd")
const Grip := Hand.Grip
const Stage := preload("res://examples/workshop/stage.gd")
var patch: Hand
var cases: Array[Stage] = []
var far_hands: Array[MeshInstance3D] = []


func _init():
	joint = "WRIST AND HAND"
	limit = 120.
	length_seconds = 16.
	scene_times = [0., 4., 8., 12.]
	preview_times = [0., 1., 2., 3., 4., 5., 5.6, 6.35, 7., 8., 9., 10.5, 12., 13., 14.]
	orbit_limit = PI


func build_view(x: int):
	if not patch:
		patch = Hand.new(rig.profile)
	super(x)
	var parent := cameras.back().get_parent() as SubViewport
	var prop := Stage.new()
	parent.add_child(prop)
	cases.append(prop)
	var other := MeshInstance3D.new()
	other.material_override = skin_material
	parent.add_child(other)
	far_hands.append(other)
	var env: Environment = cameras.back().environment
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d6e4ff")
	env.ambient_light_energy = .53
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, -34, 0)
	parent.add_child(light)


func draw_pose():
	var scene := int(fposmod(clock, length_seconds) / 4.)
	current_angle = manual if manual >= 0. else fposmod(clock, 4.) * 30.
	var phase := current_angle / limit
	for i in ticks.size():
		ticks[i].text = "%d%%" % (25 * i)
	indicator.position.x = 36 + 1198. * phase
	stage.text = [
		"01    /    Wrist flexion",
		"02    /    Closing the hand",
		"03    /    Along the handle",
		"04    /    Two-handed lift"
	][scene]
	caption.text = [
		"Watch the wrist narrow and the tendons move as the hand bends.",
		"Watch the fingers curl in sequence and the thumb close on the other side.",
		"Cutaway    /    Teal marks skin within 0.4 mm of the bar. Coral marks skin inside it.",
		"The case follows the lift path. Both hands stay wrapped around the bars."
	][scene]
	help.text = "Space   Pause     ← →   Step     Drag   Orbit     G   Grid     S   Slow     1 – 4   Scene     Home   Reset     Drag scale to scrub"
	if shooting:
		help.text = "Same joints, skin weights and camera    /    Corrective shapes on the right."
	var body := rig.lift(phase if scene == 3 else 0.)
	var limb: Dictionary = body.sides[1]
	var arm: Vector3 = (limb.elbow - limb.wrist).normalized()
	var flex := deg_to_rad(67.) * sin(TAU * phase)
	var close := Hand.closure_at(phase)
	var offset := Hand.approach_at(phase)
	var focus := Vector3(.018, .023, 0.)
	var size := .170
	var orbit := -1.14
	var pitch := -.28
	var rotation := Basis.IDENTITY
	var placement := Vector3.ZERO
	if scene == 0:
		close = .12
		offset = Vector3.ZERO
		arm = Hand.PALM.normalized().rotated(Vector3.BACK, flex)
		rotation = Basis(Vector3.BACK, -flex)
		focus = patch.wrist_origin * .001
		placement = focus - rotation * focus
		orbit = .29
		size = .173
		readout.text = "Wrist   %+.0f°" % rad_to_deg(flex)
	elif scene == 3:
		close = 1.
		offset = Vector3.ZERO
		placement = limb.hand
		focus = Vector3(0., .43, .38).lerp(body.box / (rig.height / 1.74), .68) + Vector3.UP * .119
		size = .76
		orbit = -.23
		pitch = .12
		readout.text = "Height   %.0f cm" % (body.box.y * 100.)
	else:
		if scene == 2:
			focus = Vector3(0, .007, 0)
			size = lerpf(.146, .108, close)
			pitch = .09 * (1. - close)
			orbit = -.28 * (1. - close)
		readout.text = "Grip   %.0f%%" % (close * 100.)
	var view := Basis(Vector3.RIGHT, tilt + pitch) * Basis(Vector3.UP, orbit + yaw)
	var unit := rig.height / 1.74 if scene == 3 else 1.
	skin_material.set_shader_parameter("hand", true)
	skin_material.set_shader_parameter("show_contact", scene == 2)
	skin_material.set_shader_parameter("bar", 0. if scene == 0 else Grip.RADIUS)
	skin_material.set_shader_parameter("show_lines", lines)
	for i in 2:
		cameras[i].size = size * unit
		var camera_frame := Transform3D(view, view * (-focus * unit))
		var prop := cases[i]
		prop.visible = scene != 0
		prop.transform = camera_frame
		prop.cursor = 0
		prop.scale_unit = unit
		if scene == 2:
			prop.bar(Vector3(0, 0, -.09), Vector3(0, 0, -.062))
		elif scene != 0:
			prop.draw_case(body.box if scene == 3 else -Grip.center(1., 1.), unit)
		if scene == 3:
			for side in body.sides:
				prop.link(side.wrist, side.elbow, .027, Stage.IVORY, "rod")
				prop.joint(side.elbow, .055, Stage.TEAL)
				prop.link(side.elbow, side.shoulder, .039, Stage.IVORY)
				prop.joint(side.shoulder, .061, Stage.TEAL)
			prop.link(body.sides[0].shoulder, body.sides[1].shoulder, .026, Stage.INK, "rod")
		for k in range(prop.cursor, prop.pool.size()):
			prop.pool[k].hide()
		patch.pose(arm, close, i == 1, offset, scene != 0)
		var frame := Transform3D(rotation.scaled(Vector3.ONE * .001 * unit), placement)
		objects[i].mesh = patch.mesh()
		objects[i].transform = camera_frame * frame
		far_hands[i].visible = scene == 3
		if scene == 3:
			far_hands[i].mesh = objects[i].mesh
			far_hands[i].transform = camera_frame * frame.scaled(Vector3(-1., 1., 1.))
