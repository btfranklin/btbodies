extends Node3D
## Public node faces Godot's -Z. The internal pose solver uses +Z.
const Figure := preload("anatomy.gd")
const Motion := preload("motion.gd")
var rig: Motion
var figure := Figure.new()
var phase := 0.
var lifting := false
var playing := false
var pose: Dictionary


func _init(motion: Motion, form: Figure.Form):
	rig = motion
	figure.rotation.y = PI
	add_child(figure)
	figure.form = form
	seek(0.)


func set_form(form: Figure.Form) -> void:
	figure.form = form
	figure.pose(pose, rig.height / 1.74)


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
	figure.pose(pose, rig.height / 1.74)


func _process(delta: float) -> void:
	if playing:
		seek(phase + delta / (4. if lifting else rig.period))
