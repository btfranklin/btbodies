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
const Hand := Human.Binding.Model.Hand
const Detail := Human.Detail
const Condition := preload("condition.gd")
const ConditionPose := preload("condition_pose.gd")
var _identity: BTFaces.Identity
var identity: BTFaces.Identity:
	get: return _identity
const History := preload("history.gd")
var _base_rig: Motion
var _base_limbs := Structure.STANDARD
var _condition := {}
var _limits: Dictionary
var condition: Dictionary:
	get:
		return _condition.duplicate(true)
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
## Disable when the caller controls the attached portrait independently.
var auto_head_detail := true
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
const Air := preload("wear/air.gd")
var _air := Air.new()
const Wardrobe := preload("wear/wardrobe.gd")
const Outfit := Wardrobe.Outfit
var wardrobe: Wardrobe
const Headwear := preload("wear/headwear.gd")
var _choice := {}
var _arrangement := {}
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


# The generator supplies an already validated history sample.
func _init(motion: Motion, form: Figure.Form, cache := Cache.new(), initial := {}):
	_cache = weakref(cache)
	_base_rig = motion
	_condition = initial
	rig = Condition.refit(motion, initial)
	_limits = Condition.resolve(_base_limbs, initial)
	figure.limbs = _limits.limbs
	figure.service = initial.get("limbs", {})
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
	if plan and _payload > plan.available(limbs).capacity_kg * _limits.capacity:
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
	if not _machine_plan:
		return {}
	var limits := _machine_plan.available(limbs)
	if _condition.is_empty():
		return limits
	var current := limits.duplicate()
	current.speed *= _limits.speed
	current.capacity_kg *= _limits.capacity
	current.make_read_only()
	return current


func _powered() -> bool:
	return _machine_plan != null and figure.form == Figure.Form.ROBOT


func _rate() -> float:
	if not _powered():
		return _limits.speed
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
	if not is_finite(kg) or kg < 0. or (kg > 0. and kg > condition_limits().capacity_kg):
		last_error = "Payload is outside the available capacity."
		return false
	return true


func supports(action: String) -> bool:
	return Structure.supports(limbs, action)


func set_limb(socket: String, kind: String, state := "intact") -> bool:
	var result := Structure.change(_base_limbs, socket, kind, state)
	if result.is_empty():
		last_error = "Invalid socket, material or condition for " + socket
		return false
	var limits := Condition.resolve(result, _condition)
	last_error = limits.get("error", "")
	if not last_error.is_empty():
		return false
	_base_limbs = result
	return _apply_sample(_condition, limits, socket)


## Shape changes are built off-tree. An abandoned fitting owns its nodes
## until it is released. A successful swap transfers ownership to Figure.
class Fitting:
	var source: WeakRef
	var original: Motion
	var state: Dictionary
	var limits: Dictionary
	var machine: Dictionary
	var plan: MachinePlan
	var base: Dictionary
	var sockets: Dictionary
	var next: Motion
	var skin: Human
	var clothes: Wardrobe
	var items: Dictionary
	var options: Dictionary

	func _notification(what: int):
		if what == NOTIFICATION_PREDELETE:
			if is_instance_valid(skin):
				skin.free()
			if is_instance_valid(clothes):
				clothes.free()


func _sample_condition(state: Dictionary) -> Fitting:
	if _identity and _identity.type == BTFaces.HeadType.HUMAN:
		state = History.resolve(_identity.person, _identity.history, state).condition
	var track := Condition.new(state)
	last_error = track.error
	if not last_error.is_empty():
		return null
	var values := track.sample(0.)
	if _identity and values.get("age_years", _identity.age_years) != _identity.age_years:
		last_error = "Resolve a new identity to change the age of a complete humanoid."
		return null
	var fit := Fitting.new()
	fit.state = values
	fit.limits = Condition.resolve(_base_limbs, values)
	last_error = fit.limits.get("error", "")
	return fit if last_error.is_empty() else null


func validate_condition(state: Dictionary) -> bool:
	return _sample_condition(state) != null


func prepare_condition(state: Dictionary) -> Dictionary:
	var fit := _sample_condition(state)
	return _prepare_fitting(fit) if fit else {}


