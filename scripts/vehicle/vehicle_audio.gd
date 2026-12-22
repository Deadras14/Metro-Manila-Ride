class_name VehicleAudio
extends Node3D
## Attachable vehicle audio rig. Owns an engine loop (idle/rev crossfade driven
## by speed), one-shots for horn/brake/collision and indicator ticking. All
## clips are Phase 1 procedural placeholders (see ASSET_INTEGRATION.md).

const SFX_DIR := "res://assets/audio/sfx"

var engine_idle: AudioStreamPlayer3D
var engine_rev: AudioStreamPlayer3D
var _horn: AudioStreamPlayer3D
var _brake: AudioStreamPlayer3D
var _collision: AudioStreamPlayer3D
var _door: AudioStreamPlayer3D
var _indicator: AudioStreamPlayer3D

var _vehicle: Node3D = null
var _last_indicator_on := false
var _tick_timer := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	engine_idle = _make_loop("engine_idle.wav", -14.0)
	engine_rev = _make_loop("engine_rev.wav", -40.0)
	_horn = _make_one_shot("horn.wav", -4.0)
	_brake = _make_one_shot("brake.wav", -10.0)
	_collision = _make_one_shot("collision.wav", -4.0)
	_door = _make_one_shot("door_close.wav", -8.0)
	_indicator = _make_one_shot("indicator_tick.wav", -12.0)


func attach(vehicle: Node3D) -> void:
	_vehicle = vehicle


func _make_loop(file: String, volume_db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = load(SFX_DIR.path_join(file))
	p.bus = "SFX"
	p.volume_db = volume_db
	p.unit_size = 24.0
	p.max_db = 0.0
	p.attenuation_filter_cutoff_hz = 8000.0
	add_child(p)
	p.play()
	return p


func _make_one_shot(file: String, volume_db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = load(SFX_DIR.path_join(file))
	p.bus = "SFX"
	p.volume_db = volume_db
	p.unit_size = 24.0
	add_child(p)
	return p


func _process(delta: float) -> void:
	if _vehicle == null or not is_instance_valid(_vehicle):
		return
	if not GameManager.is_playing() or GameManager.state != GameManager.State.PLAYING:
		engine_idle.stream_paused = true
		engine_rev.stream_paused = true
		return
	engine_idle.stream_paused = false
	engine_rev.stream_paused = false

	var speed_ratio := 0.0
	var braking := false
	if _vehicle.has_method("speed_ms") and _vehicle.has_method("speed_kph"):
		var ms := absf(float(_vehicle.call("speed_ms")))
		var max_ms := 41.0
		if "max_speed" in _vehicle:
			max_ms = maxf(float(_vehicle.get("max_speed")), 1.0)
		speed_ratio = clampf(ms / max_ms, 0.0, 1.0)
		braking = Input.is_action_pressed("brake") and ms > 8.0

	# Idle when still, rev rises with speed; crossfade between the two loops.
	engine_idle.volume_db = lerpf(-16.0, -34.0, speed_ratio)
	engine_rev.volume_db = lerpf(-40.0, -9.0, speed_ratio)
	engine_rev.pitch_scale = lerpf(0.85, 1.35, speed_ratio)

	if braking and not _brake.playing:
		_brake.play()

	# Indicator tick every 0.9s while an indicator is active.
	var ind_on := false
	if _vehicle.has_method("indicator_blink_on"):
		ind_on = bool(_vehicle.call("indicator_blink_on"))
	if ind_on and not _last_indicator_on:
		_tick_timer = 0.0
	if ind_on:
		_tick_timer -= delta
		if _tick_timer <= 0.0:
			_tick_timer = 0.9
			_indicator.play()
	_last_indicator_on = ind_on


func play_horn() -> void:
	if _horn != null and not _horn.playing:
		_horn.play()


func play_collision(intensity: float = 1.0) -> void:
	if _collision != null:
		_collision.volume_db = clampf(-4.0 - 10.0 * (1.0 - clampf(intensity, 0.1, 1.0)), -18.0, -2.0)
		_collision.play()


func play_door() -> void:
	if _door != null:
		_door.play()
