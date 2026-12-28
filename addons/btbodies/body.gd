extends Node3D
## Public node faces Godot's -Z. The internal pose solver uses +Z.
const Figure := preload("anatomy.gd")
const HeadAttachment := preload("head_attachment.gd")
const Motion := preload("motion.gd")
var rig: Motion
var figure := Figure.new()
var phase := 0.
var lifting := false
var playing := false
var pose: Dictionary
var _attachment: HeadAttachment


func _init(motion: Motion, form: Figure.Form):
	rig = motion
	figure.rotation.y = PI
	add_child(figure)
	figure.form = form
	seek(0.)


func set_form(form: Figure.Form) -> void:
	figure.form = form
	_refresh()


## The body owns the node until detach_head returns it to the caller.
func attach_head(head: Node3D, size := 1.) -> bool:
	if _has_attachment() or not is_instance_valid(head) or head.get_parent() != null:
		return false
	if head == self or head.is_ancestor_of(self):
		return false
	_attachment = HeadAttachment.create(head, size)
	if not _attachment:
		return false
	figure.show_head = false
	figure.add_child(head)
	_refresh()
	return true


## Leave the neck visible. A built-in head has no separate node to return.
func detach_head() -> Node3D:
	var head: Node3D
	if _has_attachment():
		head = _attachment.node
		figure.remove_child(head)
		_attachment.release()
	_attachment = null
	figure.show_head = false
	_refresh()
	return head


func restore_head() -> bool:
	if _has_attachment():
		return false
	figure.show_head = true
	_refresh()
	return true


func walk() -> void:
	lifting = false
	playing = true
	seek(0.)


func lift() -> void:
	lifting = true
	playing = true
	seek(0.)


func seek(cycle: float) -> void:
	phase = fposmod(cycle, 1.)
	pose = rig.lift(phase) if lifting else rig.walk(phase)
	_refresh()


func _has_attachment() -> bool:
	if not _attachment:
		return false
	var head := _attachment.node
	if is_instance_valid(head) and head.get_parent() == figure:
		return true
	_attachment = null
	return false


func _refresh():
	var unit := rig.height / 1.74
	figure.show_upper_neck = not (_has_attachment() and _attachment.apply(pose, unit))
	figure.pose(pose, unit)


func _process(delta: float) -> void:
	if playing:
		seek(phase + delta / (4. if lifting else rig.period))
