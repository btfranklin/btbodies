extends "res://tools/cast.gd"
## Hold framing, person and time constant while replacing the layers.


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[1].to_int() not in range(5):
		printerr("Pass output directory and row (0–4) after --")
		quit(1)
		return
	build(args[1].to_int() * 5, "Clothing")
	for recipe in ["base", "fitted", "gear", "jacket", "coat"]:
		for model in models:
			if not model.dress(recipe):
				quit(1)
				return
		for frame in [0, 72, 120]:
			sample(frame)
			caption.text = recipe.capitalize() + "    /    " + caption.text
			caption.position.x = 740
			for warmup in 2:
				await process_frame
			await RenderingServer.frame_post_draw
			var file := "%s-%03d-%s.png" % [recipe, frame, args[1]]
			if root.get_texture().get_image().save_png(args[0].path_join(file)) != OK:
				quit(1)
				return
	print("Captured 15 wardrobe plates")
	quit()
