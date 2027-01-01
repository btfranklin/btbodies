extends Control
## Apply the same socket choices to both figures, including the hidden one.
## Native parts follow the selected form when the wearer changes.
signal closed
const FRAMES := ["", "hydraulic", "rotary", "linkage"]
const FIELDS := BTHumanoids.Structure.REQUIREMENTS
const LOCKS := ["spine", "chest", "shoulder", "hip", "arm", "leg", "drive", "hand", "foot"]
const KINDS := BTHumanoids.Structure.KINDS
const SOCKETS := BTHumanoids.Structure.SOCKETS
const STATES := BTHumanoids.Structure.STATES
var workshop
var forms := OptionButton.new()
var machine := OptionButton.new()
var tabs := []
var sockets := Control.new()
var design := Control.new()
var inspection := RichTextLabel.new()
var purposes := BTHumanoids.Structure.PURPOSES.keys()
var purpose := OptionButton.new()
var lock := OptionButton.new()
var reroll := Button.new()
var sliders := {}
var readouts := {}
var resets := {}
var kinds := {}
var states := {}
var motion := OptionButton.new()
var status: Label
var reset := Button.new()
var copy := Button.new()
var frame := {}
var edits := {}


func choices(item: OptionButton, names: Array, x: int, y: int, width: int, select: Callable, page: Control = self):
	workshop.decorate(item)
	for title in names:
		item.add_item(title)
	item.item_selected.connect(select)
	workshop.put(page, item, x, y, width, 42)


func build(app):
	workshop = app
	app.panel(self, 0, 0, 388, 824, app.SURFACE)
	app.panel(self, 0, 0, 1, 824, app.LINE)
	app.label(self, 32, 20, 220, 40, "Structure", 25, app.BRIGHT)
	app.button(self, 258, 20, 96, 40, "Done", func(): closed.emit())
	app.label(self, 32, 76, 156, 24, "Body", 15, app.MUTED)
	app.label(self, 198, 76, 156, 24, "Machine frame", 15, app.MUTED)
	choices(forms, app.FORMS, 32, 104, 156, app.set_form)
	choices(machine, ["From seed", "Hydraulic", "Rotary", "Linkage"], 198, 104, 156, select_frame)
	var titles := ["Limbs", "Design", "Inspect"]
	for i in titles.size():
		tabs.append(app.button(self, 32 + 110 * i, 158, 102, 40, titles[i], select_tab.bind(i)))
	for page in [sockets, design, inspection]:
		app.put(self, page, 32, 210, 322, 332)
	inspection.add_theme_font_size_override("normal_font_size", 15)
	inspection.add_theme_color_override("default_color", app.BRIGHT)
	inspection.selection_enabled = true
	build_limbs()
	build_design()
	select_tab(0)
	app.panel(self, 32, 548, 322, 1, app.LINE)
	app.label(self, 32, 560, 322, 24, "Motion", 15, app.MUTED)
	var tasks := []
	for i in app.motion.item_count:
		tasks.append(app.motion.get_item_text(i))
	choices(motion, tasks, 32, 588, 322, app.choose_motion)
	status = app.label(self, 32, 636, 322, 84, "", 15, app.MUTED)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	app.button(self, 32, 735, 156, 48, "Restore all", restore, reset)
	app.button(self, 198, 735, 156, 48, "Copy example", app.copy_example, copy)


func build_limbs():
	for i in SOCKETS.size():
		var socket: String = SOCKETS[i]
		var y := 7 + 79 * i
		var title := socket.left(1).to_upper() + socket.substr(1).replace("_", " ")
		workshop.label(sockets, 0, y, 156, 24, title, 15, workshop.MUTED)
		var parts := OptionButton.new()
		var condition := OptionButton.new()
		kinds[socket] = parts
		states[socket] = condition
		choices(parts, ["Native", "Mechanical", "Skeletal", "Human"], 0, y + 26, 156,
				change.bind(socket, parts), sockets)
		var arm := socket.ends_with("_arm")
		var labels := ["Intact", "Damaged", "Locked"]
		labels.append_array(["No arm", "No hand"] if arm else ["No leg", "No foot"])
		choices(condition, labels, 166, y + 26, 156, change.bind(socket, condition), sockets)


