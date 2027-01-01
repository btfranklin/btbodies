extends SceneTree
const Motion := preload("res://addons/bthumanoids/motion.gd")
const Figure := preload("res://addons/bthumanoids/anatomy.gd")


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


const Hardware := Figure.Mechanism
const Route := preload("res://examples/route.gd")
var overlap := INF
var reserve := INF
var moment := INF
var clearance := INF
var radius := INF
var length_error := 0.
var travel := Vector2.ZERO
var tested := 0


func inspect(g: Dictionary, arm: bool, u: float):
	var pivot: Vector3 = g.pivot
	var axis: Vector3 = g.axis
	var at := int(arm)
	travel[at] = maxf(travel[at], g.angle)
	assert(g.angle <= deg_to_rad(164.01) and g.angle >= 0.)
	assert(is_equal_approx(g.top.determinant(), 1.) and is_equal_approx(g.bottom.determinant(), 1.))
	assert(g.top.x.is_equal_approx(g.bottom.x))
	var output: Basis = Basis(g.top.x, -g.angle if arm else g.angle) * g.top
	assert(output.y.distance_to(g.bottom.y) < .004)
	match g.drive:
		"piston", "long_piston":
			var stroke: float = g.a.distance_to(g.b)
			var dir: Vector3 = (g.b - g.a).normalized()
			var offset := axis * u * (.074 if arm else .092)
			assert((g.cap + offset).distance_to(g.a) < .000001)
			assert((g.eye + offset).distance_to(g.b) < .000001)
			var lever: float = (g.cap - pivot).cross(dir).dot(g.top.x)
			moment = minf(moment, lever if arm else -lever)
			overlap = minf(overlap, g.rod + g.barrel - stroke)
			reserve = minf(reserve, stroke - maxf(g.rod, g.barrel))
		"rocker", "bellcrank":
			var pins := Hardware.linkage(g, u)
			var crank := (.046 if g.drive == "rocker" else .059) * u
			assert((pins[0] - axis * .052*u).distance_to(pivot) < .000001)
			assert(pins[3].distance_to(pins[0] + g.top.y * .69 * g.prox) < .000001)
			for j in 4:
				var nominal: float = crank if j % 2 == 0 else g.prox * .69
				assert(absf(pins[j].distance_to(pins[(j+1)%4]) - nominal) < .000001)
			assert((pins[1] - pins[0]).distance_to(output.z * crank) < .0003)
		_:
			assert(g.drive in ["hub", "ring"])
			assert(absf(g.bottom.z.dot(axis)) < .000001)
	var hose := Hardware.cable(g, arm, u, 12)
	var points: PackedVector3Array = hose.points
	var outward := -1. if arm else 1.
	var hub: Vector3 = pivot + axis * (hose.envelope + .015 * u)
	var first: Vector3 = hub + (g.top.y*.069 + g.top.z*.049*outward)*u
	var last: Vector3 = hub + (-g.bottom.y*.069 + g.bottom.z*.049*outward)*u
	assert(first.distance_to(points[0]) < .000001 and last.distance_to(points[-1]) < .000001)
	var length := 0.
	for j in points.size():
		# Project onto the hinge axis. Linear interpolation cannot move a
		# point on a straight section closer than its nearer endpoint.
		var margin: float = (points[j]-pivot).dot(axis) - hose.envelope - hose.tube
		clearance = minf(clearance, margin/u)
		if j:
			length += points[j-1].distance_to(points[j])
	length_error = maxf(length_error, absf(length - hose.length)/u)
	radius = minf(radius, hose.radius/u)
	assert(absf(hose.radius * 2. * hose.angle - hose.length) < .00002)
	tested += 1


func sweep():
	for build in 6:
		for pelvis in [Motion.Pelvis.MALE, Motion.Pelvis.FEMALE]:
			var seed := Seedpath.create(2857927792).child("stress", "assembly", build, pelvis)
			var rig := Motion.new(seed, build, pelvis, preload("profile_limits.gd").sample(1. if pelvis == 1 else -1.))
			var route := Route.build(rig)
			var u := rig.height / 1.74
			for j in 324:
				var pose := route.sample(route.duration * j / 259.) if j < 260 else rig.lift((j-260)/64.)
				for side in 2:
					var l: Dictionary = pose.sides[side]
					for arm in [true, false]:
						for parts in Figure.Structure.FAMILIES.values():
							for drive in parts.drive:
								inspect(Hardware.geometry(l.shoulder if arm else l.hip, l.elbow if arm else l.knee,
									l.wrist if arm else l.ankle, arm, side*2.-1., u, drive), arm, u)
	print("%d samples | knee %.2f elbow %.2f deg | engagement %.2f reserve %.2f lever %.2f mm" %
		[tested, rad_to_deg(travel.x), rad_to_deg(travel.y), overlap*1000., reserve*1000., moment*1000.])
	print("Reference hose radius %.2f clearance %.2f chord error %.2f mm" %
		[radius*1000., clearance*1000., length_error*1000.])
	assert(overlap > .003 and reserve > .003 and moment > .003)
	assert(radius >= .03 and clearance > .009 and length_error < .002)


# Exercise the entire flexion interval even when the route skips an angle.
# A wrist at the minimum 16% reach gives just over 163 degrees of flexion.
func limits():
	for build in 6:
		var rig := Motion.new(Seedpath.create(2857927792).child("limits", build), build)
		var u := rig.height / 1.74
		for arm in [true, false]:
			var a := Vector3.UP * (rig.arm * .535 if arm else rig.thigh)
			var lower := Vector3.DOWN * (rig.arm * .465 if arm else rig.shin)
			for degrees in range(165 if arm else 141):
				var angle := deg_to_rad(degrees) * (-1. if arm else 1.)
				var c := lower.rotated(Vector3.RIGHT, angle)
				for side in [-1., 1.]:
					for parts in Figure.Structure.FAMILIES.values():
						for drive in parts.drive:
							inspect(Hardware.geometry(a, Vector3.ZERO, c, arm, side, u, drive), arm, u)
	print("Including one-degree samples | %d poses | engagement %.2f reserve %.2f lever %.2f mm" %
		[tested, overlap*1000., reserve*1000., moment*1000.])
	assert(overlap > .003 and reserve > .003 and moment > .003)
	assert(radius >= .03 and clearance > .009 and length_error < .002)


func _initialize():
	sweep()
	limits()
	var figure := Figure.new()
	var minimum_overlap := INF
	var minimum_reserve := INF
	var minimum_lever := INF
	var samples := 0
	for index in 6:
		var rig := Motion.new(
			Seedpath.create(2857927792).child("person", "port/%02d" % index), index
		)
		figure.machine = Figure.Structure.resolve(rig.seed, {})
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
						var g := Figure.Mechanism.geometry(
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
