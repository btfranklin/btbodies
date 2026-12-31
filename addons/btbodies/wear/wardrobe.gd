extends Node3D
## Clothing is a presentation of the existing human. This node owns only
## independent pieces. The fitted panels share the human's indexed skin.
const Accessories := preload("accessories.gd")
const Kit := preload("kit.gd")
const Tails := preload("tails.gd")
const Scarf := preload("scarf.gd")
const Patterns := preload("patterns.gd")
const Fitted := preload("fitted.gd")
const Outfit := preload("outfit.gd")
const Human := preload("../human/renderer.gd")
const LINEN := Color("dec298")
var accessories: Accessories
var kit := Kit.new()
var tails: Tails
var scarf: Scarf
var options := {}
var pattern: Patterns
var rig: Human.Motion
var identity: Seedpath.Seed
var unit: float
var dye: Color
var measurements: Dictionary


func _init(model: Human.Motion, sections: Dictionary, source: Seedpath.Seed = null):
	rig = model
	identity = source if source else rig.identity
	unit = rig.height / 1.74
	measurements = rig.profile.measurements.duplicate()
	measurements.merge(sections)
	measurements.merge({
		"chest_fullness": rig.profile.chest, "thigh_scale": rig.profile.thigh,
		"hip_scale": rig.profile.hips, "waist_scale": rig.profile.waist,
		"inseam": rig.legs - .068 * unit, "hand_width": .086 * rig.profile.palm * unit,
		"wrist_radii": Vector2(.0205, .0275 * rig.profile.palm) * unit,
		"ankle_height": rig.foot * rig.ANKLE_HEIGHT, "sole": .016 * rig.foot / .25752
	})
	measurements.make_read_only()
	var swatch := identity.child("clothing", "dye").random().below(Outfit.COLORS.size())
	dye = Outfit.COLORS[swatch]
	accessories = Accessories.new(rig)
	tails = Tails.new(measurements, dye)
	scarf = Scarf.new(measurements, dye.lightened(.23))
	add_child(scarf)
	add_child(accessories)
	add_child(kit)
	add_child(tails)


static func belt_frame(pose: Dictionary, unit: float) -> Transform3D:
	var x: Vector3 = (pose.sides[1].hip - pose.sides[0].hip).normalized()
	var spine: Vector3 = (pose.back[1] - pose.pelvis).normalized()
	var z := x.cross(Vector3.UP + spine).normalized()
	var waist := Basis(x, z.cross(x), z)
	var ribs: Vector3 = pose.collar - pose.chest.y * .121 * unit
	var center := ribs.lerp(pose.pelvis + waist.y * .046 * unit, .71)
	return Transform3D(waist.slerp(pose.chest, .29), center)


func mount(name: String, pose: Dictionary) -> Transform3D:
	var belt := belt_frame(pose, unit)
	match name:
		"belt":
			return belt
		"holster":
			var angle := -2.08
			var reach := .5 * rig.width + (.095 + rig.profile.hips * .06) * unit
			var offset := Vector3(reach * sin(angle), -.016 * unit, .147 * unit * cos(angle))
			return belt * Transform3D(Basis(Vector3.UP, angle), offset)
		"pack":
			var depth := (.118 * rig.profile.ribs.y + .017) * unit
			return Transform3D(pose.chest, pose.collar).translated_local(Vector3(0., -.145 * unit, -depth))
	return Transform3D.IDENTITY


func fit(items: Dictionary, edits: Dictionary, reset := false) -> bool:
	var garment: String = "shirt" if items.outer == "none" else items.outer
	var next := Patterns.defaults(identity, garment) if reset else Patterns.change(options, edits)
	if next.is_empty():
		return false
	var draft := Patterns.new(measurements, identity, garment, next)
	if not draft.valid():
		return false
	pattern = draft
	options = next
	tails.configure(pattern.fabric, options, pattern)
	scarf.configure(pattern.fabric, options, pattern)
	return true


func configure(material: ShaderMaterial, items: Dictionary, cutaway: bool):
	Fitted.bind_pattern(material, pattern, options, measurements)
	material.set_shader_parameter("clothes", Vector4(float(items.shirt), float(items.trousers),
		float(items.gloves), ["bare", "shoes", "boots"].find(items.footwear)))
	material.set_shader_parameter("layers", Vector4(["none", "jacket", "coat"].find(items.outer),
		float(items.belt), float(items.strap), float(cutaway)))
	material.set_shader_parameter("jacket", Vector3(dye.r, dye.g, dye.b))
	material.set_shader_parameter("linen", Vector3(LINEN.r, LINEN.g, LINEN.b))
	material.set_shader_parameter("hide_color", Vector3(Kit.LEATHER.r, Kit.LEATHER.g, Kit.LEATHER.b))


func history(pose: Dictionary, plan, time: float, phase: float) -> Callable:
	# The scarf and coat ask for the same samples. Keep them only for this pose.
	var samples := {}
	return func(ago: float) -> Dictionary:
		if not samples.has(ago):
			if plan:
				samples[ago] = plan.sample_legs(maxf(0., time - ago))
			elif pose.has("box"):
				samples[ago] = rig.lift_legs(fposmod(phase - ago / 4., 1.))
			else:
				samples[ago] = rig.walk_legs(fposmod(phase - ago / rig.period, 1.))
		return samples[ago]


func apply(pose: Dictionary, level: int, material: ShaderMaterial, coverage: Vector4,
		head: Node3D, items: Dictionary, moving: bool, cutaway: bool, sample: Callable):
	var fit := Vector4(unit, 0., 0., 0.)
	for i in 2:
		var l: Dictionary = pose.sides[i]
		var arm: Vector3 = (l.elbow - l.shoulder).normalized()
		var leg: Vector3 = (l.knee - l.hip).normalized()
		fit[i + 1] = smoothstep(1., -.45, arm.dot((l.wrist - l.elbow).normalized()))
		fit.w = maxf(fit.w, smoothstep(1., -.45, leg.dot((l.ankle - l.knee).normalized())))
	material.set_shader_parameter("fitting", fit)
	accessories.apply(pose, level, head, items.footwear, items.hat, Kit.LEATHER, dye)
	for side in 2:
		if coverage[side + 2] < 2.:
			accessories.feet[side].hide()
	var pack := mount("pack", pose)
	kit.apply(pack, mount("holster", pose), unit, items, level, cutaway)
	tails.visible = items.outer == "coat"
	scarf.visible = items.scarf
	if not tails.visible and not scarf.visible:
		return
	var obstacles := {"pack": pack} if items.pack and not cutaway else {}
	for limb: Dictionary in pose.sides:
		if limb.has("rail_segment"):
			obstacles.rail = limb.rail_segment
			break
	var belt := belt_frame(pose, unit)
	if tails.visible:
		tails.apply(pose, belt, level, moving, cutaway, sample, obstacles)
	if scarf.visible:
		scarf.apply(pose, belt, level, moving, cutaway, sample, obstacles)
