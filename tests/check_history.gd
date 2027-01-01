extends SceneTree
## Exercise the body-only adapter, then reconstruct both clothed actors
## from the preset and the workshop's copied example.
const Workshop := preload("res://examples/workshop/main.tscn")
const History := BTHumanoids.History
const HARD := {"hardship":.9,"health":.12,"weight":-.8,"nutrition":.12,"training":.4}
var person := Seedpath.create(2857927792).child("person","port/00")


func _initialize():
	run.call_deferred()


func run():
	assert(History.resolve(person,{}).condition == {})
	assert(History.resolve(person,{"training":NAN}).error)
	assert(History.resolve(person,{"sun":1.2}).error)
	var input := {"weight":0.,"effort":0.}
	var resolved := History.resolve(person,HARD,input)
	assert(resolved.condition.weight == 0. and resolved.condition.effort == 0.)
	assert(input.size() == 2)
	check_actor()
	var app = Workshop.instantiate()
	root.add_child(app)
	app.paused = true
	app.open_condition()
	app.open_history()
	var dialog = app.get_child(-1)
	dialog.age.value = 55.
	dialog._apply()
	assert(app.history_pair() and app.bodies[1].visible)
	var recipe: Dictionary = app.capture_preset()
	assert(recipe.history.age == 55. and recipe.history.paired)
	var left: BTHumanoids.Body = app.bodies[0]
	var right: BTHumanoids.Body = app.bodies[1]
	assert(left.rig.identity.hex == right.rig.identity.hex)
	assert(left.outfit == right.outfit and left.rig.movement.values == right.rig.movement.values)
	assert(left.rig.profile.values.age_years == 55. and right.rig.profile.values.age_years == 55.)
	assert(left.skin_color != right.skin_color and left.skin_color == left.get_head().skin_color)
	assert(right.condition_limits().speed < left.condition_limits().speed)
	var states := [left.condition,right.condition]
	var colors := [left.skin_color,right.skin_color]
	var invalid := recipe.duplicate(true)
	invalid.history.primary.append({"age":23.})
	assert(app.restore_preset(invalid) and app.capture_preset() == recipe)
	assert(app.apply_history({}).is_empty())
	assert(app.restore_preset(JSON.parse_string(JSON.stringify(recipe,"",false,true))).is_empty())
	for i in 2:
		assert(app.bodies[i].condition == states[i] and app.bodies[i].skin_color == colors[i])
	assert(app.set_condition_timeline({"age_years":70.,"weight":0.},[{"time":2.,"effort":.35}],2.).is_empty())
	for actor in app.bodies:
		assert(actor.condition.weight == 0. and actor.condition.effort == .35)
		assert(actor.rig.profile.values.age_years == 70.)
	var example := GDScript.new()
	example.source_code = "extends Node3D\nfunc _ready():\n" + app.example().indent("\t")
	assert(example.reload() == OK)
	var consumer: Node3D = example.new()
	root.add_child(consumer)
	for i in 2:
		var copy: BTHumanoids.Body = consumer.get_child(i)
		assert(copy.condition == app.bodies[i].condition)
		assert(copy.skin_color == app.bodies[i].skin_color)
		assert(copy.outfit == app.bodies[i].outfit)
	consumer.free()
	app.free()
	await process_frame
	print("Completed check_history")
	quit()


func check_actor():
	var body := BTHumanoids.new().generate_body(person)
	var base := body.rig
	var result := History.resolve(person,HARD)
	assert(result.limits.size() == 1 and result.condition.weight == -1.)
	assert(body.set_condition(result.condition),body.last_error)
	assert(body.rig.thigh == base.thigh and body.rig.shin == base.shin and body.rig.arm == base.arm)
	assert(body.rig.movement.values == base.movement.values)
	var slow: float = body.condition_limits().speed
	assert(slow < 1.)
	assert(body.lift(2.) and body.seek_motion(.53))
	var prop := body.prop_transform
	var existing := body.pose.duplicate(true)
	var rested := HARD.duplicate()
	rested.recovery = 1.
	assert(body.set_condition(History.resolve(person,rested).condition))
	assert(body.condition_limits().speed > slow and body.prop_transform == prop)
	for i in 2:
		for key in ["wrist","hand","heel","toe"]:
			assert(existing.sides[i][key] == body.pose.sides[i][key])
	assert(body.set_condition(result.condition) and body.pose == existing)
	body.free()
