extends RefCounted
## Sew a measured grid into an outer shell. Edges, seams and bindings
## follow the panel samples so the opening survives different skull shapes.
const UP := Vector3.UP
const BACK := Vector3.BACK
const RIGHT := Vector3.RIGHT
const BRASS := Color("ddaa5b")
const LEATHER := Color("452c23")
const PIPE := Color("d2af75")
const INDIGO := Color("2c5568")
const COLORS := {"desert_hat": Color("a7794c"), "helmet": Color("505f5f"),
	"cap": Color("31565a"), "closed_cap": Color("7b4034"), "hood": Color("645449"),
	"bandana": Color("973927"), "desert_wrap": Color("b48d5c"), "braid_wrap": Color("275a5b"),
	"shawl": Color("765367"), "turban": Color("35647c")}
var tool := SurfaceTool.new()
var sliced := false
var count := 0
var guides := []


func sew(fit: Dictionary, item: Dictionary, section: bool) -> void:
	sliced = section
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	match item.slot:
		"eyes": _goggles(fit, item)
		"jaw": _cover(fit, item)
		"crown": _crown(fit, item)
	tool.generate_normals()


func finish(item: Dictionary) -> ArrayMesh:
	var cloth := StandardMaterial3D.new()
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.roughness = .39 if item.material in ["steel","glass"] else .87
	cloth.metallic = .56 if item.material == "steel" else .05
	cloth.vertex_color_use_as_albedo = true
	tool.set_material(cloth)
	var mesh := tool.commit()
	if guides:
		mesh.set_meta("guides", guides)
	return mesh


func _pin(rows: Array, tail: bool) -> Vector2:
	var start := guides.size() + 1
	var columns := 1 if tail else 7
	for i in columns:
		var points := PackedVector3Array()
		var x := 3 if tail else roundi(i * (rows[0].size()-1) / 6.)
		for k in 7:
			var t := k * (rows.size()-1) / 6.
			var j := mini(int(t), rows.size()-2)
			points.append(rows[j][x].lerp(rows[j+1][x], t - j))
		guides.append({"rest":points, "tail":tail})
	return Vector2(start, columns-1)


# Each row winds from the forehead around the right ear. Use separate
# vertices on opposite sides of a seam to keep the binding edge sharp.
func _strip(rows: Array, dye: Color, closed := true, pins := Vector2.ZERO, cord := Vector4.ZERO):
	var n: int = rows[0].size()
	tool.set_color(dye)
	for k in rows.size():
		var row: PackedVector3Array = rows[k]
		for col in row.size():
			var t := float(k) / (rows.size()-1)
			var uv := Vector2.ZERO
			if pins.x:
				uv = Vector2(pins.x + pins.y * col / (n-1), t*6.)
			elif cord.x:
				uv = Vector2(cord.x + t*cord.z, cord.y + t*cord.w)
			tool.set_uv2(uv)
			tool.add_vertex(row[col])
		if k:
			for j in (n if closed else n-1):
				if sliced and row[j].x < 0.:
					continue
				var a := count + j
				var b := count + (j+1)%n
				for index in [a-n,a,b,b,b-n,a-n]:
					tool.add_index(index)
		count += n


func _cord(points: PackedVector3Array, radius: float, dye: Color, loop := false, cord := Vector4.ZERO):
	var rows := []
	var side := UP
	for i in range(points.size() + int(loop)):
		var k := i % points.size()
		var last := points[k-1] if k or loop else points[k]
		var next := points[(k+1)%points.size()] if loop or k < points.size()-1 else points[k]
		var axis := (next - last).normalized()
		side = side.slide(axis)
		if side.length_squared() < .01:
			side = axis.cross(BACK if absf(axis.z) < .95 else RIGHT)
		side = side.normalized()
		var ring := PackedVector3Array()
		for j in 6:
			ring.append(points[k] + radius * side.rotated(axis, TAU * j / 6.))
		rows.append(ring)
	_strip(rows, dye, true, Vector2.ZERO, cord)


