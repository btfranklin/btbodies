extends RefCounted
## Per-generator LRU. Characters retain their geometry for their own lifetime.
const Renderer := preload("renderer.gd")
const Motion := Renderer.Motion
const LIMIT := 4
var entries := {}
var hits := 0
var misses := 0
var evictions := 0


static func _key(rig: Motion) -> Array:
	return [rig.seed.hex, rig.type, rig.width, rig.profile.signature, rig.movement.values]


func _find(key: Array) -> Renderer.Geometry:
	var data: Renderer.Geometry = entries.get(key)
	if data:
		hits += 1
		entries.erase(key)
		entries[key] = data
	return data


func _store(key: Array, baked: Renderer.Bake) -> Renderer.Geometry:
	var data := Renderer.Geometry.new(baked)
	misses += 1
	if entries.size() == LIMIT:
		entries.erase(entries.keys().front())
		evictions += 1
	entries[key] = data
	return data


func acquire(rig: Motion) -> Renderer.Geometry:
	var key := _key(rig)
	var data := _find(key)
	return data if data else _store(key, Renderer.Bake.new(rig))


# Only the main thread owns the LRU, creates meshes and uploads textures.
# The worker never retains the job, so dropping the last reference cancels it.
class Preparation:
	var _worker: Thread
	var _stop := Semaphore.new()
	var _publish: Callable

	static func _bake(rig: Motion, stop: Semaphore) -> Renderer.Bake:
		return Renderer.Bake.new(rig, stop)

	## True means finished, including a cancelled job that has stopped.
	func advance() -> bool:
		if not _worker:
			return true
		if _worker.is_alive():
			return false
		var baked: Renderer.Bake = _worker.wait_to_finish()
		_worker = null
		if _publish.is_valid():
			_publish.call(baked)
			_publish = Callable()
		return true

	## Discard the result immediately. Keep polling advance() to join later.
	func request_cancel() -> void:
		if _worker and _publish.is_valid():
			_publish = Callable()
			_stop.post()

	func cancel() -> void:
		if _worker:
			request_cancel()
			_worker.wait_to_finish()
			_worker = null

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE and _worker:
			_stop.post()
			_worker.wait_to_finish()


func prepare(rig: Motion) -> Preparation:
	var key := _key(rig)
	var job := Preparation.new()
	if not _find(key):
		var worker := Thread.new()
		if worker.start(Preparation._bake.bind(rig, job._stop), Thread.PRIORITY_LOW) != OK:
			return null
		job._worker = worker
		# Another caller could finish a matching skin while the job ran.
		var cache := self
		job._publish = func(baked: Renderer.Bake):
			if not cache._find(key):
				cache._store(key, baked)
	return job
