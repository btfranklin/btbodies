extends RefCounted
## Flat pattern in metres. No scene, rig, motion or rendering dependencies.
## A pair of mirrored pieces shares one template, including its seam direction.
const FABRICS := {
	"light": {"mass": .15, "bend": .16, "damping": .25, "thickness": .0007, "stretch": .055},
	"canvas": {"mass": .39, "bend": .48, "damping": .55, "thickness": .0016, "stretch": .03},
	"leather": {"mass": .78, "bend": .84, "damping": .83, "thickness": .0032, "stretch": .012},
}
const FASTENINGS := ["buttons", "zip", "open"]
const VIEWS := ["normal", "pattern", "seams", "clearance"]
var pieces := {}
var seams := []
var openings := []
var fabric: Dictionary
var closure: String
var fasteners := PackedFloat32Array()
var knee: Vector2
var pocket: Vector2
var repair: Vector2
var fade: float
var clearance: float
var coat_length: float
var scarf_length: float
var scarf_width: float


static func defaults(person: Seedpath.Seed, garment: String) -> Dictionary:
	var cut := person.child("clothing", "pattern", garment)
	var cloth := person.child("clothing", "fabric", garment)
	var choices := ["light", "canvas"] if garment == "shirt" else ["light", "canvas", "leather"]
	var options := {
		"pattern": -1, "fabric": choices[cloth.random().below(choices.size())],
		"ease": .22 + .54 * cut.child("front").random().random(),
		"roll": .55 * cut.child("sleeve").random().random() if garment == "shirt" else 0.,
		"fastening": FASTENINGS[cut.child("placket").random().below(3 if garment != "shirt" else 2)],
		"wear": person.child("clothing", "wear", garment).random().random(),
		"view": "normal"
	}
	options.make_read_only()
	return options


static func change(options: Dictionary, edits: Dictionary) -> Dictionary:
	var next := options.duplicate()
	for key in edits:
		var value: Variant = edits[key]
		match key:
			"pattern":
				if not value is int or value < -1:
					return {}
			"ease", "roll", "wear":
				if typeof(value) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(value) or value < 0. or value > 1.:
					return {}
				value = float(value)
			"fabric", "fastening", "view":
				if not value is String or value not in {"fabric": FABRICS, "fastening": FASTENINGS, "view": VIEWS}[key]:
					return {}
			_:
				return {}
		next[key] = value
	next.make_read_only()
	return next


# Clockwise in cutting-table coordinates (+Y down). The two side edges
# are always read from top to hem, including on the reflected piece.
func _panel(name: String, top: float, bottom: float, length: float):
	pieces[name] = PackedVector2Array([
		Vector2(-.5 * top, 0.), Vector2(.5 * top, 0.),
		Vector2(.5 * bottom, length), Vector2(-.5 * bottom, length)
	])


func width(name: String) -> float:
	return pieces[name][1].x * 2.


func length_of(name: String) -> float:
	return pieces[name][2].y


func _edge(name: String, start: int, end: int, from := 0., to := 1.) -> PackedVector2Array:
	var p: PackedVector2Array = pieces[name]
	return PackedVector2Array([p[start].lerp(p[end], from), p[start].lerp(p[end], to)])


func _join(name: String, a: PackedVector2Array, b: PackedVector2Array):
	# One shared distance parameter fixes both endpoints and all notches.
	seams.append({"name": name, "a": a, "b": b})


func _tube(name: String):
	_join(name, _edge(name, 0, 3), _edge(name, 1, 2))


func valid() -> bool:
	for p: PackedVector2Array in pieces.values():
		for i in 4:
			if not p[i].is_finite() or (p[(i + 1) % 4] - p[i]).cross(p[(i + 2) % 4] - p[i]) <= 0.:
				return false
	for seam: Dictionary in seams:
		var a: float = seam.a[0].distance_to(seam.a[1])
		var b: float = seam.b[0].distance_to(seam.b[1])
		if a <= 0. or absf(a - b) > .00001:
			return false
	for edge: PackedVector2Array in openings:
		if edge[0].is_equal_approx(edge[1]):
			return false
	return true


