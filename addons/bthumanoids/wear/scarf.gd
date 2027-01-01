extends "cloth.gd"
## A folded loop around the neck with two unequal ends over the chest.
static var wraps := {}
var wrap := MeshInstance3D.new()
var radii: Vector2
var fullness: float


func _init(measures: Dictionary, color: Color):
	super(measures, color)
	radii = measures.collar_radii
	fullness = maxf(0., measures.chest_fullness) * .001 * unit
	material.set_shader_parameter("scarf", true)
	wrap.material_override = material
	add_child(wrap)


# Return the outer folds under the rim so the edge has a rounded profile.
static func loop_mesh(level: int) -> ArrayMesh:
	if wraps.has(level):
		return wraps[level]
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = [32, 24, 16][level - 1]
	var profile := [0., .17, .32, .5, .66, .84, 1.] if level == 1 else [0., .17, .5, .84, 1.]
	for j in profile.size():
		var f: float = profile[j]
		var fold := sin(PI * f) * (.31 + .055 * cos(6. * PI * f))
		for i in count + 1:
			var angle := TAU * i / count
			var z := cos(angle)
			var dip := .037 * maxf(0., z) + .006 * sin(angle * 2. + f)
			var radius := .68 + fold + .11 * f
			builder.set_uv(Vector2(float(i) / count, f))
			builder.set_uv2(Vector2(-1., sin(angle)))
			builder.add_vertex(Vector3(sin(angle) * radius, .106 - .064 * f - dip, z * radius))
			if j and i:
				var k := j * (count + 1) + i
				for index in [k - count - 2, k - 1, k, k, k - count - 1, k - count - 2]:
					builder.add_index(index)
	builder.generate_normals()
	wraps[level] = builder.commit()
	return wraps[level]


func apply(pose: Dictionary, _belt: Transform3D, level: int, moving: bool, cutaway: bool,
		history := Callable(), obstacles := {}):
	if grid(level):
		wrap.mesh = loop_mesh(level)
	var chest := Transform3D(pose.chest, pose.collar)
	var margin: float = fabric.thickness + .004 * ease * unit
	# The folded front crosses the raised lapels and diagonal pack strap.
	margin += .017 * unit * smoothstep(.48, .84, fabric.bend)
	var width := radii.x + .052 * unit + margin
	var depth := radii.y + .060 * unit + margin
	wrap.transform = chest.scaled_local(Vector3(width, unit, depth))
	var rail: PackedVector3Array = obstacles.get("rail", PackedVector3Array())
	var has_rail := not rail.is_empty()
	var span := draft.scarf_width if draft else .056 * unit
	var force: Vector3 = obstacles.get("force", Vector3.ZERO) * (1. - .64 * fabric.bend)
	var impulse := lag(pose, history) if moving else Vector3.ZERO
	var drift := .6 * impulse.z
	var down := Vector3.DOWN.lerp(-chest.basis.y, .24 + .38 * fabric.bend)
	# Height and front depth of the clothed rib cage in chest space.
	var apex: float = (.116 * pose.rib_depth + .033) * unit + fullness * 1.32 + margin
	for s in 2:
		var side := s * 2. - 1.
		var length := (draft.scarf_length if draft else .275 * unit) - .058 * unit * s
		var step: float = length / (rows - 1) * (1. + fabric.stretch * absf(impulse[s]))
		var swing := .17 * impulse[s]
		for col in columns:
			var u := float(col) / (columns - 1)
			var start := s * columns * rows + col
			var angle := u * span / width
			var p := chest * Vector3(side * width * sin(angle), (.035 + .006 * u) * unit, depth * cos(angle))
			points[start] = p
			lengths[s * columns + col] = step
			var spread := side * (.045 + .035 * u)
			var wave := swing + .04 * sin(PI * 2. * u)
			for j in range(1, rows):
				var f := float(j) / (rows - 1)
				var sway := drift * f + spread
				var flutter := wave * f
				var direction := down + chest.basis * Vector3(sway, 0., flutter)
				direction += force * f
				var q := p + direction.normalized() * step
				if has_rail:
					q = clear_rail(p, q, rail, step)
				var local := q * chest
				var front := lerpf(depth, apex, smoothstep(.035 * unit, -.105 * unit, local.y))
				var gap := local.z - front
				if gap < 0.:
					q = project_link(p, q, chest.basis.z, gap, step)
				var index := start + j * columns
				clearances[index] = (q * chest).z - front if gap < 0. else gap
				points[index] = q
				p = q
	publish(cutaway)
