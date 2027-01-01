extends SceneTree
const Motion := preload("res://addons/bthumanoids/motion.gd")
const Figure := preload("res://addons/bthumanoids/anatomy.gd")
const Bones := preload("res://addons/bthumanoids/extremities.gd")
const Grip := preload("res://addons/bthumanoids/grip.gd")
var f := Figure.new()
var clouds := {}
var edges := {}
var floor_min := INF
var floor_max := -INF
var bar_gap := INF
var closed_gap := 0.
var stretch := 0.


func vertices(i: int) -> PackedVector3Array:
	var n: MeshInstance3D = f.pool[i]
	if not clouds.has(n.mesh):
		var arrays := n.mesh.surface_get_arrays(0)
		clouds[n.mesh] = arrays[Mesh.ARRAY_VERTEX]
		# Keep one orientation of the shared triangle edges.
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var pairs := []
		for j in indices.size():
			var k := j - 2 if j % 3 == 2 else j + 1
			if indices[j] < indices[k]:
				pairs.append(Vector2i(indices[j], indices[k]))
		edges[n.mesh] = pairs
	return n.transform * clouds[n.mesh]


# Check rigid links on the placed geometry, including the rotating thumb
# and each metatarsal while the toes roll about the ball.
func rigid(count: int, sizes: Array):
	assert(f.cursor == count)
	for i in count:
		var axes: Basis = f.pool[i].transform.basis
		assert(axes.is_finite() and axes.determinant() > 1e-12)
		var lengths := axes.get_scale()
		if i == sizes.size():
			sizes.append(lengths)
		else:
			stretch = maxf(stretch, lengths.distance_to(sizes[i]))


func hand(l: Dictionary, s: float):
	f.gripping = true
	var sizes := []
	var open := []
	for step in 33:
		l.curl = step / 32.
		f.cursor = 0
		Bones.hand(f, l, s)
		rigid(27, sizes)
		var start := 8
		for end in [11, 15, 19, 23, 26]:
			var gap := INF
			for i in range(start, end + 1):
				var points := PackedVector2Array()
				for point in vertices(i):
					var p: Vector3 = (point - l.hand) * (1000. / f.scale_unit)
					var mount := Vector3(maxf(0., s * p.x), p.y, absf(p.z) - Grip.HALF_LENGTH)
					assert(mount.length() > Grip.MOUNT_RADIUS)
					points.append(Vector2(p.x, p.y))
				for edge in edges[f.pool[i].mesh]:
					var closest := Geometry2D.get_closest_point_to_segment(
						Vector2.ZERO, points[edge.x], points[edge.y])
					gap = minf(gap, closest.length() - Grip.RADIUS)
			bar_gap = minf(bar_gap, gap)
			var tip: Transform3D = f.pool[end].transform
			var at: Vector3 = (tip * Vector3.UP - l.hand) * (1000. / f.scale_unit)
			if step == 0:
				open.append(at)
			if step == 32:
				closed_gap = maxf(closed_gap, gap)
				assert(at.distance_to(open.pop_front()) > 20.)
				assert(at.x * s < -10.)
				if end == 26:
					assert(at.z > 30.)
				else:
					assert(at.y < 0.)
			start = end + 1


func foot(rig: Motion, j: int):
	var sizes := []
	var most := -INF
	var least := INF
	for step in 96:
		var l: Dictionary = rig.walk(step / 96.).sides[j]
		f.cursor = 0
		Bones.foot(f, l, 2. * j - 1.)
		rigid(26, sizes)
		var reference := minf(l.heel.y, minf(l.ball.y, l.toe.y))
		var ground := INF
		for i in 26:
			for point in vertices(i):
				ground = minf(ground, point.y)
		var gap := (ground - reference) * 1000. / f.scale_unit
		floor_min = minf(floor_min, gap)
		floor_max = maxf(floor_max, gap)
		var heel: Basis = f.pool[0].transform.basis
		var hallux: Basis = f.pool[8].transform.basis
		var bend := heel.y.signed_angle_to(hallux.y, Vector3.RIGHT)
		most = maxf(most, bend)
		least = minf(least, bend)
	assert(most - least > deg_to_rad(20.))


func _initialize():
	for build in 6:
		var rig := Motion.new(Seedpath.create(2857927792).child("person", "port/%02d" % build), build)
		f.scale_unit = rig.height / 1.74
		for j in 2:
			hand(rig.lift(.45).sides[j], 2. * j - 1.)
			foot(rig, j)
	f.free()
	print("Rigid length drift %.6f mm | bar gap %.2f to %.2f mm | sole %.2f to %.2f mm"
		% [stretch * 1000., bar_gap, closed_gap, floor_min, floor_max])
	if stretch >= .000001 or bar_gap < 0. or closed_gap >= 1. or floor_min < 0. or floor_max >= .6:
		quit(1)
		return
	print("Completed check_extremities")
	quit(0)
