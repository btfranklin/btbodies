extends "res://tools/collar.gd"
## Use this driver unchanged with both installed pairs. All framing follows
## the sampled character, including the same camera through each turn.
const Course := preload("res://examples/gangway/course.gd")
const Landing := preload("res://examples/gangway/stage.gd")
const Cases := preload("res://tools/headwear_cases.gd")
const FPS := 18
const VIEWS := ["walk", "turn", "bend", "lift"]
const MOVIES := {"cap":9, "coat":2, "braids":7, "wrap":0, "sweep":17, "crossing":6, "case":8}
const HEADWEAR := {0:"desert_wrap", 1:"hood", 4:"shawl", 9:"cap", 19:"turban"}
const Crate := preload("res://examples/workshop/stage.gd")
var body: BTHumanoids.Body
var head: BTFaces.Portrait
var stage: SubViewport
var cam: Camera3D
var folder: String
var table: FileAccess
var reference := false
var modes := ["off", "still", "gust"]
var crate: Crate
var pivot: float
var grasp: float
var end: float
var landing: Landing
var motion := ""
var id: int


func run():
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	assert(DirAccess.make_dir_recursive_absolute(folder) == OK)
	reference = "--reference" in args
	var shard := int(args[1])
	var count := int(args[2])
	cam = camera(World3D.new())
	stage = cam.get_viewport()
	stage.size = Vector2i(300, 364)
	for main in [true, false]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-35,135,0) if main else Vector3(-20,-42,0)
		light.light_energy = 1.05 if main else .65
		stage.add_child(light)
	if reference:
		modes = ["before"]
	var films := "--film" in args
	table = FileAccess.open(folder + "/%s-%d.csv" % ["films" if films else "samples",shard], FileAccess.WRITE)
	table.store_csv_line(["name","mode","person","time","root_mm","stretch_mm","hair_overlap_mm",
			"fabric_overlap_mm","collar_mm","contacts","locks","panels","face_level","pose_us"])
	for index in range(shard, MOVIES.size() if films else 25, count):
		motion = MOVIES.keys()[index] if films else ""
		id = MOVIES[motion] if films else index
		if "--only" in args and (motion if films else str(id)) not in args.slice(args.find("--only")+1):
			continue
		model()
		if films:
			await film()
		else:
			for mode in modes:
				weather(mode)
				for j in 4:
					var time: float = [.43, pivot + (grasp-pivot)*.53, grasp + (end-grasp)*.49, end-.045][j]
					var angle: float = [2.72, 1.95, 1.18, .68][j]
					await shoot("%02d-%s" % [id,VIEWS[j]], mode, time, angle, 1.15 if j < 2 else 1.72)
		print(id, " ", motion, " ", Cases.CUTS[id])
		table.flush()
		if landing:
			landing.free()
		else:
			body.free()
			crate.free()
	table.close()
	stage.free()
	quit()


func model():
	var seed := Seedpath.create(2857927792).child("person","port/%02d" % id)
	body = generator.generate_body(seed, BTHumanoids.Form.HUMAN, BTHumanoids.Build.GENERATED,
			BTHumanoids.Pelvis.GENERATED, {"age_years":35.})
	head = faces.generate_portrait(seed, Cases.controls(Cases.CUTS[id],35.,id), 1)
	body.auto_head_detail = false
	body.set_detail(BTHumanoids.Detail.MEDIUM)
	body.skin_color = head.skin_color
	assert(body.dress("fitted"))
	assert(body.equip("outer", "coat"))
	assert(body.equip("scarf", true))
	if id in [8,12,17,22]:
		assert(body.equip("strap", true) and body.equip("pack", true))
	assert(body.attach_head(head,.91))
	if HEADWEAR.has(id):
		var result := body.equip_headwear(HEADWEAR[id],true)
		assert(result.decision != "incompatible", result.reason)
	landing = null
	if motion in ["crossing", "case"]:
		landing = Landing.new()
		stage.add_child(landing)
		landing.setup(body, Course.new(body.rig, true, true, motion == "case"))
		assert(body.activity)
		return
	stage.add_child(body)
	var plan := BTHumanoids.Activity.new(body.rig)
	assert(plan.travel([1.,1.,1.,1.]))
	pivot = plan.duration
	assert(plan.turn(PI))
	grasp = plan.duration
	assert(plan.pick_up(plan.end_frame.translated_local(Vector3(0.,.43,-.445) * (body.rig.height/1.74))))
	end = plan.duration
	assert(plan.idle(1.))
	assert(body.follow(plan))
	body.playing = false
	crate = Crate.new()
	stage.add_child(crate)
	crate.draw_case(Vector3.ZERO, body.rig.height/1.74)


