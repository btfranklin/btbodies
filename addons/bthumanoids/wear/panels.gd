extends RefCounted
## Seven vertical controls for each moving strip. A wide drape shares
## offsets across neighbouring columns including the binding cord.
const SHADER := preload("panels.gdshader")


static func apply(layer: MeshInstance3D, air: Dictionary) -> Array:
	if not air:
		layer.material_override = null
		return []
	if not layer.material_override:
		var material := ShaderMaterial.new()
		material.shader = SHADER
		layer.material_override = material
		layer.extra_cull_margin = .32
	var guides: Array = layer.mesh.get_meta("guides").duplicate(true)
	var bends := PackedVector3Array()
	bends.resize(49)
	for i in guides.size():
		var guide: Dictionary = guides[i]
		var rest: PackedVector3Array = guide.rest
		var points := rest.duplicate()
		var flutter := .12 * sin(air.time * 5.7 + i) if guide.tail else 0.
		var push: Vector3 = air.wind.limit_length(18.) * ((.037 + flutter*.02) if guide.tail else .013)
		push += (Vector3.UP + air.gravity / 9.81)*.52 + air.inertia * (.045 if guide.tail else .012)
		for k in range(1, rest.size()):
			var f := k / 6.
			var span := rest[k] - rest[k-1]
			var p := points[k-1]
			var turn: Vector3 = air.turn.cross(rest[k]).limit_length(.36)
			var force := (push + turn).limit_length(.8) * smoothstep(.05, 1., f)
			var aim := (span.normalized() + force).normalized() * span.length()
			points[k] = _clear_tip(p, aim, air.contacts)
			bends[i*7+k] = points[k] - rest[k]
		guide.points = points
	layer.material_override.set_shader_parameter("scarf", air.get("scarf", Vector4.ZERO))
	layer.material_override.set_shader_parameter("bends", bends)
	return guides


# A tip sliding along one shoulder can get trapped against the chest.
# On a link sphere, the outside of each obstacle is a half-space. The
# closest valid point lies on one boundary circle or where two meet.
static func _clear_tip(p: Vector3, aim: Vector3, balls: Array) -> Vector3:
	var length := aim.length()
	var planes: Array[Vector4] = []
	var valid := true
	for ball: Vector4 in balls:
		var offset := Vector3(ball.x,ball.y,ball.z) - p
		var d := offset.length()
		var radius := ball.w + .005
		if d >= length + radius or d < .000001:
			continue
		var normal := offset / d
		var height := (length*length + d*d - radius*radius)/(2.*d)
		if aim.dot(normal) > height + .000001:
			valid = false
		planes.append(Vector4(normal.x,normal.y,normal.z,height))
	if valid:
		return p + aim
	var choices: Array[Vector3] = []
	for i in planes.size():
		var a := planes[i]
		var n := Vector3(a.x,a.y,a.z)
		var size := length*length - a.w*a.w
		if size < 0.:
			continue
		var t := aim.slide(n)
		if t.length_squared() < 1e-10:
			t = n.cross(Vector3.UP if absf(n.y) < .9 else Vector3.RIGHT)
		choices.append(n*a.w + t.normalized()*sqrt(size))
		for j in i:
			var b := planes[j]
			var m := Vector3(b.x,b.y,b.z)
			var along := n.cross(m)
			if along.length_squared() < 1e-8:
				continue
			var center := n*a.w + m.slide(n)*((b.w - a.w*n.dot(m))/along.length_squared())
			var remaining := length*length - center.length_squared()
			if remaining >= 0.:
				var side := along.normalized()*sqrt(remaining)
				choices.append(center+side)
				choices.append(center-side)
	var q := p + aim
	var best := INF
	for v in choices:
		var cost := v.distance_squared_to(aim)
		if cost >= best:
			continue
		var clear := true
		for b in planes:
			if v.dot(Vector3(b.x,b.y,b.z)) > b.w + .000001:
				clear = false
				break
		if clear:
			q = p+v
			best = cost
	return q
