extends Node
## Versioned, atomic career save system. Every career (Passenger Driver now,
## Delivery Rider and future careers later) shares this single profile.

signal profile_loaded
signal profile_saved
signal save_failed(message: String)

const SAVE_VERSION := 1
const SAVE_DIR := "user://saves"
const PROFILE_FILE := "profile.json"
const BACKUP_FILE := "profile.bak.json"
const TMP_FILE := "profile.json.tmp"
const STARTING_BALANCE := 25000

var profile: Dictionary = {}
var is_loaded := false
var _save_disabled := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_profile()


func _now() -> int:
	return int(Time.get_unix_time_from_system())


func default_profile() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"created_unix": _now(),
		"updated_unix": _now(),
		"player": {
			"name": "Biyahero",
			"career": "passenger_driver",
			"level": 1,
			"xp": 0,
			"rating": 5.0,
			"rating_count": 0,
			"completed_rides": 0,
			"total_distance_m": 0.0,
			"total_earnings": 0,
		},
		"wallet": {
			"balance": STARTING_BALANCE,
			"lifetime_earned": 0,
			"lifetime_spent": 0,
			"ledger": [],
		},
		"careers": {
			"passenger_driver": {"unlocked": true, "completed": 0, "earnings": 0},
			"delivery_rider": {"unlocked": false, "completed": 0, "earnings": 0},
		},
		"vehicles": {
			"active": "sedan",
			"owned": {
				"sedan": {
					"condition": 100.0,
					"fuel": 45.0,
					"engine_health": 100.0,
					"tire_health": 100.0,
					"battery_health": 100.0,
					"oil_condition": 100.0,
					"brake_condition": 100.0,
					"upgrades": [],
					"odometer_m": 0.0,
					"purchased_unix": 0,
				},
			},
		},
		"world_state": {
			"district_id": "",
			"vehicle_position": [],
			"vehicle_yaw": 0.0,
			"player_position": [],
			"player_on_foot": false,
		},
		"progression": {
			"achievements": [],
			"unlocked_districts": ["manila_core"],
		},
		"bookings": {
			"recent": [],
			"completed_count": 0,
		},
		"stats": {
			"rides_completed": 0,
			"best_rating": 0,
			"favorite_district": "manila_core",
		},
	}


func load_profile() -> bool:
	var path := _profile_path()
	if not FileAccess.file_exists(path):
		# Attempt backup recovery before creating a fresh profile.
		var backup := _backup_path()
		if FileAccess.file_exists(backup) and _read_into_profile(backup):
			profile = _migrate(profile)
			is_loaded = true
			profile_loaded.emit()
			save_profile()
			return true
		profile = default_profile()
		is_loaded = true
		profile_loaded.emit()
		save_profile()
		return true

	if _read_into_profile(path):
		profile = _migrate(profile)
		is_loaded = true
		profile_loaded.emit()
		return true
	# Main file corrupted: try backup, otherwise fall back to default.
	if FileAccess.file_exists(_backup_path()) and _read_into_profile(_backup_path()):
		profile = _migrate(profile)
		is_loaded = true
		profile_loaded.emit()
		return true
	push_warning("SaveManager: profile unreadable, creating a fresh profile.")
	profile = default_profile()
	is_loaded = true
	profile_loaded.emit()
	save_profile()
	return false


