extends Node
## Streams processed map chunks around the player. Visual 3D geometry only;
## navigation data lives in NavigationManager.

signal chunk_loaded(key: Vector2i)
signal chunk_unloaded(key: Vector2i)
signal district_changed(district: Dictionary)
signal streaming_progress(loaded: int, pending: int)
signal streaming_idle

const PROCESSED_DIR := "res://assets/map/processed"
const CHUNK_SIZE := 256.0
const CHUNK_CACHE_LIMIT := 96
const CACHE_FILE := "user://map_chunk_cache"
const BUILD_BUDGET_MS := 7.0
const MAX_BUILDS_PER_FRAME := 2

var manifest: Dictionary = {}
var district_index: Dictionary = {}
var active_district_id: String = ""
var active_district: Dictionary = {}
var container: Node3D = null
var streaming_enabled := true

var _chunk_index: Dictionary = {}      # Vector2i -> chunk meta entry
var _loaded: Dictionary = {}           # Vector2i -> Node3D
var _queue: Array[Vector2i] = []
var _focus := Vector2.ZERO
var _center_chunk := Vector2i(999999, 999999)
var _radius := 3
var _data_cache: Dictionary = {}       # Vector2i -> Dictionary
var _cache_order: Array[Vector2i] = []
var _active := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	manifest = _read_json(PROCESSED_DIR.path_join("manifest.json"), {})
	var districts_doc: Variant = _read_json(PROCESSED_DIR.path_join("districts.json"), {})
	if districts_doc is Dictionary and districts_doc.has("districts"):
		for d in districts_doc["districts"]:
			district_index[str(d.get("id", ""))] = d


func _read_json(path: String, fallback: Variant) -> Variant:
	if not FileAccess.file_exists(path):
		return fallback
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return fallback
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		return fallback
	return parsed


func set_container(node: Node3D) -> void:
	container = node


func has_world() -> bool:
	return _active and container != null


func load_district(district_id: String) -> bool:
	if not district_index.has(district_id):
		push_warning("MapManager: district '%s' has no generated map data." % district_id)
		return false
	var dist: Dictionary = district_index[district_id]
	if not bool(dist.get("available", true)) or not dist.has("chunks"):
		push_warning("MapManager: district '%s' is registered but not generated yet." % district_id)
		return false
	unload_all()
	active_district_id = district_id
	active_district = dist
	_chunk_index.clear()
	for c in dist.get("chunks", []):
		var key := Vector2i(int(c.get("cx", 0)), int(c.get("cz", 0)))
		_chunk_index[key] = c
	_radius = SettingsManager.streaming_radius()
	_center_chunk = Vector2i(999999, 999999)
	_active = true
	district_changed.emit(active_district)
	return true


func unload_all() -> void:
	for key in _loaded.keys():
		var node: Node3D = _loaded[key]
		if is_instance_valid(node):
			node.queue_free()
		chunk_unloaded.emit(key)
	_loaded.clear()
	_queue.clear()
	_data_cache.clear()
	_cache_order.clear()
	_chunk_index.clear()
	_active = false


func clear_world() -> void:
	unload_all()
	container = null
	active_district_id = ""
	active_district = {}


func set_focus(world_pos: Vector2) -> void:
	_focus = world_pos
	if not _active:
		return
	var new_center := Vector2i(int(floor(world_pos.x / CHUNK_SIZE)), int(floor(world_pos.y / CHUNK_SIZE)))
	if new_center != _center_chunk:
		_center_chunk = new_center
		_rebuild_queue()


func _rebuild_queue() -> void:
	var desired := {}
	var r := _radius + 1
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			if absi(dx) + absi(dz) > r + 1:
				continue
			var key := _center_chunk + Vector2i(dx, dz)
			if _chunk_index.has(key):
				desired[key] = true
	# Unload chunks that moved outside the keep radius.
	for key in _loaded.keys():
		if not desired.has(key):
			var node: Node3D = _loaded[key]
			if is_instance_valid(node):
				node.queue_free()
			_loaded.erase(key)
			chunk_unloaded.emit(key)
	# Queue missing chunks ordered by proximity to the focus chunk.
	var missing: Array[Vector2i] = []
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			if absi(dx) + absi(dz) > r:
				continue
			var key := _center_chunk + Vector2i(dx, dz)
			if _chunk_index.has(key) and not _loaded.has(key):
				missing.append(key)
	missing.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - _center_chunk).length_squared() < (b - _center_chunk).length_squared())
	_queue = missing
	streaming_progress.emit(_loaded.size(), _queue.size())


