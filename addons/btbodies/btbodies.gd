class_name BTBodies
extends RefCounted
## Create an independently poseable humanoid for a Seedpath identity.
const Activity := preload("activity.gd")
const Condition := preload("condition.gd")
const History := preload("history.gd")
const Body := preload("body.gd")
const HeadAttachment := Body.HeadAttachment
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
enum Build { GENERATED = -1, BALANCED, LONG_LEGS, LONG_TORSO, BROAD, COMPACT, TALL }


func generate(
	person: Seedpath.Seed,
	form := Form.SKELETON,
	build := Build.GENERATED,
	pelvis := Pelvis.GENERATED,
	overrides := {},
	movement := {}
) -> Body:
	if form not in Form.values():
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
	if not Movement.valid(movement):
		return null
	if not Profile.valid(overrides) or person == null or build not in Build.values() or pelvis not in Pelvis.values():
		return null
	var index := int(build)
	if build == Build.GENERATED:
		index = person.child("body", "build").random().below(Motion.TYPES.size())
	return Motion.new(person, index, pelvis, overrides, movement)
