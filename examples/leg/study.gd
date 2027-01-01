extends "../study.gd"
const Leg := preload("res://addons/bthumanoids/human/leg.gd")
const Guide := preload("guide.gd")
var patch: Leg
var person := Seedpath.create(2857927792).child("person", "port/00")
var overrides := {}
var guides: Array[Guide] = []
var profiles: Array[Motion] = []


func _init():
	joint = "HIP AND KNEE"
	limit = 120.
	length_seconds = 16.
	scene_times = [0., 4., 8., 12.]
	preview_times = [0., .9, 1.6, 2.1, 4., 5., 6., 8., 8.75, 9.6, 11., 12., 12.55, 13.2]
	orbit_limit = PI


func _ready():
	patch = Leg.new(rig)
	for preset in [Motion.Pelvis.MALE, Motion.Pelvis.FEMALE]:
		profiles.append(Motion.new(person, rig.type, preset, overrides))
	super()


func build_view(x: int):
	super(x)
	var guide := Guide.new()
	guide.scale_unit = rig.height / 1.74
	cameras.back().get_parent().add_child(guide)
	guides.append(guide)
	var env: Environment = cameras.back().environment
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d6e4ff")
	env.ambient_light_energy = .54


func draw_pose():
	var seconds := fposmod(clock, length_seconds)
	var scene := int(seconds / 4.)
	current_angle = manual if manual >= 0. else fposmod(seconds, 4.) * 30.
	var phase := current_angle / limit
	for i in ticks.size():
		ticks[i].text = "%d%%" % (25 * i)
	indicator.position.x = 36 + 1198. * phase
	stage.text = [
		"01    /    Knee during a lift",
		"02    /    Hip during a lift",
		"03    /    Walking stride",
		"04    /    Pelvic proportions"
	][scene]
	caption.text = [
		"Follow the kneecap and the crease behind the knee as the leg bends.",
		"Watch the outer hip and the fold where the thigh meets the trunk.",
		"Both joints share a single surface. Follow the thigh through one slow stride.",
		"Same build and pace. Gold marks the joint centers, teal traces leg alignment."
	][scene]
	help.text = "Space   Pause     ← →   Step     Drag   Orbit     G   Grid     S   Slow     1 – 4   Scene     Home   Reset     Drag scale to scrub"
	if shooting:
		help.text = "Same mesh, weights, pose and lighting    /    Corrective shapes on the right."
		if scene == 3:
			help.text = "Illustrative presets with overlapping ranges. Hip spacing influences leg alignment and pelvic roll."
	for i in 2:
		objects[i].visible = scene != 3
		guides[i].visible = scene == 3
	if scene == 3:
		draw_walk(phase)
		return
	var pose := rig.walk(phase) if scene == 2 else rig.lift(phase + .5)
	var bones := patch.frames(pose)
	var focus: Vector3 = bones.knee
	var size := .295
	var orbit := -1.08 - .29 * sin(phase * TAU)
	if scene == 1:
		focus = Vector3(0., -12., 10.) * patch.unit
		size = .302
		orbit = -1.52 - .14 * sin(phase * TAU)
	elif scene == 2:
		focus = bones.knee * .49
		size = patch.thigh * .001 / patch.unit + .29
		orbit = -1.34
	readout.text = "Hip %.0f°    Knee %.0f°" % [rad_to_deg(bones.flex), rad_to_deg(bones.bend)]
	var view := Basis(Vector3.RIGHT, tilt) * Basis(Vector3.UP, orbit + yaw)
	skin_material.set_shader_parameter("leg_length", patch.thigh / patch.unit)
	skin_material.set_shader_parameter("bone", Vector2(sin(bones.flex * .5), sin(bones.bend * .5)))
	skin_material.set_shader_parameter("show_lines", lines)
	for i in 2:
		labels[i].text = ["Standard skinning", "Skinning with corrective shapes"][i]
		cameras[i].size = size * patch.unit
		objects[i].transform = Transform3D(view.scaled(Vector3.ONE * .001), view * (-focus * .001))
		objects[i].mesh = patch.mesh(patch.pose(bones, i == 1))


func draw_walk(phase: float):
	var view := Basis(Vector3.RIGHT, tilt) * Basis(Vector3.UP, yaw)
	readout.text = "Stride   %.0f%%" % (phase * 100.)
	for i in 2:
		var model := profiles[i]
		var body := model.walk(phase)
		var across: Vector3 = body.sides[1].hip - body.sides[0].hip
		var roll := rad_to_deg(asin(across.normalized().y))
		labels[i].text = (
			"%s pelvis    /    %.1f cm span    /    Roll %+.1f°"
			% [["Male", "Female"][i], model.width * 100., roll]
		)
		cameras[i].size = model.legs + .36 * patch.unit
		guides[i].transform = Transform3D(
			view, view * Vector3.DOWN * (model.legs * .5 + .135 * patch.unit)
		)
		guides[i].draw_rig(body, model.width)