func _prepare_fitting(fit: Fitting) -> Dictionary:
	fit.source = weakref(self)
	fit.original = rig
	fit.base = _base_limbs
	fit.sockets = limbs
	fit.next = rig
	if Condition.shape(fit.state) != Condition.shape(_condition):
		fit.next = Condition.refit(_base_rig, fit.state)
		fit.machine = machine
		if _machine_plan:
			fit.plan = MachinePlan.new(fit.next, _machine_plan.design)
		if human:
			fit.skin = _make_skin(fit.next)
		if wardrobe:
			fit.items = outfit
			fit.options = tailoring
			fit.clothes = Wardrobe.new(fit.next, fit.skin.data.sections, wardrobe.identity)
			if not fit.clothes.fit(outfit, {}, true) or not fit.clothes.fit(outfit, tailoring):
				last_error = "The current garment cannot be fitted to this shape."
				return {}
	var result := {"fitting": fit}
	result.make_read_only()
	return result


func apply_condition(prepared: Dictionary) -> bool:
	var fit: Fitting = prepared.get("fitting") as Fitting
	# A new injury can disable a grip while the next shape is being fitted.
	if (not fit or not fit.source or fit.source.get_ref() != self or fit.original != rig
			or fit.base != _base_limbs or fit.sockets != limbs):
		last_error = "Prepare a fitting for this body and its current sockets."
		return false
	if fit.next != rig:
		if not is_same(fit.machine, machine):
			last_error = "Prepare the fitting again after changing the machine."
			return false
		if activity or playing or lifting:
			last_error = "Park before changing body shape."
			return false
		if is_instance_valid(fit.skin) != is_instance_valid(human) or fit.items != (outfit if wardrobe else {}) or fit.options != tailoring:
			last_error = "Prepare the fitting again after changing the outfit or form."
			return false
		if wardrobe and not wardrobe.identity.equals(fit.clothes.identity):
			last_error = "Prepare the fitting again after changing the outfit identity."
			return false
		rig = fit.next
		_machine_plan = fit.plan
		if wardrobe:
			wardrobe.free()
			wardrobe = fit.clothes
			fit.clothes = null
			figure.add_child(wardrobe)
			wardrobe.configure(fit.skin.material, outfit, cutaway)
			if _arrangement:
				wardrobe.accessories.fit_layers(get_head(), _arrangement)
		if human:
			human.free()
			human = fit.skin
			fit.skin = null
			human.set_tone(skin_color)
			figure.add_child(human)
	fit.source = null
	return _apply_sample(fit.state, fit.limits)


func set_condition(state: Dictionary) -> bool:
	# A short-term edit needs neither a skin nor an off-tree wardrobe.
	var fit := _sample_condition(state)
	if not fit:
		return false
	if Condition.shape(fit.state) == Condition.shape(_condition):
		return _apply_sample(fit.state, fit.limits)
	if activity or playing or lifting:
		last_error = "Park before changing body shape."
		return false
	var prepared := _prepare_fitting(fit)
	return not prepared.is_empty() and apply_condition(prepared)


func condition_limits() -> Dictionary:
	var result := _limits.duplicate(true)
	var p := rig.profile
	result.age_years = p.values.age_years
	var power := machine_limits() if _powered() else {}
	var capacity := (24. + 9. * p.muscle - 3. * p.age) * (1. - .78 * p.youth)
	result.capacity_kg = power.get("capacity_kg", capacity * _limits.capacity)
	if not supports("lift"):
		result.capacity_kg = 0.
	result.speed = _rate()
	if _powered() and result.limiting == "":
		for socket in limbs:
			if limbs[socket].state == "damaged":
				result.limiting = socket.capitalize() + " • drive"
				break
	return result


