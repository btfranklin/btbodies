extends RefCounted
## Limits in local metres and plan time. Keep the authored path intact and
## vary progress along it, so a drive cannot move a hand off a handle.
const Structure := preload("structure.gd")
const Mechanism := preload("mechanism.gd")
const Motion := preload("motion.gd")
var design: Dictionary
var parts: Dictionary
var limits: Dictionary
var reach_scale: float
var take_up: float
var precision: float


func _init(rig: Motion, assembly: Dictionary):
	design = assembly
	parts = design.parts
	var drive: Array = Structure.DRIVES[parts.drive]
	var u := rig.height / 1.74
	var bore: float = parts.gauge
	var play: float = drive[3]
	var moment: float = drive[0] * bore * bore * u ** 3
	var speed: float = drive[1] / maxf(1., bore)
	# A reclaimed gearbox limits both sides of a two-handed operation.
	if parts.purpose == "salvage":
		speed *= .76
		moment *= .78
		play += .65
	reach_scale = 1. + .34 * maxf(0., parts.reach - .55)
	precision = parts.precision
	take_up = deg_to_rad(play)
	var arm := rig.arm * reach_scale
	var travel: float = drive[2] - 9. * maxf(0., bore - 1.)
	var sweep := Mechanism.envelope(parts.drive, true, bore) * u
	var mass: float = (32. + 44. * bore ** 2 + 4. * parts.modules + 9. * parts.footprint) * u ** 3
	if parts.purpose == "heavy_labor":
		mass += 8. * parts.modules * u ** 3
	var hose := sweep + (.059 if parts.redundant else .015) * u
	var stroke := 0.
	if parts.frame == "hydraulic":
		# Cylinder length decreases monotonically between these stops.
		var a := Vector3.UP * arm * .535
		var c := Vector3.DOWN * arm * .465
		var rest := Mechanism.geometry(a, Vector3.ZERO, c, true, 1., u, parts.drive, parts)
		var end := Mechanism.geometry(a, Vector3.ZERO, c.rotated(Vector3.RIGHT, -deg_to_rad(travel)),
			true, 1., u, parts.drive, parts)
		stroke = rest.a.distance_to(rest.b) - end.a.distance_to(end.b)
	limits = {
		"mass_kg": mass, "capacity_kg": 2. * moment / (9.81 * arm),
		"travel_deg": travel, "stroke_m": stroke, "speed": speed, "reach_m": arm,
		"hose_offset_m": hose, "sweep_m": sweep, "backlash_deg": play,
		"path": "%s → %s → %s → %s → %s" % [parts.hand, parts.shoulder, parts.spine, parts.hip, parts.foot],
		"trace": design.trace, "excluded": design.excluded,
	}
	limits.make_read_only()


func available(limbs: Dictionary) -> Dictionary:
	for limb in limbs.values():
		if limb.state == "damaged":
			var reduced := limits.duplicate()
			reduced.speed *= .76 if parts.redundant else .46
			reduced.capacity_kg *= .65 if parts.redundant else .32
			reduced.make_read_only()
			return reduced
	return limits


# Two equal strokes. Slow down through a reversal, taking up the gearbox
# play before acceleration. Blending the easing with linear travel keeps
# the clock strictly monotonic, including at load transfers.
func progress(t: float, lift: bool) -> float:
	if not lift:
		return t
	var half := floorf(t * 2.)
	var f := t * 2. - half
	var slack := take_up / PI
	var stroke := smoothstep(slack, 1. - slack, f)
	return .5 * (half + lerpf(f, stroke, .32 + .58 * precision))


func clock_at(phase: float, lift: bool) -> float:
	if not lift or phase == 0.:
		return phase
	var lo := 0.
	var hi := 1.
	for i in 26:
		var t := .5 * (lo + hi)
		if progress(t, lift) < phase:
			lo = t
		else:
			hi = t
	return .5 * (lo + hi)


# On a route use local clip time. Plan events and support transforms are
# subsequently sampled at the same warped instant as the robot.
func route_time(plan, time: float, inverse := false) -> float:
	if time <= 0. or time >= plan.duration:
		return clampf(time, 0., plan.duration)
	var clip: Dictionary = plan.at(time)
	if clip.kind not in [&"pick", &"place"]:
		return time
	var t: float = (time - clip.start) / clip.seconds
	return clip.start + clip.seconds * (clock_at(t, true) if inverse else progress(t, true))


# Verify both grips at ownership changes before changing a live plan.
func transfer_error(plan, limbs: Dictionary) -> String:
	for clip in plan.clips:
		if not clip.has("transfer") or clip.has("withdraw"):
			continue
		var pose: Dictionary = plan.sample(clip.transfer)
		if not pose.has("box"):
			return "The transfer is outside the supported route."
		fit(pose, plan.rig, limbs)
		for i in 2:
			var limb: Dictionary = pose.sides[i]
			var basis: Basis = pose.get("box_basis", Basis.IDENTITY)
			var grip: Vector3 = pose.box + basis * Motion.Grip.center(i * 2. - 1., plan.rig.height / 1.74)
			var upper: Vector3 = limb.elbow - limb.shoulder
			var lower: Vector3 = limb.wrist - limb.elbow
			if limb.hand.distance_to(grip) > .001 or rad_to_deg(upper.angle_to(lower)) > limits.travel_deg:
				return "%s cannot reach the handle within the drive stops." % Structure.SOCKETS[i]
	return ""


func fit(pose: Dictionary, rig: Motion, limbs: Dictionary):
	var bracing := pose.has("box") and not pose.has("action")
	for i in 2:
		var l: Dictionary = pose.sides[i]
		var side := i * 2. - 1.
		# Set the support polygon before lifting. Never slide a foot on a route.
		if bracing and parts.load > .65:
			var shift: Vector3 = Vector3.RIGHT * side * (parts.load - .65) * .13 * rig.height / 1.74
			for key in ["heel", "ball", "toe", "ankle"]:
				l[key] += shift
			l.knee = Motion.hinge(l.hip, l.ankle, Vector3.BACK + Vector3.RIGHT * side * .27, rig.thigh, rig.shin)
		if reach_scale <= 1. or limbs[Structure.SOCKETS[i]].kind not in ["mechanical", "native"]:
			continue
		var pole: Vector3 = l.elbow - l.shoulder
		if not pose.has("action") and not bracing:
			var reach: Vector3 = (l.wrist - l.shoulder) * (reach_scale - 1.)
			l.hand += reach
			l.wrist += reach
		# The extension changes the elbow solution, never the rail or case.
		l.elbow = Motion.hinge(l.shoulder, l.wrist, pole, limits.reach_m * .535, limits.reach_m * .465)
