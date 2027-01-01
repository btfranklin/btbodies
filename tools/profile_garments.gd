extends SceneTree
## Time pose sampling and both moving garments without rendering or skinning.
const Wardrobe := BTHumanoids.Body.Wardrobe
const Route := preload("res://examples/route.gd")
const FRAMES := 24
var actors: Array[Wardrobe] = []
var plans: Array[BTHumanoids.Activity] = []


func _initialize():
	var route := "--route" in OS.get_cmdline_user_args()
	var world := Seedpath.create(2857927792)
	for i in 64:
		var seed := world.child("person", "port/%02d" % i)
		var rig := BTHumanoids.Motion.new(seed, seed.child("body", "build").random().below(6))
		actors.append(Wardrobe.new(rig, {}))
		if route:
			plans.append(Route.build(rig))
	var results := {}
	for count in [1, 8, 32, 64]:
		var passes := []
		for run in 3:
			var frames := PackedInt64Array()
			for frame in FRAMES + 2:
				var start := Time.get_ticks_usec()
				advance(count, frame)
				if frame >= 2:
					frames.append(Time.get_ticks_usec() - start)
			frames.sort()
			passes.append({"median_ms": .0005 * (frames[11] + frames[12]), "p95_ms": frames[22] * .001})
		results[count] = passes
	for actor in actors:
		actor.free()
	print(JSON.stringify({"route": route, "samples_per_pass": FRAMES, "actors": results}))
	quit()


func advance(count: int, frame: int):
	for i in count:
		var w := actors[i]
		var phase := fposmod(.618 * i + frame / float(FRAMES), 1.)
		var plan := plans[i] if not plans.is_empty() else null
		var time := phase * plan.duration if plan else 0.
		var pose := plan.sample(time) if plan else w.rig.walk(phase)
		var belt := Wardrobe.belt_frame(pose, w.unit)
		var level := 1 + i % 3
		var history := w.history(pose, plan, time, phase)
		w.tails.apply(pose, belt, level, true, false, history)
		w.scarf.apply(pose, belt, level, true, false, history)
