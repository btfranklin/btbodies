extends RefCounted
## Project flat pattern distances into the immutable skin atlas. Only this
## adapter and the panel shader need to know its course numbers.
const Patterns := preload("patterns.gd")


static func bind_pattern(material: ShaderMaterial, draft: Patterns, options: Dictionary, m: Dictionary):
	var torso := draft.length_of("front")
	var cuff := 50. * draft.length_of("sleeve") / float(m.arm_length)
	var roll := 50. * draft.length_of("cuff") / float(m.arm_length)
	material.set_shader_parameter("cut_lines", Vector4(cuff, roll,
		26. * draft.length_of("collar") / torso, 26. * draft.length_of("waistband") / torso))
	material.set_shader_parameter("finish", Vector4(draft.fabric.thickness * 1000.,
		draft.fabric.bend, draft.fade, Patterns.VIEWS.find(options.view)))
	material.set_shader_parameter("construction", Vector4(Patterns.FASTENINGS.find(draft.closure),
		26. * draft.fasteners[0] / torso, 26. * (draft.fasteners[1] - draft.fasteners[0]) / torso,
		1000. * (draft.clearance - draft.fabric.thickness) * 1.74 / float(m.height)))
	material.set_shader_parameter("pocket_cut", Vector4(sin(PI * draft.pocket.x), 26. * draft.pocket.y,
		draft.width("pocket") / draft.width("front"), 13. * draft.length_of("pocket") / torso))
	material.set_shader_parameter("patches", Vector4(draft.knee.x, 74. * draft.knee.y,
		draft.repair.x, 26. * draft.repair.y))