func _apply_sample(state: Dictionary, next: Dictionary, changed := "") -> bool:
	last_error = ""
	_condition = state
	_limits = next
	var limbs_changed: bool = limbs != next.limbs
	figure.limbs = next.limbs
	figure.service = _condition.get("limbs", {})
	var blocked := not Structure.accepts(limbs, activity) if activity else (
		not pose.has("action") and not supports("lift" if lifting else "walk")
	)
	if not blocked and _powered() and activity and limbs_changed:
		blocked = not _machine_plan.transfer_error(activity, limbs).is_empty()
	if blocked or (_payload > 0. and _payload > condition_limits().capacity_kg):
		var released: Variant = prop_transform if pose.get("held", lifting) else null
		var socket: String = changed if changed else next.socket
		park()
		support_lost.emit(socket if socket else "capacity", released)
	elif activity:
		seek_time(elapsed)
	elif pose.has("action"):
		park()
	else:
		seek(phase)
	return true


func _make_skin(model: Motion) -> Human:
	var cache: Cache = _cache.get_ref()
	if not cache:
		cache = Cache.new()
	return Human.new(cache.acquire(model), model.height / 1.74)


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


## Pose a body from a host solver. Start from this rig's stand() or walk().
## The caller owns placement and contact events. Keep the source sample reusable.
func apply_pose(sample: Dictionary, seconds: float) -> bool:
	if not is_finite(seconds) or not _complete_pose(sample):
		last_error = "Supply a complete rig pose and a finite time."
		return false
	last_error = ""
	activity = null
	_payload = 0.
	playing = false
	lifting = false
	elapsed = seconds
	phase = fposmod(seconds / rig.period, 1.)
	displacement = sample.get("displacement", Transform3D.IDENTITY)
	prop_transform = sample.get("prop_transform", Transform3D.IDENTITY)
	pose = sample.duplicate(true)
	pose.action = sample.get("action", &"external")
	pose.displacement = displacement
	for limb: Dictionary in pose.sides:
		limb.get_or_add("curl", 1. if Hand.has_grip(pose, limb) else .4)
		limb.get_or_add("support_y", minf(limb.heel.y, minf(limb.ball.y, limb.toe.y)))
		limb.get_or_add("planted", false)
	_apply_locks()
	if figure.form == Figure.Form.HUMAN:
		for i in 2:
			var limb: Dictionary = pose.sides[i]
			if limb.has("hand_basis") and not Hand.has_grip(pose, limb):
				Hand.fit_wrist(limb, i)
	_refresh()
	return true


static func _complete_pose(sample: Dictionary) -> bool:
	if not sample.has_all(["pelvis", "back", "chest", "axis", "collar", "neck", "skull", "neck_scale", "span", "sides"]):
		return false
	if sample.sides is not Array or sample.sides.size() != 2 or sample.back is not Array or sample.back.size() < 3:
		return false
	for limb in sample.sides:
		if limb is not Dictionary or not limb.has_all(["shoulder", "elbow", "wrist", "hand", "scapula",
				"clavicle", "hip", "knee", "ankle", "heel", "ball", "toe"]):
			return false
		if not Hand.valid_controls(limb):
			return false
		if limb.get("planted", false) and limb.has("support_normal") and not limb.has("pivot"):
			return false
	return true


func _clock() -> float:
	return elapsed if pose.has("action") else phase * (4. if lifting else rig.period)


func _apply_locks():
	if not _condition.is_empty():
		ConditionPose.apply(pose, rig, _limits, phase, _clock())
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


func dress(recipe: String, clothing_identity: Seedpath.Seed = null,
		slots := {}, edits := {}) -> bool:
	var source := clothing_identity if clothing_identity else rig.identity
	var base := Outfit.recipe(recipe, source)
	var items := Outfit.combine(base, slots)
	if items.is_empty():
		return false
	# Keep the pattern chosen by the recipe, just as successive equip calls do.
	var garment: String = "shirt" if base.outer == "none" else base.outer
	var options := Wardrobe.Patterns.change(Wardrobe.Patterns.defaults(source, garment), edits)
	return not options.is_empty() and _wear(items, options, source)


func tailor(edits: Dictionary) -> bool:
	if not wardrobe or figure.form != Figure.Form.HUMAN or not wardrobe.fit(outfit, edits):
		return false
	wardrobe.configure(human.material, outfit, cutaway)
	_refresh()
	return true


func equip(slot: String, value: Variant) -> bool:
	return _wear(Outfit.change(outfit, slot, value))


func get_headwear() -> Dictionary:
	return _arrangement.duplicate(true)


