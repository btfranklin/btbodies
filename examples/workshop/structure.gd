extends Control
## Apply the same socket choices to both figures, including the hidden one.
## Native parts follow the selected form when the wearer changes.
signal closed
const FRAMES := ["", "hydraulic", "rotary", "linkage"]
const KINDS := BTBodies.Structure.KINDS
const SOCKETS := BTBodies.Structure.SOCKETS
const STATES := BTBodies.Structure.STATES
var workshop
var forms := OptionButton.new()
var machine := OptionButton.new()
var kinds := {}
var states := {}
var motion := OptionButton.new()
var status: Label
var layout: Label
var reset := Button.new()
var copy := Button.new()
var frame := {}
var edits := {}


func choices(item: OptionButton, names: Array, x: int, y: int, width: int, select: Callable):
	workshop.decorate(item)
	for title in names:
		item.add_item(title)
	item.item_selected.connect(select)
	workshop.put(self, item, x, y, width, 42)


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
	layout = app.label(self, 32, 154, 322, 58, "", 15, app.GREEN)
	layout.mouse_filter = Control.MOUSE_FILTER_PASS
	app.panel(self, 32, 222, 322, 1, app.LINE)
	for i in SOCKETS.size():
		var socket: String = SOCKETS[i]
		var y := 232 + 77 * i
		var title := socket.left(1).to_upper() + socket.substr(1).replace("_", " ")
		app.label(self, 32, y, 156, 24, title, 15, app.MUTED)
		var parts := OptionButton.new()
		var condition := OptionButton.new()
		kinds[socket] = parts
		states[socket] = condition
		choices(parts, ["Native", "Mechanical", "Skeletal", "Human"], 32, y + 26, 156, change.bind(socket, parts))
		var arm := socket.ends_with("_arm")
		var labels := ["Intact", "Damaged", "Locked"]
		labels.append_array(["No arm", "No hand"] if arm else ["No leg", "No foot"])
		choices(condition, labels, 198, y + 26, 156, change.bind(socket, condition))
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


func end_part(socket: String) -> String:
	return "missing_hand" if socket.ends_with("_arm") else "missing_foot"


func fit(body: BTBodies.Body):
	if not frame.is_empty():
		body.configure_machine(frame)
	for socket in edits:
		body.set_limb(socket, edits[socket].kind, edits[socket].state)


func select_frame(index: int):
	var request := {} if index == 0 else {"frame": FRAMES[index]}
	for body in workshop.bodies:
		if not body.configure_machine(request):
			refresh(body.last_error)
			return
	frame = request
	refresh()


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
	var body: BTBodies.Body = workshop.bodies[0]
	var parts := body.machine
	forms.select(workshop.form)
	machine.select(FRAMES.find(frame.get("frame", "")))
	layout.text = "%s frame   /   %s drive\n%s chest   /   %s spine" % [
		parts.frame.capitalize(), parts.drive.capitalize(), parts.chest.capitalize(), parts.spine.capitalize()
	]
	var lines := PackedStringArray()
	for key in parts:
		lines.append("%s    %s" % [key.capitalize(), str(parts[key]).capitalize()])
	layout.tooltip_text = "\n".join(lines)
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
	elif body.supported_only:
		status.text = "Support required. Restore both legs and feet to travel."
	elif not body.supports("lift"):
		status.text = "Walking is available. Restore both arms and hands to lift, carry or climb a ladder."
	else:
		status.add_theme_color_override("font_color", workshop.MUTED)
		status.text = "All motions available. Native parts follow the body you choose."
	reset.disabled = frame.is_empty() and edits.is_empty()
	copy.text = "Copy example"


func example(variable: String) -> String:
	var code := ""
	if not frame.is_empty():
		code += '%s.configure_machine(%s)\n' % [variable, JSON.stringify(frame)]
	for socket in edits:
		var limb: Dictionary = edits[socket]
		code += '%s.set_limb("%s", "%s", "%s")\n' % [variable, socket, limb.kind, limb.state]
	return code
