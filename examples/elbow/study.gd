extends "../study.gd"
const Arm := preload("res://addons/bthumanoids/human/elbow.gd")
@onready var arm := Arm.new(rig.arm * 1000.)


func _init():
	joint = "ELBOW"
	limit = 120.
	length_seconds = 12.
	scene_times = [0., 5., 9.]
	preview_times = [0., 1.64, 2.24, 3.4, 5.85, 7., 9., 10.5]
	orbit_limit = .78


# Use a common orthographic frame centered on the joint. Only the
# bind-space offsets differ between viewports.
func draw_pose():
	var seconds := fposmod(clock, length_seconds)
	var angle := 0.
	var rotation := 0.
	var orbit := 0.
	var pitch := 0.
	var bank := 0.
	var zoom := .249
	if seconds < 5.:
		stage.text = "01    /    Flexion"
		angle = 120. * smoothstep(.17, 3.24, seconds) - 43. * smoothstep(3.62, 5., seconds)
		caption.text = "Follow the lower contour as the skin stretches over the point of the elbow."
	elif seconds < 9.:
		stage.text = "02    /    Crease and contour"
		var u := (seconds - 5.) / 4.
		angle = 77. + 38. * smoothstep(.0, .5, u) - 28. * smoothstep(.60, 1., u)
		pitch = .73 * sin(PI * u)
		orbit = .28 * sin(2. * PI * u)
		rotation = .75 * sin(2. * PI * u)
		zoom -= .068 * pow(sin(PI * u), 2)
		caption.text = "The view turns toward the inside crease as the forearm rolls."
	else:
		stage.text = "03    /    Case lift"
		var l: Dictionary = rig.lift((seconds - 9.) / 3.).sides[1]
		var humerus: Vector3 = (l.elbow - l.shoulder).normalized()
		var forearm: Vector3 = (l.wrist - l.elbow).normalized()
		angle = rad_to_deg(humerus.angle_to(forearm))
		bank = atan2(forearm.y, forearm.z) - deg_to_rad(angle) * .5
		caption.text = "Elbow angle from the case lift. The camera tracks the joint."
	if manual >= 0.:
		angle = manual
		stage.text = "Manual    /    Flexion"
		caption.text = "Use the arrow keys to vary the bend. Drag to inspect the surface."
	current_angle = angle
	var h := deg_to_rad(angle) * .5
	readout.text = "Bend   %5.1f°" % angle
	indicator.position.x = 36 + 1198. * angle / 120.
	skin_material.set_shader_parameter("bone", Vector2(cos(h), sin(h)))
	skin_material.set_shader_parameter("load", sin(h))
	skin_material.set_shader_parameter("show_lines", lines)
	var view := (
		Basis(Vector3.BACK, bank)
		* Basis(Vector3.UP, clampf(yaw + orbit, -.78, .78))
		* Basis(Vector3.RIGHT, clampf(pitch + tilt, -1., 1.))
	)
	var middle := view * Vector3(0., zoom * .245 * sin(h), 0.)
	for i in 2:
		cameras[i].size = zoom
		objects[i].transform = Transform3D(view.scaled(Vector3.ONE * .001), -middle)
		objects[i].mesh = arm.mesh(arm.pose(angle, rotation, i == 1))
	help.text = (
		"Identical mesh, weights, motion and light      /      Five poses at 30° intervals drive the right side."
		if shooting
		else "Space   Pause     ← →   Bend     Drag   Orbit     G   Grid     S   Slow     1 – 3   Scene     Home   Reset     Drag scale to scrub"
	)
