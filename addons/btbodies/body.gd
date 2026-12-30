extends Node3D
## Public node faces Godot's -Z. The internal pose solver uses +Z.
const Figure := preload("anatomy.gd")
const HeadAttachment := preload("head_attachment.gd")
const Activity := preload("activity.gd")
const MachinePlan := preload("machine_plan.gd")
var _machine_plan: MachinePlan
var _payload := 0.
const Structure := preload("structure.gd")
signal support_lost(socket: String, released_prop: Variant)
signal contact(kind: StringName, side: int, time: float)

var activity: Activity
var elapsed := 0.
var displacement := Transform3D.IDENTITY
var prop_transform := Transform3D.IDENTITY

const Motion := preload("motion.gd")
const Cache := preload("human/cache.gd")
const Human := Cache.Renderer
const Detail := Human.Detail
var rig: Motion
var human: Human
var _cache: WeakRef
var _history := false
var _onscreen := true
var detail := Detail.AUTO:
	set(value):
		if value in Detail.values():
			detail = value
			_history = false
			_refresh_visibility()
var active_detail := Detail.CLOSE
var skin_color := Color("ce8862"):
	set(value):
		skin_color = value
		if human:
			human.set_tone(value)
var figure := Figure.new()
var phase := 0.
var lifting := false
var playing := false
var pose: Dictionary
var machine: Dictionary:
	get:
		return figure.machine
var limbs: Dictionary:
	get:
		return figure.limbs
var last_error := ""
var supported_only: bool:
	get:
		return not supports("walk")
var _attachment: HeadAttachment
const Wardrobe := preload("wear/wardrobe.gd")
const Outfit := Wardrobe.Outfit
var wardrobe: Wardrobe
var outfit: Dictionary
var tailoring: Dictionary:
	get:
		return wardrobe.options if wardrobe else {}
var coat_motion := true:
	set(value):
		coat_motion = value
		if wardrobe:
			_refresh()
var cutaway := false:
	set(value):
		cutaway = value
		if wardrobe:
			wardrobe.configure(human.material, outfit, cutaway)
			_refresh()


func _init(motion: Motion, form: Figure.Form, cache := Cache.new()):
	_cache = weakref(cache)
	rig = motion
	outfit = Outfit.recipe("base", rig.identity)
	figure.rotation.y = PI
	add_child(figure)
	figure.form = form
	figure.identity = rig.identity
	figure.machine = Structure.resolve(rig.seed, {})
	seek(0.)


func configure_machine(parts: Dictionary) -> bool:
	var design := Structure.design(rig.seed, parts)
	if design.parts.is_empty():
		last_error = design.error
		return false
	var plan := MachinePlan.new(rig, design) if design.parts.has("purpose") else null
	if plan and figure.form == Figure.Form.ROBOT and activity:
		last_error = plan.transfer_error(activity, limbs)
		if not last_error.is_empty():
			return false
	if plan and _payload > plan.available(limbs).capacity_kg:
		last_error = "The new drive cannot support the current payload."
		return false
	last_error = ""
	_machine_plan = plan
	figure.machine = design.parts
	if activity:
		seek_time(elapsed)
	elif pose.has("action"):
		park()
	else:
		seek(phase)
	return true


func machine_limits() -> Dictionary:
	return _machine_plan.available(limbs) if _machine_plan else {}


func _powered() -> bool:
	return _machine_plan != null and figure.form == Figure.Form.ROBOT


func _rate() -> float:
	if not _powered():
		return 1.
	var limits := machine_limits()
	return limits.speed / (1. + .35 * _payload / limits.capacity_kg)


func motion_duration() -> float:
	var seconds := activity.duration if activity else (4. if lifting else rig.period)
	return seconds / _rate()


func seek_motion(progress: float) -> bool:
	if not is_finite(progress):
		return false
	if activity:
		var time := progress * activity.duration
		seek_time(_machine_plan.route_time(activity, time) if _powered() else time)
		return activity != null
	return seek(_machine_plan.progress(progress, lifting) if _powered() else progress)


