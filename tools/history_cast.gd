extends "res://tools/wind_cast.gd"
## Render the same phase and physical camera with either installed pair.
## Keep construction of the new controls behind the reference switch.
const PATHS := ["shelter", "outdoor", "recovery"]
const YEARS := [6, 13, 18, 25, 40, 55, 70, 85]
const STYLES := ["bob","bob","high_tail","wavy","crew","buzz","buzz","crew"]
var measures: FileAccess
var isolated := {}


func run():
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	assert(DirAccess.make_dir_recursive_absolute(folder) == OK)
	reference = "--reference" in args
	var shard := int(args[1])
	var count := int(args[2])
	cam = camera(World3D.new())
	stage = cam.get_viewport()
	for main in [true, false]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-35,135,0) if main else Vector3(-20,-42,0)
		light.light_energy = 1.05 if main else .65
		stage.add_child(light)
	table = FileAccess.open(folder + "/contacts-%d.csv" % shard, FileAccess.WRITE)
	table.store_csv_line(["name","mode","person","time","root_mm","stretch_mm","hair_overlap_mm",
			"fabric_overlap_mm","collar_mm","contacts","locks","panels","face_level","pose_us"])
	measures = FileAccess.open(folder + "/people-%d.csv" % shard, FileAccess.WRITE)
	measures.store_csv_line(["name","mode","person","age","progress","cycle_seconds","stride_m",
		"head_y_m","head_z_m","speed","skin","height_m","thigh_m","arm_m","wind","cover","cut"])
	var options := ["prior"] if reference else ["off"] + PATHS
	if "--inputs" in args:
		assert(not reference)
		id = 14
		for field in ["sun","hardship","weight","nutrition","training","health","recovery"]:
			for step in 5:
				isolated = {"health":.12} if field == "recovery" else {}
				isolated[field] = step*.5-1. if field in ["weight","training"] else step*.25
				await actor_views("%s-%d" % [field,step],55)
			print("Input · ",field)
	for index in range(shard,25,count) if isolated.is_empty() else []:
		id = index
		if "--only" in args and str(id) not in args.slice(args.find("--only")+1):
			continue
		for path in options:
			for years in [55,70] if id == 0 else [55]:
				await actor_views(path,years)
		if id == 0:
			for j in YEARS.size():
				for wrap in [false,true] if YEARS[j] >= 40 else [false]:
					for path in options:
						await portrait_view(path,j,wrap)
		table.flush()
		measures.flush()
		print("Life histories · port/%02d" % id)
	table.close()
	measures.close()
	stage.free()
	quit()


func create_person(path: String, age: int, cut: String, wrap: bool, wind: float, close: bool):
	var seed := Seedpath.create(2857927792).child("person","port/%02d" % id)
	body = generator.generate_body(seed, BTHumanoids.Form.HUMAN)
	var edits := Cases.controls(cut,age,id)
	var state := {"age_years":float(age)}
	if isolated:
		edits.hair_length = .12
		edits.beard_style = "clean"
		edits.set("history",isolated)
		state = load("res://addons/bthumanoids/history.gd").resolve(seed,isolated,state).condition
	elif path in PATHS:
		var history = load("res://addons/btfaces/internal/history.gd")
		var keys: Array = history.examples().values()[PATHS.find(path)]
		var values: Dictionary = history.new(keys).sample(age)
		edits.set("history",values)
		state = load("res://addons/bthumanoids/history.gd").resolve(seed,values,state).condition
	assert(body.set_condition(state),body.last_error)
	head = faces.generate_portrait(seed, edits, 0 if close else 1)
	assert(head,faces.last_error)
	body.auto_head_detail = false
	body.set_detail(BTHumanoids.Detail.CLOSE if close else BTHumanoids.Detail.MEDIUM)
	body.skin_color = head.skin_color
	assert(body.dress("fitted") and body.attach_head(head,.91))
	if wrap:
		var result := body.equip_headwear("desert_wrap",true)
		assert(result.decision != "incompatible",result.reason)
	if wind > 0.:
		assert(body.set_weather({"enabled":true,"wind":Vector3.RIGHT*wind,"gusts":.58}))
	stage.add_child(body)
	assert(body.skin_color == head.skin_color)


func actor_views(path: String, age: int):
	stage.size = Vector2i(284,480)
	var cut: String = "crew" if isolated else Cases.CUTS[id]
	create_person(path,age,cut,false,0.,false)
	crate = Crate.new()
	stage.add_child(crate)
	crate.rotation.y = PI
	cam.size = 2.33
	var frame := Basis(Vector3.UP,PI-.74)*Basis(Vector3.RIGHT,-.095)
	cam.transform = Transform3D(frame, Vector3.UP*.97 + frame.z*5.)
	for action in ["walk","lift"]:
		assert(body.walk() if action == "walk" else body.lift(2.),body.last_error)
		body.playing = false
		var length := (36 if action == "walk" else 72) if id == 0 else 1
		for k in length:
			var progress := k/36. if action == "walk" else k/72.
			if length == 1:
				progress = .14 if action == "walk" else .53
			assert(body.seek_motion(progress))
			head.sample_at(progress * (2. if action == "walk" else 4.))
			var travel := body.phase * body.rig.stride if action == "walk" else 0.
			crate.draw_stage(body.pose,travel,body.rig.height/1.74,body.limbs)
			await save_view("%02d-%d-%s-%03d" % [id,age,action,k],path,age,progress,cut,false,0.)
	body.free()
	crate.free()


func portrait_view(path: String, j: int, wrap: bool):
	stage.size = Vector2i(392,460)
	var wind := 8. if j in [3,5,6] else 0.
	create_person(path,YEARS[j],STYLES[j],wrap,wind,true)
	assert(body.walk())
	body.playing = false
	assert(body.seek_motion(.18))
	head.sample_at(.36)
	cam.size = .54
	var frame := Basis(Vector3.UP,PI-.43)*Basis(Vector3.RIGHT,-.06)
	cam.transform = Transform3D(frame,head.global_transform * Vector3(0.,-.043,.066) + frame.z*5.)
	await save_view("portrait-%02d-%s" % [YEARS[j],"wrap" if wrap else "free"],path,YEARS[j],.18,STYLES[j],wrap,wind)
	body.free()


func save_view(label: String, path: String, age: int, progress: float, cut: String, wrap: bool, wind: float):
	body._refresh_visibility()
	record(label,path,progress,0)
	measures.store_csv_line([label,path,str(id),str(age),str(progress),str(body.motion_duration()),
		str(body.rig.stride),str(body.pose.skull.y),str(body.pose.skull.z),str(body.condition_limits().speed),
		head.skin_color.to_html(false),str(body.rig.height),str(body.rig.thigh),str(body.rig.arm),
		str(wind),"desert_wrap" if wrap else "none",cut])
	await RenderingServer.frame_post_draw
	assert(stage.get_texture().get_image().save_png(folder.path_join(label+"-"+path+".png")) == OK)