func build_design():
	workshop.label(design, 0, 0, 105, 42, "Purpose", 16, workshop.MUTED)
	var names := ["General"]
	for job in purposes:
		names.append(job.capitalize())
	choices(purpose, names, 114, 0, 208, select_purpose, design)
	for i in FIELDS.size():
		var key: String = FIELDS[i]
		var y := 51 + 41 * i
		workshop.label(design, 0, y, 112, 35, key.capitalize(), 15, workshop.MUTED)
		var slider := HSlider.new()
		slider.max_value = 1.
		slider.step = .01
		var fill := StyleBoxFlat.new()
		fill.bg_color = workshop.GREEN
		fill.set_corner_radius_all(4)
		fill.set_content_margin_all(3.)
		slider.add_theme_stylebox_override("grabber_area", fill)
		slider.add_theme_stylebox_override("grabber_area_highlight", fill)
		slider.value_changed.connect(set_requirement.bind(key))
		workshop.put(design, slider, 114, y, 88, 35)
		sliders[key] = slider
		readouts[key] = workshop.label(design, 206, y, 46, 35, "", 15, workshop.BRIGHT, true)
		resets[key] = workshop.button(design, 256, y, 66, 35, "Auto", reset_requirement.bind(key))
	names = ["No lock"]
	for key in LOCKS:
		names.append("Lock " + key)
	choices(lock, names, 0, 265, 182, select_lock, design)
	workshop.button(design, 192, 265, 130, 42, "Reroll", regenerate, reroll)


func select_tab(index: int):
	workshop.select(tabs, index)
	sockets.visible = index == 0
	design.visible = index == 1
	inspection.visible = index == 2


func end_part(socket: String) -> String:
	return "missing_hand" if socket.ends_with("_arm") else "missing_foot"


func fit(body: BTHumanoids.Body):
	if not frame.is_empty() and not body.configure_machine(frame):
		# The next identity may need a different variant to fit a pinned part.
		frame = next_variant(body.rig.seed)
		body.configure_machine(frame)
	for socket in edits:
		body.set_limb(socket, edits[socket].kind, edits[socket].state)


func configure(request: Dictionary):
	for body in workshop.bodies:
		if not body.configure_machine(request):
			var reason: String = body.last_error
			# Keep both viewports on the last accepted assembly.
			for previous in workshop.bodies:
				if previous == body:
					break
				previous.configure_machine(frame)
			refresh(reason)
			return
	frame = request
	workshop.prepare_motion()


func select_frame(index: int):
	var request := frame.duplicate()
	if index:
		request["frame"] = FRAMES[index]
	else:
		request.erase("frame")
	configure(request)


func select_purpose(index: int):
	# A new job starts with its own requirements. Keep an explicit frame.
	var request := {}
	if frame.has("frame"):
		request.frame = frame.frame
	if index:
		request["purpose"] = purposes[index - 1]
		if workshop.form not in [BTHumanoids.Form.ROBOT, workshop.COMPARE]:
			workshop.set_form(BTHumanoids.Form.ROBOT)
	configure(request)


func set_requirement(value: float, key: String):
	var request := frame.duplicate()
	request[key] = value
	configure(request)


func reset_requirement(key: String):
	var request := frame.duplicate()
	request.erase(key)
	configure(request)


func select_lock(index: int):
	var request := frame.duplicate()
	for key in LOCKS:
		request.erase(key)
	if index:
		var key: String = LOCKS[index - 1]
		request[key] = workshop.bodies[0].machine[key]
	configure(request)


func next_variant(seed: Seedpath.Seed) -> Dictionary:
	# A locked part can rule out a variant's generated requirements.
	var request := frame.duplicate()
	for offset in range(1, 1000):
		request["variant"] = (frame.get("variant", 0) + offset) % 1000
		if not BTHumanoids.Structure.resolve(seed, request).is_empty():
			return request
	return {}


func regenerate():
	var request := next_variant(workshop.bodies[0].rig.seed)
	if request.is_empty():
		refresh("No other variant fits. Unlock the part or relax a requirement.")
	else:
		configure(request)


func change(index: int, socket: String, item: OptionButton):
	item.select(index)
	var kind: String = KINDS[kinds[socket].selected]
	var options := STATES + [end_part(socket)]
	var state: String = options[states[socket].selected]
	for body in workshop.bodies:
		if not body.set_limb(socket, kind, state):
			refresh(body.last_error)
			return
	if kind == "native" and state == "intact":
		edits.erase(socket)
	else:
		edits[socket] = {"kind": kind, "state": state}
	workshop.prepare_motion()


