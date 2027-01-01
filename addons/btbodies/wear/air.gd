extends RefCounted
## The trace is sampled in the route's initial -Z frame. A single conversion
## supplies the internal +Z pose, then each attachment takes its local copy.
const FLIP := preload("../activity.gd").FLIP
const Panels := preload("panels.gd")
const STEP := .08
var settings := {}
var frame := {}
var fabric := []
var scarf := Vector4.ZERO


static func valid(options: Dictionary) -> bool:
	for key in options:
		var value: Variant = options[key]
		match key:
			"enabled", "reset":
				if value is not bool:
					return false
			"time", "gusts":
				if (value is not float and value is not int) or not is_finite(value):
					return false
				if key == "gusts" and (value < 0. or value > 1.):
					return false
			"gravity", "wind":
				if value is not Vector3 or not value.is_finite() or value.length() > 100.:
					return false
			_: return false
	return true


static func history(rig, pose: Dictionary, plan, time: float, phase: float) -> Callable:
	# The hair, scarf and coat ask for the same samples. Keep them only for this pose.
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


# Finite, damped impulse response. The small negative lobe lets a stopped
# bundle swing back before it rests. Seeks need no mutable velocity.
static func lag(pose: Dictionary, past: Callable, unit: float, distant: bool) -> Dictionary:
	var now: Transform3D = pose.get("displacement", Transform3D.IDENTITY)
	var last: Vector3 = now * (FLIP * pose.pelvis)
	var facing := now.basis.z
	var velocity := Vector3.ZERO
	var push := Vector3.ZERO
	var yaw := 0.
	var weights := [.29, .40, .25, .10, -.085, -.04]
	for i in (3 if distant else weights.size()):
		var old: Dictionary = past.call(STEP * (i+1))
		if not old.has("pelvis") or old.has("displacement") != pose.has("displacement"):
			return {}
		var track: Transform3D = old.get("displacement", Transform3D.IDENTITY)
		var origin: Vector3 = track * (FLIP * old.pelvis)
		var step := origin - last
		var angle := facing.signed_angle_to(track.basis.z, Vector3.UP)
		if step.length() > .56 * unit or absf(angle) > 1.45:
			return {}
		if i:
			push += (velocity - step) * weights[i-1]
		yaw += angle * weights[i]
		velocity = step
		last = origin
		facing = track.basis.z
	return {"inertia":(FLIP * now.basis.transposed() * push / (STEP * STEP)).limit_length(12.),
		"turn":Vector3.UP * clampf(yaw / STEP, -6., 6.)}


func sample(pose: Dictionary, seconds: float, unit: float, worn, outfit: Dictionary,
		past: Callable, distant: bool, needs_hair: bool):
	frame = {}
	scarf = Vector4.ZERO
	fabric = []
	if not settings.get("enabled", true):
		return
	var t := float(settings.get("time", seconds))
	var track: Transform3D = pose.get("displacement", Transform3D.IDENTITY)
	var axes := FLIP * track.basis.transposed()
	var gust := .66*sin(3.1*t) + .34*sin(7.4*t)
	var wind: Vector3 = axes * settings.get("wind", Vector3.ZERO)
	var gravity: Vector3 = axes * settings.get("gravity", Vector3.DOWN * 9.81)
	frame = {"time":t, "wind":wind.limit_length(18.) * (1. + gust * settings.get("gusts", 0.)),
		"gravity":gravity, "contacts":[], "inertia":Vector3.ZERO, "turn":Vector3.ZERO}
	if not needs_hair:
		return
	if past.is_valid() and not settings.get("reset", false):
		frame.merge(lag(pose, past, unit, distant), true)
	if worn and outfit.pack:
		frame.extra_depth = .115 * unit
	var chest := Transform3D(pose.chest, pose.collar)
	if worn and outfit.scarf:
		var center := chest * (Vector3.UP * (.072*unit))
		var radii: Vector2 = worn.scarf.radii
		scarf = Vector4(center.x,center.y,center.z,maxf(radii.x,radii.y)+.083*unit)
	var coat := .012 if outfit.outer == "coat" else 0.
	var width := .067 + coat
	for arm in pose.sides:
		_ball(arm.shoulder, width * unit)
		_ball(arm.shoulder.lerp(pose.collar, .44), .058 * unit)
	_ball(pose.collar, (.067 + (.012 if outfit.scarf else 0.)) * unit)
	for i in [-1., 1.]:
		_ball(chest * (Vector3(i*.061,-.124,-.029) * unit), (.098 + coat) * unit)
		_ball(chest * (Vector3(i*.061,-.142,.045) * unit), .089 * unit)
		_ball(chest * (Vector3(i*.054,-.264,-.031) * unit), (.089 + coat) * unit)
		if worn and outfit.pack:
			var pack: Transform3D = worn.mount("pack", pose)
			for x in [.026, .096]:
				_ball(pack * (Vector3(i*x,.131,-.043)*unit), .046 * unit)
			for y in [.04, -.095]:
				_ball(pack * (Vector3(i*.06,y,-.066)*unit), .092 * unit)
		if pose.has("box"):
			_ball(pose.box + pose.get("box_basis", Basis.IDENTITY) * Vector3(.107*i,0.,0.) * unit, .135 * unit)


func _ball(point: Vector3, radius: float):
	frame.contacts.append(Vector4(point.x, point.y, point.z, radius))


static func localize(input: Dictionary, mount: Transform3D) -> Dictionary:
	if not input:
		return {}
	var inverse := mount.affine_inverse()
	var axes := inverse.basis.orthonormalized()
	var local := {"time":input.time, "contacts":[]}
	if input.has("extra_depth"):
		local.extra_depth = minf(.5, input.extra_depth * inverse.basis.x.length())
	for key in ["wind","gravity","inertia","turn"]:
		local[key] = axes * input[key]
	for ball: Vector4 in input.contacts:
		var p := inverse * Vector3(ball.x,ball.y,ball.z)
		local.contacts.append(Vector4(p.x,p.y,p.z,ball.w * inverse.basis.x.length()))
	return local


func apply(head: Node3D, crown: Node3D):
	fabric = []
	var groom := head.has_method("sample_hair_motion")
	if groom:
		head.call("sample_hair_motion", localize(frame, head.transform))
	if not crown or not crown.visible:
		return
	for layer in crown.get_children():
		if not layer is MeshInstance3D or not layer.mesh or not layer.mesh.has_meta("guides"):
			continue
		var mount: Transform3D = crown.transform * layer.transform
		var local := localize(frame, mount)
		if local and groom and head.has_method("get_hair_motion") and head.has_method("scalp_frame"):
			var space: Transform3D = mount.affine_inverse() * head.transform * head.call("scalp_frame")
			for lock in head.call("get_hair_motion"):
				for i in [2,4,6]:
					var p: Vector3 = space * lock.points[i]
					local.contacts.append(Vector4(p.x,p.y,p.z,lock.radius))
		if local and scarf.w:
			var center := mount.affine_inverse() * Vector3(scarf.x,scarf.y,scarf.z)
			local.scarf = Vector4(center.x,center.y,center.z,scarf.w / mount.basis.x.length())
		var guides := Panels.apply(layer, local)
		fabric.append({"frame":mount, "guides":guides, "contacts":local.get("contacts", [])})