func equip_headwear(choice: String, restyle := false, alternatives := []) -> Dictionary:
	if not get_head() or figure.form != Figure.Form.HUMAN:
		return Headwear.refused("Fit headwear on an attached human head.")
	var request := {"choice": choice, "restyle": restyle, "alternatives": alternatives.duplicate()}
	var plan := _plan_hat(get_head(), request)
	if plan.get("decision") == "incompatible":
		last_error = plan.reason
		return plan
	if not _wear(Outfit.change(outfit, "hat", choice != "none"), {}, null, request, plan):
		return Headwear.refused("The outfit could not be fitted.")
	return plan.duplicate(true)


func _plan_hat(head: Node3D, request: Dictionary) -> Dictionary:
	if request.is_empty():
		if not Headwear.supports(head):
			return {}
		# A recipe's plain hat follows the measured band where available.
		return Headwear.plan(head, "desert_hat", true)
	return Headwear.plan(head, request.choice, request.restyle, request.alternatives)


func _apply_hat(head: Node3D, plan: Dictionary):
	if _arrangement or plan:
		_arrangement = plan if plan.get("choice", "none") != "none" else {}
		if Headwear.supports(head):
			head.call("fit_headwear", plan.get("patterns", []), plan.get("restyle", false))
		wardrobe.accessories.fit_layers(head, _arrangement)


func _wear(items: Dictionary, options := {}, source: Seedpath.Seed = null, request := {}, plan := {}) -> bool:
	if items.is_empty() or figure.form != Figure.Form.HUMAN:
		return false
	var changing: bool = not options.is_empty() or items.hat != outfit.hat or not request.is_empty()
	if items.hat and get_head():
		last_error = Wardrobe.Accessories.hat_error(get_head())
		if not last_error.is_empty():
			return false
		if changing and plan.is_empty():
			plan = _plan_hat(get_head(), request)
			if plan.get("decision") == "incompatible":
				last_error = plan.reason
				return false
	if not wardrobe or (source and not wardrobe.identity.equals(source)):
		var fitted := Wardrobe.new(rig, human.data.sections, source)
		if not fitted.fit(items, options):
			fitted.free()
			return false
		if wardrobe:
			wardrobe.free()
		wardrobe = fitted
		figure.add_child(wardrobe)
	elif not wardrobe.fit(items, options):
		return false
	outfit = items
	if changing:
		_choice = request if items.hat else {}
		_apply_hat(get_head(), plan)
		last_error = ""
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
	if _identity and form != figure.form:
		last_error = "Generate the matching identity or detach the current head before changing form."
		return
	var reapply := _machine_plan and (figure.form == Figure.Form.ROBOT or form == Figure.Form.ROBOT)
	if form != figure.form and _arrangement and get_head():
		if form == Figure.Form.HUMAN:
			get_head().call("fit_headwear", _arrangement.patterns, _arrangement.restyle)
		elif figure.form == Figure.Form.HUMAN:
			get_head().call("fit_headwear", [])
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
	if outfit.hat:
		last_error = Wardrobe.Accessories.hat_error(head)
		if not last_error.is_empty():
			return false
	var plan := _plan_hat(head, _choice) if outfit.hat and figure.form == Figure.Form.HUMAN else {}
	if plan.get("decision") == "incompatible":
		last_error = plan.reason
		return false
	_attachment = HeadAttachment.create(head, size)
	if not _attachment:
		return false
	figure.add_child(head)
	if plan:
		_apply_hat(head, plan)
	if head.has_signal("fittings_changed"):
		head.connect("fittings_changed", _refit_hat)
	_refresh()
	return true


# A portrait can seek or play while the body holds its pose.
func _refit_hat() -> void:
	if wardrobe and outfit.hat and figure.form == Figure.Form.HUMAN and get_head():
		var items := wardrobe.accessories
		items.crown.visible = items.fit_hat(get_head())
		last_error = items.last_error
		_air.apply(get_head(), items.crown)