func _read_into_profile(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed
	if not _validate(d):
		return false
	profile = d
	return true


func _validate(d: Dictionary) -> bool:
	if not d.has("version") or int(d.get("version", 0)) < 1:
		return false
	for key in ["player", "wallet", "vehicles", "progression"]:
		if typeof(d.get(key)) != TYPE_DICTIONARY:
			return false
	if typeof(d["vehicles"].get("owned")) != TYPE_DICTIONARY:
		return false
	if str(d["vehicles"].get("active", "")) == "":
		return false
	if typeof(d["wallet"].get("balance")) != TYPE_FLOAT and typeof(d["wallet"].get("balance")) != TYPE_INT:
		return false
	return true


func _migrate(data: Dictionary) -> Dictionary:
	var migrated := data.duplicate(true)
	var version := int(migrated.get("version", 1))
	if version < SAVE_VERSION:
		# Reserved for future migrations. Version 1 is the Phase 0 baseline.
		migrated["version"] = SAVE_VERSION
	# Fill missing keys from the canonical default without overwriting data.
	_fill_defaults(migrated, default_profile())
	return migrated


func _fill_defaults(target: Dictionary, defaults: Dictionary) -> void:
	for key in defaults.keys():
		if not target.has(key):
			target[key] = defaults[key]
		elif typeof(target[key]) == TYPE_DICTIONARY and typeof(defaults[key]) == TYPE_DICTIONARY:
			_fill_defaults(target[key], defaults[key])


func save_profile() -> bool:
	if _save_disabled or not is_loaded:
		return false
	profile["updated_unix"] = _now()
	profile["version"] = SAVE_VERSION
	_ensure_dir()
	var tmp_path := _dir_path().path_join(TMP_FILE)
	var path := _profile_path()
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		save_failed.emit("Unable to open save file for writing.")
		return false
	f.store_string(JSON.stringify(profile, "  "))
	f.flush()
	f.close()

	# Validate the written temporary file before replacing the live profile.
	if not _is_valid_json_file(tmp_path):
		_remove_file(tmp_path)
		save_failed.emit("Save validation failed; previous profile kept.")
		return false

	# Rotate the previous good save into the backup slot.
	if FileAccess.file_exists(path):
		var dir := DirAccess.open(_dir_path())
		if dir != null:
			dir.remove(BACKUP_FILE)
			dir.copy(path, _backup_path())

	var dir2 := DirAccess.open(_dir_path())
	if dir2 == null:
		save_failed.emit("Save directory unavailable.")
		return false
	var err := dir2.rename(TMP_FILE, PROFILE_FILE)
	if err != OK:
		save_failed.emit("Atomic save rename failed (%d)." % err)
		return false
	profile_saved.emit()
	return true


func world_checkpoint(district_id: String) -> Dictionary:
	var state: Dictionary = profile.get("world_state", {})
	if str(state.get("district_id", "")) != district_id:
		return {}
	var position: Variant = state.get("vehicle_position", [])
	if not position is Array or position.size() < 2:
		return {}
	return state.duplicate(true)


func update_world_checkpoint(district_id: String, vehicle_position: Vector2, vehicle_yaw: float,
		player_position: Vector2 = Vector2.ZERO, player_on_foot: bool = false,
		write_to_disk: bool = true) -> bool:
	if not is_loaded or district_id.is_empty():
		return false
	profile["world_state"] = {
		"district_id": district_id,
		"vehicle_position": [vehicle_position.x, vehicle_position.y],
		"vehicle_yaw": vehicle_yaw,
		"player_position": [player_position.x, player_position.y] if player_on_foot else [],
		"player_on_foot": player_on_foot,
	}
	return save_profile() if write_to_disk else true


func _is_valid_json_file(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return typeof(parsed) == TYPE_DICTIONARY and _validate(parsed)


func reset_profile() -> void:
	profile = default_profile()
	profile_loaded.emit()
	save_profile()


func create_backup() -> bool:
	var dir := DirAccess.open(_dir_path())
	if dir == null or not FileAccess.file_exists(_profile_path()):
		return false
	dir.remove(BACKUP_FILE)
	return dir.copy(_profile_path(), _backup_path()) == OK


func _ensure_dir() -> void:
	if not DirAccess.dir_exists_absolute(_dir_path()):
		DirAccess.make_dir_recursive_absolute(_dir_path())


func _dir_path() -> String:
	# Automated QA can point at an isolated writable folder without touching a
	# player's real profile. Normal game runs leave this unset and use user://.
	var qa_dir := OS.get_environment("MMR_GODOT_TEST_SAVE_DIR")
	if not qa_dir.is_empty():
		return qa_dir
	return ProjectSettings.globalize_path(SAVE_DIR)


func _profile_path() -> String:
	return _dir_path().path_join(PROFILE_FILE)


func _backup_path() -> String:
	return _dir_path().path_join(BACKUP_FILE)


func _remove_file(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.close()
		DirAccess.remove_absolute(path)
