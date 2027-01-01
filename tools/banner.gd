extends SceneTree
## Render the repository banner with the public generation API.
const OUTPUT := "res://.github/social preview/bthumanoids_social_preview.jpg"
var view := SubViewport.new()


func _initialize():
	run.call_deferred()


func caption(words: String, y: int, size: int, color: Color, bold := false):
	var label := Label.new()
	label.position = Vector2(35, y)
	label.text = words
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", size)
	if bold:
		var font := FontVariation.new()
		font.base_font = ThemeDB.fallback_font
		font.variation_embolden = 1.1
		label.add_theme_font_override("font", font)
	view.add_child(label)


func backdrop(texture: Texture2D, size: Vector2, center: Vector3):
	var panel := MeshInstance3D.new()
	panel.mesh = QuadMesh.new()
	panel.mesh.size = size
	panel.position = center
	var surface := StandardMaterial3D.new()
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.albedo_texture = texture
	surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	panel.material_override = surface
	view.add_child(panel)


func run():
	view.size = Vector2i(1280, 640)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var texture := GradientTexture2D.new()
	texture.width = 1280
	texture.height = 640
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.69, .6)
	texture.fill_to = Vector2(.23, .1)
	texture.gradient = Gradient.new()
	texture.gradient.colors = PackedColorArray([Color("455e70"), Color("081321")])
	backdrop(texture, Vector2(4.66, 2.34), Vector3(-.68, .96, -3.))
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.32
	camera.position = Vector3(-.68, .96, 5.)
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("172639")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("c7d8f0")
	camera.environment.ambient_light_energy = .65
	view.add_child(camera)
	for i in 3:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = [Vector3(-40, -47, 0),Vector3(-25, 132, 0),Vector3(-12, 39, 0)][i]
		light.light_energy = [1.35, 2.1, .48][i]
		light.light_color = [Color("fff0db"), Color("a2ddff"), Color("b9d4ff")][i]
		view.add_child(light)
	var actors := BTHumanoids.new()
	var person := Seedpath.create(2857927792).child("person", "port/11")
	var edits := BTFaces.Controls.new()
	edits.age_years = 55.
	edits.hair_style = "crew"
	edits.beard_style = "full"
	for i in 3:
		var identity := actors.faces.resolve(person, edits, BTFaces.HeadType.values()[i],
				BTFaces.RobotLayout.CYCLOPS if i == 2 else BTFaces.RobotLayout.GENERATED)
		var actor := actors.from_identity(identity, BTHumanoids.Build.BALANCED)
		assert(actor)
		actor.position.x = (i-1)*.95
		actor.rotation.y = 2.42
		actor.set_detail(BTHumanoids.Detail.CLOSE)
		view.add_child(actor)
		if i == 0:
			assert(actor.dress("coat"))
		if i == 2:
			assert(actor.configure_machine({"frame":"rotary","shoulder":"disc","chest":"capsule","leg":"spindle"}))
		actor.walk()
		actor.playing = false
		actor.seek(.12)
		var spot := GradientTexture2D.new()
		spot.width = 300
		spot.height = 34
		spot.fill = GradientTexture2D.FILL_RADIAL
		spot.fill_from = Vector2(.5,.5)
		spot.fill_to = Vector2(1.,.5)
		spot.gradient = Gradient.new()
		spot.gradient.colors = PackedColorArray([Color("030810cf"), Color("03081000")])
		backdrop(spot, Vector2(1.1, .12), Vector3(actor.position.x, .0, -2.))
	caption("BTHumanoids", 210, 58, Color("83e8d9"), true)
	caption("Procedural bodies\nand motion for Godot", 301, 32, Color("edf5fb"))
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	assert(image.save_jpg(OUTPUT, .95) == OK)
	view.free()
	quit()