## Return the attached node to the caller, or null for a bare neck.
func detach_head() -> Node3D:
	var head := get_head()
	if head:
		if head.has_signal("fittings_changed") and head.is_connected("fittings_changed", _refit_hat):
			head.disconnect("fittings_changed", _refit_hat)
		if _arrangement:
			_apply_hat(head, {})
		if head.has_method("sample_hair_motion"):
			head.call("sample_hair_motion", {})
		figure.remove_child(head)
		_attachment.release()
		if wardrobe:
			wardrobe.accessories.crown.hide()
	_attachment = null
	_identity = null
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
	var hands := int(Structure.functional(limbs.right_arm)) + 2 * int(Structure.functional(limbs.left_arm))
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
		seek_time(start + seconds * _rate())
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
		if not _onscreen:
			return
		if next == Detail.AUTO:
			next = active_detail if _history else Detail.CLOSE
			while next > Detail.CLOSE and pixels >= Human.THRESHOLDS[next - 2] * 1.1:
				next -= 1
			while next < Detail.FAR and pixels < Human.THRESHOLDS[next - 1] * (.9 if _history else 1.):
				next += 1
			_history = true
	elif next == Detail.AUTO:
		next = Detail.CLOSE
		_history = false
	active_detail = next


func _update_head_detail():
	var head := get_head()
	if not auto_head_detail or not head or not head.has_method("select_detail") or not head.has_method("projected_height"):
		return
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera:
		head.call("select_detail", head.call("projected_height", camera))


## Supply velocity (m/s) and gravity (m/s²) in route-start coordinates.
## Omit time to follow the action. The complete settings replace the last.
func set_weather(options: Dictionary) -> bool:
	if not Air.valid(options):
		return false
	_air.settings = options.duplicate()
	_refresh()
	return true


func get_weather() -> Dictionary:
	return _air.settings.duplicate()


## Diagnostic points and spheres in the internal figure's local frame.
func get_air_sample() -> Dictionary:
	var result := _air.frame.duplicate(true)
	result.fabric = _air.fabric.duplicate(true)
	return result


func _refresh():
	_update_detail()
	_refresh_figure()


func _refresh_figure():
	var torso := figure.form == Figure.Form.HUMAN
	if wardrobe:
		wardrobe.visible = torso
	var coverage := figure.human_coverage()
	var skin := torso or coverage != Vector4.ZERO
	if skin and not human:
		human = _make_skin(rig)
		figure.add_child(human)
		human.set_tone(skin_color)
	if human:
		human.visible = skin
	figure.visible = _onscreen
	if not _onscreen:
		return
	var unit := rig.height / 1.74
	var depth := .118 * rig.profile.ribs.y + (.015 if outfit.outer == "none" else .032)
	figure.show_upper_neck = not (get_head() and _attachment.apply(pose, unit, depth))
	_update_head_detail()
	if human:
		human.set_level(active_detail)
	figure.level = active_detail
	figure.pose(pose, unit)
	if skin:
		human.material.set_shader_parameter("coverage", coverage)
		human.material.set_shader_parameter("torso_visible", torso)
		human.apply(pose, phase, torso and figure.show_upper_neck, unit)
	var head := get_head()
	var worn := wardrobe if torso else null
	if not worn and not head:
		return
	var past := Callable()
	if not _air.settings.get("reset", false) and (activity or not pose.has("displacement")):
		past = Air.history(rig, pose, activity, elapsed, phase)
	var needs_guides: bool = head and (head.has_method("sample_hair_motion") or (worn and outfit.hat))
	_air.sample(pose, _clock(), unit, worn, outfit, past, active_detail == Detail.FAR, needs_guides)
	if worn:
		worn.apply(pose, active_detail, human.material, coverage, head,
			outfit, coat_motion, cutaway, past, _air.frame)
	if needs_guides:
		_air.apply(head, worn.accessories.crown if worn and outfit.hat else null)


func _refresh_visibility():
	var visible_before := _onscreen
	var level := active_detail
	_update_detail()
	if visible_before != _onscreen or level != active_detail:
		_refresh_figure()
	elif _onscreen:
		_update_head_detail()


func _process(delta: float) -> void:
	if playing and activity:
		advance(delta)
	elif playing:
		var t := _machine_plan.clock_at(phase, lifting) if _powered() else phase
		seek_motion(t + delta / motion_duration())
	else:
		_refresh_visibility()
