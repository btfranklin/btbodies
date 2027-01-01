extends "figure.gd"
## Independent rigid assemblies following the same pose landmarks.
enum Form { GUIDES, SKELETON, ROBOT, HUMAN }
const Grip := preload("grip.gd")
const PIECES := preload("parts.res")
const IRON := "37434d"
const BLACK := "14212b"
const RUBBER := "0b121a"
const STEEL := "87969e"
const PAINT := "98744b"
const RED := "a74325"
const UP := Vector3.UP
const RIGHT := Vector3.RIGHT
const FRONT := Vector3.BACK
const Mechanism := preload("mechanism.gd")
const FINISH := preload("machine.gdshader")
const PAINTS := ["a38957", "c1c0b6", "924932", "54706b", "495c6e", "676b4c", "704642", "354449"]
const LAMPS := ["5afaff", "ffa436", "ff4f33", "66ffb7", "9bacff", "fff697"]
const SUFFIX := ["", "", "_medium", "_far"]
var level := 1
var machine: Dictionary
static var assemblies := {}
var form := Form.GUIDES
var actuators := []
var identity: Seedpath.Seed
var finish: ShaderMaterial
var service := {}
var _beam_finishes := {}


# BTFaces reads these same independent paths on the person, outside body/machine.
func coating() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FINISH
	if identity:
		var seed := identity.child("robot")
		var enamel := Color(PAINTS[seed.child("enamel").random().below(PAINTS.size())])
		var lamp := Color(LAMPS[seed.child("signal").random().below(LAMPS.size())])
		var trim := Color("778087") if seed.child("metal").random().below(2) else Color("a98558")
		mat.set_shader_parameter("enamel", Vector3(enamel.r, enamel.g, enamel.b))
		mat.set_shader_parameter("indicator", Vector3(lamp.r, lamp.g, lamp.b))
		mat.set_shader_parameter("trim", Vector3(trim.r, trim.g, trim.b))
	return mat


# Only split out surfaces the cast actually uses. Each rigid assembly is
# one draw surface, shared across all identities and both sides of a body.
static func assembly(key: String) -> ArrayMesh:
	if not assemblies.has(key):
		var i := PIECES.surface_find_by_name(key)
		var mesh := ArrayMesh.new()
		mesh.resource_name = key
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, PIECES.surface_get_arrays(i))
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = .64
		mesh.surface_set_material(0, mat)
		assemblies[key] = mesh
	return assemblies[key]


func part(key: String, p: Vector3, frame: Basis, stretch := Vector3.ONE):
	place(assembly(key), p, frame.scaled_local(stretch))


# Both castings use the same finish. Keep at most one material per socket,
# even when a caller scrubs through many different replacement parts.
func service_finish(socket: String) -> ShaderMaterial:
	if not service.has(socket):
		return null
	var item: Dictionary = service[socket]
	var serial: String = item.get("replacement", "")
	var wear: float = item.get("wear", 0.)
	if serial.is_empty() and wear == 0.:
		return null
	var entry: Dictionary = _beam_finishes.get(socket, {})
	if entry.get("serial") != serial:
		if not finish:
			finish = coating()
		var mat := finish.duplicate() as ShaderMaterial
		if not serial.is_empty():
			var seed := identity.child("robot", "replacement", socket, serial)
			var paint := Color(PAINTS[seed.child("enamel").random().below(PAINTS.size())])
			mat.set_shader_parameter("enamel", Vector3(paint.r, paint.g, paint.b))
			mat.set_shader_parameter("band_width", 9. + 5. * seed.child("band").random().below(4))
		entry = {"serial": serial, "material": mat}
		_beam_finishes[socket] = entry
	if entry.get("wear") != wear:
		entry.material.set_shader_parameter("oxidation", wear)
		entry.wear = wear
	return entry.material


func hardware(key: String, p: Vector3, frame: Basis, stretch: Vector3, coating_override: ShaderMaterial = null):
	if not finish:
		finish = coating()
	place(assembly(key + SUFFIX[level]), p, frame.scaled_local(stretch), coating_override if coating_override else finish)


