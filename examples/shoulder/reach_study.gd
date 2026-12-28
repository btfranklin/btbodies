extends "study.gd"
const Reach := preload("reach.gd")


func create_patch() -> Shoulder:
	return Reach.new(rig)


func _init():
	super()
	joint = "REACH"
	limit = Reach.SWEEP
	preview_times = [0., 1., 1.7, 2.45, 3.35, 5.2, 6.7, 8.4, 10., 11.35, 13.65]


func draw_pose():
	var reach := patch as Reach
	var seconds := fposmod(clock, length_seconds)
	var u := fposmod(seconds, 5.)
	var guide := seconds >= 5. and seconds < 10.
	var twisting := seconds >= 10.
	var value := 60. * (smoothstep(.1, 1.65, u) + smoothstep(1.9, 3.25, u))
	value -= 60. * (smoothstep(3.5, 4.25, u) + smoothstep(4.25, 5., u))
	if twisting:
		value = 60. + 60. * sin(TAU * u / 5.)
	if manual >= 0.:
		value = manual
	current_angle = value
	var travel := 60. if twisting else value
	var roll := value - 60. if twisting else 0.
	var bones := reach.reach(travel, roll)
	var sweep := maxf(0., travel - 60.) / 60.
	var orbit := -1.03 + sweep * .28
	var pitch := .14 + sweep * .15
	var focus := Vector3(-.02, -.018, .0).lerp(Vector3(-.01, .0, .06), travel / 120.)
	var zoom := .267
	if guide:
		stage.text = "02    /    Shoulder blade travel"
		caption.text = "Watch the teal blade slide around the ribs as the gold collarbone swings forward."
		orbit = .32
		pitch = 1.15
		zoom = .55
		focus = Vector3(-.082, 0., .13)
	elif twisting:
		stage.text = "03    /    Upper arm twist"
		caption.text = "The elbow stays in place while the upper arm turns around its long axis."
		orbit = -1.35
		pitch = .3
		zoom = .205
		focus = Vector3(.01, .017, .083)
	else:
		stage.text = "01    /    Forward and across"
		caption.text = "Follow the shoulder cap as the arm reaches forward and crosses the chest."
	for i in ticks.size():
		ticks[i].text = (
			["−60°", "−30°", "0°", "+30°", "+60°"]
			if twisting
			else ["Down", "45° up", "Ahead", "22.5° in", "45° in"]
		)[i]
	if twisting:
		readout.text = "Twist   %+.1f°" % roll
	elif travel <= 60.:
		readout.text = "Lift   %.1f°" % (travel * 1.5)
	else:
		readout.text = "Across   %.1f°" % (sweep * 45.)
	indicator.position.x = 36 + 1198. * value / limit
	skin_material.set_shader_parameter("shoulder", true)
	skin_material.set_shader_parameter("load", minf(travel / 60., 1.))
	skin_material.set_shader_parameter("show_lines", lines or (shooting and twisting))
	var view := Basis(Vector3.RIGHT, pitch + tilt) * Basis(Vector3.UP, orbit + yaw)
	for i in 2:
		if guide:
			draw_guide(
				i, view, view * focus, zoom, bones if i == 1 else reach.reach(travel, roll, false)
			)
		else:
			draw_skin(i, view, view * focus, zoom, reach.deform(bones, i == 1))
	if shooting:
		help.text = (
			"Same arm direction    /    Only the right socket follows the shoulder blade."
			if guide
			else "Same skeleton, weights, light and camera    /    Corrective shapes on the right."
		)
	else:
		help.text = "Space   Pause     ← →   Step     Drag   Orbit     G   Grid     S   Slow     1 – 3   Scene     Home   Reset     Drag scale to scrub"
