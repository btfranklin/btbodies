extends RefCounted
## An indexed surface assembled from descending rings. Side branches reuse
## the actual perimeter vertices of the armholes and the shared inseam.
var points := PackedVector3Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var indices := PackedInt32Array()
var building := true


func begin():
	points.clear()
	building = indices.is_empty()


func vertex(p: Vector3, color: Color, row: float, column: float) -> int:
	var index := points.size()
	points.append(p)
	if building:
		colors.append(color)
		uv.append(Vector2(column, row))
	return index


func ring(row: PackedVector3Array, color: Color, v: float) -> PackedInt32Array:
	var start := points.size()
	points.append_array(row)
	var ids := PackedInt32Array()
	for j in row.size():
		ids.append(start + j)
		if building:
			colors.append(color)
			uv.append(Vector2(float(j) * 16. / row.size(), v))
	return ids


func join(a: PackedInt32Array, b: PackedInt32Array, flip := false, armholes := false):
	if not building:
		return
	for j in a.size():
		if armholes and (j % 24 < 4 or j % 24 >= 20):
			continue
		var k := (j + 1) % a.size()
		if a[j] < 0 or a[k] < 0 or b[j] < 0 or b[k] < 0:
			continue
		if flip:
			indices.append_array([a[j], a[k], b[j], a[k], b[k], b[j]])
		else:
			indices.append_array([a[j], b[j], a[k], a[k], b[j], b[k]])


func surface_normals() -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		var normal := (points[c] - points[a]).cross(points[b] - points[a])
		normals[a] += normal
		normals[b] += normal
		normals[c] += normal
	for i in points.size():
		normals[i] = normals[i].normalized()
	return normals


func mesh() -> ArrayMesh:
	var normals := surface_normals()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


# Stitch two clockwise loops of different resolutions. Advance the nearer
# sample in perimeter order, so each boundary edge is consumed exactly once.
func bridge(a: PackedInt32Array, b: PackedInt32Array, flip: bool):
	if not building:
		return
	var i := 0
	var j := 0
	while i < a.size() or j < b.size():
		var p := a[i % a.size()]
		var q := b[j % b.size()]
		var advance := (i + 1) * b.size() <= (j + 1) * a.size()
		i += int(advance)
		j += int(not advance)
		var r := a[i % a.size()] if advance else b[j % b.size()]
		indices.append_array([p, r, q] if flip else [p, q, r])


func cap(loop: PackedInt32Array, tip: Vector3, pigment: Color, flip: bool):
	var pole := vertex(tip, pigment, 0., 0.)
	if building:
		for j in loop.size():
			var a := loop[j]
			var b := loop[(j + 1) % loop.size()]
			indices.append_array([a, b, pole] if flip else [a, pole, b])
