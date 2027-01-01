extends "measure_profiles.gd"
## Change one control at a time on the same Balanced person. Distances are in mm.
func reading(person: Seedpath.Seed, key: String, value: float) -> float:
	var rig := BTHumanoids.Motion.new(person, BTHumanoids.Build.BALANCED, 0, {key: value})
	var stance := rig.stand()
	match key:
		"age_years", "cadence": return 120. / rig.period
		"stance": return stance.pelvis.x * 1000.
		"shoulder_slope": return (stance.collar.y - stance.sides[1].shoulder.y) * 1000.
		"pelvis": return rig.width * 1000.
		"step_width": return rig.track * 1000.
		"stride": return rig.stride * 1000.
		"posture": return stance.collar.z * 1000.
		"head_carriage": return (stance.skull.z - stance.collar.z) * 1000.
		"arm_swing": return rig.walk(0.).sides[1].wrist.z * 1000.
		"weight_transfer": return absf(rig.walk(.25).pelvis.x) * 1000.
		"toe_taper", "arch":
			var foot := Model.Foot.new(Model.Foot.STEPS, 64, 35, 32, rig.profile)
			var v := foot.rest[14 * Model.Foot.STEPS * 64 + 24].y
			if key == "toe_taper":
				v = -INF
				for p in foot.rest.slice(foot.rest.size() - 35 * 32):
					v = maxf(v, p.z)
			return v * rig.foot * 1000. / Model.Foot.LENGTH
		"finger_taper":
			var finger := Model.Grip.finger(3, 0., rig.profile.fingers, rig.profile.values.finger_taper)
			return finger[0].distance_to(finger[3])
	var fields := {
		"muscle": "upper_arm_girth", "body_fat": "waist_girth", "shoulder_breadth": "shoulder_breadth",
		"rib_width": "rib_breadth", "rib_depth": "rib_depth", "chest_fullness": "rib_depth",
		"waist": "waist_breadth", "abdomen": "waist_girth", "hip_fullness": "hip_breadth",
		"upper_arm": "upper_arm_girth", "forearm": "forearm_girth", "thigh": "thigh_girth",
		"calf": "calf_girth", "taper": "forearm_girth", "hand_span": "hand_span",
		"finger_length": "hand_length", "foot_length": "foot_length", "foot_breadth": "foot_breadth"
	}
	return measure(rig)[fields[key]]


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("Pass OUTPUT.json after --")
		quit(1)
		return
	var person := Seedpath.create(WORLD).child("person", "port/11")
	var report := {}
	for key in BTHumanoids.Profile.KEYS:
		var low := reading(person, key, 18. if key == "age_years" else -1.)
		var high := reading(person, key, 85. if key == "age_years" else 1.)
		if not is_finite(low) or not is_finite(high) or is_equal_approx(low, high):
			printerr("No measured change for ", key)
			quit(1)
			return
		report[key] = [low, high]
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if not file:
		quit(1)
		return
	file.store_string(JSON.stringify(report, "  "))
	file.close()
	print("Measured ", report.size(), " individual controls")
	quit()
