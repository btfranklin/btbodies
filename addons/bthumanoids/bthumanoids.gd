class_name BTHumanoids
extends RefCounted
## Create an independently poseable humanoid for a Seedpath identity.
const Activity := preload("activity.gd")
const Condition := preload("condition.gd")
const History := preload("history.gd")
const Body := preload("body.gd")
const HeadAttachment := Body.HeadAttachment
const SkinPreparation := Body.Cache.Preparation
const Headwear := preload("wear/headwear.gd")
const Outfit := Body.Outfit
const Structure := Body.Structure
const Motion := preload("motion.gd")
const Movement := Motion.Movement
const Profile := Motion.Profile
const Pelvis := Motion.Pelvis
const Form := Body.Figure.Form
const Detail := Body.Detail
var human_cache := Body.Cache.new()
var portrait_cache := BTFaces.PortraitCache.new()
enum Build { GENERATED = -1, BALANCED, LONG_LEGS, LONG_TORSO, BROAD, COMPACT, TALL }


const HEAD_TYPES := {
	Form.HUMAN: BTFaces.HeadType.HUMAN,
	Form.SKELETON: BTFaces.HeadType.SKULL,
	Form.ROBOT: BTFaces.HeadType.ROBOT,
}
var faces := BTFaces.new()
var last_error := ""


## Resolve a fresh identity, then use the same construction path as a saved one.
func generate(person: Seedpath.Seed, form := Form.HUMAN, build := Build.GENERATED,
		pelvis := Pelvis.GENERATED, overrides := {}, movement := {}) -> Body:
	last_error = ""
	if form == Form.GUIDES:
		return generate_body(person, form, build, pelvis, overrides, movement)
	if not HEAD_TYPES.has(form) or not Profile.valid(overrides):
		last_error = "Choose a valid form and physical profile."
		return null
	var controls := BTFaces.Controls.new()
	controls.age_years = overrides.get("age_years")
	var identity := faces.resolve(person, controls, HEAD_TYPES[form])
	if not identity:
		last_error = faces.last_error
		return null
	var shape := overrides.duplicate()
	shape.erase("age_years")
	return from_identity(identity, build, pelvis, shape, movement)


## A snapshot fixes the head type, age and history before the rig is built.
func from_identity(identity: BTFaces.Identity, build := Build.GENERATED, pelvis := Pelvis.GENERATED,
		overrides := {}, movement := {}, level := 1) -> Body:
	var rig := _identity_motion(identity, build, pelvis, overrides, movement)
	if not rig:
		return null
	var form: Form = HEAD_TYPES.find_key(identity.type)
	var head := faces.generate_resolved(identity, level, portrait_cache)
	if not head:
		last_error = faces.last_error
		return null
	var body := Body.new(rig, form, human_cache, _initial_condition(identity))
	if form == Form.HUMAN:
		body.skin_color = identity.skin_color
	if not body.attach_head(head):
		last_error = body.last_error if body.last_error else "Could not mount the resolved head."
		head.free()
		body.free()
		return null
	body._identity = identity
	return body


## Preload the same human geometry and portrait that from_identity will use.
func prepare_identity(identity: BTFaces.Identity, build := Build.GENERATED, pelvis := Pelvis.GENERATED,
		overrides := {}, movement := {}, level := 1) -> bool:
	var rig := motion_for_identity(identity, build, pelvis, overrides, movement)
	if not rig:
		return false
	if not faces.prewarm_resolved(portrait_cache, identity, level):
		last_error = faces.last_error
		return false
	human_cache.acquire(rig)
	return true


## Resolve the effective rig without preparing a skin or a head.
func motion_for_identity(identity: BTFaces.Identity, build := Build.GENERATED, pelvis := Pelvis.GENERATED,
		overrides := {}, movement := {}) -> Motion:
	var rig := _identity_motion(identity, build, pelvis, overrides, movement)
	return Condition.refit(rig, _initial_condition(identity)) if rig else null


## Start a private CPU bake. Advance on the main thread to publish the geometry.
func prepare_skin(identity: BTFaces.Identity, build := Build.GENERATED, pelvis := Pelvis.GENERATED,
		overrides := {}, movement := {}) -> SkinPreparation:
	if not identity or identity.type != BTFaces.HeadType.HUMAN:
		last_error = "Resolve a human identity before preparing a skin."
		return null
	var rig := motion_for_identity(identity, build, pelvis, overrides, movement)
	if not rig:
		return null
	var job := human_cache.prepare(rig)
	if not job:
		last_error = "Could not start the skin preparation worker."
	return job


func _identity_motion(identity: BTFaces.Identity, build: Build, pelvis: Pelvis,
		overrides: Dictionary, movement: Dictionary) -> Motion:
	if not identity or not identity.person or not HEAD_TYPES.values().has(identity.type):
		last_error = "Resolve a BTFaces identity first."
		return null
	if overrides.has("age_years"):
		last_error = "Set age_years when resolving the identity."
		return null
	var shape := overrides.duplicate()
	shape.age_years = identity.age_years
	return _motion(identity.person, build, pelvis, shape, movement)


static func _initial_condition(identity: BTFaces.Identity) -> Dictionary:
	if identity.type != BTFaces.HeadType.HUMAN:
		return {}
	var history := identity.history
	return History.resolve(identity.person, history).condition if history else {}


## For rig studies and callers that manage the head themselves.
func generate_body(
	person: Seedpath.Seed,
	form := Form.SKELETON,
	build := Build.GENERATED,
	pelvis := Pelvis.GENERATED,
	overrides := {},
	movement := {}
) -> Body:
	if form not in Form.values():
		last_error = "Choose a valid form."
		return null
	var rig := _motion(person, build, pelvis, overrides, movement)
	return Body.new(rig, form, human_cache) if rig else null


## Prepare both actions and all three detail levels during loading.
func prepare_human(person: Seedpath.Seed, build := Build.GENERATED, pelvis := Pelvis.GENERATED,
		overrides := {}, movement := {}) -> bool:
	var rig := _motion(person, build, pelvis, overrides, movement)
	if not rig:
		return false
	human_cache.acquire(rig)
	return true


func _motion(person: Seedpath.Seed, build: Build, pelvis: Pelvis, overrides: Dictionary, movement := {}) -> Motion:
	last_error = ""
	if not person:
		last_error = "A person seed is required."
		return null
	if (not Movement.valid(movement) or not Profile.valid(overrides)
			or build not in Build.values() or pelvis not in Pelvis.values()):
		last_error = "Check build, pelvis, profile and movement."
		return null
	var index := int(build)
	if build == Build.GENERATED:
		index = person.child("body", "build").random().below(Motion.TYPES.size())
	return Motion.new(person, index, pelvis, overrides, movement)
