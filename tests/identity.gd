extends SceneTree


func _initialize():
	var generator := BTHumanoids.new()
	for i in 25:
		var person := Seedpath.create(2857927792).child("person", "port/%02d" % i)
		var bones := generator.generate_body(person)
		person.child("face", "detail", 0).random().random()
		var robot := generator.generate_body(Seedpath.from_hash(person.hex), BTHumanoids.Form.ROBOT)
		assert(bones.rig.seed.equals(person.child("body")))
		assert(bones.rig.type == robot.rig.type)
		assert(bones.pose == robot.pose)
		bones.walk()
		bones._process(.16)
		robot.seek(bones.phase)
		assert(bones.pose == robot.pose)
		bones.set_form(BTHumanoids.Form.GUIDES)
		assert(bones.pose == robot.pose)
		robot.lift()
		robot.seek(.38)
		assert(robot.pose.has("box"))
		assert(bones.pose == bones.rig.walk(bones.phase))
		bones.free()
		robot.free()
	print("Completed identity")
	quit()