func _crown(fit: Dictionary, item: Dictionary):
	var dye: Color = COLORS[item.id]
	var wrap: bool = item.id in ["turban", "desert_wrap", "bandana", "braid_wrap"]
	var draped: bool = item.id in ["hood", "shawl"]
	var panels := []
	for k in item.panel.size():
		var row: PackedVector3Array = item.panel[k].duplicate()
		for j in row.size():
			var angle: float = j * TAU / row.size()
			var up: float = k / 8.
			var normal := (row[j].slide(UP).normalized() + UP * up).normalized()
			var thickness: float = item.thickness
			if wrap:
				thickness += .0018 * (1. + sin(3.*angle + up*14.))
			if draped:
				thickness += (.009 + .005 * sin(13.*angle + up*2.) + .003 * sin(8.*angle)) * (1. - up)
				row[j].z -= .035 * pow(maxf(0., cos(angle)), 3.) * (1. - up)
				row[j].y += .011 * cos(angle*3.) * (1. - up)
			row[j] += normal * thickness
		panels.append(row)
	var top: PackedVector3Array = panels[-1]
	var center := top[0].lerp(top[48], .5) + UP * .012
	var end := PackedVector3Array()
	for j in top.size():
		end.append(center.lerp(top[j], .48) + UP * .003)
	panels.append(end)
	end = PackedVector3Array()
	end.resize(top.size())
	end.fill(center)
	panels.append(end)
	_strip(panels, dye)
	var hem: PackedVector3Array = panels[0]
	var lining := PackedVector3Array()
	for j in hem.size():
		var inner: Vector3 = item.panel[0][j]
		var direction := inner.slide(UP).normalized()
		var band: Vector3 = fit.band.path[j/3].lerp(fit.band.path[(j/3+1)%32], (j%3)/3.) - item.frame.origin
		var depth: float = minf(item.minimum - item.clearance, .005 if fit.hair.shell > 0 else 0.)
		lining.append(inner if inner.y > .005 else band + direction * depth + UP * .001)
	if not draped:
		_strip([lining, hem], dye.darkened(.39))
	if draped:
		_cord(hem.slice(85) + hem.slice(0, 12), .004, PIPE)
	else:
		_cord(hem, .0024, dye.darkened(.28), true)
	if wrap:
		_wraps(item, panels, dye)
	elif item.id in ["hood","shawl"]:
		_drape(hem, dye, item.id == "shawl")
		# Soft overlap between the top and the hanging panels.
		var fold := []
		for i in 6:
			var lip := PackedVector3Array()
			for j in range(11,86):
				var t := i / 5.
				var p: Vector3 = panels[1][j].lerp(hem[j], t)
				p += p.slide(UP).normalized() * (.002 + .004 * sin(t*PI))
				p.y -= .014 * t
				lip.append(p)
			fold.append(lip)
		_strip(fold, dye.darkened(.09), false)
		_cord(fold[-1], .0013, dye.darkened(.21))
	else:
		_hat(item, panels, dye)


func _hat(item: Dictionary, panels: Array, dye: Color):
	var hem: PackedVector3Array = panels[0]
	var helmet: bool = item.id == "helmet"
	var cap: bool = item.id in ["cap", "closed_cap"]
	var band := []
	for t in [0., .7, 1.]:
		var row := PackedVector3Array()
		for j in hem.size():
			var p := hem[j]
			var normal := p.slide(UP).normalized()
			row.append(p.lerp(panels[2][j], t * .79) + normal * (.001 + .0015 * sin(PI*t)))
		band.append(row)
	_strip(band, dye.darkened(.12) if cap else LEATHER)
	_cord(band[-1], .0011, dye.lightened(.25) if cap else PIPE, true)
	for j in range(0, 96, 16 if cap else 24):
		var seam := PackedVector3Array()
		for row in panels:
			seam.append(row[j])
		_cord(seam, .0021 if helmet else .0009, dye.lightened(.18))
	if helmet:
		_cord(panels[4], .002, dye.darkened(.29), true)
	var brim := []
	for i in 6:
		var t := i / 5.
		var edge := PackedVector3Array()
		for j in range(-19, 20) if cap else 96:
			var angle: float = j * TAU / 96.
			var p := hem[j]
			var outward := p.slide(UP).normalized()
			if cap:
				var reach := t * .069 * sqrt(maxf(0., 1. - pow(j/19., 2.)))
				p += (Vector3.FORWARD + outward * .25) * reach
				p.y += reach * (.07 - t * .18 - .33 * absf(sin(angle)))
			else:
				p += outward * t * item.brim
				p.y += item.brim * t * (.28 * t * sin(angle) * sin(angle) - .14 * cos(angle) - .05)
			edge.append(p)
		brim.append(edge)
	_strip(brim, dye, not cap)
	_cord(brim[-1], .0036 if helmet else .0021, dye.darkened(.28), not cap)
	if not cap:
		for j in range(4, 96, 8):
			var pin: Vector3 = band[1][j]
			_cord([pin, pin + pin.slide(UP).normalized() * .003], .0038, BRASS)


