extends Node3D
## Public node faces Godot's -Z. The internal pose solver uses +Z.
const Figure := preload("anatomy.gd")
const HeadAttachment := preload("head_attachment.gd")
const Activity := preload("activity.gd")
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
var _attachment: HeadAttachment
const Wardrobe := preload("wear/wardrobe.gd")
const Outfit := Wardrobe.Outfit
var wardrobe: Wardrobe
var outfit: Dictionary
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
	seek(0.)


func dress(recipe: String) -> bool:
	return _wear(Outfit.recipe(recipe, rig.identity))


func equip(slot: String, value: Variant) -> bool:
	return _wear(Outfit.change(outfit, slot, value))


func _wear(items: Dictionary) -> bool:
	if items.is_empty() or figure.form != Figure.Form.HUMAN:
		return false
	if not wardrobe:
		wardrobe = Wardrobe.new(rig, human.data.sections)
		figure.add_child(wardrobe)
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
	figure.form = form
	_history = false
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


func walk() -> void:
	lifting = false
	playing = true
	seek(0.)


func lift() -> void:
	lifting = true
	playing = true
	seek(0.)


func seek(cycle: float) -> void:
	activity = null
	displacement = Transform3D.IDENTITY
	prop_transform = Transform3D.IDENTITY
	elapsed = 0.
	phase = fposmod(cycle, 1.)
	pose = rig.lift(phase) if lifting else rig.walk(phase)
	_refresh()


func follow(plan: Activity) -> bool:
	if not plan or plan.rig != rig or plan.clips.is_empty():
		return false
	activity = plan
	playing = true
	lifting = false
	seek_time(0.)
	return true


## Seeking is silent. Only forward playback delivers interval events.
func seek_time(seconds: float) -> void:
	if not activity or not is_finite(seconds):
		return
	elapsed = clampf(seconds, 0., activity.duration)
	phase = elapsed / activity.duration
	pose = activity.sample(elapsed)
	displacement = pose.displacement
	prop_transform = pose.get("prop_transform", Transform3D.IDENTITY)
	_refresh()


func advance(seconds: float) -> void:
	if not activity or not is_finite(seconds) or seconds <= 0.:
		return
	var start := elapsed
	var plan := activity
	seek_time(start + seconds)
	if elapsed >= plan.duration:
		playing = false
	for event in plan.events:
		if event.time > start and event.time <= elapsed:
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
	if wardrobe:
		wardrobe.visible = figure.form == Figure.Form.HUMAN
	if figure.form != Figure.Form.HUMAN:
		if human:
			human.hide()
		figure.pose(pose, unit)
		return
	if not human:
		var cache: Cache = _cache.get_ref()
		if not cache:
			cache = Cache.new()
		human = Human.new(cache.acquire(rig), unit)
		figure.add_child(human)
		human.set_tone(skin_color)
	if not human.visible or figure.cursor:
		for piece in figure.pool:
			piece.hide()
		figure.cursor = 0
		figure.actuators.clear()
		human.show()
	_update_detail()
	if _onscreen:
		human.apply(pose, phase, figure.show_upper_neck, unit)
		if wardrobe:
			wardrobe.apply(self, get_head())


func _refresh_visibility():
	var refresh := not _onscreen
	var level := active_detail
	_update_detail()
	if (refresh or level != active_detail) and _onscreen and human and figure.form == Figure.Form.HUMAN:
		human.apply(pose, phase, figure.show_upper_neck, rig.height / 1.74)
		if wardrobe:
			wardrobe.apply(self, get_head())


func _process(delta: float) -> void:
	if playing and activity:
		advance(delta)
	elif playing:
		seek(phase + delta / (4. if lifting else rig.period))
	elif figure.form == Figure.Form.HUMAN:
		_refresh_visibility()
