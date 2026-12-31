extends RefCounted
## Anticipation and follow-through on either side of a planned contact.
## The two clips share timing and intent, never a pose or a node.
const Motion := preload("motion.gd")
const MOVING := [&"travel", &"carry"]
const HANDLING := [&"pick", &"place"]
var before: float
var after: float
var turn := 0.
var step := 0.
var approach := false
var rising := false


static func connect_clips(previous: Dictionary, next: Dictionary, rig: Motion) -> void:
	var a: StringName = previous.kind
	var b: StringName = next.kind
	if previous.has("withdraw") or previous.has("cancel_exit"):
		return
	var cue := new()
	if b == &"turn" and (a in HANDLING or a in MOVING):
		cue.turn = clampf(next.path.turn / 1.65, -1., 1.)
	elif b in MOVING and (a == &"turn" or a in HANDLING):
		# The first swinging foot is opposite the first supporting foot.
		cue.step = 1. - 2. * next.path.events[0].side
	elif b in HANDLING and (a == &"turn" or a in MOVING):
		cue.approach = true
	else:
		return
	cue.rising = a in HANDLING
	var pace: float = sqrt(rig.period) * (1. + .10 * rig.movement.values.assurance)
	cue.before = minf(previous.seconds * .47, (.76 if cue.rising else .54) * pace)
	cue.after = minf(next.seconds * .47, (.56 if cue.turn else .48) * pace)
	if cue.step:
		cue.after = minf(next.seconds * .47, next.path.times[1] + .08)
	previous.departure = cue
	next.arrival = cue


## A negative clock anticipates the join. A positive clock carries the
## same gesture into the next action. Each channel peaks at its own time.
func shape(state: Dictionary, seconds: float, strength: float) -> void:
	# Evaluate in seconds so the derivative also matches when the
	# preparation and recovery windows differ in length.
	var early := smoothstep(-before, 0., seconds) * smoothstep(after, 0., seconds) * strength
	var late := smoothstep(-.72 * before, .14 * after, seconds) * smoothstep(after, .14 * after, seconds) * strength
	if turn:
		state.pan = .72 * turn * early
		state.rotate = .27 * turn * late
		state.shift = -.024 * turn * late
	elif step:
		# Sustain the push until the root has started moving forward.
		var push := smoothstep(-.72 * before, .39 * after, seconds)
		state.drive = push * smoothstep(after, .39 * after, seconds) * strength
		state.shift = .038 * step * early
		state.rotate = -.085 * step * late
		state.reach = .41 * step * late
	elif approach:
		state.scan = .33 * early
		# Keep descending as the reach takes over.
		var lower := smoothstep(-.80 * before, .36 * after, seconds)
		state.flex = .14 * lower * smoothstep(after, .36 * after, seconds) * strength
	if rising:
		# Finish extending through the pivot or push-off, after both
		# hands have secured the load (or let go of the handles).
		var rise := smoothstep(-before, -.22 * before, seconds)
		state.flex = .17 * rise * smoothstep(.80 * after, -.22 * before, seconds) * strength
	# Keep the hips over the planted leg as the knees straighten
	# into a turn. A straight lift or approach can sit back.
	if approach or (rising and not turn):
		state.setback = .14 * state.flex