func _init(m: Dictionary, person: Seedpath.Seed, garment: String, options: Dictionary):
	var seed := person if options.pattern == -1 else Seedpath.create(options.pattern)
	var cut := seed.child("clothing", "pattern", garment)
	var marks := person.child("clothing", "wear", garment)
	fabric = FABRICS[options.fabric]
	closure = options.fastening
	var outer := garment != "shirt"
	var unit: float = m.height / 1.74
	clearance = unit * (.004 + .006 * options.ease) + fabric.thickness
	coat_length = unit * (.415 + .046 * seed.child("clothing", "pattern", "coat", "hem").random().random())
	var scarf := seed.child("clothing", "pattern", "scarf")
	scarf_length = unit * (.25 + .05 * scarf.child("length").random().random())
	scarf_width = unit * (.05 + .012 * scarf.child("width").random().random())
	var extra := TAU * (clearance + (.007 * unit if outer else 0.))
	var front: float = .5 * (m.chest + extra)
	var hem: float = .5 * (m.waist + extra)
	var torso: float = .296 * m.height
	for piece in ["front", "back"]:
		_panel(piece, front, hem, torso)
	var armhole: float = m.biceps + extra
	var side := _edge("front", 0, 3)
	var split := armhole * .5 / side[0].distance_to(side[1])
	var sleeve: float = m.arm_length * (1. - .51 * options.roll)
	var wrist: float = m.wrist + extra + .085 * unit * options.roll
	_panel("sleeve", armhole, wrist, sleeve)
	_tube("sleeve")
	_join("front cap", _edge("front", 0, 3, 0., split), _edge("sleeve", 0, 1, 0., .5))
	_join("back cap", _edge("back", 1, 2, 0., split), _edge("sleeve", 0, 1, .5, 1.))
	_join("side", _edge("front", 0, 3, split), _edge("back", 1, 2, split))
	_panel("cuff", wrist, wrist, (.039 + .029 * options.roll) * unit)
	_tube("cuff")
	_join("wrist", _edge("sleeve", 3, 2), _edge("cuff", 0, 1))
	var neck: float = PI * (m.collar_radii.x + m.collar_radii.y) + extra
	_panel("collar", neck, neck, unit * (.041 + .036 * cut.child("collar").random().random()))
	var inset := .25 * neck / front
	for i in 2:
		_join("neck", _edge(["front", "back"][i], 0, 1, .5 - inset, .5 + inset),
			_edge("collar", 0, 1, .5 * i, .5 * (i + 1)))
	_join("shoulder", _edge("front", 0, 1, 0., .5 - inset), _edge("back", 0, 1, .5 + inset))
	var pants := seed.child("clothing", "pattern", "trousers")
	var belt: float = m.belt + TAU * clearance
	_panel("waistband", belt, belt, .041 * unit)
	_panel("seat", belt, m.hips + TAU * clearance, .112 * m.height)
	_join("waist", _edge("seat", 0, 1), _edge("waistband", 3, 2))
	_panel("leg", m.upper_leg + TAU * clearance, .32 * unit, m.inseam)
	_tube("leg")
	openings = [_edge("leg", 3, 2), _edge("cuff", 3, 2), _edge("collar", 3, 2), _edge("front", 3, 2)]
	# Trim locations live in their own panel coordinates, not world space.
	_panel("pocket", .24 * front, .21 * front, .23 * torso)
	pocket = Vector2(.27 + .05 * cut.child("pocket").random().random(), .53 + .08 * cut.child("pocket", "height").random().random())
	var count := 5 + cut.child("fasteners").random().below(4)
	for i in count:
		fasteners.append(lerpf(.24, .88, float(i) / (count - 1)) * torso)
	knee = Vector2(.56 + .1 * pants.child("knee").random().random(), .063 + .038 * pants.child("leg").random().random())
	repair = Vector2(.25 + .34 * marks.child("sleeve").random().random(), .23 + .21 * marks.child("front").random().random())
	fade = options.wear * (.74 + .26 * marks.child("back").random().random())