func piston(g: Dictionary, arm: bool):
	var u := scale_unit
	var dir: Vector3 = (g.b - g.a).normalized()
	var diameter: float = (.032 if arm else .044) * g.gauge
	var radius_scale := diameter * u / .032
	var shaft := Mechanism.basis(g.axis, dir)
	hardware("barrel", g.a, shaft, Vector3(radius_scale, g.barrel/.10, radius_scale))
	link(g.b - dir * g.rod, g.b, diameter * .54, STEEL, "rod")
	link(g.cap, g.a, .024, STEEL, "rod")
	link(g.eye, g.b, .024, STEEL, "rod")
	for anchor in [g.a, g.b]:
		var edge: Vector3 = g.axis * diameter * u
		link(anchor - edge * .56, anchor + edge * .56, diameter * 1.19, BLACK, "rod")
		link(anchor + edge * .56, anchor + edge * .67, diameter * .7, STEEL, "rod")
		link(anchor + edge * .67, anchor + edge * .74, diameter * .34, IRON, "rod")


func chassis(body: Dictionary, hips: Basis, width: float, w: float, length: float):
	var u := scale_unit
	var p: Vector3 = body.pelvis
	var c: Vector3 = body.collar
	var frame: Basis = body.chest
	var x := frame.x * w
	var y := frame.y * length
	link(c, body.neck, .079, BLACK, "rod")
	if show_upper_neck:
		link(body.neck, body.skull, .075, IRON, "rod")
		for f in [.17, .39, .61]:
			link(body.neck.lerp(body.skull, f), body.neck.lerp(body.skull, f+.09), .082, STEEL, "rod")
	joint(body.neck, .092, IRON)
	var bulk: float = machine.get("gauge", 1.)
	var width_factor := lerpf(1., bulk, .53)
	hardware(machine.chest, c, frame, Vector3(w * width_factor, length, u * body.rib_depth))
	if machine.has("purpose"):
		carrier(body, w, length)
	hardware(machine.hip, p, hips, Vector3(width, u, u))
	for i in 2:
		var s := 2. * i - 1.
		var a := p + hips * Vector3(.065 * s * width, .009 * u, 0.)
		var b := c - y * .214 + x * s * .069
		if machine.spine in ["struts", "rams"]:
			link(a, b, .032, "64727a", "rod")
			link(a, a.lerp(b, .64), .064 if machine.spine == "rams" else .045, BLACK, "rod")
			var d := .069 if machine.spine == "rams" else .052
			link(a.lerp(b, .54), a.lerp(b, .64), d, IRON, "rod")
			link(a.lerp(b, .57), a.lerp(b, .59), d*1.02, PAINT, "rod")
		elif machine.spine in ["truss", "ladder"]:
			link(a, b, .031, "667883", "rod")
			for j in 3:
				var opposite := b - x * s * .138
				var start := a - hips.x * s * .13 * width
				var rise := 1 if machine.spine == "truss" else 0
				if rise or i == 0:
					link(a.lerp(b, j/3.), start.lerp(opposite, (j + rise)/3.), .017, IRON, "rod")
		var shoulder: Vector3 = body.sides[i].shoulder
		link(c, shoulder, .068, BLACK, "rod")
		if machine.shoulder == "fork":
			for offset in [-.048, .048]:
				var shift: Vector3 = frame.z * u * offset
				link(c + x * s * .09 + shift, shoulder + shift, .033, STEEL, "rod")
		hardware(machine.shoulder, shoulder, frame, Vector3(w*s*width_factor, u, u*width_factor))
	if machine.spine not in ["ladder","truss"]:
		for j in 3:
			var a: Vector3 = body.back[j]
			var b: Vector3 = body.back[j+1]
			# The chest encloses the top two sections of the back.
			var radius := u * (1.33 if machine.spine == "drums" else 1.)
			var stretch := Vector3(radius, a.distance_to(b)/.10, radius)
			hardware("vertebra", a, Mechanism.basis(frame.x, b-a), stretch)


# Mount a rigid beam between two attachment points. The casting's negative
# Y axis spans 300 mm and its access cover faces the outside of the frame.
func beam_between(key: String, a: Vector3, b: Vector3, across: Vector3, width: float):
	var frame := Mechanism.basis(across, a - b)
	hardware(key, a, frame, Vector3(width, a.distance_to(b) / .30, width))


