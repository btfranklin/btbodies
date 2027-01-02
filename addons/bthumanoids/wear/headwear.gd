extends RefCounted
## Wardrobe patterns. The head owns measurements and hair. Only Godot
## values cross this boundary. Coordinates in a request are marker-local.
const Millinery := preload("millinery.gd")
const STYLES := ["none", "desert_hat", "cap", "closed_cap", "helmet", "hood",
	"desert_wrap", "turban", "bandana", "shawl", "braid_wrap", "dust_cover",
	"goggles_over_wrap", "hat_over_scarf"]
const STACKS := {"goggles_over_wrap": ["desert_wrap", "goggles"],
	"hat_over_scarf": ["bandana", "desert_hat"]}
const BLOCKS := {
	"cap": {"rear": .022, "stretch": .003},
	"closed_cap": {"stretch": .003},
	"desert_hat": {"gap": .013, "stand": .81, "height": .029, "brim": .073,
		"stretch": .006, "material": "felt", "over": ["bandana"]},
	"helmet": {"gap": .011, "stand": .22, "height": .006,
		"material": "steel", "thickness": .006, "brim": .017},
	"hood": {"gap": .021, "height": .021, "stand": .29, "stretch": .012, "edges": []},
	"shawl": {"gap": .026, "height": .027, "stand": .39, "stretch": .014, "edges": []},
	"turban": {"gap": .017, "height": .061, "stand": .52, "pocket": .056, "stretch": .011},
	"desert_wrap": {"gap": .018, "height": .014, "stand": .25, "stretch": .012},
	"bandana": {"gap": .0085, "thickness": .002, "stretch": .003},
	"braid_wrap": {"gap": .014, "height": .008, "rear": .024, "stretch": .006},
}


static func supports(head: Node3D) -> bool:
	return head and head.has_method("headwear_block") and head.has_method("get_head_fit") \
			and head.has_method("inspect_headwear") and head.has_method("fit_headwear")


static func valid(choice: String, alternatives: Array) -> bool:
	if choice not in STYLES:
		return false
	var used := [choice]
	for other in alternatives:
		if other not in STYLES or other == "none" or other in used:
			return false
		used.append(other)
	return true


static func patterns(head: Node3D, choice: String) -> Array:
	var items := []
	for key in STACKS.get(choice, [choice]):
		if key in BLOCKS:
			var options: Dictionary = BLOCKS[key].duplicate(true)
			if items:
				options.gap = .020
			items.append(head.call("headwear_block", key, options))
		elif key == "goggles":
			items.append({"id": key, "anchor": "EyewearAnchor", "offset": Transform3D.IDENTITY,
				"slot": "eyes", "depth": .022, "thickness": .004, "stretch": 0.,
				"material": "glass", "clearance": .002, "over": ["desert_wrap"]})
		elif key == "dust_cover":
			items.append({"id": key, "anchor": "FaceCoverAnchor", "offset": Transform3D.IDENTITY,
				"slot": "jaw", "depth": .032, "thickness": .002, "stretch": .035,
				"material": "fabric", "clearance": .003, "over": []})
	return items


static func refused(reason: String) -> Dictionary:
	return {"decision": "incompatible", "reason": reason, "section": "head", "item": "", "adjustment": ""}


## Preview all pieces together. Alternatives are tried in caller order.
static func plan(head: Node3D, choice: String, restyle := false, alternatives := []) -> Dictionary:
	if not valid(choice, alternatives):
		return refused("Choose a known pattern and distinct alternatives.")
	if not supports(head):
		return refused("Attach a head with fitting measurements.")
	var first := {}
	for option in [choice] + alternatives:
		var items := patterns(head, option)
		var result: Dictionary = head.call("inspect_headwear", items, restyle)
		if result.decision != "incompatible":
			if first:
				result.decision = "adjusted"
				result.reason = first.reason + " Used " + option + ". " + result.reason
				result.adjustment = "alternate"
			result.choice = option
			result.patterns = items
			result.restyle = restyle
			return result
		if not first:
			first = result
	return first


## Draw in the local frame of the head's hat marker, even for face pieces.
class Preparation:
	var _worker := Thread.new()
	var _target: WeakRef
	var _profile: Dictionary
	var _items: Array
	var _cancelled := false

	static func _sew(profile: Dictionary, items: Array) -> Array:
		var shells := []
		for item in items:
			var shell := Millinery.new()
			shell.sew(profile, item, false)
			shells.append(shell)
		return shells

	func advance() -> bool:
		if not _worker:
			return true
		if _worker.is_alive():
			return false
		var shells: Array = _worker.wait_to_finish()
		_worker = null
		var head := _target.get_ref() as Node3D
		if not _cancelled and head:
			head.set_meta(&"_bt_sewn", {"profile": _profile, "items": _items, "shells": shells})
		return true

	func request_cancel() -> void:
		_cancelled = true

	func cancel() -> void:
		request_cancel()
		if _worker:
			_worker.wait_to_finish()
			_worker = null

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE and _worker and _worker.is_started():
			_worker.wait_to_finish()


## Sew the planned layers on a worker. One pending set per head, consumed
## only when the measurements and every layer still match.
static func prepare(head: Node3D, result: Dictionary) -> Preparation:
	if not supports(head) or result.get("items", []).is_empty() or result.decision == "incompatible":
		return null
	var job := Preparation.new()
	job._target = weakref(head)
	job._profile = head.call("get_head_fit")
	job._items = result.items.duplicate(true)
	if job._worker.start(Preparation._sew.bind(job._profile, job._items), Thread.PRIORITY_LOW) != OK:
		return null
	return job


static func mount(parent: Node3D, head: Node3D, result: Dictionary):
	var profile: Dictionary = head.call("get_head_fit")
	var shells := []
	if head.has_meta(&"_bt_sewn"):
		var ready: Dictionary = head.get_meta(&"_bt_sewn")
		head.remove_meta(&"_bt_sewn")
		if profile == ready.profile and result.items == ready.items:
			shells = ready.shells
	build(parent, profile, result, false, shells)


static func build(parent: Node3D, profile: Dictionary, result: Dictionary, section := false, shells := []):
	var origin: Transform3D = profile.anchors.HatAnchor
	for i in result.items.size():
		var item: Dictionary = result.items[i]
		var layer := MeshInstance3D.new()
		layer.name = item.id
		var shell: Millinery = shells[i] if shells else Millinery.new()
		if not shells:
			shell.sew(profile, item, section)
		layer.mesh = shell.finish(item)
		layer.transform = origin.affine_inverse() * item.frame
		parent.add_child(layer)
