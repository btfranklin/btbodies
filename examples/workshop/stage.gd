extends "res://addons/btbodies/figure.gd"


## Reference marks and case belong only to the workshop.
func draw_stage(body: Dictionary, travel: float, u: float):
	cursor = 0
	scale_unit = u
	var p: Vector3 = body.pelvis
	# A moving scale on the ground makes the contact intervals visible.
	var count := 9
	var width := .66
	for i in count:
		var z := fposmod(.20 * i - travel, .20 * count) - .10 * count
		piece("line", "334861", Vector3(0, -.012, z), Vector3(width, .002, .005))
	for i in [-1, 1]:
		piece("line", "3d556d", Vector3(width * .5 * i, -.012, 0), Vector3(.006, .002, .20 * count))
	piece("ball", "111d2b", Vector3(p.x, -.016, 0), Vector3(.43, .004, .84))
	if body.has("box"):
		var b: Vector3 = body.box
		piece("cube", "324863", Vector3(0, .135, .445) * u, Vector3(.40, .27, .26) * u)
		piece("cube", "ae6634", b, Vector3(.44, .32, .29) * u)
		for j in [-1, 1]:
			piece("cube", "efac68", b + Vector3(0, j * .142, 0) * u, Vector3(.449, .036, .301) * u)
			piece("cube", INK, b + Vector3(j * .148, 0, 0) * u, Vector3(.034, .328, .299) * u)
			link(
				b + Vector3(.246 * j, .06, -.09) * u,
				b + Vector3(.246 * j, .06, .09) * u,
				.025,
				IVORY
			)
			for k in [-1, 1]:
				link(
					b + Vector3(.21 * j, .06, .09 * k) * u,
					b + Vector3(.246 * j, .06, .09 * k) * u,
					.023,
					INK
				)
	if not body.has("box"):
		for i in 2:
			var side: Dictionary = body.sides[i]
			var hue := TEAL if i == 0 else GOLD
			for marker in [side.heel, side.toe]:
				if marker.y < .002:
					piece(
						"line", hue, Vector3(marker.x, -.005, marker.z), Vector3(.118, .005, .053)
					)
	for i in range(cursor, pool.size()):
		pool[i].hide()
