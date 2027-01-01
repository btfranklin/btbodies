extends RefCounted
## Per-generator LRU. Characters retain their geometry for their own lifetime.
const Renderer := preload("renderer.gd")
const Motion := Renderer.Motion
const LIMIT := 4
var entries := {}
var hits := 0
var misses := 0
var evictions := 0


func acquire(rig: Motion) -> Renderer.Geometry:
	var key := [rig.seed.hex, rig.type, rig.width, rig.profile.signature, rig.movement.values]
	var data: Renderer.Geometry = entries.get(key)
	if data:
		hits += 1
		entries.erase(key)
	else:
		misses += 1
		data = Renderer.Geometry.new(Renderer.Bake.new(rig))
		if entries.size() == LIMIT:
			entries.erase(entries.keys().front())
			evictions += 1
	entries[key] = data
	return data
