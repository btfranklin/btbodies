extends RefCounted
## Pure recipes. A change produces a new combination or fails atomically.
const RECIPES := ["base", "fitted", "gear", "jacket", "coat", "seeded"]
const COLORS := [Color("216166"), Color("873e30"), Color("41577b"), Color("536243")]


static func recipe(name: String, person: Seedpath.Seed) -> Dictionary:
	if name not in RECIPES:
		return {}
	var pick := name
	if pick == "seeded":
		pick = RECIPES[1 + person.child("clothing", "outfit").random().below(4)]
	var gear := pick in ["gear", "jacket", "coat"]
	var suit := pick != "base"
	var outfit := {
		"shirt": suit, "trousers": suit, "hat": gear, "gloves": gear,
		"footwear": ("boots" if gear else "shoes") if suit else "bare",
		"outer": pick if pick in ["jacket", "coat"] else "none",
		"scarf": pick == "coat", "belt": gear, "strap": gear, "holster": gear, "pack": gear,
	}
	outfit.make_read_only()
	return outfit


static func change(items: Dictionary, slot: String, value: Variant) -> Dictionary:
	return combine(items, {slot: value})


static func combine(items: Dictionary, slots: Dictionary) -> Dictionary:
	if items.is_empty():
		return {}
	var result := items.duplicate()
	for slot in slots:
		var value: Variant = slots[slot]
		if not items.has(slot) or typeof(items[slot]) != typeof(value):
			return {}
		if slot == "footwear" and value not in ["bare", "shoes", "boots"]:
			return {}
		if slot == "outer" and value not in ["none", "jacket", "coat"]:
			return {}
		result[slot] = value
	if not result.shirt and (result.outer != "none" or result.strap or result.scarf):
		return {}
	if (result.holster and not result.belt) or (result.belt and not result.trousers):
		return {}
	if result.pack and not result.strap:
		return {}
	result.make_read_only()
	return result
