extends SceneTree


func _initialize():
	run.call_deferred()


func run():
	var app := preload("res://examples/workshop/main.tscn").instantiate()
	root.add_child(app)
	app.scrub(.34)
	assert(app.paused and app.phase == .34)
	assert(app.bodies[0].pose == app.bodies[1].pose)
	for form in app.FORMS.size():
		app.set_form(form)
		assert(app.bodies[0].phase == .34)
		assert(app.bodies[1].visible == (form == app.COMPARE))
		if form == 0:
			assert(app.bodies[0].get_head() == null)
		elif form == BTHumanoids.Form.HUMAN:
			var human: BTHumanoids.Body = app.bodies[0]
			assert(human.get_head() is BTFaces.Portrait)
			assert(human.skin_color == human.get_head().get("skin_color"))
			app.detail.select(BTHumanoids.Detail.FAR)
			app.detail.item_selected.emit(BTHumanoids.Detail.FAR)
			assert(human.active_detail == BTHumanoids.Detail.FAR)
			var example := GDScript.new()
			example.source_code = "extends Node3D\nfunc _ready():\n" + app.example().indent("\t")
			assert(example.reload() == OK)
		else:
			assert(app.bodies[0].get_head().name == ("Robot" if form == 2 else "Skull"))
	var skull: MeshInstance3D = app.bodies[0].get_head()
	var robot: MeshInstance3D = app.bodies[1].get_head()
	assert(robot.name == "Robot")
	var walk_time: float = app.phase * app.bodies[0].rig.period
	assert(is_equal_approx(skull.time_seconds, walk_time))
	assert(is_equal_approx(robot.time_seconds, walk_time))
	app.choose_motion(1)
	assert(is_equal_approx(skull.time_seconds, .34 * 4.))
	assert(is_equal_approx(robot.time_seconds, skull.time_seconds))
	app.scrub(.85)
	assert(is_equal_approx(skull.jaw_open, 1.))
	app.scrub(.34)
	assert(app.bodies[0].get_head() == skull)
	assert(app.bodies[1].get_head() == robot)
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
	app.pelvis.select(BTHumanoids.Pelvis.FEMALE)
	app.change_id('Ada "J"')
	var script := GDScript.new()
	script.source_code = "extends Node3D\nfunc _ready():\n" + app.example().indent("\t")
	assert(script.reload() == OK)
	var consumer: Node3D = script.new()
	root.add_child(consumer)
	assert(consumer.get_child_count() == 2)
	assert(consumer.get_child(0).rig.seed.equals(app.bodies[0].rig.seed))
	assert(consumer.get_child(0).rig.width == app.bodies[0].rig.width)
	for i in 2:
		var copied: MeshInstance3D = consumer.get_child(i).get_head()
		var shown: MeshInstance3D = app.bodies[i].get_head()
		assert(copied.name == shown.name and copied.playing)
		var points := copied.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
		assert(points == shown.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	consumer.free()
	app.open_lab(app.Tab.ELBOW)
	assert(app.lab.visible and not app.ui.visible)
	app.lab.scrub(1239.)
	app.lab.draw_pose()
	assert(app.lab.current_angle == 120. and app.lab.stopped)
	app.open_lab(app.Tab.SHOULDER)
	app.lab.scrub(1239.)
	app.lab.draw_pose()
	assert(app.lab.current_angle == 150. and app.lab.stopped)
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = KEY_2
	app.lab._input(event)
	assert(app.lab.guides[1].visible and app.lab.clock == 5.)
	event.keycode = KEY_3
	app.lab._input(event)
	assert(app.lab.objects[0].visible and app.lab.clock == 10.)
	app.open_lab(app.Tab.REACH)
	app.lab.scrub(640.)
	app.lab.draw_pose()
	assert(app.lab.current_angle == 60. and app.lab.stopped)
	event.keycode = KEY_2
	app.lab._input(event)
	assert(app.lab.guides[0].visible and app.lab.guides[1].visible)
	event.keycode = KEY_3
	app.lab._input(event)
	app.lab.scrub(41.)
	app.lab.draw_pose()
	assert(app.lab.objects[1].visible and app.lab.current_angle == 0.)
	event.keycode = KEY_RIGHT
	app.lab._input(event)
	assert(app.lab.current_angle == 1.)
	app.open_lab(app.Tab.LEG)
	assert(app.lab.rig == app.bodies[0].rig)
	app.lab.scrub(640.)
	app.lab.draw_pose()
	assert(app.lab.current_angle == 60. and app.lab.objects[1].mesh != null)
	event.keycode = KEY_4
	app.lab._input(event)
	assert(app.lab.guides[1].visible and app.lab.clock == 12.)
	assert(app.lab.profiles[1].width == app.bodies[0].rig.width)
	event.keycode = KEY_2
	app.lab._input(event)
	assert(app.lab.objects[0].visible and app.lab.clock == 4.)
	app.open_lab(app.Tab.HAND)
	assert(app.lab.rig == app.bodies[0].rig)
	event.keycode = KEY_2
	app.lab._input(event)
	app.lab.scrub(875.)
	app.lab.draw_pose()
	assert(
		app.lab.clock == 4. and app.lab.Hand.closure_at(app.lab.current_angle / app.lab.limit) == 1.
	)
	assert(app.lab.cases[1].visible and app.lab.objects[1].mesh != null)
	event.keycode = KEY_4
	app.lab._input(event)
	assert(app.lab.far_hands[1].visible and app.lab.clock == 12.)
	assert(app.lab.far_hands[1].mesh == app.lab.objects[1].mesh)
	app.open_lab(app.Tab.FOOT)
	assert(app.lab.rig == app.bodies[0].rig)
	app.lab.scrub(640.)
	app.lab.draw_pose()
	assert(app.lab.current_angle == 60. and app.lab.objects[1].mesh != null)
	event.keycode = KEY_3
	app.lab._input(event)
	assert(app.lab.skin_material.get_shader_parameter("show_contact"))
	event.keycode = KEY_4
	app.lab._input(event)
	assert(app.lab.other[1].visible and app.lab.other[1].mesh != null)
	assert(app.lab.meters[3].visible and app.lab.clock == 12.)
	app.open_lab(app.Tab.FULL)
	assert(app.lab.rig == app.bodies[0].rig)
	assert(app.lab.views[0].head.mesh == app.lab.views[1].head.mesh)
	assert(not app.lab.views[0].props.visible)
	assert(app.lab.model.skin_color == app.lab.views[0].head.skin_color)
	assert(app.lab.model.colors.has(app.lab.model.skin_color))
	for scene in [KEY_3, KEY_4]:
		event.keycode = scene
		app.lab._input(event)
		app.lab.scrub(640.)
		app.lab.draw_pose()
		assert(app.lab.current_angle == 60. and app.lab.stopped)
		for i in 2:
			assert(app.lab.views[i].props.visible and app.lab.objects[i].mesh != null)
		assert(app.lab.views[0].head.transform == app.lab.views[1].head.transform)
		assert(app.lab.views[0].head.get_pose() == app.lab.views[1].head.get_pose())
		assert(app.lab.views[0].head.elapsed == 2.)
		var head: BTFaces.Portrait = app.lab.views[0].head
		var material: ShaderMaterial = head.get_active_material(0)
		var opening: Transform3D = head.transform * material.get_shader_parameter("collar")
		var collar: Transform3D = BTHumanoids.HeadAttachment.collar(app.lab.rig.lift(.5))
		assert(opening.origin.is_equal_approx(collar.origin))
		assert(opening.basis.z.normalized().dot(-collar.basis.z) > .999)
	var original: ArrayMesh = app.lab.views[0].head.mesh
	app.lab.zoom = .125
	app.lab.draw_pose()
	assert(app.lab.views[0].head.detail_level == 0)
	assert(app.lab.views[0].head.mesh == app.lab.views[1].head.mesh)
	app.open_lab(app.Tab.MOTION)
	app.change_id("port/05")
	app.open_lab(app.Tab.FULL)
	assert(app.lab.rig.identity.equals(Seedpath.create(app.WORLD).child("person", "port/05")))
	var other: ArrayMesh = app.lab.views[0].head.mesh
	var vertices: PackedVector3Array = other.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert(original.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] != vertices)
	app.open_lab(app.Tab.MOTION)
	app.build.select(1)
	app.rebuild()
	app.open_lab(app.Tab.FULL)
	assert(app.lab.views[0].head.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == vertices)
	app.open_lab(app.Tab.MOTION)
	assert(app.ui.visible and app.bodies[0].phase == .34)
	check_profile_editor(app)
	check_routes(app)
	check_outfits(app)
	check_tailoring(app)
	check_structure(app)
	check_gangway(app)
	app.free()
	print("Completed workshop")
	quit()