func weather(mode: String):
	if reference:
		return
	var gust := mode == "gust"
	assert(body.call("set_weather", {"enabled":mode != "off", "wind":Vector3.RIGHT * (10. if gust else 0.),
		"gusts":.72 if gust else 0.}))


func film():
	var length := 72
	var start := 0.
	var stop := end + .61
	if landing:
		start = landing.course.plan.clips[1].start - .15
		stop = landing.course.marks.brake + .85
		length = ceili((stop-start)*FPS)
	elif motion == "cap" or motion == "braids":
		start = maxf(0.,pivot-.68)
		stop = grasp+.53
	elif motion == "wrap":
		start = grasp
	else:
		stop = pivot + .25
	for mode in modes:
		weather(mode)
		for k in length:
			var f := k / float(length-1)
			var angle: float = {"cap":2.93,"coat":1.54,"braids":2.65,"wrap":2.78,
					"sweep":2.83,"case":.87,"crossing":1.98}[motion]
			var size := 2.64 if landing else (.93 if motion != "wrap" else 1.05)
			if motion == "sweep":
				size = lerpf(.247, 3.5, .5-.5*cos(TAU*f))
			await shoot("%s-%03d" % [motion,k], mode, lerpf(start,stop,f), angle, size)


func shoot(label: String, mode: String, t: float, angle: float, size: float):
	var start := Time.get_ticks_usec()
	if landing:
		landing.sample(t)
	else:
		body.seek_time(t)
		body.transform = body.displacement
		head.sample_at(t)
		crate.visible = body.pose.has_prop
		if crate.visible:
			crate.transform = body.prop_transform.rotated_local(Vector3.UP,PI)
	var cost := Time.get_ticks_usec()-start
	var frame := Basis(Vector3.UP, PI + angle) * Basis(Vector3.RIGHT,-.09)
	if not landing and not motion:
		frame = body.basis * frame
	var target: Vector3 = head.global_transform * Vector3(0.,-.058,.074)
	if landing:
		target = body.position + Vector3.UP * body.rig.height*.53
	else:
		target.y -= minf(.44, maxf(0.,size-.53)*.34)
	if motion == "sweep":
		target.y += .052 * (1. - smoothstep(.25,.49,size))
	cam.size = size
	cam.transform = Transform3D(frame,target + frame.z*5.)
	if motion == "sweep":
		head.select_detail(head.projected_height(cam))
	body._refresh_visibility()
	record(label, mode, t, cost)
	await RenderingServer.frame_post_draw
	var image := stage.get_texture().get_image()
	assert(image.save_png(folder.path_join(label + "-" + mode + ".png")) == OK)


func record(label: String, mode: String, t: float, cost: int):
	var expected := BTHumanoids.HeadAttachment.collar(body.pose).rotated_local(Vector3.UP,PI)
	var actual := head.transform * head._collar
	var gap := 0.
	var radii := BTHumanoids.HeadAttachment.RADII * body.rig.height / 1.74 * float(body.pose.get("neck_scale",1.))
	for j in 12:
		var a := TAU*j/12.
		var p := actual * (Vector3(cos(a),0.,sin(a)) * Vector3(head._radii.x,0.,head._radii.y))
		gap = maxf(gap,p.distance_to(expected * Vector3(cos(a)*radii.x,0.,sin(a)*radii.y)))
	var sample: Dictionary = {} if reference else body.call("get_air_sample")
	var locks: Array = [] if reference else head.call("get_hair_motion")
	var fabric: Array = sample.get("fabric", [])
	var result := [0.,0.,0.,0.]
	if locks:
		inspect(result,locks,head.transform * head.call("scalp_frame"),sample.contacts,2)
	for layer in fabric:
		inspect(result,layer.guides,Transform3D.IDENTITY,layer.contacts,3)
	table.store_csv_line([label,mode,str(id),str(t),str(result[0]),str(result[1]),str(result[2]),
		str(result[3]),str(gap*1000.),str(sample.get("contacts",[]).size()),str(locks.size()),str(fabric.size()),
		str(head.detail_level),str(cost)])


static func inspect(result: Array, guides: Array, space: Transform3D, contacts: Array, index: int):
	for line in guides:
		var path: PackedVector3Array = line.points
		var rest: PackedVector3Array = line.rest
		result[0] = maxf(result[0],path[0].distance_to(rest[0])*1000.)
		for j in range(1,path.size()):
			var span := path[j].distance_to(path[j-1])
			result[1] = maxf(result[1],absf(span - rest[j].distance_to(rest[j-1]))*1000.)
			var p := space * path[j]
			var radius: float = line.get("radius",.005) * space.basis.x.length()
			for ball: Vector4 in contacts:
				var depth := ball.w + radius - p.distance_to(Vector3(ball.x,ball.y,ball.z))
				result[index] = maxf(result[index],depth*1000.)