func carrier(body: Dictionary, w: float, length: float):
	var u := scale_unit
	var c: Vector3 = body.collar
	var frame: Basis = body.chest
	var y := frame.y * u
	var z := frame.z * u
	var bulk: float = machine.gauge
	var count: int = machine.modules
	var brace: String = {"plate":"boom", "truss":"braced", "cage":"rails"}[machine.reinforcement]
	var bulkhead := c - frame.y * .21 * length
	# The counterweight stack hangs behind the load path, on a spine
	# separate from the forward bends of the jointed vertebrae.
	if machine.purpose == "heavy_labor":
		var rack := c - z * .176
		beam_between(brace, rack + y * .04, rack - y * .292, frame.x, 1.6 * u)
		for s in [-1., 1.]:
			var pin: Vector3 = rack + frame.x * w * s * .108 - z * .089
			var bottom := pin - y * (.053 * count)
			link(pin + y * .03, bottom, .036, STEEL, "rod")
			link(bottom, bottom - y * .014, .052, BLACK, "rod")
		for i in count:
			var block := rack - z * .049 - y * (.012 + .053 * i)
			hardware("saddle", block, frame, Vector3(1.48 * w, .41 * u, u))
	elif machine.purpose == "precision":
		# A bank of individually replaceable control cartridges.
		for i in count:
			var dx := (i - (count - 1) * .5) * .03 * w
			var mount := bulkhead + frame.x * dx + z * .063
			hardware("barrel", mount - y * .063, frame, Vector3(.78, .67, .78) * u)
	for i in 2:
		var s := 2. * i - 1.
		var shoulder: Vector3 = body.sides[i].shoulder
		var x := frame.x * s * w
		var lug := c + x * .107 - z * .055
		var support := bulkhead + x * .063 - z * .042
		var mounts := frame.scaled_local(Vector3(s * w, u, u))
		match machine.purpose:
			"industrial":
				# Paired high pressure reservoirs with guarded relief valves.
				var tank := c + x * .153 - z * .14
				beam_between(brace, support, tank, frame.x, u)
				var h := .28 + .024 * count
				var tank_size := Vector3(2.1 * bulk, 10. * h, 2.1 * bulk) * u
				hardware("barrel", tank - y * .203, frame, tank_size)
				var cap := tank + y * (h - .203)
				link(cap - y * .01, cap + y * .027, .053, STEEL, "rod")
				link(cap + y * .026, cap + y * .03, .047, BLACK, "rod")
				hardware("ring", shoulder, mounts, Vector3(1.59, .91, .91))
				link(lug, tank, .056, IRON, "rod")
			"precision":
				# Thin struts carry the controller into the waist joint.
				var clamp_point: Vector3 = body.pelvis + x * .044
				beam_between(brace, support, clamp_point, frame.x, .53 * u)
				hardware("hub", shoulder, mounts, Vector3(1.13, .64, .64))
				var sink := shoulder + x * .067 + z * .017
				link(shoulder, sink, .042, BLACK, "rod")
				hardware("stator", sink, mounts, Vector3(.5, .73, .73))
			"agricultural":
				# Outboard service booms keep the fill ports accessible
				# without boxing in the central lattice.
				var tank := c + x * .132 - z * .16
				var outer: Vector3 = c + x * (.256 + .103 * machine.reach) + y * .072 - z * .124
				beam_between(brace, lug, outer, s * frame.y, u)
				beam_between("rails", support, tank, frame.x, .81 * u)
				link(tank, outer, .026, STEEL, "rod")
				hardware("barrel", tank - y * .196, frame, Vector3(2.9, 2.4, 2.9) * u)
				hardware("hinge", outer, mounts, Vector3.ONE * .82)
				if level != 3:
					for j in count:
						var tap := lug.lerp(outer, (j + .5) / count)
						hardware("barrel", tap + y * .025, frame, Vector3(.57, .37, .57) * u)
			"expedition":
				# Sealed packs and a whip aerial on a protected rack.
				var pack := c + x * .091 - z * .166
				beam_between(brace, support, pack, frame.x, .95 * u)
				hardware("capsule", pack, frame.rotated(frame.y, PI), Vector3(.64 * w, 1.31 * u, u))
				hardware("guard", shoulder + x * .035, mounts, Vector3(1., .97, 1.23))
				if s == machine.donor or machine.redundant:
					var base := pack + x * .052
					var tip := base + y * (.12 + .034 * count) + x * .039
					link(base, tip, .011, IRON)
					link(base, base.lerp(tip, .33), .02, STEEL, "rod")
					joint(tip, .014, IRON)
			"salvage":
				if s == machine.donor:
					# A bulky replacement with an adaptor flange and
					# a diagonal tie back to the original bulkhead.
					hardware("guard", shoulder + x * .045, mounts, Vector3(1.18, 1.23, 1.26))
					var lug_front := shoulder + x * .04 + z * .1
					var plate := bulkhead - x * .058 + z * .103
					beam_between(brace, lug_front, plate, -s * frame.y, .64 * u)
					link(plate, bulkhead - x * .058, .036, IRON, "rod")
					link(plate, plate + z * .018, .043, RED, "rod")
				else:
					var stack := c + x * .148 - z * .127
					beam_between("rails", support, stack, frame.x, .8 * u)
					var axle := stack + y * .135
					link(axle, axle - y * (.092 * count + .03), .053, STEEL, "rod")
					for j in count:
						var hub := stack + y * (.074 - .092 * j)
						hardware("stator", hub, frame.rotated(frame.z, PI * .5), Vector3.ONE * 1.15 * u)
			"heavy_labor":
				var rail := c + x * .295 + y * .018 - z * .113
				beam_between(brace, c - z * .152, rail, s * frame.y, 1.75 * u)
				beam_between("sleeve", support, rail, frame.x, 1.25 * u)
				var outrigger := shoulder + x * .087 + y * .016
				hardware("yoke", outrigger, mounts, Vector3(1.48, 1.25, 1.52))
				link(rail, outrigger, .087, BLACK, "rod")
				var piston_end: Vector3 = body.pelvis + x * .078 + z * .048
				beam_between("sleeve", bulkhead + x * .07 + z * .032, piston_end, frame.x, .89 * u)


