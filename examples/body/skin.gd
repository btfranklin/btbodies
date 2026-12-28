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
		if flip:
			indices.append_array([a[j], a[k], b[j], a[k], b[k], b[j]])
		else:
			indices.append_array([a[j], b[j], a[k], a[k], b[j], b[k]])


func mesh() -> ArrayMesh:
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
