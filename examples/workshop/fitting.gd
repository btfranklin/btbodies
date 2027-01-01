extends Control
## Keep the requested pattern and its policy separate from inspection state.
const Life := preload("life.gd")
const Hats := BTHumanoids.Headwear
const Heads := preload("heads.gd")
var app
var choice := OptionButton.new()
var fallback := OptionButton.new()
var cut := OptionButton.new()
var restyle := Button.new()
var hair := Button.new()
var sections := Button.new()
var isolate := OptionButton.new()
var message: Label
var request := {}


static func conflict(faces: BTFaces, seed: Seedpath.Seed, edits: Dictionary, age: Variant, values: Dictionary, history := {}, task := {}) -> String:
	if not values:
		return ""
	if values.size() != 3 or values.get("choice") is not String or values.get("alternatives") is not Array \
			or values.get("restyle") is not bool or not Hats.valid(values.choice, values.alternatives):
		return "Invalid headwear settings."
	for i in 2 if history.get("paired",false) else 1:
		var controls := Heads.controls(edits, age, Life.sample(history,i,task))
		var head := faces.generate_portrait(seed, controls, 2)
		if not head:
			return faces.last_error
		var plan := Hats.plan(head, values.choice, values.restyle, values.alternatives)
		head.free()
		if plan.decision == "incompatible":
			return plan.reason
	return ""


func build(workshop):
	app = workshop
	for value in Hats.STYLES:
		choice.add_item(value.capitalize())
		fallback.add_item("No alternative" if value == "none" else "Or " + value.capitalize())
	cut.add_item("Seeded hair")
	for value in BTFaces.Hairstyles.NAMES:
		cut.add_item(value.capitalize())
	for value in ["All layers", "Inner layer", "Outer layer"]:
		isolate.add_item(value)
	for picker in [choice, fallback, cut, isolate]:
		app.decorate(picker)
		picker.fit_to_longest_item = false
	app.put(self, cut, 0, 0, 156, 39)
	app.put(self, choice, 166, 0, 156, 39)
	app.put(self, fallback, 0, 46, 156, 39)
	app.put(self, isolate, 166, 46, 156, 39)
	choice.item_selected.connect(try_choice)
	cut.item_selected.connect(try_cut)
	fallback.item_selected.connect(func(_i): try_choice(choice.selected))
	isolate.item_selected.connect(func(_i): display())
	for button in [restyle, hair, sections]:
		button.toggle_mode = true
	app.button(self, 0, 92, 156, 39, "Allow restyle", func(): try_choice(choice.selected), restyle)
	app.button(self, 166, 92, 156, 39, "Hide hair", display, hair)
	app.button(self, 0, 138, 156, 39, "Sections", display, sections)
	app.button(self, 166, 138, 156, 39, "Orbit 45°", orbit)
	message = app.label(self, 0, 183, 322, 140, "", 15, app.GREEN)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func orbit():
	app.orbited = true
	app.yaw += PI / 4.
	app.refresh()


func try_choice(index: int):
	var value: String = Hats.STYLES[index]
	var alternatives := []
	if value != "none" and fallback.selected > 0 and fallback.selected != index:
		alternatives.append(Hats.STYLES[fallback.selected])
	var proposed := {"choice": value, "restyle": restyle.button_pressed, "alternatives": alternatives}
	if app.history_pair():
		var reason := conflict(app.faces,app.person_for("body"),app.head_edits,
			app.bodies[0].rig.profile.values.age_years,proposed,app.history,app.condition_sample)
		if reason:
			refresh()
			message.text = reason
			return
	var result: Dictionary = app.outfits.wearer.equip_headwear(value, restyle.button_pressed, alternatives)
	if result.decision == "incompatible":
		refresh()
		message.text = "Incompatible · " + result.reason
		return
	request = proposed
	if app.history_pair():
		apply(app.bodies[1])
	app.outfits.edits.erase("hat")
	app.outfits.refresh()
	refresh()