func drive_limb(a: Vector3, b: Vector3, c: Vector3, arm: bool, s: float, g: Dictionary,
		state: String, casing: ShaderMaterial):
	var u := scale_unit
	var style: String = machine.arm if arm else machine.leg
	var beam: String = "boom" if style == "pylon" else style
	var span: float = u * (1. if arm else 1.29) * g.gauge
	if machine.get("purpose") == "salvage" and s == machine.donor:
		beam = "braced" if beam == "shell" else "shell"
		link(a.lerp(b, .27), a.lerp(b, .34), .108 if arm else .13, RED, "rod")
		link(b.lerp(c, .63), b.lerp(c, .68), .09 if arm else .12, STEEL, "rod")
	if machine.get("purpose") == "expedition" and not arm:
		# A ridge on each shin shelters the service cover from impacts.
		var ridge: Vector3 = g.bottom.z * .049 * span
		beam_between("boom", b.lerp(c, .17) + ridge, b.lerp(c, .83) + ridge, g.bottom.x, .87 * span)
	hardware(beam, a, g.top, Vector3(span*s, g.prox/.30, span), casing)
	hardware(beam, b, g.bottom, Vector3(span*s, g.dist/.30, span), casing)
	joint(a, .082 if arm else .104, IRON)
	joint(c, .06 if arm else .079, IRON)
	if g.frame != "rotary":
		var depth := .83*u if g.frame == "linkage" else span
		hardware("hinge", b, g.bottom, Vector3(s*depth, span, span))
	match g.frame:
		"hydraulic":
			piston(g, arm)
		"rotary":
			var radius: float = (u if g.drive == "hub" else u*1.2) * g.gauge
			hardware("stator", b, g.top, Vector3(s*u, radius, radius))
			hardware(g.drive, b, g.bottom, Vector3(s, g.gauge, g.gauge) * u)
		"linkage":
			var pins := Mechanism.linkage(g,u)
			g.pins = pins
			for i in 4:
				var edge: Vector3 = g.axis * .012 * u
				var start: Vector3 = pins[i] - edge if i in [1,2] else pins[i] - g.axis * .052 * u
				link(start, pins[i] + edge, .029, BLACK, "rod")
				if i < 3:
					link(pins[i], pins[i+1], .018 if i == 1 else .023, STEEL if i == 1 else PAINT, "rod")
	if level != 3:
		var segments := 12 if level == 1 else 6
		g.cable = Mechanism.cable(g, arm, u, segments, state in ["damaged", "locked"])
		feed(g, g.cable, "883922" if state == "intact" else RUBBER)
		if machine.get("redundant", false) and state != "damaged":
			g.secondary = Mechanism.cable(g, arm, u, segments, state == "locked", true)
			feed(g, g.secondary, BLACK)
	actuators.append(g)


