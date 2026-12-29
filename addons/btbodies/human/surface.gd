extends RefCounted
## A skin patch with circular cross sections and open ends.
var indices := PackedInt32Array()
var uv := PackedVector2Array()
var rings: int
var sides: int


func _init(count: int, resolution: int):
	rings = count
	sides = resolution
	for i in rings - 1:
		for j in sides:
			var a := i * sides + j
			var b := i * sides + (j + 1) % sides
			indices.append_array([a, a + sides, b, b, a + sides, b + sides])


func normals(points: PackedVector3Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	result.resize(points.size())
	for i in rings:
		var prev := maxi(0, i - 1) * sides
		var next := mini(rings - 1, i + 1) * sides
		var start := i * sides
		for j in sides:
			var along := points[next + j] - points[prev + j]
			var around := points[start + (j + 1) % sides] - points[start + (j + sides - 1) % sides]
			result[start + j] = around.cross(along).normalized()
	return result


func mesh(points: PackedVector3Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals(points)
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


# Signed volume of the patch with triangle fans at its two ends.
func volume(points: PackedVector3Array) -> float:
	var sum := 0.
	for j in range(0, indices.size(), 3):
		sum -= points[indices[j]].dot(points[indices[j + 1]].cross(points[indices[j + 2]]))
	var end := points.size() - sides
	for j in sides:
		var k := (j + 1) % sides
		sum -= points[0].dot(points[j].cross(points[k]))
		sum += points[end].dot(points[end + j].cross(points[end + k]))
	return sum / 6.


# Cubic interpolation between adjacent sculpts. Use one-sided slopes
# at the first and last keys, central differences everywhere else.
func interpolate(
	keys: Array[PackedVector3Array], angle: float, spacing: float
) -> PackedVector3Array:
	var key := mini(int(angle / spacing), keys.size() - 2)
	var t := angle / spacing - key
	var a := keys[maxi(0, key - 1)]
	var b := keys[key]
	var d := keys[key + 1]
	var e := keys[mini(keys.size() - 1, key + 2)]
	var w := t * t * (3. - 2. * t)
	var l := t * (1. - t) * (1. - t) * (1. if key == 0 else .5)
	var r := t * t * (t - 1.) * (1. if key == keys.size() - 2 else .5)
	var deltas := PackedVector3Array()
	deltas.resize(b.size())
	for i in deltas.size():
		deltas[i] = b[i] * (1. - w - r) + d[i] * (w + l) - a[i] * l + e[i] * r
	return deltas


static func bell(x: float, width: float) -> float:
	return exp(-x * x / (width * width))