func restore():
	for body in workshop.bodies:
		for socket in edits:
			body.set_limb(socket, "native")
		body.configure_machine({})
	frame = {}
	edits.clear()
	workshop.prepare_motion()


func refresh(error := ""):
	var body: BTHumanoids.Body = workshop.bodies[0]
	var parts := body.machine
	forms.select(workshop.form)
	machine.select(FRAMES.find(frame.get("frame", "")))
	purpose.select(1 + purposes.find(frame.get("purpose", "")))
	var general := not frame.has("purpose")
	for key in FIELDS:
		sliders[key].editable = not general
		sliders[key].set_value_no_signal(parts.get(key, 0.))
		readouts[key].text = "—" if general else "%d%%" % roundi(parts[key] * 100.)
		resets[key].disabled = not frame.has(key)
	lock.disabled = general
	lock.select(0)
	for i in LOCKS.size():
		if frame.has(LOCKS[i]):
			lock.select(i + 1)
	reroll.disabled = general
	refresh_inspection(body)
	for socket in SOCKETS:
		var limb: Dictionary = body.limbs[socket]
		kinds[socket].select(KINDS.find(limb.kind))
		states[socket].select((STATES + [end_part(socket)]).find(limb.state))
	for i in motion.item_count:
		motion.set_item_disabled(i, workshop.motion.is_item_disabled(i))
	motion.select(workshop.motion.selected)
	status.add_theme_color_override("font_color", workshop.AMBER)
	if not error.is_empty():
		status.text = error
		if error.length() > 105:
			status.text = "That combination does not fit. Open Inspect for details."
			inspection.text = "CONFLICT\n" + error + "\n\n" + inspection.text
			inspection.scroll_to_line(0)
	elif body.supported_only:
		status.text = "Support required. Restore both legs and feet to travel."
	elif not body.supports("lift"):
		status.text = "Walking is available. Restore both arms and hands to lift, carry or climb a ladder."
	else:
		status.add_theme_color_override("font_color", workshop.MUTED)
		if general:
			status.text = "%s frame · %s drive\nChoose a purpose in Design to tune this machine." % [
				parts.frame.capitalize(), parts.drive.capitalize()
			]
		else:
			status.text = "%s · %s drive · Variant %d\n%s chest · %s spine · %s" % [
				parts.frame.capitalize(), parts.drive.capitalize(), frame.get("variant", 0),
				parts.chest.capitalize(), parts.spine.capitalize(), parts.hand.capitalize()
			]
	status.tooltip_text = error if not error.is_empty() else status.text
	reset.disabled = frame.is_empty() and edits.is_empty()
	copy.text = "Copy example"


func refresh_inspection(body: BTHumanoids.Body):
	var parts := body.machine
	var limits := body.machine_limits()
	var lines := PackedStringArray()
	if not limits.is_empty():
		lines.append("ANIMATION ESTIMATES")
		lines.append("Mass %.1f kg · Load %.1f kg" % [limits.mass_kg, limits.capacity_kg])
		lines.append("Speed %.2f× · Travel %.1f°" % [limits.speed, limits.travel_deg])
		lines.append("Reach %.0f mm · Backlash %.2f°" % [limits.reach_m * 1000., limits.backlash_deg])
		lines.append("Stroke %.0f mm · Sweep %.0f mm" % [limits.stroke_m * 1000., limits.sweep_m * 1000.])
		lines.append("Hose offset %.0f mm" % (limits.hose_offset_m * 1000.))
		lines.append("\nLOAD PATH\n" + limits.path)
		lines.append("\nCHOICES")
		lines.append_array(limits.trace)
		if not limits.excluded.is_empty():
			lines.append("\nEXCLUSIONS")
			lines.append_array(limits.excluded)
	lines.append("\nPARTS" if not limits.is_empty() else "PARTS")
	for key in ["frame"] + LOCKS:
		lines.append("%s    %s" % [key.capitalize(), parts[key].capitalize()])
	inspection.text = "\n".join(lines)


func example(variable: String) -> String:
	var code := ""
	if not frame.is_empty():
		code += '%s.configure_machine(%s)\n' % [variable, JSON.stringify(frame, "", true, true)]
	for socket in edits:
		var limb: Dictionary = edits[socket]
		code += '%s.set_limb("%s", "%s", "%s")\n' % [variable, socket, limb.kind, limb.state]
	return code
