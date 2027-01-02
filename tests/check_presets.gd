extends SceneTree
## Save through the sidebar and reload from disk in a fresh workshop.
const Workshop := preload("res://examples/workshop/main.tscn")
var path := "user://test-presets-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]


func _initialize():
	run.call_deferred()


func start():
	var app := Workshop.instantiate()
	root.add_child(app)
	app.presets.storage_path = path
	return app


func run():
	var app = start()
	app.change_world("2857927793")
	app.change_id('Port "Mira"')
	app.set_form(BTHumanoids.Form.HUMAN)
	app.pelvis.select(BTHumanoids.Pelvis.FEMALE)
	app.build.select(BTHumanoids.Build.TALL + 1)
	app.apply_overrides({"age_years": 55., "muscle": 0., "arm_swing": -.32})
	app.open_head()
	var editor = app.head_editor
	editor.slider.value = .75
	editor.select_group(editor.groups.keys().find("Aging"))
	editor.slider.value = 42.5
	editor.select_group(editor.groups.keys().find("Facial volume"))
	editor.slider.value = -.6
	editor.select_group(editor.groups.keys().find("Creases"))
	editor.slider.value = .87
	editor.select_group(editor.groups.keys().find("Grooming"))
	editor.menu.item_selected.emit(BTFaces.STYLES.hair_style.find("curly"))
	editor.select_group(editor.groups.keys().find("Hair aging"))
	editor.slider.value = 31.
	editor.apply.pressed.emit()
	assert(app.head_edits == {"width": .75, "eyes_onset": 42.5, "temple_volume": -.6, "forehead_lines": .87, "hair_style": "curly", "pigment_age": 31.})
	app.apply_head({"facial_profile": .875, "width": .75, "eyes_onset": 42.5, "temple_volume": -.6, "forehead_lines": .87, "hair_style": "twin_braids",
		"pigment_age":31., "density_age":67.5, "brow_gray":.0, "gray_pattern":"patches", "crown_loss":.4,
		"hair_length": 1.15, "hair_part": -.52, "hair_drop": .79, "thinning": 0., "beard_style": "clean", "brows": false,
		"skin_strength": 0., "lower_duration": 37.25, "skin_tone": .45, "expression": "concern", "smile": 0., "idle": false, "face_detail": "Medium"})
	var path_to_age := [{"age": 24., "hardship": .65, "sun": .4}]
	assert(app.apply_history({"age": 55., "paired": false, "primary": path_to_age,
			"comparison": path_to_age}).is_empty())
	app.open_outfits()
	app.outfits.select_recipe(BTHumanoids.Outfit.RECIPES.find("base"))
	for layer in ["shirt", "strap", "pack"]:
		app.outfits.equip(layer, true)
	app.outfits.equip("outer", "coat")
	app.outfits.change("leather", "fabric")
	app.outfits.select_tab(3)
	var wind = app.outfits.wind
	wind.sliders.heading.value = 270
	wind.sliders.speed.value = 9
	wind.sliders.gusts.value = 45
	assert(app.bodies[0].get_weather().wind.is_equal_approx(Vector3.LEFT*9.))
	wind.overlay.button_pressed = true
	wind.draw()
	wind._process(0.)
	assert(wind.drawing.mesh.get_surface_count() == 1)
	app.outfits.select_tab(2)
	var fitting = app.outfits.fitting
	fitting.try_choice(BTHumanoids.Headwear.STYLES.find("braid_wrap"))
	assert(fitting.request.choice == "braid_wrap")
	fitting.sections.button_pressed = true
	fitting.display()
	assert(app.bodies[0].get_head().has_node("HatAnchor/Sections"))
	fitting.hair.button_pressed = true
	fitting.display()
	assert(not app.bodies[0].get_head().get_node("scalp").visible)
	app.outfits.motion.set_pressed_no_signal(false)
	app.outfits.toggle_motion()
	app.close_editor()
	app.targets.values.reach = .01
	app.choose_motion(2 + app.Route.TASKS.find("Carry case"))
	app.cycles = 2
	app.scrub(.35)
	app.toggle_speed()
	app.zoom = 1.7
	app.orbited = true
	app.yaw = -.28
	app.refresh()
	var saved: Dictionary = app.capture_preset()
	var person: BTHumanoids.Body = app.bodies[0]
	var portrait: BTFaces.Portrait = person.get_head()
	var vertices: PackedVector3Array = portrait.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var guides := portrait.get_hair_guides()
	assert(portrait.get_head_fit().hair.ties.size() == 2)
	var pose := portrait.get_pose()
	var example: String = app.example()
	var eye := app.camera.position as Vector3
	assert(portrait.detail_level == 1 and pose.smile == 0.)
	app.open_presets()
	app.presets.name_field.text = "Mira / 船"
	app.presets.save_current()
	assert(app.presets.selected_name() == "Mira / 船")
	assert(app.presets.create_preset("Mira / 船", saved) != "")
	app.free()

	app = start()
	app.open_presets()
	var library = app.presets
	library.load_button.pressed.emit()
	assert(app.settings.visible and app.capture_preset() == saved)
	assert(app.bodies[0].get_weather().gusts == .45)
	assert(app.outfits.wind.sliders.speed.value == 9.)
	assert(app.camera.position == eye)
	assert(is_equal_approx(app.head_edits.temple_volume, -.6))
	assert(app.head_edits.pigment_age == 31. and app.head_edits.density_age == 67.5)
	assert(app.head_edits.brow_gray == 0. and app.head_edits.gray_pattern == "patches")
	assert(is_equal_approx(app.head_edits.crown_loss,.4))
	assert(is_equal_approx(app.head_edits.forehead_lines, .87))
	assert(app.head_edits.eyes_onset == 42.5 and app.head_edits.lower_duration == 37.25)
	assert(app.head_edits.skin_strength == 0.)
	assert(app.head_edits.facial_profile == .875 and app.bodies[0].identity.traits.facial_profile == .875)
	person = app.bodies[0]
	portrait = person.get_head()
	assert(portrait.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == vertices)
	assert(portrait.get_pose() == pose and person.skin_color == portrait.skin_color)
	assert(portrait.get_hair_guides() == guides)
	assert(not person.auto_head_detail)
	app.zoom = .45
	app.refresh()
	app.scrub(.67)
	assert(portrait.detail_level == 1 and portrait.hair_cost().strands > 0)
	app.open_head()
	app.head_editor.select_group(app.head_editor.groups.keys().find("Portrait detail"))
	assert("Medium" in app.head_editor.hint.text and "triangles" in app.head_editor.hint.text)
	app.close_editor()
	app.zoom = 1.7
	app.scrub(.35)
	app.refresh()
	assert(person.get_headwear().choice == "braid_wrap")
	var impossible := saved.duplicate(true)
	impossible.head.hair_style = "high_tail"
	impossible.headwear = {"choice":"helmet", "restyle":false, "alternatives":[]}
	assert("tie" in app.restore_preset(impossible))
	assert(app.capture_preset() == saved and person.get_head() == portrait)
	var short := saved.duplicate(true)
	short.head.hair_length = .02
	assert("Increase" in app.restore_preset(short))
	assert(person.get_head() == portrait and app.capture_preset() == saved)
	assert(person.outfit.pack and person.outfit.strap and person.tailoring.fabric == "leather")
	assert(not person.coat_motion and person.rig.profile.values.age_years == 55.)
	check_example(app, example)
	assert(library.duplicate_preset("Mira / 船", "Second").is_empty())
	assert(library.rename_preset("Second", "Loader").is_empty())
	app.apply_head({"hair_style": "bare", "hair_length": 0., "face_detail": "Distant"})
	var shaved: Dictionary = app.capture_preset()
	var auto := saved.duplicate(true)
	auto.head.face_detail = "Automatic"
	assert(app.restore_preset(auto).is_empty())
	assert(app.bodies[0].auto_head_detail and app.bodies[0].get_head().detail_level < 3)
	assert(app.restore_preset(shaved).is_empty())
	assert(app.bodies[0].get_head().get_head_fit().hair.style == "bare")
	assert(app.bodies[0].get_head().detail_level == 3)
	app.set_form(BTHumanoids.Form.ROBOT)
	app.choose_motion(1)
	app.structure.configure({"purpose": "heavy_labor", "variant": 17, "drive": "long_piston", "load": .95})
	app.structure.edits = {"left_arm": {"kind": "mechanical", "state": "damaged"}}
	app.apply_head({"layout": "SENTINEL", "aim_x": -.4, "focus": .8, "signal": 1., "skull_jaw": .37})
	app.scrub(.4)
	var robot: Dictionary = app.capture_preset()
	var assembly: Dictionary = app.bodies[0].machine
	var joint: Transform3D = app.bodies[0].get_head().rig.get_bone_pose(1)
	assert(library.update_preset("Loader", robot).is_empty())
	app.change_id("other")
	assert(app.restore_preset(library.read_preset("Loader")).is_empty())
	assert(app.capture_preset() == robot and app.bodies[0].machine == assembly)
	assert(app.bodies[0].limbs.left_arm.state == "damaged")
	assert(app.bodies[0].get_head().rig.get_bone_pose(1) == joint)
	check_example(app, app.example())
	app.set_form(app.COMPARE)
	var pair: Dictionary = app.capture_preset()
	app.set_form(BTHumanoids.Form.GUIDES)
	check_example(app, app.example())
	assert(app.restore_preset(pair).is_empty())
	assert(app.bodies[0].get_head().jaw_open == .37 and app.bodies[1].visible)
	check_example(app, app.example())
	for bad in [{"head": {"layout": "unknown"}}, {"machine": {"frame": "rotary", "drive": "piston"}},
		{"traits": {"muscle": "invalid"}}, {"layers": {"pack": true}}, {"zoom": INF}, {"cycles": .5}]:
		var broken := saved.duplicate(true)
		broken.merge(bad, true)
		assert(not app.restore_preset(broken).is_empty())
		assert(app.capture_preset() == pair)
	assert(library.delete_preset("Loader").is_empty())
	assert(app.restore_preset(library.read_preset("Mira / 船")).is_empty())
	assert(app.capture_preset() == saved)
	check_movement(app, saved)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{")
	file.close()
	assert(library.create_preset("New", pair) != "" and FileAccess.get_file_as_string(path) == "{")
	assert(DirAccess.remove_absolute(path) == OK)
	app.free()
	print("Completed check_presets")
	quit()


func check_movement(app, saved: Dictionary):
	app.choose_motion(0)
	app.scrub(.38)
	app.open_movement()
	var editor = app.movement_editor
	var body_seed: Seedpath.Seed = app.bodies[0].rig.identity
	var outfit_seed: Seedpath.Seed = app.bodies[0].wardrobe.identity
	var initial: Dictionary = app.bodies[0].rig.movement.values
	editor.locks.body.button_pressed = true
	editor.locks.outfit.button_pressed = true
	app.change_id("movement-only")
	assert(app.bodies[0].rig.identity.equals(body_seed))
	assert(app.bodies[0].wardrobe.identity.equals(outfit_seed))
	assert(app.bodies[0].rig.movement.values != initial)
	editor.locks.movement.button_pressed = true
	editor.locks.body.button_pressed = false
	app.change_id("new-body")
	assert(not app.bodies[0].rig.identity.equals(body_seed))
	assert(app.bodies[0].wardrobe.identity.equals(outfit_seed))
	assert(app.bodies[0].rig.movement.values == BTHumanoids.Movement.new(app.person_for("movement")).values)
	var next_motion: Dictionary = BTHumanoids.Movement.PRESETS.Practiced.duplicate()
	editor.preset.item_selected.emit(BTHumanoids.Movement.PRESETS.keys().find("Practiced") + 1)
	editor.edits.restlessness.value = .17
	next_motion.restlessness = .17
	editor.apply.pressed.emit()
	assert(is_equal_approx(app.bodies[0].rig.movement.values.restlessness, next_motion.restlessness))
	assert(app.bodies[0].rig.movement.preferred_hand() == "left")
	editor.compare.item_selected.emit(BTHumanoids.Movement.PRESETS.keys().find("Neutral") + 1)
	var primary: BTHumanoids.Body = app.bodies[0]
	var secondary: BTHumanoids.Body = app.bodies[1]
	assert(secondary.visible and primary.rig.identity.equals(secondary.rig.identity))
	assert(primary.outfit == secondary.outfit and primary.wardrobe.identity.equals(secondary.wardrobe.identity))
	assert(secondary.rig.movement.values == BTHumanoids.Movement.PRESETS.Neutral)
	app.scrub(.38)
	assert(is_equal_approx(primary.phase * primary.rig.period, secondary.phase * secondary.rig.period))
	editor.timing.item_selected.emit(1)
	assert(is_equal_approx(primary.phase, secondary.phase))
	editor.silhouette.button_pressed = true
	assert(app.world.transparent_bg and app.viewport_frame.material and not app.names[0].visible)
	var trial: Dictionary = app.capture_preset()
	app.close_editor()
	assert(app.restore_preset(trial).is_empty() and app.capture_preset() == trial)
	check_example(app, app.example())
	assert(app.restore_preset(saved).is_empty())
	# A preset saved before movement controls uses the displayed identity.
	var earlier := saved.duplicate(true)
	for key in ["movement", "identity_locks", "movement_comparison", "shared_phase", "silhouette"]:
		earlier.erase(key)
	assert(app.restore_preset(earlier).is_empty())
	assert(app.capture_preset() == saved)


func check_example(app, source: String):
	var script := GDScript.new()
	script.source_code = "extends Node3D\nfunc _ready():\n" + source.indent("\t")
	assert(script.reload() == OK)
	var consumer: Node3D = script.new()
	root.add_child(consumer)
	assert(consumer.get_child_count() == (2 if app.bodies[1].visible else 1))
	for i in consumer.get_child_count():
		var shown: BTHumanoids.Body = app.bodies[i]
		var node := consumer.get_child(i)
		var actor: BTHumanoids.Body = node.get_child(0) if app.on_route() else node
		assert(actor.rig.profile.values == shown.rig.profile.values)
		assert(actor.condition == shown.condition)
		if shown.figure.form == BTHumanoids.Form.GUIDES:
			assert(actor.figure.form == shown.figure.form and actor.get_head() == null)
			continue
		assert(actor.identity and shown.identity)
		assert(actor.identity.person.equals(shown.identity.person))
		assert(actor.identity.type == shown.identity.type and actor.identity.layout == shown.identity.layout)
		assert(actor.identity.traits == shown.identity.traits and actor.identity.history == shown.identity.history)
		if actor.figure.form == BTHumanoids.Form.HUMAN:
			check_wearer(actor, shown)
	consumer.free()


func check_wearer(actor: BTHumanoids.Body, shown: BTHumanoids.Body):
	var head: BTFaces.Portrait = actor.get_head()
	var original: BTFaces.Portrait = shown.get_head()
	assert(not actor.auto_head_detail and head.detail_level == original.detail_level)
	assert(actor.skin_color == shown.skin_color and head.get_pose() == original.get_pose())
	assert(head.get_hair_guides() == original.get_hair_guides())
	assert(actor.outfit == shown.outfit and actor.get_headwear().choice == "braid_wrap")
	assert(actor.get_weather().wind.is_equal_approx(shown.get_weather().wind))
	assert(actor.get_weather().gusts == shown.get_weather().gusts)
	# A later task inherits the original experience, including its effect on effort.
	var previous := shown.condition
	for body in [actor, shown]:
		assert(body.set_condition({"fatigue": .6}))
		assert(body.condition.fatigue == .6 and body.condition.effort > 0.)
		assert(body.seek_motion(.35))
	assert(actor.condition == shown.condition and actor.pose == shown.pose)
	assert(actor.limb_frame("left_arm", "tip").is_equal_approx(shown.limb_frame("left_arm", "tip")))
	assert(shown.set_condition(previous))