func _can_take(kg: float) -> bool:
	if not is_finite(kg) or kg < 0. or (_powered() and kg > machine_limits().capacity_kg):
		last_error = "Payload is outside the available drive capacity."
		return false
	return true


func supports(action: String) -> bool:
	return Structure.supports(limbs, action)


func set_limb(socket: String, kind: String, state := "intact") -> bool:
	var result := Structure.change(limbs, socket, kind, state)
	if result.is_empty():
		last_error = "Invalid socket, material or condition for " + socket
		return false
	last_error = ""
	figure.limbs = result
	var blocked := not Structure.accepts(limbs, activity) if activity else (
		not pose.has("action") and not supports("lift" if lifting else "walk")
	)
	if blocked or (_powered() and _payload > machine_limits().capacity_kg):
		var released: Variant = null
		if pose.get("held", lifting):
			released = prop_transform
		park()
		support_lost.emit(socket, released)
	elif activity:
		seek_time(elapsed)
	elif pose.has("action"):
		park()
	else:
		seek(phase)
	return true


## Body-local socket, hinge or end-effector frame. The socket remains
## available for a replacement even after the limb has been removed.
func limb_frame(socket: String, site := "mount") -> Variant:
	var index := Structure.SOCKETS.find(socket)
	if index < 0 or site not in ["mount", "hinge", "tip"]:
		return null
	var state: String = limbs[socket].state
	if (state == "missing" and site != "mount") or (site == "tip" and state.begins_with("missing")):
		return null
	var side := index % 2
	var arm := index < 2
	var l: Dictionary = pose.sides[side]
	var joints := Human.Binding.frames(pose)
	var first := 3 + side * Human.Binding.SIDE
	var target := joints[first + (5 if arm else 0) + int(site == "hinge")]
	if site == "tip":
		target = joints[first + (7 if arm else 3)]
		target.origin = l.hand if arm else l.ball
	return Activity.convert_frame(target)


func park() -> void:
	_payload = 0.
	activity = null
	playing = false
	lifting = false
	elapsed = 0.
	phase = 0.
	prop_transform = Transform3D.IDENTITY
	var rest := Activity.new(rig)
	rest.idle(1.)
	pose = rest.sample(0.)
	pose.displacement = displacement
	_apply_locks()
	_refresh()


func _apply_locks():
	if _powered():
		_machine_plan.fit(pose, rig, limbs)
	for i in 2:
		if limbs[Structure.SOCKETS[i]].state != "locked":
			continue
		# The shoulder still swings. The elbow brace fixes flexion at 52°.
		var l: Dictionary = pose.sides[i]
		var upper: Vector3 = (l.elbow - l.shoulder).normalized()
		var axis := Vector3.RIGHT.slide(upper).normalized()
		var lower := upper.rotated(axis, deg_to_rad(-52.))
		var rotation := Basis(Quaternion((l.wrist - l.elbow).normalized(), lower))
		var palm: Vector3 = l.hand - l.wrist
		l.wrist = l.elbow + lower * rig.arm * .465
		l.hand = l.wrist + rotation * palm
		if l.has("hand_basis"):
			l.hand_basis = rotation * l.hand_basis


func dress(recipe: String) -> bool:
	return _wear(Outfit.recipe(recipe, rig.identity), true)


func tailor(edits: Dictionary) -> bool:
	if not wardrobe or figure.form != Figure.Form.HUMAN or not wardrobe.fit(outfit, edits):
		return false
	wardrobe.configure(human.material, outfit, cutaway)
	_refresh()
	return true


func equip(slot: String, value: Variant) -> bool:
	return _wear(Outfit.change(outfit, slot, value))


func _wear(items: Dictionary, reset := false) -> bool:
	if items.is_empty() or figure.form != Figure.Form.HUMAN:
		return false
	if not wardrobe:
		wardrobe = Wardrobe.new(rig, human.data.sections)
		figure.add_child(wardrobe)
	if not wardrobe.fit(items, {}, reset):
		return false
	outfit = items
	wardrobe.configure(human.material, outfit, cutaway)
	_refresh()
	return true


