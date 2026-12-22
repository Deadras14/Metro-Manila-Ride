extends Node
## Driver level, XP, titles and achievements. Shared by all careers.

signal xp_changed(total_xp: int, level: int)
signal level_up(new_level: int, title: String)
signal achievement_unlocked(achievement_id: String)

const PROGRESSION_RESOURCE := "res://resources/data/progression/default_progression.tres"

var data: ProgressionData


func _ready() -> void:
	data = load(PROGRESSION_RESOURCE) as ProgressionData
	if data == null:
		data = ProgressionData.new()
	if SaveManager.has_signal("profile_loaded"):
		SaveManager.profile_loaded.connect(_emit_state)


func _emit_state() -> void:
	xp_changed.emit(total_xp(), level())


func total_xp() -> int:
	if not SaveManager.profile.has("player"):
		return 0
	return int(SaveManager.profile["player"].get("xp", 0))


func level() -> int:
	if not SaveManager.profile.has("player"):
		return 1
	return maxi(1, int(SaveManager.profile["player"].get("level", 1)))


func title() -> String:
	return data.title_for_level(level())


func xp_into_level() -> int:
	var into := total_xp() - data.cumulative_xp_for_level(level())
	return maxi(into, 0)


func xp_for_next_level() -> int:
	return data.xp_for_level(level())


func progress_ratio() -> float:
	var need := xp_for_next_level()
	if need <= 0:
		return 1.0
	return clampf(float(xp_into_level()) / float(need), 0.0, 1.0)


func add_xp(amount: int, _reason: String = "") -> int:
	if amount <= 0 or not SaveManager.profile.has("player"):
		return 0
	var player: Dictionary = SaveManager.profile["player"]
	var old_level := level()
	var new_xp := total_xp() + amount
	player["xp"] = new_xp
	var new_level := data.level_for_xp(new_xp)
	player["level"] = new_level
	xp_changed.emit(new_xp, new_level)
	if new_level > old_level:
		for i in range(old_level + 1, new_level + 1):
			level_up.emit(i, data.title_for_level(i))
		SaveManager.save_profile()
	else:
		_save_deferred()
	return new_level - old_level


func _save_deferred() -> void:
	SaveManager.save_profile()


func unlock_achievement(achievement_id: String) -> bool:
	if achievement_id.is_empty():
		return false
	var prog: Dictionary = SaveManager.profile.get("progression", {})
	var list: Array = prog.get("achievements", [])
	if list.has(achievement_id):
		return false
	list.append(achievement_id)
	prog["achievements"] = list
	SaveManager.profile["progression"] = prog
	SaveManager.save_profile()
	achievement_unlocked.emit(achievement_id)
	return true


func has_achievement(achievement_id: String) -> bool:
	var list: Array = SaveManager.profile.get("progression", {}).get("achievements", [])
	return list.has(achievement_id)


func is_district_unlocked(district_id: String) -> bool:
	var list: Array = SaveManager.profile.get("progression", {}).get("unlocked_districts", [])
	return list.has(district_id)


func unlock_district(district_id: String) -> bool:
	var prog: Dictionary = SaveManager.profile.get("progression", {})
	var list: Array = prog.get("unlocked_districts", [])
	if list.has(district_id):
		return false
	list.append(district_id)
	prog["unlocked_districts"] = list
	SaveManager.profile["progression"] = prog
	SaveManager.save_profile()
	return true
