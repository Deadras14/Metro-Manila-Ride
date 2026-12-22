extends Node
## Persists user preferences (theme, quality, audio, controls) separately from
## the career save so settings survive profile resets.

signal settings_changed(key: String, value: Variant)
signal theme_changed(dark: bool)

const SETTINGS_PATH := "user://settings.cfg"
const SECTION := "settings"

const THEME_DARK := "dark"
const THEME_LIGHT := "light"
const THEME_SYSTEM := "system"

const QUALITY_LOW := "low"
const QUALITY_MEDIUM := "medium"
const QUALITY_HIGH := "high"

var _config := ConfigFile.new()
var _values: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_values = _defaults()
	_load()
	_apply_runtime()


func _defaults() -> Dictionary:
	return {
		"theme": THEME_LIGHT,
		"district": "manila_core",
		"quality": QUALITY_MEDIUM,
		"master_volume": 0.9,
		"music_volume": 0.7,
		"sfx_volume": 0.9,
		"touch_controls": true,
		"touch_always_show": false,
		"camera_shake": false,
		"show_guidance": true,
		"steering_mode": "buttons",
	}


func _load() -> void:
	var err := _config.load(SETTINGS_PATH)
	if err != OK:
		return
	for key in _values.keys():
		if _config.has_section_key(SECTION, key):
			var val: Variant = _config.get_value(SECTION, key)
			if typeof(val) == typeof(_values[key]):
				_values[key] = val


func _save() -> void:
	for key in _values.keys():
		_config.set_value(SECTION, key, _values[key])
	_config.save(SETTINGS_PATH)


func get_value(key: String, fallback: Variant = null) -> Variant:
	if _values.has(key):
		return _values[key]
	return fallback


func set_value(key: String, value: Variant) -> void:
	if not _values.has(key):
		return
	if _values[key] == value:
		return
	_values[key] = value
	_save()
	_apply_runtime()
	settings_changed.emit(key, value)
	if key == "theme":
		theme_changed.emit(is_dark())


func is_dark() -> bool:
	var pref: String = str(_values.get("theme", THEME_DARK))
	if pref == THEME_SYSTEM:
		return DisplayServer.is_dark_mode()
	return pref != THEME_LIGHT


func quality() -> String:
	return str(_values.get("quality", QUALITY_MEDIUM))


func touch_controls_enabled() -> bool:
	return bool(_values.get("touch_controls", true))


func _apply_runtime() -> void:
	var master := float(_values.get("master_volume", 0.9))
	var music := float(_values.get("music_volume", 0.7))
	var sfx := float(_values.get("sfx_volume", 0.9))
	_apply_bus("Master", master)
	_apply_bus("Music", music)
	_apply_bus("SFX", sfx)


func _apply_bus(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	if linear > 0.001:
		AudioServer.set_bus_volume_db(idx, linear_to_db(linear))


func streaming_radius() -> int:
	match quality():
		QUALITY_LOW:
			return 2
		QUALITY_HIGH:
			return 4
		_:
			return 3
