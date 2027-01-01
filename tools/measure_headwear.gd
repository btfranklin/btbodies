extends SceneTree
## A full factorial sweep, including strict decisions. Clearance in mm.
const Hats := BTHumanoids.Headwear
const Cases := preload("headwear_cases.gd")
const CUTS := Cases.CUTS
var people := Seedpath.create(2857927792).child("person")
var api := BTFaces.new()
var rows := 0
var contacts := 0
var failures := 0


func _initialize():
	var folder := OS.get_cmdline_user_args()[0]
	assert(DirAccess.make_dir_recursive_absolute(folder) == OK)
	var table := FileAccess.open(folder + "/sweep.csv", FileAccess.WRITE)
	table.store_csv_line(["person","age","style","item","allow_restyle","decision","section",
		"adjustment","reason","material","ring","ray","room_mm","contact_tolerance_mm","penetration_mm","aperture_samples","aperture_slack_mm"])
	for age in [6, 13, 15.5, 17, 18, 35, 85]:
		for i in BTFaces.Hairstyles.NAMES.size():
			sweep(table, "check/%03d" % i, age, BTFaces.Hairstyles.NAMES[i], i)
		print("Completed all cuts at ", age)
	for i in CUTS.size():
		sweep(table, "port/%02d" % i, 35, CUTS[i], i)
	print(rows, " decisions, ", contacts, " measured layers, ", failures, " deliberate refusals")
	table.close()
	quit()


func sweep(table: FileAccess, id: String, age: float, cut: String, i: int):
	var e := Cases.controls(cut, age, i)
	if id.begins_with("check/"):
		e.width = -1.9 if age == 6 else (1.9 if age == 85 else 0.)
	var head := api.generate_portrait(people.child(id), e, 2)
	assert(head)
	var free := head.get_hair_guides()
	for option in Hats.STYLES.slice(1):
		for allow in [false,true]:
			var result := Hats.plan(head, option, allow)
			var line := PackedStringArray([id,str(age),cut,option,str(allow),result.decision,result.section,result.adjustment,result.reason])
			rows += 1
			if result.decision == "incompatible":
				failures += 1
				table.store_csv_line(line + PackedStringArray(["","","","","","","",""]))
				continue
			for item in result.items:
				var room: float = item.minimum - item.clearance
				var tolerance := .01 if item.material in ["steel","glass"] else .1
				var penetration := maxf(0., -1000. * room)
				assert(penetration <= tolerance and item.expansion <= item.stretch)
				var samples: int = result.get("route_samples", 0)
				if samples:
					assert(result.exit_slack >= -.0001)
				table.store_csv_line(line + PackedStringArray([item.material,str(item.location.x),str(item.location.y),
						"%.5f" % (room*1000.),str(tolerance),"%.5f" % penetration,str(samples),
						"%.4f" % (result.exit_slack * 1000.) if samples else ""]))
				contacts += 1
	assert(head.get_hair_guides() == free)
	head.free()
