extends Node
## Audio bus setup and shared sound routing. UI and one-shot SFX (horn, indicator
## tick, door, collision, brake) play through pooled players; the 3D engine
## loop lives in scripts/vehicle/vehicle_audio.gd. Clips are Phase 1 procedural
## placeholders under res://assets/audio/sfx/.

const BUSES := ["Music", "SFX", "UI"]
const SFX_DIR := "res://assets/audio/sfx"
const BUILTIN_SOUNDS := {
	"click": "indicator_tick.wav",
	"horn": "horn.wav",
	"indicator": "indicator_tick.wav",
	"door_open": "door_open.wav",
	"door_close": "door_close.wav",
	"collision": "collision.wav",
	"brake": "brake.wav",
}

var _ui_sounds: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	if SettingsManager.has_signal("settings_changed"):
		SettingsManager.settings_changed.connect(_on_setting_changed)
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX" if i >= 4 else "UI"
		add_child(p)
		_players.append(p)
	_register_builtin_sounds()


func _register_builtin_sounds() -> void:
	for sound_name in BUILTIN_SOUNDS.keys():
		var path: String = SFX_DIR.path_join(BUILTIN_SOUNDS[sound_name])
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream != null:
				register_ui_sound(sound_name, stream)


func _ensure_buses() -> void:
	for bus_name in BUSES:
		if AudioServer.get_bus_index(bus_name) < 0:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func _on_setting_changed(_key: String, _value: Variant) -> void:
	# SettingsManager applies bus volumes directly; kept for future audio tweaks.
	pass


func register_ui_sound(sound_name: String, stream: AudioStream) -> void:
	_ui_sounds[sound_name] = stream


func play_ui(sound_name: String = "click", volume_db: float = -6.0) -> void:
	if not _ui_sounds.has(sound_name):
		return
	var stream: AudioStream = _ui_sounds[sound_name]
	if stream == null or _players.is_empty():
		return
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.play()


func has_ui_sound(sound_name: String) -> bool:
	return _ui_sounds.has(sound_name)
