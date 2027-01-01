extends "res://tools/machine_cast.gd"
## Run unchanged against the previous checkout with 'baseline'.
const Heads := preload("res://examples/workshop/heads.gd")
const TRIALS := {
	"rest": {},
	"tired": {"effort": .95, "fatigue": .92},
	"guard": {"limbs": {"left_arm": {"joint": "elbow", "injury": .87},
			"right_leg": {"joint": "knee", "injury": .82}}},
	"recovery": {"limbs": {"left_arm": {"joint": "elbow", "injury": .18},
			"right_leg": {"joint": "knee", "injury": .15}}},
	"prosthesis": {"limbs": {"left_arm": {"kind": "mechanical", "replacement": "M7", "coordination": .15}}},
	"retrained": {"limbs": {"left_arm": {"kind": "mechanical", "replacement": "M7", "coordination": 1.}}},
}
const YEARS := {
	"early": {"age_years": 23.}, "middle": {"age_years": 48.}, "late": {"age_years": 77.},
	"trained": {"age_years": 48., "training": 1.}, "disuse": {"age_years": 48., "training": -1.},
	"weight": {"age_years": 48., "weight": 1.},
}
const SERVICE := {
	"new": {}, "worn": {"wear": .88}, "fault": {"wear": .98, "state": "damaged"},
	"repair": {"wear": .08}, "replace": {"replacement": "K-14"},
}


func capture(i: int, job: String) -> bool:
	var key := "%02d" % i
	if i == 0:
		await RenderingServer.frame_post_draw
	var person := Seedpath.create(WORLD).child("person", "port/" + key)
	var robot := job == "service"
	var model := generator.generate_body(person, BTHumanoids.Form.ROBOT if robot else BTHumanoids.Form.HUMAN)
	viewport.add_child(model)
	model.set_detail(BTHumanoids.Detail.CLOSE)
	var trials: Dictionary = {"before": {}}
	var traits := faces.get_traits(person)
	var grooming := {}
	for field in Heads.GROOM:
		grooming[field] = traits[field]
	if robot:
		if not model.configure_machine({"purpose": BTHumanoids.Structure.PURPOSES.keys()[i % 6]}):
			return false
		var head := faces.generate_robot(person, i % 10)
		if not model.attach_head(head, .91):
			return false
		head.sample_at(.1)
		trials = SERVICE
	elif job == "age":
		trials = YEARS
	elif job == "task":
		trials = TRIALS
	var record := {"id": "port/" + key, "engine": Engine.get_version_info().string,
		"renderer": RenderingServer.get_current_rendering_method(), "device": RenderingServer.get_video_adapter_name(),
		"grooming": grooming, "build": model.rig.type, "samples": {}}
	for trial in trials:
		model.lifting = false
		model.seek(0.)
		var state: Dictionary = trials[trial]
		if robot:
			state = {"limbs": {"left_arm": state}}
		if job != "baseline" and not model.call("set_condition", state):
			printerr(model.last_error)
			return false
		var years: float = model.rig.profile.values.age_years
		if not robot and (not model.get_head() or job == "age"):
			if model.get_head():
				model.detach_head().free()
			var head := faces.generate_portrait(person, Heads.controls(grooming, years), 1)
			head.set_pose("resting")
			head.sample_at(.1)
			model.skin_color = head.skin_color
			if not model.attach_head(head, .91):
				return false
		record.samples[trial] = {"state": state, "age": years, "period": model.motion_duration(),
			"measurements": model.rig.profile.measurements}
		if job != "baseline":
			record.samples[trial].limits = model.call("condition_limits")
		model.seek(.10)
		if not await save_frame(key + "-" + trial, model):
			return false
		model.lifting = true
		model.seek(.39)
		if not await save_frame(key + "-" + trial + "-lift", model, .87):
			return false
		if i == 11:
			var wrist: Vector3 = model.figure.transform * model.pose.sides[1].wrist
			if not await save_frame(key + "-" + trial + "-detail", model, 1.15, wrist, .72):
				return false
	var data := FileAccess.open(folder.path_join(key + ".json"), FileAccess.WRITE)
	data.store_string(JSON.stringify(record))
	data.close()
	model.free()
	return true
