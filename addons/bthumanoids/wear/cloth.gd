extends MeshInstance3D
## Two strips with a shared static grid and separate per-instance positions.
## The pose, sampler and obstacles are in local metres (+Z forward), except
## for the public displacement transform (-Z forward).
const Patterns := preload("patterns.gd")
const FABRIC := preload("tails.gdshader")
const GRID := [Vector2i(8, 6), Vector2i(6, 4), Vector2i(4, 4)]
static var patterns := {}
var material := ShaderMaterial.new()
var points := PackedVector3Array()
var columns := 0
var rows := 0
var lengths := PackedFloat32Array()
var unit: float
var fabric: Dictionary = Patterns.FABRICS.canvas
var ease := .5
var draft: Patterns
var clearances := PackedFloat32Array()


func _init(measures: Dictionary, color: Color):
	unit = measures.height / 1.74
	clearances.resize(96)
	custom_aabb = AABB(Vector3(-.6, -.22, -.9), Vector3(1.2, 2., 1.8))
	material.shader = FABRIC
	material.set_shader_parameter("cloth", color)
	material_override = material
	points.resize(96)


func configure(properties: Dictionary, options: Dictionary, pattern: Patterns = null):
	fabric = properties
	ease = options.ease
	draft = pattern
	var repair := draft.repair if draft else Vector2(.4, .35)
	var fade: float = draft.fade if draft else options.wear
	material.set_shader_parameter("finish", Vector4(fabric.bend, fade, repair.x, repair.y))
	material.set_shader_parameter("view_mode", Patterns.VIEWS.find(options.view))


# Return whether the attachment meshes must also switch detail.
func grid(level: int) -> bool:
	var size: Vector2i = GRID[level - 1]
	if columns == size.x:
		return false
	columns = size.x
	rows = size.y
	lengths.resize(2 * columns)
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
	return true


# One sample for limb and turn lag, one more for root acceleration on a
# route. No stored velocity, frame count, physics queries or wall clock.
# X/Y are the forward responses at the two hips, Z the shared lateral lag.
func lag(pose: Dictionary, history := Callable()) -> Vector3:
	if not history.is_valid():
		return Vector3.ZERO
	var dt := .08
	var old: Dictionary = history.call(dt * 2.)
	if old.is_empty() or pose.pelvis.distance_to(old.pelvis) > .45 * unit:
		return Vector3.ZERO
	var response := Vector3.ZERO
	if pose.has("displacement"):
		var mid: Dictionary = history.call(dt)
		if not mid.has("displacement") or not old.has("displacement"):
			return Vector3.ZERO
		var now: Transform3D = pose.displacement
		var first: Vector3 = mid.displacement.origin - old.displacement.origin
		var last: Vector3 = now.origin - mid.displacement.origin
		var turn: float = old.displacement.basis.z.signed_angle_to(now.basis.z, Vector3.UP)
		if maxf(first.length(), last.length()) > .55 * unit or absf(turn) > 1.3:
			return Vector3.ZERO
		# Inertial deflection opposes acceleration. Converting from host to
		# pose axes reverses X and Z again. Constant travel cancels out.
		var force := now.basis.transposed() * (last - first) / (9.81 * dt * dt)
		response = Vector3(force.z, force.z, force.x + turn).limit_length(.95)
	response.z += (old.pelvis.x - pose.pelvis.x) * 1.6 / unit
	for i in 2:
		var a: Dictionary = pose.sides[i]
		var b: Dictionary = old.sides[i]
		response[i] += (b.knee.z - b.hip.z - a.knee.z + a.hip.z) / a.hip.distance_to(a.knee)
	var gain: float = (1. - .64 * fabric.damping) / sqrt(.6 + fabric.mass)
	return response.limit_length(1.) * gain


# Intersect the sphere of reachable endpoints with the tangent plane
# of a contact. This retains the link length when a constraint engages.
static func project_link(p: Vector3, q: Vector3, normal: Vector3, distance: float, step: float) -> Vector3:
	var delta := q - p
	var rise := clampf(delta.dot(normal) - distance, -step, step)
	var tangent := delta.slide(normal).normalized()
	return p + normal * rise + tangent * sqrt(maxf(0., step * step - rise * rise))


func clear_rail(p: Vector3, q: Vector3, rail: PackedVector3Array, step: float) -> Vector3:
	var axis := Geometry3D.get_closest_point_to_segment(q, rail[0], rail[1])
	var delta := q - axis
	var gap: float = delta.length() - .025 - fabric.thickness
	if gap >= 0.:
		return q
	var normal := delta.normalized() if delta.length_squared() > 1e-8 else (p - axis).normalized()
	return project_link(p, q, normal, gap, step)


func publish(cutaway: bool):
	material.set_shader_parameter("cutaway", cutaway)
	material.set_shader_parameter("panels", points)
	if material.get_shader_parameter("view_mode") == 3:
		material.set_shader_parameter("clearance", clearances)