func try_cut(index: int):
	var next: Dictionary = app.head_edits.duplicate()
	if index:
		var style: String = BTFaces.Hairstyles.NAMES[index - 1]
		next.hair_style = style
		var length: float = app.faces.get_traits(app.person_for("body")).hair_length
		next.hair_length = maxf(next.get("hair_length", length), BTFaces.Hairstyles.LENGTH[style])
	else:
		next.erase("hair_style")
		next.erase("hair_length")
	var error: String = app.fit_error(next, app.overrides, app.condition_sample)
	if error:
		refresh()
		message.text = "Incompatible · " + error
		return
	app.head_edits = next
	app.rebuild()
	refresh()


func apply(body: BTHumanoids.Body):
	if request:
		var result := body.equip_headwear(request.choice, request.restyle, request.alternatives)
		if result.decision == "incompatible":
			message.text = result.reason


func refresh():
	var body: BTHumanoids.Body = app.outfits.wearer
	var selected: String = request.get("choice", "desert_hat" if body.outfit.hat else "none")
	choice.select(Hats.STYLES.find(selected))
	var options: Array = request.get("alternatives", [])
	fallback.select(0 if options.is_empty() else Hats.STYLES.find(options[0]))
	restyle.set_pressed_no_signal(request.get("restyle", body.outfit.hat))
	cut.select(BTFaces.Hairstyles.NAMES.find(app.head_edits.get("hair_style", "")) + 1)
	var result := body.get_headwear()
	message.text = "Free hair. Select a cut and head covering."
	if result:
		var gap := INF
		for layer in result.items:
			gap = minf(gap, layer.minimum)
		message.text = "%s · %s\n%s\n%.1f mm minimum · %d exposed guides" % [
				result.choice.capitalize(), result.decision, result.reason, gap*1000., result.locks.size()]
	display()


func display():
	var body: BTHumanoids.Body = app.outfits.wearer
	var head := body.get_head() as BTFaces.Portrait
	if not head:
		return
	var active := is_visible_in_tree()
	head.set_grooming(not active or not hair.button_pressed)
	var crown := body.wardrobe.accessories.crown
	var items := crown.get_children()
	for i in items.size():
		items[i].visible = not active or isolate.selected == 0 or i == (0 if isolate.selected == 1 else items.size()-1)
	var marker := head.get_node("HatAnchor")
	var previous := marker.get_node_or_null("Sections")
	if previous:
		previous.free()
	if active and sections.button_pressed:
		marker.add_child(grid(head))


static func grid(head: BTFaces.Portrait) -> MeshInstance3D:
	var fit := head.get_head_fit()
	var lines := ImmediateMesh.new()
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo = true
	ink.no_depth_test = true
	lines.surface_begin(Mesh.PRIMITIVE_LINES, ink)
	var local: Transform3D = fit.anchors.HatAnchor.inverse()
	lines.surface_set_color(Color("ffc17f"))
	for ring in fit.crown.rings:
		loop(lines, local * ring)
	lines.surface_set_color(Color("75e2c6"))
	for layer in head.get_headwear().get("items", []):
		if layer.slot != "crown":
			continue
		var frame: Transform3D = local * layer.frame
		for ring in layer.rings:
			loop(lines, frame * ring)
		for hole in layer.exits:
			var circle := PackedVector3Array()
			for i in 32:
				var a := i/32. * TAU
				circle.append(frame * (hole.position + Vector3(cos(a),sin(a),0.) * hole.radius))
			loop(lines, circle)
	lines.surface_end()
	var view := MeshInstance3D.new()
	view.name = "Sections"
	view.mesh = lines
	return view


static func loop(mesh: ImmediateMesh, points: PackedVector3Array):
	for i in points.size():
		mesh.surface_add_vertex(points[i-1])
		mesh.surface_add_vertex(points[i])
