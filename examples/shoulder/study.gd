extends "../study.gd"
const Shoulder := preload("res://addons/bthumanoids/human/shoulder.gd")
const Guide := preload("guide.gd")
var guides: Array[Guide] = []
@onready var patch := create_patch()


func create_patch() -> Shoulder:
	return Shoulder.new(rig)


func _init():
	joint = "SHOULDER"
	limit = Shoulder.MAX_ANGLE
	length_seconds = 15.
	scene_times = [0., 5., 10.]
	preview_times = [0., 1.5, 2.2, 3., 4., 6., 8., 10., 11.8, 13.5]
	orbit_limit = PI


func build_view(x: int):
	super(x)
	var guide := Guide.new()
	cameras.back().get_parent().add_child(guide)
	guides.append(guide)
	var env: Environment = cameras.back().environment
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d6e4ff")
	env.ambient_light_energy = .55


func draw_pose():
	var seconds := fposmod(clock, length_seconds)
	var u := fposmod(seconds, 5.)
	var angle := limit * smoothstep(.15, 3.2, u) * (1. - smoothstep(3.6, 5., u))
	var orbit := -.13
	var bones_only := seconds >= 5. and seconds < 10.
	if seconds < 5.:
		stage.text = "01    /    Lateral raise"
		caption.text = "Watch the deltoid roll over the joint as the arm rises."
	elif bones_only:
		orbit = PI - .33
		stage.text = "02    /    Shoulder girdle"
		caption.text = "Gold    Collarbone          Teal    Shoulder blade          Ivory    Upper arm"
	else:
		stage.text = "03    /    Rear view"
		orbit = PI + .12
		caption.text = "Follow the shoulder blade and the unfolding underarm."
	if manual >= 0.:
		angle = manual
	current_angle = angle
	readout.text = "Raise   %5.1f°" % angle
	indicator.position.x = 36 + 1198. * angle / limit
	skin_material.set_shader_parameter("shoulder", true)
	skin_material.set_shader_parameter("load", angle / limit)
	skin_material.set_shader_parameter("show_lines", lines)
	var view := Basis(Vector3.UP, yaw + orbit) * Basis(Vector3.RIGHT, tilt)
	var center := view * Vector3(-.018, -.017 + .052 * angle / limit, 0.)
	if bones_only:
		center = view * Vector3(-.042, -.014, 0.)
		var blade := rad_to_deg(patch.skeleton(angle).blade)
		caption.text += "          /          Blade rotation   %.1f°" % blade
	for i in 2:
		if bones_only:
			draw_guide(i, view, center, .41, patch.skeleton(angle, i == 1))
		else:
			draw_skin(i, view, center, .267, patch.pose(angle, i == 1))
	if shooting:
		help.text = (
			"Same arm angle    /    Only the right socket follows the shoulder blade."
			if bones_only
			else "Same skeleton, weights, light and camera     /     Six corrective poses on the right."
		)
	else:
		help.text = "Space   Pause     ← →   Raise     Drag   Orbit     G   Grid     S   Slow     1 – 3   Scene     Home   Reset     Drag scale to scrub"


func draw_guide(i: int, view: Basis, center: Vector3, zoom: float, bones: Dictionary):
	objects[i].hide()
	guides[i].show()
	labels[i].text = ["Fixed socket", "Moving collarbone and shoulder blade"][i]
	cameras[i].size = zoom
	guides[i].transform = Transform3D(view, -center)
	guides[i].draw_rig(patch, bones)


func draw_skin(i: int, view: Basis, center: Vector3, zoom: float, points: PackedVector3Array):
	guides[i].hide()
	objects[i].show()
	labels[i].text = ["Standard skinning", "Skinning with corrective shapes"][i]
	cameras[i].size = zoom
	objects[i].transform = Transform3D(view.scaled(Vector3.ONE * .001), -center)
	objects[i].mesh = patch.mesh(points)
