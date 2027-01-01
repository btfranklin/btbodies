extends SceneTree
const Patterns := preload("res://addons/bthumanoids/wear/patterns.gd")
const Limits := preload("profile_limits.gd")


func _initialize():
	run.call_deferred()


func check_seams(draft: Patterns):
	assert(draft.valid() and draft.seams.size() >= 9 and draft.openings.size() == 4)
	for seam: Dictionary in draft.seams:
		for t in [0., .25, .5, .75, 1.]:
			var a: Vector2 = seam.a[0].lerp(seam.a[1], t)
			var b: Vector2 = seam.b[0].lerp(seam.b[1], t)
			assert(absf(a.distance_to(seam.a[0]) - b.distance_to(seam.b[0])) < .00001)
	var front: Dictionary = draft.seams[1]
	var back: Dictionary = draft.seams[2]
	assert(front.b[1] == back.b[0])
	assert(is_equal_approx(draft.width("sleeve"), front.b[0].distance_to(back.b[1])))


func run():
	var factory := BTHumanoids.new()
	var world := Seedpath.create(2857927792)
	var reference := {}
	for build in 6:
		var person := world.child("person", "port/%02d" % build)
		var high := build % 2 == 1
		var pelvis := BTHumanoids.Pelvis.FEMALE if high else BTHumanoids.Pelvis.MALE
		var body := factory.generate_body(person, BTHumanoids.Form.HUMAN, build, pelvis, Limits.sample(1. if high else -1.))
		root.add_child(body)
		for recipe in ["fitted", "jacket", "coat"]:
			assert(body.dress(recipe))
			var wear := body.wardrobe
			var initial := body.tailoring
			var color := wear.dye
			assert(initial.is_read_only() and body.equip("scarf", true))
			check_seams(wear.pattern)
			for fabric in Patterns.FABRICS:
				assert(body.tailor({"pattern": 11, "fabric": fabric, "ease": .5, "roll": 0., "wear": 0.}))
				var full := wear.pattern
				var m := wear.measurements
				assert(full.width("front") * 2. > m.chest and full.width("leg") > m.upper_leg)
				assert(full.width("sleeve") > m.biceps and full.width("cuff") > m.wrist)
				if not reference.has(recipe):
					reference[recipe] = full.pocket
				assert(full.pocket == reference[recipe] and full.fade == 0.)
				assert(body.tailor({"roll": 1., "wear": 1., "view": "seams"}))
				check_seams(wear.pattern)
				assert(wear.pattern.length_of("sleeve") < full.length_of("sleeve"))
				assert(wear.pattern.length_of("cuff") > full.length_of("cuff"))
				assert(wear.pattern.pocket == full.pocket and wear.pattern.fade > .56)
				assert(wear.pattern.repair == full.repair and wear.dye == color)
			var saved := body.tailoring
			var fitted := wear.pattern
			for bad in [{"ease": -1.}, {"roll": NAN}, {"wear": INF}, {"fabric": "fog"},
					{"view": 1}, {"pattern": false}, {"roll": .4, "fastening": "none"}, {"other": 1}]:
				assert(not body.tailor(bad) and saved == body.tailoring and fitted == wear.pattern)
			assert(body.dress(recipe) and body.tailoring == initial)
		body.lift()
		body.seek(.5)
		assert(body.set_limb("right_arm", "mechanical"))
		assert(body.tailor({"roll": .85, "fabric": "leather", "fastening": "open"}))
		var moving := body.wardrobe.scarf.points.duplicate()
		for level in [2, 3, 1]:
			body.set_detail(level)
			assert(body.wardrobe.kit.pack.visible and body.wardrobe.tails.visible)
		assert(moving == body.wardrobe.scarf.points)
		body.free()
	print("Completed check_patterns")
	quit()
