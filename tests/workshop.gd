extends SceneTree


func _initialize():
	run.call_deferred()


func run():
	var app := preload("res://examples/workshop/main.tscn").instantiate()
	root.add_child(app)
	app.scrub(.34)
	assert(app.paused and app.phase == .34)
	assert(app.bodies[0].pose == app.bodies[1].pose)
	for form in 4:
		app.set_form(form)
		assert(app.bodies[0].phase == .34)
		assert(app.bodies[1].visible == (form == 3))
	app.set_motion(true)
	assert(app.bodies[0].pose.box == app.bodies[1].pose.box)
	var first: Dictionary = app.bodies[0].pose
	app.next_id()
	assert(app.bodies[0].pose != first)
	app.change_id("port/00")
	assert(app.bodies[0].pose == first)
	for build in 7:
		app.build.select(build)
		app.rebuild()
		assert(app.bodies[0].pose == app.bodies[1].pose)
		if build:
			assert(app.bodies[0].rig.type == build - 1)
	app.change_id('Ada "J"')
	var script := GDScript.new()
	script.source_code = "extends Node3D\nfunc _ready():\n" + app.example().indent("\t")
	assert(script.reload() == OK)
	var consumer: Node3D = script.new()
	root.add_child(consumer)
	assert(consumer.get_child_count() == 2)
	assert(consumer.get_child(0).rig.seed.equals(app.bodies[0].rig.seed))
	consumer.free()
	app.open_lab(true)
	assert(app.lab.visible and not app.ui.visible)
	app.lab.scrub(1239.)
	app.lab.draw_pose()
	assert(app.lab.current_angle == 120. and app.lab.stopped)
	app.open_lab(false)
	assert(app.ui.visible and app.bodies[0].phase == .34)
	app.free()
	print("Completed workshop")
	quit()
