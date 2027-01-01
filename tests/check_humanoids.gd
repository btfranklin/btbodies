extends SceneTree


func _initialize():
	var seed := Seedpath.create(2857927792).child("person", "port/11")
	var actors := BTHumanoids.new()
	var edits := BTFaces.Controls.new()
	edits.age_years = 12.5
	edits.skin_tone = .4
	edits.history = {"weight": -.35, "training": .2, "sun": .75}
	var resolved := actors.faces.resolve(seed, edits)
	var actor := actors.from_identity(resolved)
	assert(actor.identity == resolved and actor.rig.identity.equals(seed))
	assert(actor.rig.profile.values.age_years == 12.5)
	assert(actor.get_head() is BTFaces.Portrait and actor.skin_color == actor.get_head().skin_color)
	assert(actor.condition.weight == -.35 and actor.condition.training == .2)
	assert(actor.set_condition({"fatigue": .1}) and actor.condition.weight == -.35)
	assert(actor.dress("fitted") and actor.walk() and actor.seek(.25))
	assert(actor.is_ancestor_of(actor.get_head()))
	var other := actors.from_identity(resolved, BTHumanoids.Build.BROAD)
	assert(other.get_head() != actor.get_head() and other.rig.profile.values.age_years == resolved.age_years)
	other.free()
	actor.free()
	var adult := actors.generate(seed)
	assert(adult.identity.age_years == BTFaces.seeded_age(seed))
	assert(adult.get_head() is BTFaces.Portrait)
	adult.free()
	for form in [BTHumanoids.Form.SKELETON, BTHumanoids.Form.ROBOT]:
		var model := actors.generate(seed, form)
		assert(model.get_head() is BTFaces.Articulated)
		assert(model.identity.type == BTHumanoids.HEAD_TYPES[form])
		assert(model.identity.age_years == model.rig.profile.values.age_years)
		assert(model.walk() and model.seek(.32))
		model.free()
	print("Completed check_humanoids")
	quit()