func equipment_frame(slot: String) -> Variant:
	if not wardrobe or figure.form != Figure.Form.HUMAN or slot not in ["belt", "holster", "pack"]:
		return null
	return Activity.convert_frame(wardrobe.mount(slot, pose))


func set_form(form: Figure.Form) -> void:
	if form not in Figure.Form.values():
		return
	var reapply := _machine_plan and (figure.form == Figure.Form.ROBOT or form == Figure.Form.ROBOT)
	figure.form = form
	_history = false
	if reapply and activity:
		seek_time(elapsed)
	elif reapply and not pose.has("action"):
		seek(phase)
	else:
		_refresh()


## The body owns the node until detach_head returns it to the caller.
func attach_head(head: Node3D, size := 1.) -> bool:
	if get_head() or not is_instance_valid(head) or head.get_parent() != null:
		return false
	if head == self or head.is_ancestor_of(self):
		return false
	_attachment = HeadAttachment.create(head, size)
	if not _attachment:
		return false
	figure.add_child(head)
	_refresh()
	return true


## Return the attached node to the caller, or null for a bare neck.
func detach_head() -> Node3D:
	var head := get_head()
	if head:
		figure.remove_child(head)
		_attachment.release()
	_attachment = null
	_refresh()
	return head


func walk() -> bool:
	return _start_cycle(false)


func lift(payload_kg := 0.) -> bool:
	return _start_cycle(true, payload_kg)


func _start_cycle(load_case: bool, payload_kg := 0.) -> bool:
	if not _can_take(payload_kg):
		return false
	if not supports("lift" if load_case else "walk"):
		last_error = "This cycle needs working limbs at each contact."
		return false
	activity = null
	_payload = payload_kg
	lifting = load_case
	playing = true
	return seek(0.)


func seek(cycle: float) -> bool:
	if not is_finite(cycle) or not supports("lift" if lifting else "walk"):
		last_error = "This cycle is unavailable."
		return false
	last_error = ""
	if not lifting or activity:
		_payload = 0.
	activity = null
	displacement = Transform3D.IDENTITY
	prop_transform = Transform3D.IDENTITY
	elapsed = 0.
	phase = fposmod(cycle, 1.)
	pose = rig.lift(phase) if lifting else rig.walk(phase)
	if lifting:
		prop_transform.origin = Activity.FLIP * pose.box
	_apply_locks()
	_refresh()
	return true


func follow(plan: Activity, payload_kg := 0.) -> bool:
	if not _can_take(payload_kg):
		return false
	if not plan or plan.rig != rig or plan.clips.is_empty() or not Structure.accepts(limbs, plan):
		last_error = "This plan needs a matching rig and working contact points."
		return false
	if _powered():
		last_error = _machine_plan.transfer_error(plan, limbs)
		if not last_error.is_empty():
			return false
	last_error = ""
	_payload = payload_kg
	activity = plan
	playing = true
	lifting = false
	seek_time(0.)
	return true


## Seeking is silent. Only forward playback delivers interval events.
func seek_time(seconds: float) -> void:
	if not activity or not is_finite(seconds):
		return
	# A caller can extend the plan after follow().
	if not Structure.accepts(limbs, activity):
		park()
		last_error = "The changed plan needs an unavailable contact."
		return
	elapsed = clampf(seconds, 0., activity.duration)
	phase = elapsed / activity.duration
	var hands := 3
	if activity.supports:
		hands = int(Structure.functional(limbs.right_arm)) + 2 * int(Structure.functional(limbs.left_arm))
	pose = activity.sample(elapsed, supported_only, hands)
	_apply_locks()
	displacement = pose.displacement
	prop_transform = pose.get("prop_transform", Transform3D.IDENTITY)
	_refresh()


