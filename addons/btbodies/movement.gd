extends RefCounted
## Preferences are independent of the skeleton and of the current workload.
const KEYS := ["assurance", "restlessness", "stiffness", "coordination", "transfer", "handedness", "bias"]
const PRESETS := {
	"Neutral": {"assurance": 0., "restlessness": 0., "stiffness": 0., "coordination": 0.,
		"transfer": 0., "handedness": 0., "bias": 0.},
	"Military": {"assurance": .95, "restlessness": -.55, "stiffness": .86, "coordination": .9,
		"transfer": -.65, "handedness": .8, "bias": 0.},
	"Practiced": {"assurance": .48, "restlessness": .55, "stiffness": -.28, "coordination": .65,
		"transfer": -.28, "handedness": -.9, "bias": .48},
	"Relaxed": {"assurance": -.56, "restlessness": -.77, "stiffness": -.85, "coordination": -.65,
		"transfer": .78, "handedness": .55, "bias": -.38}
}
var values := {}
var tempo: float
var idle_interval: float
var lean: float
var twist: float
var shoulder: float
var arm_gain: Array[float] = []
var flex: float
var arm_phase: Array[float] = []
var handedness: float
var transfer: float
var dominant: int
var _events: Seedpath.Seed
var _index := -1
var _peak: float
var _size: float


static func valid(edits: Dictionary) -> bool:
	for key in edits:
		if key not in KEYS or typeof(edits[key]) not in [TYPE_INT, TYPE_FLOAT]:
			return false
		if not is_finite(edits[key]) or absf(edits[key]) > 1.:
			return false
	return true


func _init(person: Seedpath.Seed, edits := {}):
	var seed := person.child("body", "movement")
	for key in KEYS:
		values[key] = float(edits[key]) if edits.has(key) else seed.child(key).random().random() * 2. - 1.
	values.make_read_only()
	handedness = values.handedness
	dominant = int(handedness < 0.)
	tempo = 1. - .068 * values.assurance - .058 * values.restlessness + .024 * values.stiffness
	idle_interval = 2.58 - 1.12 * values.restlessness
	lean = -.073 * values.assurance
	twist = 1. - .54 * values.stiffness
	shoulder = 1. + .35 * values.stiffness
	var swing: float = 1. + .25 * values.assurance + .14 * values.restlessness
	flex = .115 * values.restlessness - .092 * values.stiffness
	for side in [-1., 1.]:
		arm_gain.append(swing * (1. + .18 * side * values.bias))
		arm_phase.append(.34 * values.coordination + .17 * side * values.bias)
	arm_gain.make_read_only()
	arm_phase.make_read_only()
	transfer = .26 * values.transfer


func preferred_hand() -> String:
	return "right" if dominant == 0 else "left"


## One smooth lift and release per interval. Cache only the current event.
## Derive its seed from the copied preference so a new body repeats the take.
func gesture(t: float) -> float:
	var cycle := t / (idle_interval * 1.62)
	var index := floori(cycle)
	if index != _index:
		if not _events:
			_events = Seedpath.create(roundi(values.restlessness * 1e7)).child("gesture")
		var rng := _events.child(index).random()
		_peak = .29 + .28 * rng.random()
		_size = .62 + .38 * rng.random()
		_index = index
	var u := cycle - index
	return _size * smoothstep(_peak - .25, _peak, u) * smoothstep(_peak + .36, _peak + .05, u)
