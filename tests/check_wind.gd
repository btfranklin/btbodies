extends SceneTree
## Replay a complete angular reversal and compare the same stop at three
## display rates. Use bone and accessory data without a rendering device.
const Air := BTHumanoids.Body.Air
const Cases := preload("res://tools/headwear_cases.gd")


func check_corner():
	# Two obstacles meet at x = y = .02 on a 4 cm link.
	var obstacles := [Vector4(.04,0.,0.,.035), Vector4(0.,.04,0.,.035)]
	var aim := Vector3(1.,1.,.1).normalized()*.04
	var tip := Air.Panels._clear_tip(Vector3.ZERO, aim, obstacles)
	assert(tip.distance_to(Vector3(.02,.02,sqrt(.0008))) < .000001)
	assert(is_equal_approx(tip.length(),aim.length()))


func _initialize():
	check_corner()
	var seed := Seedpath.create(2857927792).child("person","port/09")
	var body := BTHumanoids.new().generate_body(seed, BTHumanoids.Form.HUMAN)
	var head := BTFaces.new().generate_portrait(seed, Cases.controls("high_tail",35.,9), 2)
	body.auto_head_detail = false
	body.set_detail(BTHumanoids.Detail.MEDIUM)
	assert(body.dress("coat") and body.attach_head(head,.91))
	assert(body.equip_headwear("cap",true).decision != "incompatible")
	var plan := BTHumanoids.Activity.new(body.rig)
	assert(plan.turn(PI))
	var turn := plan.duration
	assert(plan.idle(1.25))
	assert(body.follow(plan))
	body.playing = false
	var weather := {"wind":Vector3.RIGHT * 9., "gusts":.61}
	assert(body.set_weather(weather))
	body.seek_time(turn*.52)
	var reference := head.get_hair_motion()
	assert(reference.size() == 1)
	assert(body.get_air_sample().turn.length() > .05)
	var scarf := body.wardrobe.scarf.points.duplicate()
	var coat := body.wardrobe.tails.points.duplicate()
	var pose := body.pose
	var hat := body.wardrobe.accessories.crown.transform
	assert(body.set_weather({"enabled":false}))
	assert(body.pose == pose and hat == body.wardrobe.accessories.crown.transform)
	assert(scarf != body.wardrobe.scarf.points and coat != body.wardrobe.tails.points)
	assert(body.set_weather(weather))
	var max_error := 0.
	for fps in [24,60,120]:
		body.seek_time(0.)
		while body.elapsed < turn*.52:
			body.advance(minf(1./fps,turn*.52-body.elapsed))
		var result := head.get_hair_motion()
		for k in reference[0].points.size():
			max_error = maxf(max_error, reference[0].points[k].distance_to(result[0].points[k]))
		assert(max_error < .000001 and scarf == body.wardrobe.scarf.points)
		assert(coat == body.wardrobe.tails.points)
	assert(body.set_weather({}))
	body.seek_time(turn)
	var residual := 0.
	for i in 61:
		body.seek_time(turn + i*.01)
		var sample := body.get_air_sample()
		if absf(sample.turn.y) > .001:
			residual = i*.01
	assert(residual <= .48)
	print("Reversal replay error mm ", max_error*1000., " last yaw over 0.001 rad/s at ", residual, " s")
	body.seek_time(turn*.52)
	assert(body.set_weather({"reset":true}))
	assert(body.get_air_sample().turn == Vector3.ZERO)
	var trace := func(_ago): return {"pelvis":Vector3.UP, "displacement":Transform3D(Basis.IDENTITY,Vector3.RIGHT*20.)}
	assert(Air.lag(body.pose,trace,1.,false).is_empty())
	assert(body.set_weather(weather))
	assert(head.get_hair_motion() == reference)
	var removed := body.detach_head()
	assert(removed.get_air_sample().is_empty())
	removed.free()
	var wrapped := BTFaces.new().generate_portrait(seed, Cases.controls("buzz",35.,0), 2)
	assert(body.equip("hat",false) and body.attach_head(wrapped,.91))
	assert(body.equip_headwear("desert_wrap",true).decision != "incompatible")
	var layer: Dictionary = body.get_air_sample().fabric[0]
	assert(layer.guides.size() == 2)
	for strip in layer.guides:
		assert(strip.rest[0] == strip.points[0] and strip.rest[-1] != strip.points[-1])
		for i in range(1,strip.rest.size()):
			var span: float = strip.rest[i].distance_to(strip.rest[i-1])
			assert(absf(span - strip.points[i].distance_to(strip.points[i-1])) < .000001)
	body.free()
	print("Completed check_wind")
	quit()