func advance(seconds: float) -> void:
	if not activity or not is_finite(seconds) or seconds <= 0.:
		return
	var start := elapsed
	var plan := activity
	if _powered():
		var time := _machine_plan.route_time(plan, start, true)
		seek_time(_machine_plan.route_time(plan, time + seconds * _rate()))
	else:
		seek_time(start + seconds)
	if not activity:
		return
	if elapsed >= plan.duration:
		playing = false
	for event in plan.events:
		if event.time > start and event.time <= elapsed:
			if event.kind == &"support_lost":
				support_lost.emit("ground", prop_transform if pose.held else null)
				if activity != plan:
					break
			contact.emit(event.kind, event.side, event.time)
			if activity != plan:
				break


func get_head() -> Node3D:
	if not _attachment:
		return null
	var head := _attachment.node
	if is_instance_valid(head) and head.get_parent() == figure:
		return head
	_attachment = null
	return null


func set_detail(value: Detail) -> bool:
	if value not in Detail.values():
		return false
	detail = value
	return true


func projected_height(camera: Camera3D) -> float:
	if not is_inside_tree() or not is_instance_valid(camera) or not camera.is_inside_tree():
		return 0.
	var center := to_global(Vector3.UP * rig.height * .5)
	if camera.is_position_behind(center):
		return 0.
	var radius := camera.global_basis.y.normalized() * rig.height * global_basis.y.length() * .5
	return camera.unproject_position(center + radius).distance_to(camera.unproject_position(center - radius))


func _update_detail():
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var next := detail
	_onscreen = true
	if camera:
		var pixels := projected_height(camera)
		var center := to_global(Vector3.UP * rig.height * .5)
		var viewport := get_viewport().get_visible_rect().grow(pixels)
		_onscreen = pixels > 0. and viewport.has_point(camera.unproject_position(center))
		if next == Detail.AUTO:
			next = active_detail if _history else Detail.CLOSE
			while next > Detail.CLOSE and pixels >= Human.THRESHOLDS[next - 2] * 1.1:
				next -= 1
			while next < Detail.FAR and pixels < Human.THRESHOLDS[next - 1] * (.9 if _history else 1.):
				next += 1
			_history = true
		var head := get_head()
		if head and head.has_method("select_detail") and head.has_method("projected_height"):
			head.call("select_detail", head.call("projected_height", camera))
	elif next == Detail.AUTO:
		next = Detail.CLOSE
		_history = false
	active_detail = next
	if human:
		human.set_level(next)


func _refresh():
	var unit := rig.height / 1.74
	figure.show_upper_neck = not (get_head() and _attachment.apply(pose, unit))
	var torso := figure.form == Figure.Form.HUMAN
	if wardrobe:
		wardrobe.visible = torso
	var coverage := figure.human_coverage()
	var skin := torso or coverage != Vector4.ZERO
	if skin and not human:
		var cache: Cache = _cache.get_ref()
		if not cache:
			cache = Cache.new()
		human = Human.new(cache.acquire(rig), unit)
		figure.add_child(human)
		human.set_tone(skin_color)
	if human:
		human.visible = skin
	_update_detail()
	figure.visible = _onscreen
	if not _onscreen:
		return
	figure.level = active_detail
	figure.pose(pose, unit)
	if skin:
		human.material.set_shader_parameter("coverage", coverage)
		human.material.set_shader_parameter("torso_visible", torso)
		human.apply(pose, phase, torso and figure.show_upper_neck, unit)
		if wardrobe and torso:
			wardrobe.apply(pose, active_detail, human.material, coverage, get_head(),
				outfit, coat_motion, cutaway, wardrobe.history(pose, activity, elapsed, phase))


func _refresh_visibility():
	var visible_before := _onscreen
	var level := active_detail
	_update_detail()
	if visible_before != _onscreen or level != active_detail:
		_refresh()


func _process(delta: float) -> void:
	if playing and activity:
		advance(delta)
	elif playing:
		var t := _machine_plan.clock_at(phase, lifting) if _powered() else phase
		seek_motion(t + delta / motion_duration())
	else:
		_refresh_visibility()
