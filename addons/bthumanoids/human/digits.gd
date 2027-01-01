extends RefCounted
## Build a row of digit sockets with a single shared saddle at each cleft.
## Each 16-point loop starts on the pad, turns toward the little digit at 4,
## crosses the nail at 8 and returns toward the thumb or great toe at 12.
const Surface := preload("skin.gd")


static func rotate(ids: PackedInt32Array, start: int) -> PackedInt32Array:
	var ring := ids.slice(start)
	ring.append_array(ids.slice(0, start))
	return ring


static func sockets(
	skin: Surface, rim: PackedInt32Array, roots: Array[PackedVector3Array],
	pigment: Color, flip: bool
) -> Array[PackedInt32Array]:
	var count := roots.size()
	var holes: Array[PackedInt32Array] = []
	var outer := PackedInt32Array()
	for d in count:
		var hole := PackedInt32Array()
		for j in 16:
			if d > 0 and j >= 10 and j <= 14:
				hole.append(holes[d - 1][16 - j])
				continue
			var p := roots[d][j]
			if d + 1 < count and j >= 2 and j <= 6:
				p = p.lerp(roots[d + 1][16 - j], .5)
			hole.append(skin.vertex(p, pigment, 0., j))
		holes.append(hole)
	# Walk the backs of the knuckles, round the first digit, then follow
	# the pads in reverse. Each internal divider belongs to both sockets.
	for d in range(count - 1, -1, -1):
		outer.append_array(holes[d].slice(6, 10))
	outer.append_array(holes[0].slice(10, 14))
	for d in count:
		outer.append_array(holes[d].slice(14))
		outer.append_array(holes[d].slice(0, 2))
	outer.append_array(holes.back().slice(2, 6))
	outer = rotate(outer, 2 * count)
	# Blend the perimeter toward the parent, leaving each interior web
	# farther forward. The crest follows both digits during a spread.
	for i in outer.size():
		var t := float(i * rim.size()) / outer.size()
		var k := floori(t)
		var a := skin.points[rim[k]].lerp(skin.points[rim[(k + 1) % rim.size()]], t - k)
		var id := outer[i]
		skin.points[id] = skin.points[id].lerp(a, .49)
	for d in count - 1:
		var loop := holes[d]
		for j in range(3, 6):
			var mid := skin.points[loop[2]].lerp(skin.points[loop[6]], (j - 2.) * .25)
			var id := loop[j]
			skin.points[id] = mid.lerp(skin.points[id], .54 if j == 4 else .37)
	skin.bridge(rim, outer, flip)
	return holes


static func tip(row: PackedVector3Array) -> Vector3:
	var center := Vector3.ZERO
	for p in row:
		center += p
	return center / row.size()
