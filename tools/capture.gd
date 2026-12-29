extends SceneTree


func _initialize():
	run.call_deferred()


func shot(path: String, crop := Rect2i()):
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if crop.has_area():
		image = image.get_region(crop)
	if image.save_jpg(path, .94) != OK:
		push_error("Could not save " + path)
		quit(1)


func run():
	var app := preload("res://examples/workshop/main.tscn").instantiate()
	root.add_child(app)
	app.scrub(.125)
	await shot("res://docs/images/workshop.jpg")
	app.choose_motion(1)
	app.scrub(.31)
	await shot("res://docs/images/lift.jpg")
	app.set_form(BTBodies.Form.ROBOT)
	app.open_structure()
	app.structure.select_frame(app.structure.FRAMES.find("linkage"))
	app.structure.kinds.left_arm.item_selected.emit(app.structure.KINDS.find("skeletal"))
	await shot("res://docs/images/structure.jpg")
	app.structure.restore()
	app.close_editor()
	app.set_form(BTBodies.Form.HUMAN)
	app.choose_motion(0)
	app.scrub(.125)
	await shot("res://docs/images/human.jpg")
	app.open_editor()
	await shot("res://docs/images/proportions.jpg")
	app.editor.close.pressed.emit()
	app.choose_motion(app.CYCLES.size())
	app.scrub(.32)
	app.open_targets()
	await shot("res://docs/images/targets.jpg")
	app.close_editor()
	app.choose_motion(1)
	app.scrub(.36)
	app.open_outfits()
	app.outfits.select_recipe(app.outfits.RECIPES.find("coat"))
	await shot("res://docs/images/outfit.jpg")
	app.close_editor()
	app.set_form(app.COMPARE)
	app.choose_motion(1)
	app.scrub(.31)
	app.open_lab(app.Tab.ELBOW)
	app.lab.scrub(1110.)
	app.lab.draw_pose()
	await shot("res://docs/images/elbow.jpg")
	app.open_lab(app.Tab.SHOULDER)
	app.lab.scrub(1239.)
	app.lab.draw_pose()
	await shot("res://docs/images/shoulder.jpg")
	app.open_lab(app.Tab.REACH)
	app.lab.scrub(640.)
	app.lab.draw_pose()
	await shot("res://docs/images/reach.jpg")
	app.open_lab(app.Tab.LEG)
	app.lab.scrub(640.)
	app.lab.draw_pose()
	await shot("res://docs/images/knee.jpg")
	app.lab.clock = 4.
	app.lab.draw_pose()
	await shot("res://docs/images/hip.jpg")
	app.lab.clock = 12.
	app.lab.scrub(342.)
	app.lab.draw_pose()
	await shot("res://docs/images/gait.jpg")
	app.open_lab(app.Tab.HAND)
	app.lab.clock = 4.
	app.lab.scrub(875.)
	app.lab.draw_pose()
	await shot("res://docs/images/grip.jpg")
	app.lab.clock = 8.
	app.lab.draw_pose()
	await shot("res://docs/images/contact.jpg")
	app.open_lab(app.Tab.FOOT)
	app.lab.scrub(970.)
	app.lab.draw_pose()
	await shot("res://docs/images/roll.jpg")
	app.lab.clock = 8.
	app.lab.scrub(510.)
	app.lab.draw_pose()
	await shot("res://docs/images/sole.jpg")
	app.lab.clock = 12.
	app.lab.scrub(760.)
	app.lab.draw_pose()
	await shot("res://docs/images/stride.jpg")
	app.open_lab(app.Tab.FULL)
	app.lab.scrub(41.)
	app.lab.draw_pose()
	await shot("res://docs/images/walk-body.jpg")
	app.lab.clock = 8.
	app.lab.draw_pose()
	await shot("res://docs/images/lift-body.jpg")
	app.open_lab(app.Tab.MOTION)
	app.choose_motion(0)
	app.scrub(.132)
	app.zoom = 1.94
	app.yaw = .27
	app.refresh()
	# Reuse the actual workshop lighting and actors for the repository banner.
	app.ui.hide()
	var canvas: SubViewportContainer = app.world.get_parent()
	canvas.reparent(app)
	canvas.position = Vector2(467, -24)
	canvas.size = Vector2(902, 708)
	app.world.size = Vector2i(902, 708)
	for i in 2:
		app.frames[i].position.x = (i - .5) * .665
	app.panel(app, 0, 0, 524, 640, app.BASE)
	app.label(app, 65, 175, 500, 100, "BTBodies", 84, app.GREEN)
	app.label(app, 71, 297, 510, 60, "Procedural humanoids", 36, app.BRIGHT)
	app.label(app, 71, 352, 510, 60, "for Godot", 36, app.BRIGHT)
	app.panel(app, 73, 465, 86, 5, app.GREEN)
	await shot("res://.github/social preview/btbodies_social_preview.jpg", Rect2i(0, 0, 1280, 640))
	app.free()
	quit()