func _process(_delta: float) -> void:
	if not _active or container == null or not streaming_enabled:
		return
	var start := Time.get_ticks_msec()
	var built := 0
	while not _queue.is_empty() and built < MAX_BUILDS_PER_FRAME:
		if Time.get_ticks_msec() - start > BUILD_BUDGET_MS and built > 0:
			break
		var key: Vector2i = _queue.pop_front()
		if _loaded.has(key):
			continue
		if not _chunk_index.has(key):
			continue
		_build_chunk(key)
		built += 1
	if built > 0:
		streaming_progress.emit(_loaded.size(), _queue.size())
		if _queue.is_empty():
			streaming_idle.emit()


func pump_streaming(max_builds: int = 2, budget_ms: float = 7.0) -> void:
	## Explicitly process a few chunks (used while the loading screen is visible
	## so streaming does not depend on a scene frame loop).
	if not _active or container == null:
		return
	var start := Time.get_ticks_msec()
	var built := 0
	while not _queue.is_empty() and built < max_builds:
		if Time.get_ticks_msec() - start > budget_ms and built > 0:
			break
		var key: Vector2i = _queue.pop_front()
		if _loaded.has(key) or not _chunk_index.has(key):
			continue
		_build_chunk(key)
		built += 1
	if _queue.is_empty():
		streaming_idle.emit()


func _build_chunk(key: Vector2i) -> void:
	var data := _get_chunk_data(key)
	if data.is_empty():
		return
	var node := ChunkBuilder.build(data)
	var meta: Dictionary = _chunk_index.get(key, {})
	node.name = "Chunk_%s_%d_%d" % [active_district_id, key.x, key.y]
	node.set_meta("chunk_id", str(meta.get("id", "%s:%d:%d" % [active_district_id, key.x, key.y])))
	node.set_meta("district_id", active_district_id)
	node.set_meta("chunk_coords", key)
	node.set_meta("local_bounds", meta.get("bounds", {}))
	node.set_meta("neighbor_ids", meta.get("neighbors", []))
	node.set_meta("stream_status", "loaded")
	container.add_child(node)
	_loaded[key] = node
	chunk_loaded.emit(key)


func _get_chunk_data(key: Vector2i) -> Dictionary:
	if _data_cache.has(key):
		return _data_cache[key]
	var meta: Dictionary = _chunk_index.get(key, {})
	var path := PROCESSED_DIR.path_join(str(meta.get("file", "")))
	var parsed: Variant = _read_json(path, {})
	if not (parsed is Dictionary):
		return {}
	_data_cache[key] = parsed
	_cache_order.append(key)
	while _cache_order.size() > CHUNK_CACHE_LIMIT:
		var old: Vector2i = _cache_order.pop_front()
		_data_cache.erase(old)
	return parsed


func is_streaming() -> bool:
	return not _queue.is_empty()


func pending_count() -> int:
	return _queue.size()


func loaded_count() -> int:
	return _loaded.size()


func loaded_chunk_root(key: Vector2i) -> Node3D:
	return _loaded.get(key, null)


func current_chunk_coords() -> Vector2i:
	return _center_chunk


func distance_to_nearest_unloaded(pos: Vector2) -> float:
	if _queue.is_empty():
		return 0.0
	var key: Vector2i = _queue[0]
	var center := Vector2((key.x + 0.5) * CHUNK_SIZE, (key.y + 0.5) * CHUNK_SIZE)
	return pos.distance_to(center)


func is_position_inside_district(pos: Vector2) -> bool:
	if active_district.is_empty():
		return false
	var b: Dictionary = active_district.get("local_bounds", {})
	return pos.x >= float(b.get("min_x", -INF)) and pos.x <= float(b.get("max_x", INF)) \
		and pos.y >= float(b.get("min_z", -INF)) and pos.y <= float(b.get("max_z", INF))


func district_local_bounds() -> Rect2:
	if active_district.is_empty():
		return Rect2()
	var b: Dictionary = active_district.get("local_bounds", {})
	return Rect2(float(b.get("min_x", 0.0)), float(b.get("min_z", 0.0)),
		float(b.get("max_x", 0.0)) - float(b.get("min_x", 0.0)),
		float(b.get("max_z", 0.0)) - float(b.get("min_z", 0.0)))


func district_center() -> Vector2:
	if active_district.is_empty():
		return Vector2.ZERO
	var c: Dictionary = active_district.get("center", {})
	return Vector2(float(c.get("x", 0.0)), float(c.get("z", 0.0)))