func check_profile_editor(app):
	app.set_form(BTHumanoids.Form.HUMAN)
	app.open_editor()
	var editor = app.editor
	var age: int = BTHumanoids.Profile.KEYS.find("age_years")
	var shoulder: int = BTHumanoids.Profile.KEYS.find("shoulder_breadth")
	var source: BTHumanoids.Body = app.bodies[0]
	var seed_traits: Dictionary = source.rig.profile.values
	assert(editor.traits.item_count == seed_traits.size())
	assert(editor.visible and app.bodies[0].visible and not app.settings.visible)
	editor.traits.item_selected.emit(shoulder)
	editor.slider.value = .76
	assert(editor.draft == {"shoulder_breadth": .76})
	assert(editor.readout.text.contains("Shoulder span"))
	editor.traits.item_selected.emit(age)
	editor.slider.value = 6.5
	assert(editor.draft.age_years == 6.5)
	assert(preload("res://examples/workshop/heads.gd").controls({}, editor.draft.age_years).age_years == 6.5)
	editor.number.value = 95.
	assert(editor.readout.text.contains("Limited to 85"))
	assert(app.bodies[0] == source and not editor.apply.disabled)
	editor.apply.pressed.emit()
	var body: BTHumanoids.Body = app.bodies[0]
	assert(app.settings.visible and body.rig.profile.values.age_years == 85.)
	assert(is_equal_approx(body.rig.profile.values.shoulder_breadth, .76))
	assert(body.rig.profile.values.rib_width == seed_traits.rib_width)
	var script := GDScript.new()
	script.source_code = "extends Node3D\nfunc _ready():\n" + app.example().indent("\t")
	assert(script.reload() == OK)
	var consumer: Node3D = script.new()
	root.add_child(consumer)
	var copy: BTHumanoids.Body = consumer.get_child(0)
	assert(copy.rig.profile.values == body.rig.profile.values)
	var shown: BTFaces.Portrait = body.get_head()
	var copied: BTFaces.Portrait = copy.get_head()
	copied.set_detail(shown.detail_level)
	var vertices := copied.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	assert(vertices == shown.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	assert(shown.get_active_material(0).get_shader_parameter("maturity") == 1.)
	consumer.free()
	app.open_lab(app.Tab.FULL)
	assert(app.lab.rig == body.rig and app.lab.face_controls.age_years == 85.)
	app.open_lab(app.Tab.LEG)
	for rig in app.lab.profiles:
		assert(rig.profile.values == body.rig.profile.values)
	app.open_lab(app.Tab.MOTION)
	app.open_editor()
	editor.traits.item_selected.emit(age)
	editor.reset.pressed.emit()
	assert(editor.draft == {"shoulder_breadth": .76})
	editor.close.pressed.emit()
	app.open_editor()
	assert(editor.draft == app.overrides and editor.draft.has("age_years"))
	editor.reset_all.pressed.emit()
	editor.apply.pressed.emit()
	assert(app.bodies[0].rig.profile.values == seed_traits)
	assert(app.age_controls(app.bodies[0].rig.profile) == null)


func check_target_ranges(app):
	var person: Seedpath.Seed = app.bodies[0].rig.identity
	for build in [BTHumanoids.Build.COMPACT, BTHumanoids.Build.TALL]:
		var rig := BTHumanoids.Motion.new(person, build)
		for limit in ["min_value", "max_value"]:
			var settings := {}
			for name in app.targets.sliders:
				settings[name] = app.targets.sliders[name].get(limit)
			for task in app.Route.TASKS:
				var plan: BTHumanoids.Activity = app.Route.build(rig, task, settings)
				assert(plan.duration > 0. and plan.sample(plan.duration).displacement.is_finite())


func check_routes(app):
	check_target_ranges(app)
	var human: BTHumanoids.Body = app.bodies[0]
	for task in app.Route.TASKS:
		var index: int = app.Route.TASKS.find(task) + app.CYCLES.size()
		app.motion.item_selected.emit(index)
		app.scrub(.42)
		assert(app.paused and app.motion.text == task)
		assert(app.duration() > 0. and not app.adjust.disabled)
		assert(app.supports[0].is_visible_in_tree() and not app.stages[0].visible)
		assert(app.action.text == String(human.pose.action).capitalize())
		assert(human.transform.is_equal_approx(human.displacement))
		assert(human.global_position.is_equal_approx(app.stages[0].position))
		assert(is_equal_approx(human.get_head().elapsed, .42 * app.duration()))
		assert(human._onscreen)
		app.scrub(.84)
		assert(human._onscreen)
	app.choose_motion(app.CYCLES.size())
	app.scrub(.32)
	app.adjust.pressed.emit()
	var panel = app.targets
	assert(panel.visible and not app.settings.visible)
	for key in panel.FIELDS:
		assert(panel.rows[key].visible)
	panel.sliders.turn.value = -60.
	panel.sliders.speed.value = 1.9
	assert(is_equal_approx(panel.values.turn, -60.) and panel.readouts.speed.text == "1.90 m/s")
	assert(app.paused and app.phase == .32)
	panel.closed.emit()
	assert(app.settings.visible)
	app.set_form(app.COMPARE)
	assert(app.bodies[0].pose == app.bodies[1].pose)
	assert(app.supports[1].is_visible_in_tree())
	var script := GDScript.new()
	script.source_code = "extends Node3D\nfunc _ready():\n" + app.example().indent("\t")
	assert(script.reload() == OK)
	var consumer: Node3D = script.new()
	root.add_child(consumer)
	for i in 2:
		var actor: BTHumanoids.Body = consumer.get_child(i).get_child(0)
		assert(actor.playing)
		actor.seek_time(.32 * app.duration())
		assert(actor.pose == app.bodies[i].pose)
		assert(actor.displacement == app.bodies[i].displacement)
	consumer.free()
	app.open_targets()
	panel.reset.pressed.emit()
	assert(panel.values == app.Route.DEFAULTS)
	app.close_editor()
	app.toggle_play()
	app.toggle_speed()
	var t: float = app.phase * app.duration()
	app._process(.4)
	assert(is_equal_approx(app.phase * app.duration(), t + .1))
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_RIGHT
	app._input(key)
	assert(app.paused and is_equal_approx(app.phase * app.duration(), t + .1 + 1. / 30.))
	app.choose_motion(1)
	assert(app.stages[0].visible and app.bodies[0].pose.has("box"))


func check_outfits(app):
	app.open_outfits()
	var editor = app.outfits
	var human: BTHumanoids.Body = app.bodies[0]
	assert(editor.visible and not app.settings.visible)
	assert(human.figure.form == BTHumanoids.Form.HUMAN)
	var face := human.get_head()
	var phase := human.phase
	var pose := human.pose
	editor.recipe.item_selected.emit(editor.RECIPES.find("coat"))
	assert(human.outfit.outer == "coat" and editor.layers.shirt.disabled)
	assert(not editor.motion.disabled and editor.reset.disabled)
	editor.cutaway.button_pressed = true
	editor.cutaway.pressed.emit()
	assert(human.cutaway)
	editor.motion.button_pressed = false
	editor.motion.pressed.emit()
	assert(not human.coat_motion)
	editor.layers.footwear.item_selected.emit(1)
	assert(human.outfit.footwear == "shoes")
	var gloves: bool = human.outfit.gloves
	editor.layers.gloves.button_pressed = not gloves
	editor.layers.gloves.pressed.emit()
	assert(human.outfit.gloves != gloves and not editor.reset.disabled)
	assert(human.get_head() == face and human.pose == pose and human.phase == phase)
	editor.closed.emit()
	assert(app.settings.visible and not human.cutaway)
	var script := GDScript.new()
	script.source_code = "extends Node3D\nfunc _ready():\n" + app.example().indent("\t")
	assert(script.reload() == OK)
	var scene: Node3D = script.new()
	root.add_child(scene)
	var actor: BTHumanoids.Body = scene.get_child(0)
	assert(actor.outfit == human.outfit and actor.coat_motion == human.coat_motion)
	assert(actor.lifting and actor.playing)
	scene.free()
	app.open_outfits()
	editor.recipe.item_selected.emit(editor.RECIPES.find("base"))
	assert(editor.layers.outer.disabled and editor.layers.belt.disabled)
	for key in ["trousers", "belt", "holster", "shirt", "strap", "pack"]:
		var item: Button = editor.layers[key]
		assert(not item.disabled)
		item.button_pressed = true
		item.pressed.emit()
		assert(human.outfit[key])
	assert(editor.layers.belt.disabled and editor.layers.strap.disabled)
	editor.reset.pressed.emit()
	assert(editor.reset.disabled and editor.layers.strap.disabled)
	app.toggle_play()
	app._process(.01)
	var moving: float = app.phase
	editor.recipe.item_selected.emit(editor.RECIPES.find("seeded"))
	var outfit := human.outfit
	assert(not app.paused and app.phase == moving)
	app.close_editor()
	app.set_form(app.COMPARE)
	app.set_form(BTHumanoids.Form.HUMAN)
	human = app.bodies[0]
	assert(human.outfit == outfit and human.phase == moving)


func check_tailoring(app):
	app.open_outfits()
	var editor = app.outfits
	var human: BTHumanoids.Body = app.bodies[0]
	editor.recipe.item_selected.emit(editor.RECIPES.find("coat"))
	var generated := human.tailoring
	assert(human.outfit.scarf)
	editor.tabs[1].pressed.emit()
	assert(editor.tailoring.visible and not editor.clothes.visible)
	editor.fields.fabric.item_selected.emit(0)
	editor.fields.fastening.item_selected.emit(2)
	editor.fields.ease.value = .94
	editor.fields.roll.value = .81
	editor.fields.wear.value = .97
	assert(human.tailoring.fabric == "light" and human.tailoring.fastening == "open")
	assert(is_equal_approx(human.tailoring.ease, .94) and is_equal_approx(human.tailoring.roll, .81))
	editor.resets.ease.pressed.emit()
	assert(human.tailoring.ease == generated.ease and is_equal_approx(human.tailoring.wear, .97))
	for i in editor.FIELDS.view.size():
		editor.fields.view.item_selected.emit(i)
		assert(human.tailoring.view == editor.FIELDS.view[i])
	editor.task.item_selected.emit(1)
	app.scrub(.46)
	editor.compare.item_selected.emit(1 + editor.FIELDS.fabric.find("leather"))
	var other: BTHumanoids.Body = app.bodies[1]
	assert(other.visible and other.pose == human.pose and other.outfit == human.outfit)
	assert(other.tailoring == human.tailoring.merged({"fabric": "leather"}, true))
	assert(app.names[0].text.begins_with("LIGHT") and app.names[1].text.begins_with("LEATHER"))
	editor.fields.roll.value = .58
	editor.layers.scarf.button_pressed = false
	editor.layers.scarf.pressed.emit()
	editor.cutaway.button_pressed = true
	editor.cutaway.pressed.emit()
	assert(other.tailoring.roll == human.tailoring.roll and not other.outfit.scarf and other.cutaway)
	check_outfit_example(app)
	editor.compare.item_selected.emit(1 + editor.FIELDS.fabric.size() + BTHumanoids.Build.BROAD)
	other = app.bodies[1]
	assert(other.rig.type == BTHumanoids.Build.BROAD and other.rig.type != human.rig.type)
	assert(other.rig.identity.equals(human.rig.identity) and other.tailoring == human.tailoring)
	assert(other.phase == human.phase and human.phase == .46 and app.paused)
	check_outfit_example(app)
	editor.task.item_selected.emit(app.CYCLES.size() + app.Route.TASKS.find("Walk and run"))
	app.scrub(.37)
	assert(is_equal_approx(other.elapsed, human.elapsed))
	assert(human.get_head().elapsed == other.get_head().elapsed)
	editor.closed.emit()
	assert(not app.bodies[1].visible and app.bodies[1].rig.type == human.rig.type)
	assert(not human.cutaway and human.tailoring.view == "normal")
	assert(is_equal_approx(human.tailoring.roll, .58))
	app.open_outfits()
	editor.reset.pressed.emit()
	assert(human.tailoring == generated and human.outfit.scarf)
	app.close_editor()


func check_outfit_example(app):
	var script := GDScript.new()
	script.source_code = "extends Node3D\nfunc _ready():\n" + app.example().indent("\t")
	assert(script.reload() == OK)
	var scene: Node3D = script.new()
	root.add_child(scene)
	assert(scene.get_child_count() == 2)
	for i in 2:
		var actor: BTHumanoids.Body = scene.get_child(i)
		var shown: BTHumanoids.Body = app.bodies[i]
		assert(actor.rig.type == shown.rig.type and actor.outfit == shown.outfit)
		assert(actor.tailoring == shown.tailoring and actor.cutaway == shown.cutaway)
	scene.free()


func check_structure(app):
	app.choose_motion(1)
	app.scrub(.39)
	app.open_structure()
	var editor = app.structure
	assert(editor.visible and not app.settings.visible)
	var human: BTHumanoids.Body = app.bodies[0]
	var outfit := human.outfit
	editor.kinds.right_arm.item_selected.emit(editor.KINDS.find("mechanical"))
	editor.states.right_arm.item_selected.emit(editor.STATES.find("locked"))
	assert(human.limbs.right_arm.kind == "mechanical" and human.outfit == outfit)
	assert(app.parked() and not editor.motion.is_item_disabled(0))
	editor.reset.pressed.emit()
	editor.motion.item_selected.emit(1)
	app.scrub(.39)
	editor.forms.item_selected.emit(BTHumanoids.Form.ROBOT)
	var robot: BTHumanoids.Body = app.bodies[0]
	var head := robot.get_head()
	var pose := robot.pose
	editor.machine.item_selected.emit(editor.FRAMES.find("rotary"))
	editor.kinds.left_arm.item_selected.emit(editor.KINDS.find("skeletal"))
	editor.states.left_arm.item_selected.emit(editor.STATES.find("damaged"))
	assert(robot.machine.frame == "rotary" and robot.limbs.left_arm.kind == "skeletal")
	assert(robot.limbs.left_arm.state == "damaged" and robot.supports("lift"))
	assert(robot.get_head() == head and robot.phase == .39 and robot.pose == pose)
	var carry: int = app.CYCLES.size() + app.Route.TASKS.find("Carry case")
	editor.motion.item_selected.emit(carry)
	app.scrub(.5)
	assert(robot.pose.held and app.supports[0].crate.visible)
	editor.states.left_arm.item_selected.emit(editor.STATES.size())
	assert(robot.limbs.left_arm.state == "missing_hand")
	assert(editor.motion.is_item_disabled(carry) and app.motion.is_item_disabled(1))
	assert(app.parked() and app.stages[0].visible and app.supports.is_empty())
	assert(app.play.disabled and not app.time.editable and not robot.pose.has_prop)
	app.scrub(.7)
	app._process(.05)
	assert(app.phase == 0. and robot.phase == 0.)
	editor.motion.item_selected.emit(0)
	app.scrub(.62)
	assert(robot.phase == .62 and app.time.editable)
	editor.states.right_leg.item_selected.emit(editor.STATES.size())
	assert(robot.limbs.right_leg.state == "missing_foot" and robot.supported_only)
	assert(app.parked() and editor.motion.is_item_disabled(0))
	editor.forms.item_selected.emit(app.COMPARE)
	app.next_id()
	var script := GDScript.new()
	script.source_code = "extends Node3D\nfunc _ready():\n" + app.example().indent("\t")
	assert(script.reload() == OK)
	var scene: Node3D = script.new()
	root.add_child(scene)
	for i in 2:
		var shown: BTHumanoids.Body = app.bodies[i]
		var copy: BTHumanoids.Body = scene.get_child(i)
		assert(shown.machine.frame == "rotary" and shown.limbs.left_arm.kind == "skeletal")
		assert(copy.machine == shown.machine and copy.limbs == shown.limbs)
		assert(copy.supported_only and copy.pose == shown.pose)
	scene.free()
	var idle: int = app.CYCLES.size() + app.Route.TASKS.find("Idle and look")
	editor.motion.item_selected.emit(idle)
	app.scrub(.3)
	assert(app.on_route() and app.bodies[0].pose.action == "idle")
	editor.reset.pressed.emit()
	for body in app.bodies:
		assert(body.limbs == BTHumanoids.Structure.STANDARD and body.supports("route"))
	assert(editor.reset.disabled and not editor.motion.is_item_disabled(carry))
	check_design(app)
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_ESCAPE
	app._input(key)
	assert(app.settings.visible and not editor.visible)


func check_design(app):
	var editor = app.structure
	editor.forms.item_selected.emit(BTHumanoids.Form.ROBOT)
	editor.motion.item_selected.emit(0)
	editor.tabs[1].pressed.emit()
	assert(editor.design.visible)
	editor.purpose.item_selected.emit(1 + editor.purposes.find("industrial"))
	var robot: BTHumanoids.Body = app.bodies[0]
	var initial := robot.machine
	assert(initial.purpose == "industrial" and editor.sliders.load.editable)
	var target := .79 if is_equal_approx(editor.sliders.load.value, .78) else .78
	editor.sliders.load.value = target
	assert(is_equal_approx(robot.machine.load, target) and not editor.resets.load.disabled)
	editor.resets.load.pressed.emit()
	assert(robot.machine == initial)
	editor.lock.item_selected.emit(1 + editor.LOCKS.find("drive"))
	editor.reroll.pressed.emit()
	assert(editor.frame.variant == 1 and editor.frame.drive == initial.drive)
	for body in app.bodies:
		assert(body.machine == robot.machine and body.machine.drive == initial.drive)
	editor.tabs[2].pressed.emit()
	assert(editor.inspection.visible and robot.machine_limits().path in editor.inspection.text)
	assert(app.duration() == robot.motion_duration())
	var script := GDScript.new()
	script.source_code = "extends Node3D\nfunc _ready():\n" + app.example().indent("\t")
	assert(script.reload() == OK)
	var scene: Node3D = script.new()
	root.add_child(scene)
	assert(scene.get_child(0).machine == robot.machine)
	scene.free()
	editor.reset.pressed.emit()
	editor.tabs[0].pressed.emit()
	assert(editor.sockets.visible and editor.purpose.selected == 0 and editor.lock.selected == 0)


func check_gangway(app):
	app.build.select(0)
	app.pelvis.select(BTHumanoids.Pelvis.GENERATED)
	app.change_id("port/00")
	var workshop_phase: float = app.phase
	app.open_lab(app.Tab.GANGWAY)
	var view = app.lab
	var stage = view.stage
	assert(not app.ui.visible and stage.body.get_head() is BTFaces.Portrait)
	assert(stage.body.rig.identity.equals(app.bodies[0].rig.identity))
	assert(stage.body.activity == stage.course.plan and stage.body.activity.supports != null)
	view._jump("seam")
	var seam: float = stage.course.marks.seam
	assert(is_equal_approx(view.clock, seam) and stage.body.pose.held)
	assert(stage.body.transform.is_equal_approx(stage.body.displacement))
	assert(stage.props.transform.is_equal_approx(stage.body.prop_transform))
	assert(stage.contacts[0].visible and stage.contacts[1].visible)
	var feet: Array = stage.body.pose.sides.map(func(foot): return foot.support)
	assert("ramp" in feet and "deck" in feet)
	view._toggle_guides(false)
	assert(not stage.contacts[0].visible and not stage.contacts[1].visible)
	var moving_deck: Transform3D = stage.supports.deck.transform
	view._toggle_motion(false)
	assert(not stage.course.moving and absf(view.clock - seam) < .001)
	assert(not stage.supports.deck.transform.is_equal_approx(moving_deck))
	view._toggle_load(false)
	assert(not stage.props.visible and not stage.body.pose.held)
	assert(view.jump_buttons.release.disabled)
	view._toggle_rail(false)
	assert(not stage.course.rail and not stage.supports.rail.visible)
	view._select_detail(3)
	assert(stage.body.active_detail == BTHumanoids.Detail.FAR)
	view._toggle_motion(true)
	view._toggle_rail(true)
	view._select_trial(view.Course.Trial.DISTANT_RAIL)
	view._jump("rail")
	assert(stage.body.pose.balance > .99 and not stage.body.pose.sides[1].rail)
	view._toggle_load(true)
	view._select_trial(view.Course.Trial.LOST_DECK)
	view._jump("brake")
	assert(stage.body.pose.support_lost and stage.body.pose.held and view.jump_buttons.rail.disabled)
	var example := GDScript.new()
	example.source_code = view.example()
	assert(example.reload() == OK)
	app.open_lab(app.Tab.MOTION)
	assert(app.ui.visible and app.lab == null and app.phase == workshop_phase)
