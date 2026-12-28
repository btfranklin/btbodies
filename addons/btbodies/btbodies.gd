class_name BTBodies
extends RefCounted
## Create an independently poseable humanoid for a Seedpath identity.
const Body := preload("body.gd")
const HeadAttachment := Body.HeadAttachment
const Motion := preload("motion.gd")
const Pelvis := Motion.Pelvis
const Form := Body.Figure.Form
enum Build { GENERATED = -1, BALANCED, LONG_LEGS, LONG_TORSO, BROAD, COMPACT, TALL }


func generate(
	person: Seedpath.Seed,
	form := Form.SKELETON,
	build := Build.GENERATED,
	pelvis := Pelvis.GENERATED
) -> Body:
	if (
		person == null
		or not Form.values().has(form)
		or not Build.values().has(build)
		or not Pelvis.values().has(pelvis)
	):
		return null
	var index: int = build
	if build == Build.GENERATED:
		index = person.child("body", "build").random().below(Motion.TYPES.size())
	return Body.new(Motion.new(person, index, pelvis), form)
