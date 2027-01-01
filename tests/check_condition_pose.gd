extends SceneTree
## Check guarding without altering foot and object contacts.
const Pose := preload("res://addons/bthumanoids/condition_pose.gd")
const Motion := BTHumanoids.Motion
const LIMITS := {
	"fatigue": .85, "effort": .68, "strain": {"right_leg": .92, "left_arm": .86},
	"joints": {"right_leg": "knee", "left_arm": "elbow"},
}


func _initialize():
	var world := Seedpath.create(2857927792)
	for i in 25:
		var rig := Motion.new(world.child("person", "port/%02d" % i), i % Motion.TYPES.size(), i % Motion.Pelvis.size())
		check(rig)
	print("Completed check_condition_pose")
	quit()


func check(rig: Motion):
	var test_phase := .25
	var walk := rig.walk(test_phase)
	var before := walk.duplicate(true)
	Pose.apply(walk, rig, LIMITS, test_phase, .54)
	assert(walk.pelvis.x > before.pelvis.x)
	assert(walk.sides[1].hand.y > before.sides[1].hand.y)
	assert(walk.skull.y < before.skull.y)
	assert(walk.has("breath"))
	var replay := rig.walk(test_phase)
	Pose.apply(replay, rig, LIMITS, test_phase, .54)
	assert(replay == walk)
	var changed_clock := rig.walk(test_phase)
	Pose.apply(changed_clock, rig, LIMITS, test_phase, .91)
	assert(changed_clock.breath == walk.breath)
	assert(changed_clock.sides == walk.sides)
	for sample in 120:
		var phase := sample / 120.
		for pose in [rig.walk(phase), rig.lift(phase)]:
			before = pose.duplicate(true)
			Pose.apply(pose, rig, LIMITS, phase, 4. * phase)
			check_contacts(rig, before, pose)
	var action := BTHumanoids.Activity.new(rig)
	assert(action.idle(4.) and action.travel(PackedFloat32Array([.85, 1.1, 1.1, .88])))
	var start := action.sample(0.)
	var later := start.duplicate(true)
	Pose.apply(start, rig, LIMITS, 0., 0.)
	Pose.apply(later, rig, LIMITS, 0., .54)
	assert(start.breath != later.breath)
	for sample in 120:
		var time := sample / 120. * action.duration
		var pose := action.sample(time)
		before = pose.duplicate(true)
		Pose.apply(pose, rig, LIMITS, time / action.duration, time)
		check_contacts(rig, before, pose)
		pose = before.duplicate(true)
		# The moving-support solver owns transfer, rail guidance and contacts.
		pose.balance = .5
		Pose.apply(pose, rig, LIMITS, time / action.duration, time)
		assert(pose.sides == before.sides and pose.displacement == before.displacement)


func check_contacts(rig: Motion, before: Dictionary, pose: Dictionary):
	for i in 2:
		var limb: Dictionary = pose.sides[i]
		for key in ["heel", "ball", "toe", "ankle"]:
			assert(limb[key] == before.sides[i][key])
		for link in [["hip", "knee", rig.thigh], ["knee", "ankle", rig.shin],
			["shoulder", "elbow", rig.arm * .535], ["elbow", "wrist", rig.arm * .465]]:
			assert(absf(limb[link[0]].distance_to(limb[link[1]]) - link[2]) < .0015)
		if before.has("box"):
			assert(pose.box == before.box)
			assert(limb.hand == before.sides[i].hand and limb.wrist == before.sides[i].wrist)
	assert(pose.get("displacement") == before.get("displacement"))
