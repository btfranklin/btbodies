extends SceneTree
const Motion := preload("res://addons/btbodies/motion.gd")
const Figure := preload("res://addons/btbodies/anatomy.gd")


# The shoulder pieces share a pivot. Measure the blade and anchor relative
# to the chest so that turning or leaning the whole torso cannot pass for reach.
func check_shoulder(rig: Motion, pose: Dictionary, j: int) -> float:
	var limb: Dictionary = pose.sides[j]
	var clavicle: Transform3D = limb.clavicle
	var blade: Transform3D = limb.scapula
	var joint := Motion.Girdle.AC * .001
	assert((clavicle * joint).distance_to(blade * joint) < .00001)
	assert(blade.origin == limb.shoulder)
	var chest := Transform3D(pose.chest, pose.collar).inverse()
	var anchor := chest * (clavicle * (Motion.Girdle.STERNUM * .001))
	var width := rig.span * .5 / Motion.Girdle.HALF_SPAN
	var u := rig.height / 1.74 * .001
	var side := 2. * j - 1.
	assert(anchor.distance_to(Vector3(14. * side * width, 7. * u, 49. * u)) < .00001)
	var tip := chest * (blade * (Motion.Girdle.BLADE_TIP * .001))
	var lever := (Motion.Girdle.BLADE_TIP - Motion.Girdle.AC) * Vector3(width, u, u)
	assert(absf(tip.distance_to(chest * (blade * joint)) - lever.length()) < .00001)
	assert(tip.x * side > 0. and tip.z < 0.)
	assert(absf(limb.shoulder.distance_to(limb.elbow) - rig.arm * .535) < .00001)
	return (chest * limb.shoulder).z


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
		var previous := {}
		var low_reach := 0.
		for i in 1001:
			var p := i * .001
			for pose in [rig.walk(p), rig.lift(p)]:
				var lifting: bool = pose.has("box")
				var forward := Vector2(check_shoulder(rig, pose, 0), check_shoulder(rig, pose, 1))
				if lifting:
					assert(absf(forward.x - forward.y) < .00001)
					if i == 0:
						low_reach = forward.x
					if i == 500:
						assert(low_reach > forward.x + .01)
				elif i == 0 or i == 500:
					var lead := forward.y - forward.x
					assert(lead > .01 if i == 0 else lead < -.01)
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
						if arm:
							# Track the whole upper arm frame, including axial rotation.
							var key := Vector2i(int(lifting), j)
							var frame: Basis = pose.chest.transposed() * g.top
							if previous.has(key):
								var delta: Basis = previous[key].transposed() * frame
								assert(delta.get_rotation_quaternion().get_angle() < deg_to_rad(2.))
							previous[key] = frame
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
