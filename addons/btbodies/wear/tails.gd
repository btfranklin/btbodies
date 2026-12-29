extends MeshInstance3D
## Two vented skirts. The static grid is shared. Positions and lag belong
## to this wearer. All integration happens in the figure's local frame.
const Motion := preload("../motion.gd")
const FABRIC := preload("tails.gdshader")
const GRID := [Vector2i(8, 6), Vector2i(6, 4), Vector2i(4, 4)]
static var patterns := {}
var material := ShaderMaterial.new()
var points := PackedVector3Array()
var columns := 0
var rows := 0
var lengths := PackedFloat32Array()
var unit: float
var breadth: float
var depth: float
var radius: float
var rig: Motion


func _init(model: Motion, color: Color):
	rig = model
	unit = rig.height / 1.74
	radius = .103 * rig.profile.thigh * unit
	breadth = rig.width * .5 + (.097 + .05 * rig.profile.hips) * unit
	# A deep waist can extend past the thigh capsules during pickup.
	var seat_ease := .18 * maxf(0., rig.profile.hips - .06)
	seat_ease += .035 * maxf(0., rig.profile.waist - 1.15)
	depth = (.139 + rig.profile.hips * .11 + seat_ease) * unit
	custom_aabb = AABB(Vector3(-.6, -.22, -.9), Vector3(1.2, 2., 1.8))
	material.shader = FABRIC
	material.set_shader_parameter("cloth", color)
	material_override = material
	points.resize(96)


func grid(level: int):
	var size: Vector2i = GRID[level - 1]
	if columns == size.x:
		return
	columns = size.x
	rows = size.y
	material.set_shader_parameter("columns", columns)
	material.set_shader_parameter("rows", rows)
	if not patterns.has(level):
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var st := PackedVector2Array()
		var slots := PackedVector2Array()
		var indices := PackedInt32Array()
		for side in [-1., 1.]:
			for y in rows:
				for x in columns:
					var i := st.size()
					st.append(Vector2(float(x) / (columns - 1), float(y) / (rows - 1)))
					slots.append(Vector2(i, side))
					if y and x:
						indices.append_array([i - columns - 1, i - 1, i, i, i - columns, i - columns - 1])
		var rest := PackedVector3Array()
		rest.resize(st.size())
		arrays[Mesh.ARRAY_VERTEX] = rest
		arrays[Mesh.ARRAY_TEX_UV] = st
		arrays[Mesh.ARRAY_TEX_UV2] = slots
		arrays[Mesh.ARRAY_INDEX] = indices
		var pattern := ArrayMesh.new()
		pattern.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		patterns[level] = pattern
	mesh = patterns[level]


# A short, absolute-time history gives the hem inertia without storing
# velocity across a seek or teleport. Sample once for the entire garment.
func lag(pose: Dictionary, activity, time: float, phase: float) -> Vector3:
	var sample: Dictionary
	if activity:
		sample = activity.sample(maxf(0., time - .145))
	elif pose.has("box"):
		sample = rig.lift(fposmod(phase - .145 / 4., 1.))
	else:
		sample = rig.walk(fposmod(phase - .145 / rig.period, 1.))
	var response := Vector3.ZERO
	for i in 2:
		var a: Dictionary = pose.sides[i]
		var b: Dictionary = sample.sides[i]
		response[i] = ((b.knee.z - b.hip.z) - (a.knee.z - a.hip.z)) / rig.thigh
	if activity:
		response.z = sample.displacement.basis.z.signed_angle_to(pose.displacement.basis.z, Vector3.UP)
	return response.limit_length(1.)


func apply(pose: Dictionary, belt: Transform3D, level: int, moving: bool, cutaway: bool, activity, time: float, phase: float):
	grid(level)
	var dynamic := moving and level < 3
	var impulse := lag(pose, activity, time, phase) if dynamic else Vector3.ZERO
	var x := belt.basis.x
	var z := belt.basis.z
	var bend: float = smoothstep(.15, .82, pose.chest.y.z)
	lengths.clear()
	for s in 2:
		var side := s * 2. - 1.
		var leg: Dictionary = pose.sides[s]
		var axis: Vector3 = (leg.knee - leg.hip).normalized()
		for col in columns:
			var u := float(col) / (columns - 1)
			var angle := u * 2.03
			var lateral := sin(angle)
			var rear := cos(angle)
			var edge := x * lateral * side - z * rear
			var length := unit * (.438 - .146 * pow(u, 3.))
			var step := length / (rows - 1)
			lengths.append(step)
			var start := s * columns * rows + col
			var anchor := belt.origin + x * side * lateral * breadth * .83 - z * rear * depth * .78
			points[start] = anchor
			var p := anchor
			for j in range(1, rows):
				var f := float(j) / (rows - 1)
				var flare := .56 * (1. - smoothstep(.0, .15 * unit, (j - 1) * step))
				var pull := flare + .08 + .06 * f + .38 * bend * maxf(0., rear)
				var travel := clampf(axis.z, -.95, .36) * smoothstep(.22, .72, f)
				var wave := impulse[s] * .48 * f
				var direction := Vector3.DOWN + edge * pull + z * (travel + wave)
				direction += x * (side * .06 + impulse.z * .68 * f)
				if pose.has("seat"):
					# Lift the panels behind the seat as the hips descend.
					var seat: Vector3 = pose.seat
					direction.z -= .95 * smoothstep(.48, .08, pose.pelvis.y - seat.y)
				var q := p + direction.normalized() * step
				# Project the free edge outside the hip and thigh, then
				# restore the link length. Pins and hems cannot overshoot.
				if moving:
					for pass_index in 3:
						var along := clampf((q - Vector3(leg.hip)).dot(axis), 0., rig.thigh)
						var center: Vector3 = leg.hip + along * axis
						var delta := q - center
						var room := radius * lerpf(1.22, .87, smoothstep(0., .31 * unit, along))
						if delta.length_squared() >= room * room:
							break
						# Project the step onto a tangent plane without stretching
						# the link. Keep clearance even on the coarse, rigid grid.
						var out := delta.normalized()
						var limit := clampf((room - (p - center).dot(out)) / step, -1., 1.)
						var tangent := (q - p).slide(out).normalized()
						q = p + (out * limit + tangent * sqrt(1. - limit * limit)) * step
				if pose.has("seat") and absf(q.x) < .252 and q.z >= pose.seat.z - .196:
					q.y = maxf(q.y, pose.seat.y + .006)
					if q.y <= pose.seat.y + .007:
						q.z = p.z - sqrt(maxf(0., step * step - (q.y - p.y) ** 2 - (q.x - p.x) ** 2))
				points[start + j * columns] = q
				p = q
	material.set_shader_parameter("cutaway", cutaway)
	material.set_shader_parameter("panels", points)
