extends "res://addons/bthumanoids/figure.gd"

const Grip := preload("res://addons/bthumanoids/grip.gd")


func bar(a: Vector3, b: Vector3):
	const BRASS := "c18d53"
	link(a, b, Grip.RADIUS * .002, BRASS, "rod")
	var metal := shapes["rod" + BRASS] as CylinderMesh
	if metal.radial_segments != 48:
		metal.radial_segments = 48


func draw_case(b: Vector3, u: float):
	# Allow the fingers to pass between the 25 mm bar and the side wall.
	piece("cube", "ae6634", b, Vector3(.001 * Grip.CASE_WIDTH, .32, .29) * u)
	for j in [-1, 1]:
		piece("cube", "efac68", b + Vector3(0, j * .142, 0) * u, Vector3(.409, .036, .301) * u)
		piece("cube", INK, b + Vector3(j * .148, 0, 0) * u, Vector3(.034, .328, .299) * u)
		var center := b + Grip.center(j, u)
		var end := Vector3.BACK * Grip.HALF_LENGTH * .001 * u
		bar(center - end, center + end)
		for k in [-1, 1]:
			var pin: Vector3 = center + end * k
			link(pin - Vector3.RIGHT * j * .05 * u, pin, Grip.MOUNT_RADIUS * .002, INK, "rod")


## A fixed post and adjustable saddle take the load off a disabled leg.
func draw_support(pelvis: Vector3, u: float):
	var foot := Vector3(0, .026, -.24) * u
	var shoulder := Vector3(0, .56, -.24) * u
	var top := Vector3(0, pelvis.y - .083 * u, foot.z)
	var seat := pelvis - Vector3(0, .083, .055) * u
	piece("cube", "435c75", foot, Vector3(.46, .052, .24) * u)
	for x in [-.18, .18]:
		for z in [-.08, .08]:
			piece("rod", JOINT, foot + Vector3(x, .028, z) * u, Vector3(.029, .015, .029) * u)
	link(foot, shoulder, .093, INK, "rod")
	link(shoulder, top, .056, JOINT, "rod")
	piece("rod", GOLD, shoulder, Vector3(.098, .045, .098) * u)
	joint(top, .065, JOINT)
	link(top, seat, .056, INK, "rod")
	piece("cube", "b57a44", seat, Vector3(.19, .061, .14) * u)


## Reference marks and case belong only to the workshop.
func draw_stage(body: Dictionary, travel: float, u: float, limbs := BTHumanoids.Structure.STANDARD, guides := true):
	cursor = 0
	scale_unit = u
	var p: Vector3 = body.pelvis
	# A moving scale on the ground makes the contact intervals visible.
	var count := 9
	var width := .66
	if guides:
		for i in count:
			var z := fposmod(.20 * i - travel, .20 * count) - .10 * count
			piece("line", "334861", Vector3(0, -.012, z), Vector3(width, .002, .005))
		for i in [-1, 1]:
			piece("line", "3d556d", Vector3(width * .5 * i, -.012, 0), Vector3(.006, .002, .20 * count))
		piece("ball", "111d2b", Vector3(p.x, -.016, 0), Vector3(.43, .004, .84))
	if body.has("box"):
		var b: Vector3 = body.box
		if guides:
			piece("cube", "324863", Vector3(0, .135, .445) * u, Vector3(.40, .27, .26) * u)
		draw_case(b, u)
	elif guides:
		for i in 2:
			var leg: Dictionary = limbs[BTHumanoids.Structure.SOCKETS[i + 2]]
			if leg.state in ["missing", "missing_foot"]:
				continue
			var side: Dictionary = body.sides[i]
			var hue := TEAL if i == 0 else GOLD
			for marker in [side.heel, side.toe]:
				if marker.y < .002:
					piece(
						"line", hue, Vector3(marker.x, -.005, marker.z), Vector3(.118, .005, .053)
					)
	for i in range(cursor, pool.size()):
		pool[i].hide()
