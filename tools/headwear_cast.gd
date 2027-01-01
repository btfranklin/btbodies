extends "res://tools/collar.gd"
## Headwear in the context of a clothed body. Run the same camera and
## action on the previous pair with --reference for the field hat.
const Cases := preload("headwear_cases.gd")
var stage: SubViewport
var cam: Camera3D
var body: BTHumanoids.Body
var head: BTFaces.Portrait
var folder: String
var table: FileAccess
var reference := false
var styles := ["desert_hat", "cap", "closed_cap", "helmet", "hood", "desert_wrap",
	"turban", "bandana", "shawl", "braid_wrap", "dust_cover", "goggles_over_wrap", "hat_over_scarf"]


func run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	assert(DirAccess.make_dir_recursive_absolute(folder) == OK)
	reference = "--reference" in args
	if "--style" in args:
		var style := args[args.find("--style") + 1]
		assert(style in styles and not reference)
		styles = [style]
	cam = camera(World3D.new())
	stage = cam.get_viewport()
	stage.size = Vector2i(296, 348)
	for main in [true, false]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-35, 135, 0) if main else Vector3(-20, -42, 0)
		light.light_energy = 1.05 if main else .65
		stage.add_child(light)
	if "--orbit" in args:
		for choice in ["cap", "turban", "desert_hat", "goggles_over_wrap", "helmet", "dust_cover"]:
			if choice in styles:
				await orbit(choice)
	else:
		var shard := int(args[1])
		var shards := int(args[2])
		table = FileAccess.open(folder + "/changes-%d.csv" % shard, FileAccess.WRITE)
		table.store_csv_line(["id","cut","request","decision","change","reason","fit_ms","restore_ms","pixel_difference"])
		for id in range(shard, Cases.CUTS.size(), shards):
			if "--only" in args and str(id) not in args.slice(args.find("--only")+1):
				continue
			await capture(id)
		table.close()
	stage.free()
	quit()


func model(id: int, detail: int):
	var seed := Seedpath.create(2857927792).child("person", "port/%02d" % id)
	body = generator.generate_body(seed, BTHumanoids.Form.HUMAN, BTHumanoids.Build.GENERATED,
			BTHumanoids.Pelvis.GENERATED, {"age_years": 35.})
	head = faces.generate_portrait(seed, Cases.controls(Cases.CUTS[id], 35., id), detail)
	body.auto_head_detail = false
	body.set_detail(BTHumanoids.Detail.CLOSE)
	body.skin_color = head.skin_color
	assert(body.dress("fitted") and body.attach_head(head, .91))
	stage.add_child(body)
	assert(body.walk() and body.seek(.14))
	body.playing = false
	head.reset_pose()


func shot(name: String, angle: float, size := .69) -> Image:
	var view := Basis(Vector3.UP, PI + angle) * Basis(Vector3.RIGHT, -.04)
	var target: Vector3 = head.global_transform * Vector3(0., -.058, .074)
	cam.size = size
	cam.transform = Transform3D(view, target + view.z * 4.)
	await RenderingServer.frame_post_draw
	var image := stage.get_texture().get_image()
	assert(image.save_png(folder.path_join(name + ".png")) == OK)
	return image


func capture(id: int):
	model(id, 1)
	var angle := 2.48 if id in [0, 3, 6, 7, 8, 9, 10, 11, 13, 18, 22, 24] else .59
	var prefix := "%02d-" % id
	var mesh: ArrayMesh = head.get_node("scalp").mesh if head.has_node("scalp") else null
	var original := head.get_hair_guides()
	var free := await shot(prefix + "free", angle)
	for style in (["field"] if reference else styles):
		var start := Time.get_ticks_usec()
		var answer: Dictionary
		if reference:
			assert(body.equip("hat", true))
			answer = {"decision":"fits", "adjustment":"", "reason":"Field hat"}
		else:
			answer = body.call("equip_headwear", style, true)
		var equip_ms := (Time.get_ticks_usec() - start) * .001
		await shot(prefix + style, angle)
		start = Time.get_ticks_usec()
		assert(body.equip("hat", false))
		var restore_ms := (Time.get_ticks_usec() - start) * .001
		assert(head.get_hair_guides() == original)
		assert(not mesh or head.get_node("scalp").mesh == mesh)
		var restored := await shot(prefix + style + "-restored", angle)
		var mismatch := int(restored.get_data() != free.get_data())
		table.store_csv_line([str(id),Cases.CUTS[id],style,answer.decision,answer.adjustment,answer.reason,
				str(equip_ms),str(restore_ms),str(mismatch)])
	print(id, " ", Cases.CUTS[id])
	table.flush()
	body.free()