func _wraps(item: Dictionary, panels: Array, dye: Color):
	var shallow: bool = item.id == "bandana"
	# Bias-cut binding follows the temples. Leave the back clear where
	# locks exit and leave the strip under the brow open for lenses.
	var fall := []
	for k in 7:
		var edge := PackedVector3Array()
		for j in 96:
			var angle := j * TAU / 96.
			var t := k / 6.
			var rim: Vector3 = panels[0][j]
			var rear := smoothstep(.45, 1., -cos(angle))
			var drop := .011 + .015 * absf(sin(angle)) + .004 * sin(3.*angle + .8)
			if item.exits:
				drop *= 1. - rear
			else:
				drop = lerpf(drop, .004, rear)
			rim.y -= t * drop
			var compression := (.004 if shallow else .012) * pow(maxf(0., cos(angle)), 4.)
			rim += rim.slide(UP).normalized() * (.003 * sin(t*PI) - t*compression)
			edge.append(rim)
		fall.append(edge)
	_strip(fall, dye.darkened(.07))
	_cord(fall[-1], .0016, dye.darkened(.28), true)
	var turns := 2 if shallow else (6 if item.id == "turban" else 4)
	for i in turns:
		var rows := []
		for k in 5:
			var edge := PackedVector3Array()
			for j in 96:
				var a := j * TAU / 96.
				var u := (i + k * .31) * (7.4 if not shallow else 3.8) / turns
				u = clampf(u + (.84*sin(a + i*.85) - .59*cos(a*2.)) * sin(u*PI/9.), 0., 8.9)
				var m := int(u)
				var p: Vector3 = panels[m][j].lerp(panels[m+1][j], u - m)
				var normal := (p.slide(UP).normalized()+UP*.13*u).normalized()
				var depth := (.001 if shallow else .003) * (1. + sin(k * .76)) + i * .00043
				edge.append(p + normal * depth)
			rows.append(edge)
		_strip(rows, dye.lightened(.032 * (i%3)))
		_cord(rows[0], .001, dye.darkened(.22), true)
	var knot: Vector3 = fall[4][32]
	var normal := knot.slide(UP).normalized()
	_cord([knot, knot + normal * .017], .013, dye.darkened(.22))
	_cord([knot + normal * .016, knot + normal * .02], .009, BRASS)
	var length := .075 if shallow else (.246 if item.id == "desert_wrap" else .15)
	for side in [-1., 1.]:
		var rows := []
		for j in 16:
			var edge := PackedVector3Array()
			var t := j / 15.
			for k in 7:
				var u := k/6. - .5
				var p := knot + normal * (.010 + .015 * smoothstep(0., .48, t) + .004 * sin(u * 12. + 4.*t))
				p.y -= length * t * (.89 + .1 * side + u * .11)
				p.z += t * (.016 + side * .019) + u * (.014 + t * .034)
				edge.append(p)
			rows.append(edge)
		var pins := _pin(rows, true)
		_strip(rows, dye.darkened(.08 if side < 0 else 0.), false, pins)
		_cord(rows[-2], .0016, PIPE, false, Vector4(pins.x, 5.6, 0., 0.))


func _drape(hem: PackedVector3Array, dye: Color, shawl: bool):
	var rows := []
	var selvedge := PackedVector3Array()
	for k in 18:
		var edge := PackedVector3Array()
		var t := k / 17.
		for j in range(11, 86):
			var p := hem[j]
			var a := j * TAU / 96.
			var flare := smoothstep(.59, 1., t)
			var radial := p.slide(UP).normalized()
			var folds := sin(a * 13. + t * 3.) * .004 + sin(a * 7. - t * 4.) * .006
			p += radial * ((.009 + folds) * smoothstep(0., .23, t) + flare * (.047 if shawl else .016))
			p.y -= (.226 if shawl else .193) * t - t * .046 * sin(a) * sin(a)
			p.z -= smoothstep(.2, .95, t) * .041 * maxf(0., cos(a))
			edge.append(p)
		selvedge.append(edge[0])
		rows.append(edge)
	_strip(rows, dye, false, _pin(rows, false))
	_cord(selvedge, .004, PIPE, false, Vector4(1., 0., 0., 6.))
	selvedge.clear()
	for row in rows:
		selvedge.append(row[-1])
	_cord(selvedge, .004, PIPE, false, Vector4(7., 0., 0., 6.))
	_cord(rows[-1], .002, dye.darkened(.24), false, Vector4(1., 6., 6., 0.))


