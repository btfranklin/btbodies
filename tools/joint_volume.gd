extends RefCounted
## Capped volume of six consecutive joint strips, in cubic millimetres.
const Model := BTHumanoids.Body.Human.Binding.Model


static func measure(points: PackedVector3Array, hinge: int) -> float:
	var first := hinge - 3 * Model.N
	var end := hinge + 3 * Model.N
	var origin := Vector3.ZERO
	var tip := Vector3.ZERO
	for j in Model.N:
		origin += points[first + j] / Model.N
		tip += points[end + j] / Model.N
	tip -= origin
	var volume := 0.
	for j in Model.N:
		var k := (j + 1) % Model.N
		for row in 6:
			var i := first + row * Model.N
			var a := points[i + j] - origin
			var b := points[i + k] - origin
			var c := points[i + j + Model.N] - origin
			var d := points[i + k + Model.N] - origin
			volume += a.dot(b.cross(c)) + b.dot(d.cross(c))
		volume += (points[end + j] - origin).dot((points[end + k] - origin).cross(tip))
	return absf(volume) / 6.
