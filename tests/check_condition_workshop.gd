extends SceneTree
## Follow a condition timeline in the workshop and restore it in a fresh scene.
const Workshop := preload("res://examples/workshop/main.tscn")
const HUMAN := BTHumanoids.Form.HUMAN
const ROBOT := BTHumanoids.Form.ROBOT
var path := "user://test-condition-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]


func _initialize():
	run.call_deferred()


func start():
	var app = Workshop.instantiate()
	root.add_child(app)
	app.presets.storage_path = path
	app.paused = true
	return app


func run():
	var app = start()
	check_people(app)
	var saved: Dictionary = check_machine(app)
	app.free()

	app = start()
	app.open_presets()
	app.presets.load_button.pressed.emit()
	assert(app.settings.visible and app.capture_preset() == saved)
	assert(app.condition_task == 1 and app.parked())
	assert(app.seek_condition(0.).is_empty())
	assert(app.motion.text == "Lift case" and app.condition_actor().supports("lift"))
	assert(app.condition_actor().condition == {})
	assert(is_equal_approx(app.phase, .31) and app.cycles == 2)
	assert(app.seek_condition(4.).is_empty())
	var example := GDScript.new()
	example.source_code = "extends Node3D\nfunc _ready():\n" + app.example().indent("\t")
	assert(example.reload() == OK)
	var consumer: Node3D = example.new()
	root.add_child(consumer)
	var copy: BTHumanoids.Body = consumer.get_child(0)
	assert(copy.condition == app.condition_actor().condition)
	assert(copy.machine == app.condition_actor().machine)
	consumer.free()
	assert(DirAccess.remove_absolute(path) == OK)
	app.free()
	print("Completed check_condition_workshop")
	quit()


func check_people(app):
	app.set_form(HUMAN)
	app.apply_overrides({"age_years": 43., "muscle": .2})
	app.apply_head({"hair_style": "swept", "beard_style": "clean", "face_detail": "Medium"})
	app.open_outfits()
	app.outfits.select_recipe(BTHumanoids.Outfit.RECIPES.find("coat"))
	app.outfits.equip("hat", false)
	app.close_editor()
	var base: Dictionary = app.capture_preset()
	app.open_condition()
	var panel = app.condition_editor
	assert(panel.visible and panel.events.item_count == 1)
	panel.add_event()
	panel.at.value = 2.
	panel.amount.value = 72.
	panel.set_field()
	assert(app.condition_seconds == 2.)
	assert(app.condition_actor().rig.profile.values.age_years == 72.)
	assert(app.age_controls(app.condition_actor().rig.profile).age_years == 72.)
	assert(app.condition_actor().outfit.outer == "coat" and not app.condition_actor().outfit.hat)
	assert(app.overrides == base.traits and app.head_edits == base.head)
	assert(app.seek_condition(0.).is_empty())
	assert(app.condition_actor().rig.profile.values.age_years == 43.)
	assert(app.condition_actor().outfit.outer == "coat")
	var unchanged: Dictionary = app.capture_preset()
	assert(not app.set_condition_timeline({}, [{"time": 3.}, {"time": 2.}], 0.).is_empty())
	assert(app.capture_preset() == unchanged)
	panel.reset()
	assert(app.capture_preset() == base)


func check_machine(app) -> Dictionary:
	app.set_form(ROBOT)
	app.structure.configure({"purpose": "heavy_labor", "drive": "long_piston", "variant": 7})
	app.apply_head({"layout": "CYCLOPS"})
	app.choose_motion(1)
	app.scrub(.31)
	app.cycles = 2
	var changes := [
		{"time": 1., "duration": 1., "limbs": {"right_arm": {"joint": "elbow", "wear": .7}}},
		{"time": 3., "limbs": {"right_arm": {"state": "locked"}}},
		{"time": 4., "limbs": {"right_arm": {"kind": "mechanical", "state": "intact",
			"replacement": "Drive A", "wear": 0.}}},
	]
	var original: Dictionary = app.condition_actor().machine
	assert(app.set_condition_timeline({}, changes, 3.).is_empty())
	assert(app.parked() and app.condition_task == 1)
	assert(app.condition_actor().machine == original)
	app.open_condition()
	var saved: Dictionary = app.capture_preset()
	app.open_presets()
	app.presets.name_field.text = "Service"
	app.presets.save_current()
	assert(app.presets.selected_name() == "Service")
	app.close_editor()

	app.open_condition()
	var panel = app.condition_editor
	panel.seek(0.)
	panel.toggle()
	app._process(2.5)
	var sampled: Dictionary = app.condition_actor().condition
	assert(app.condition_seconds == 2.5)
	assert(app.seek_condition(2.5).is_empty())
	assert(app.condition_actor().condition == sampled)
	panel.seek(4.)
	assert(app.motion.text == "Lift case")
	assert(app.condition_actor().condition.limbs.right_arm.replacement == "Drive A")
	assert(app.condition_actor().machine == original)
	return saved
