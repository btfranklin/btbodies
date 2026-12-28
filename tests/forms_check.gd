extends SceneTree
const Motion := preload("res://addons/btbodies/motion.gd")
const Figure := preload("res://addons/btbodies/anatomy.gd")


func _initialize():
	var figure := Figure.new()
	var minimum_overlap := INF
	var minimum_reserve := INF
	var minimum_lever := INF
	var samples := 0
	for index in 6:
		var rig := Motion.new(
			Seedpath.create(2857927792).child("person", "port/%02d" % index), index
		)
		var u := rig.height / 1.74
		for i in 1001:
			var p := i * .001
			for pose in [rig.walk(p), rig.lift(p)]:
				for j in 2:
					var l: Dictionary = pose.sides[j]
					for arm in [true, false]:
						var g := Figure.geometry(
							l.shoulder if arm else l.hip,
							l.elbow if arm else l.knee,
							l.wrist if arm else l.ankle,
							arm,
							2. * j - 1.,
							u
						)
						var d: float = g.a.distance_to(g.b)
						minimum_overlap = minf(minimum_overlap, g.rod + g.barrel - d)
						minimum_reserve = minf(minimum_reserve, d - maxf(g.rod, g.barrel))
						# Signed moment arm goes to zero at a dead center and
						# changes sign when flexion would reverse the cylinder.
						var hinge: Vector3 = l.elbow if arm else l.knee
						var lever: float = (g.cap - hinge).cross((g.eye - g.cap).normalized()).dot(
							g.top.x
						)
						minimum_lever = minf(minimum_lever, lever if arm else -lever)
						samples += 1
				if i % 50 == 0:
					for form in [Figure.Form.ROBOT, Figure.Form.SKELETON, Figure.Form.GUIDES]:
						figure.form = form
						figure.pose(pose, u)
						if figure.actuators.size() != (4 if form == Figure.Form.ROBOT else 0):
							figure.free()
							quit(1)
							return
						for k in figure.cursor:
							var transform: Transform3D = figure.pool[k].transform
							if (
								not transform.is_finite()
								or absf(transform.basis.determinant()) < 1e-12
							):
								print(
									"Degenerate part ",
									k,
									" build ",
									index,
									" pose ",
									p,
									" form ",
									form
								)
								figure.free()
								quit(1)
								return
	figure.free()
	print(
		(
			"%d actuator positions | minimum overlap %.2f mm | minimum compression reserve %.2f mm"
			% [samples, 1000. * minimum_overlap, 1000. * minimum_reserve]
		)
	)
	print("Minimum signed moment arm %.2f mm" % (minimum_lever * 1000.))
	print("Completed forms_check")
	quit(0 if minimum_overlap > .003 and minimum_reserve > .003 and minimum_lever > .003 else 1)