func orbit(choice: String):
	var id: int = {"cap":9, "turban":10, "desert_hat":4, "goggles_over_wrap":1, "helmet":9, "dust_cover":3}[choice]
	model(id, 0)
	stage.size = Vector2i(476, 520)
	var free := head.get_hair_guides()
	var answer: Dictionary
	if choice == "helmet":
		assert(body.call("equip_headwear", "cap").decision == "fits")
		answer = body.call("equip_headwear", "helmet")
		assert(answer.decision == "incompatible")
		await shot("refusal", 2.26)
		print("Helmet refused. ", answer.reason)
	answer = body.call("equip_headwear", choice, true)
	assert(answer.decision != "incompatible")
	if choice == "helmet":
		await shot("approved", 2.26)
	for i in 48:
		if choice == "dust_cover":
			head.set_pose("neutral", {"jaw_open": .5 - .5*cos(TAU*i/48.)})
		await shot("%s-%02d" % [choice,i], TAU * i / 48., .63 if id == 9 else .51)
	if choice == "dust_cover":
		section_shell(answer)
		for state in ["relaxed", "open"]:
			head.set_pose("neutral", {"jaw_open": 1. if state == "open" else 0.})
			await shot("jaw-" + state, 1.42, .51)
	elif choice != "helmet":
		await cutaway(choice, answer, free)
	print(choice, " ", answer.reason)
	body.free()


func section_shell(answer: Dictionary):
	var crown := body.wardrobe.accessories.crown
	for child in crown.get_children():
		child.free()
	var hats = load("res://addons/bthumanoids/wear/headwear.gd")
	hats.build(crown, head.get_head_fit(), answer, true)


# Section view. Render only the far half of each garment and trace the
# clearance surfaces. Concealed volume is a diagnostic envelope, since
# the normal fitted mesh does not submit hidden hair to the renderer.
func cutaway(choice: String, answer: Dictionary, free: Array):
	var fit := head.get_head_fit()
	var crown := body.wardrobe.accessories.crown
	var shell: Dictionary = answer.items[0]
	section_shell(answer)
	var ruler := ImmediateMesh.new()
	var ink := StandardMaterial3D.new()
	ink.vertex_color_use_as_albedo = true
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ruler.surface_begin(Mesh.PRIMITIVE_LINES, ink)
	var local: Transform3D = fit.anchors.HatAnchor.inverse()
	for j in [0, 16]:
		for i in range(1, shell.rings.size()):
			ruler.surface_set_color(Color("7ae7e2"))
			ruler.surface_add_vertex(shell.rings[i-1][j])
			ruler.surface_add_vertex(shell.rings[i][j])
			ruler.surface_set_color(Color("e6bf70"))
			ruler.surface_add_vertex(local * fit.crown.rings[i-1][j])
			ruler.surface_add_vertex(local * fit.crown.rings[i][j])
	for hole in shell.exits:
		ruler.surface_set_color(Color("7ae7e2"))
		for j in 32:
			for k in [j,j+1]:
				var a: float = k * TAU / 32.
				ruler.surface_add_vertex(hole.position + Vector3(cos(a),sin(a),0.) * hole.radius)
	if choice == "turban":
		for lock in free:
			if "/roll/" not in lock.id:
				continue
			var path: PackedVector3Array = lock.path
			for i in range(1, path.size()):
				for k in [i-1, i]:
					var p: Vector3 = path[k] - fit.hair.ties[0]
					var radial := p.slide(Vector3.UP).limit_length(.047)
					var y: float = clampf(p.y, 0., shell.pocket)
					ruler.surface_set_color(Color("e6bf70"))
					ruler.surface_add_vertex(local * fit.crown.top + radial + Vector3.UP * y)
	if choice == "desert_hat":
		for i in 32:
			for j in range(1, shell.rings.size()):
				for k in [j-1, j]:
					var skin: Vector3 = local * fit.crown.rings[k][i]
					var normal := (skin - Vector3.DOWN * .023).normalized()
					var depth := minf(shell.minimum - shell.clearance, fit.hair.shell)
					ruler.surface_set_color(Color("e6bf70"))
					ruler.surface_add_vertex(skin + normal * depth)
	ruler.surface_end()
	var diagram := MeshInstance3D.new()
	diagram.mesh = ruler
	crown.add_child(diagram)
	await shot(choice + "-section", 1.33 if choice != "cap" else 2.03, .51)