func feed(g: Dictionary, hose: Dictionary, pigment: String):
	var u := scale_unit
	for end in [hose.first,hose.last]:
		var inner: Vector3 = end - g.axis * (hose.envelope + .015 * u)
		var frame: Basis = g.top if end == hose.first else g.bottom
		link(inner - frame.z * frame.z.dot(inner-g.pivot), inner, .023, IRON, "rod")
		link(inner, end, .018, IRON, "rod")
		joint(end, .024, IRON)
		link(end - g.axis*.014*u, end - g.axis*.006*u, .024, PAINT, "rod")
	for i in range(1, hose.points.size()):
		link(hose.points[i-1], hose.points[i], .011, pigment, "rod")


func foot(l: Dictionary, side: float):
	var u := scale_unit
	var breadth: float = u * l.foot_breadth * machine.get("footprint", 1.)
	var axis: Vector3 = (l.ball - l.heel).normalized()
	var lateral: Vector3 = l.get("foot_across", Basis(UP, l.get("foot_yaw", 0.)).x)
	var foot_frame := Basis(lateral, axis.cross(lateral), axis)
	var tip: Vector3 = (l.toe - l.ball).normalized()
	var toe_frame := Basis(lateral, tip.cross(lateral), tip)
	var base := "tracks" if machine.foot == "tracks" else "boot"
	# Widen the outside edge only. Leave the inside edge clear of
	# the other foot, with both pivots on the same support lines.
	var shift := lateral * .055 * maxf(0., breadth - u * l.foot_breadth) * side
	hardware(base, l.heel + shift, foot_frame, Vector3(breadth, u, l.heel.distance_to(l.ball) / .19))
	link(l.heel.lerp(l.ball, .33) + foot_frame.y * .055*u, l.ankle, .063, IRON, "rod")
	var size := Vector3(breadth, u, l.ball.distance_to(l.toe) / .065)
	if machine.foot == "split":
		for i in [-1., 1.]:
			hardware("split", l.ball + shift + lateral*.03*breadth*i, toe_frame, size)
	else:
		hardware("pad", l.ball + shift, toe_frame, size)
	var pin_up: Vector3 = l.get("support_normal", UP)
	var pin: Vector3 = l.ball + shift + .018 * u * pin_up
	link(pin - .052 * breadth * lateral, pin + .052 * breadth * lateral, .031, STEEL, "rod")


func palm(l: Dictionary, s: float, grip: bool):
	var u := scale_unit
	var span: float = l.hand_span * u
	var along: Vector3 = (l.hand - l.wrist).normalized()
	var frame := Mechanism.basis(RIGHT, -along)
	if grip:
		frame = l.get("hand_basis", Basis.IDENTITY)
	var base: Vector3 = l.wrist
	var end: Vector3 = l.hand
	var housing := base.lerp(end, .2 if grip else .34)
	var fine: bool = machine.get("purpose") == "precision"
	hardware("palm", housing, frame, Vector3(s*u*(.8 if fine else 1.), u, span))
	if fine:
		# Tool flange stays clear of the gripping pads.
		hardware("vertebra", base, frame, Vector3(.62, .46, .62) * u)
	var digits: Array = {"digits":[0,1,2,3], "gripper":[0,1,3], "claw":[0,3]}[machine.hand]
	if grip:
		var curl: float = l.get("curl", 1.)
		var scale_mm := Vector3(s, 1., l.hand_span) * (.001 * u)
		for i in digits + [4]:
			var chain := Grip.thumb(curl) if i == 4 else Grip.finger(i, curl, l.finger_length, l.finger_taper)
			var diameter: float = .002 * (7.5 if i == 4 else Grip.PAD[i] - Grip.COMPRESSION)
			var prev := base
			for j in chain:
				var point: Vector3 = end + frame * (scale_mm * j)
				link(prev, point, diameter, STEEL, "rod")
				joint(point, diameter * 1.15, BLACK)
				prev = point
		return
	for j in digits:
		var root: Vector3 = base.lerp(end, .48) + frame.z * (j - 1.5) * .019 * span
		var length: float = u * l.finger_length * (1. + .033 * l.finger_taper * (j - 2.))
		var mid := root + along * (.043 - .004 * absf(j - 1)) * length
		var tip := mid + along * .031 * length - frame.x * s * .019 * u
		link(root, mid, .012 if fine else .016, STEEL, "rod")
		joint(mid, .019, BLACK)
		link(mid, tip, .011 if fine else .016, STEEL, "rod")
	var thumb := base.lerp(end, .64) + frame.z * .052 * span - s * frame.x * .027 * u
	link(base + frame.z * .024 * span, thumb, .019, STEEL)
