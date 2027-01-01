extends Control
## The fitting view uses the main workshop's motion, clock and camera.
const DEFAULT := {"enabled":true, "heading":90, "speed":0, "gusts":0}
const LIMITS := {"heading":360, "speed":18, "gusts":100}
const TITLES := {"heading":"Direction    %d°", "speed":"Speed    %d m/s", "gusts":"Gusts    %d%%"}
var values := DEFAULT.duplicate()
var sliders := {}
var labels := {}
var enabled := Button.new()
var overlay := Button.new()
var app
var drawing: MeshInstance3D


func build(workshop):
	app = workshop
	enabled.toggle_mode = true
	overlay.toggle_mode = true
	app.button(self, 0, 0, 156, 38, "Hair and wind", update, enabled)
	app.button(self, 166, 0, 156, 38, "Contacts", draw, overlay)
	var y := 46
	for key in LIMITS:
		labels[key] = app.label(self, 0, y, 322, 23, "", 15, app.GREEN)
		var slider := HSlider.new()
		slider.max_value = LIMITS[key]
		slider.step = 1.
		slider.value_changed.connect(func(_v): update())
		sliders[key] = slider
		app.put(self, slider, 0, y+24, 322, 28)
		y += 58
	app.button(self, 0, 225, 156, 37, "Orbit 45°", app.outfits.fitting.orbit)
	app.button(self, 166, 225, 156, 37, "Still air", calm)
	app.label(self, 0, 268, 322, 54, "0° blows forward. Use the playback bar\nto slow, freeze or seek.", 15, app.MUTED)
	visibility_changed.connect(draw)
	restore(DEFAULT)


func calm():
	sliders.speed.set_value_no_signal(0.)
	sliders.gusts.set_value_no_signal(0.)
	enabled.set_pressed_no_signal(true)
	update()


func restore(data: Dictionary):
	values = data.duplicate()
	enabled.set_pressed_no_signal(values.enabled)
	for key in LIMITS:
		sliders[key].set_value_no_signal(values[key])
		labels[key].text = TITLES[key] % values[key]


func update():
	values.enabled = enabled.button_pressed
	for key in LIMITS:
		values[key] = int(sliders[key].value)
		labels[key].text = TITLES[key] % values[key]
	app.outfits.wearer.set_weather(sample())
	app.outfits.refresh()
	app.refresh()
	draw()


func sample() -> Dictionary:
	var angle := deg_to_rad(float(values.heading))
	return {"enabled":values.enabled, "wind":Vector3(sin(angle), 0., -cos(angle)) * values.speed,
		"gusts":values.gusts / 100.}


func example(variable: String) -> String:
	if values == DEFAULT:
		return ""
	var air := sample()
	return '%s.set_weather({"enabled": %s, "wind": Vector3%s, "gusts": %s})\n' % [
			variable, str(air.enabled), str(air.wind), str(air.gusts)]


func draw():
	var active := is_visible_in_tree() and overlay.button_pressed
	set_process(active)
	if not active and is_instance_valid(drawing):
		drawing.free()


func _ready():
	draw()


func _process(_delta: float):
	var body: BTHumanoids.Body = app.outfits.wearer
	if not is_instance_valid(body):
		return
	if not is_instance_valid(drawing) or drawing.get_parent() != body.figure:
		if is_instance_valid(drawing):
			drawing.free()
		drawing = MeshInstance3D.new()
		drawing.mesh = ImmediateMesh.new()
		var ink := StandardMaterial3D.new()
		ink.vertex_color_use_as_albedo = true
		ink.no_depth_test = true
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		drawing.material_override = ink
		body.figure.add_child(drawing)
	var lines := drawing.mesh as ImmediateMesh
	lines.clear_surfaces()
	var air := body.get_air_sample()
	if not air.get("contacts", []):
		return
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	lines.surface_set_color(Color("50d9bc"))
	for sphere: Vector4 in air.contacts:
		var center := Vector3(sphere.x,sphere.y,sphere.z)
		for axis in 3:
			var v := Basis.IDENTITY[(axis+1)%3] * sphere.w
			for j in 16:
				lines.surface_add_vertex(center + v.rotated(Basis.IDENTITY[axis], j*TAU/16.))
				lines.surface_add_vertex(center + v.rotated(Basis.IDENTITY[axis], (j+1)*TAU/16.))
	var head := body.get_head() as BTFaces.Portrait
	if head:
		lines.surface_set_color(Color("ffd474"))
		paths(lines, head.transform * head.scalp_frame(), head.get_hair_motion())
	lines.surface_set_color(Color("ff9791"))
	for panel in air.fabric:
		paths(lines, panel.frame, panel.guides)
	lines.surface_end()


static func paths(lines: ImmediateMesh, frame: Transform3D, groups: Array):
	for guide in groups:
		for i in range(1, guide.points.size()):
			lines.surface_add_vertex(frame * guide.points[i-1])
			lines.surface_add_vertex(frame * guide.points[i])