func _goggles(fit: Dictionary, item: Dictionary):
	var origin: Vector3 = item.frame.origin
	var reach: float = item.depth
	var half := minf(fit.eyewear.spacing * .435, .029)
	var bridge := PackedVector3Array()
	for key in ["left", "right"]:
		var sign_x := -1. if key == "left" else 1.
		var eye: Vector3 = fit.landmarks[key].eye - origin
		eye.z = -reach
		var lens := PackedVector3Array()
		var middle := PackedVector3Array()
		var lining := PackedVector3Array()
		for j in 40:
			var a := j * TAU / 40.
			var v := Vector3(cos(a) * half, sin(a) * .022, 0.)
			lens.append(eye + v)
			lining.append(eye + v * 1.08 + BACK * (.015 + sign_x * v.x * .24))
			middle.append(eye + Vector3.FORWARD * .004)
		_strip([lining, lens], LEATHER)
		_strip([lens, middle], Color("225061"))
		_cord(lens, .003, BRASS, true)
		_cord(lining, .004, LEATHER, true)
		bridge.append(eye - RIGHT * sign_x * half + UP * .006)
		var hinge := eye + RIGHT * sign_x * (half + .001)
		var support: Vector3 = fit.landmarks[key].ear_support - origin
		var temple: Vector3 = fit.landmarks[key].temple - origin
		var side := RIGHT * sign_x
		var buckle: Vector3 = fit.band.path[10 if sign_x > 0 else 22] - origin + side * .023
		var seam := PackedVector3Array([hinge, hinge + side * .012 + BACK * .021,
				temple + side * .022, support + side * .028 + UP * .025, buckle + UP * .013])
		var lower := PackedVector3Array()
		for p in seam:
			lower.append(p - UP * .014)
		_strip([lower, seam], LEATHER, false)
		_cord(seam, .0014, PIPE)
		_cord(lower, .0014, PIPE)
		_cord([seam[-1], lower[-1]], .003, BRASS)
		_cord([seam[-1], seam[-1] - side*.008], .005, BRASS)
	_cord(bridge, .0041, LEATHER)


func _cover(fit: Dictionary, item: Dictionary):
	var origin: Vector3 = item.frame.origin
	var reach: float = item.depth + item.expansion
	# A beard fills the pouch below the nose. Keep the top binding
	# against the nose and fold the pouch back beneath the moving chin.
	var nose: Vector3 = fit.landmarks.nose_tip - origin
	var chin: Vector3 = fit.landmarks.chin - origin
	var top := nose.y + .007
	var height := -chin.y + float(fit.jaw_travel) + .008
	var rows := []
	for k in 21:
		var t := k / 20.
		var loose := smoothstep(0., .39, t)
		var tuck := smoothstep(.70, 1., t)
		var front := lerpf(nose.z - .004, -reach - .005, loose)
		front = lerpf(front, chin.z + .021, tuck)
		var edge := PackedVector3Array()
		for j in 49:
			var a := PI * (j/48. - .5)
			var side := absf(sin(a))
			var jaw: Vector3 = fit.landmarks["left" if a < 0 else "right"].jaw - origin
			var folds := .005 * sin(PI*t*9. + side * 3.) * sin(PI*t)
			var width := absf(jaw.x) + .015 + folds - .006 * tuck
			var y := lerpf(lerpf(top, .008, side), -height + .040 * side * side, t)
			var p := Vector3(width * sin(a), y, lerpf(jaw.z + .002, front + folds, cos(a)))
			edge.append(p)
		rows.append(edge)
	_strip(rows, INDIGO, false)
	_cord(rows[0], .003, PIPE)
	_cord(rows[-1], .003, INDIGO.darkened(.24))
	for i in [0, -1]:
		var ear: Vector3 = fit.landmarks["left" if i == 0 else "right"].ear - origin
		var anchor := ear + BACK * .022 - RIGHT * signf(ear.x) * .001
		var back := PackedVector3Array()
		for j in rows.size():
			var t := j / float(rows.size()-1)
			back.append(anchor + UP * (.021 - .038*t) + RIGHT * signf(ear.x) * .011)
		var edge := PackedVector3Array()
		for row in rows:
			edge.append(row[i])
		_strip([edge, back], INDIGO.darkened(.19), false)
		_cord(back, .0025, LEATHER)
