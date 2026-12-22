extends Camera3D
## Smooth third-person chase camera with driving and walking modes, three
## distance presets (near / normal / far), speed-reactive FOV and optional
## subtle shake. Pulls in automatically when geometry would block the view.

const PRESETS := [
	{"distance": 4.8, "height": 1.9, "look_height": 1.15, "look_ahead": 1.5},
	{"distance": 7.2, "height": 3.0, "look_height": 1.3, "look_ahead": 2.0},
	{"distance": 10.5, "height": 4.2, "look_height": 1.5, "look_ahead": 2.6},
]

var target: Node3D = null
var preset_index: int = 1
var walk_mode: bool = false:
	set(v):
		if walk_mode != v:
			walk_mode = v
			snap_now()
var base_fov: float = 64.0
var max_fov: float = 72.0
var smooth: float = 5.5
var collision_mask := 1

var _shake_time: float = 0.0
var _yaw: float = 0.0
var _orbiting := false


func _ready() -> void:
	fov = base_fov
	near = 0.15
	far = 1800.0
	current = true
	set_process(true)
	if target != null:
		snap_now()


func cycle_preset() -> void:
	preset_index = (preset_index + 1) % PRESETS.size()


func current_preset() -> Dictionary:
	return PRESETS[preset_index]


func snap_now() -> void:
	if target == null or not is_instance_valid(target):
		return
	global_position = _desired_position()
	_aim_at_target()


func _desired_position() -> Vector3:
	var b := target.global_transform.basis
	var p := current_preset()
	var dist: float = p["distance"]
	var h: float = p["height"]
	if walk_mode:
		dist *= 0.62
		h *= 0.75
	var pos := target.global_position + b.z * dist + Vector3.UP * h
	# Camera collision: pull the camera toward the target until the line of
	# sight is clear, instead of letting buildings occlude the vehicle.
	var from := target.global_position + Vector3.UP * 1.2
	var space := get_world_3d().direct_space_state
	if space != null:
		var query := PhysicsRayQueryParameters3D.create(from, pos, collision_mask)
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			var safe := from.lerp(pos, 0.98)
			var d := from.distance_to(hit["position"])
			var dir := (pos - from).normalized()
			pos = from + dir * maxf(d - 0.4, 0.6)
	return pos


func _aim_at_target() -> void:
	var p := current_preset()
	var look_h: float = p["look_height"]
	var ahead: float = p["look_ahead"]
	if walk_mode:
		look_h *= 0.9
	var forward := -target.global_transform.basis.z
	var look_point := target.global_position + Vector3.UP * look_h + forward * ahead
	if look_point.distance_to(global_position) > 0.05:
		look_at(look_point, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera"):
		cycle_preset()
		AudioManager.play_ui("click", -12.0)


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	if not GameManager.is_playing() or GameManager.state != GameManager.State.PLAYING:
		return
	var desired := _desired_position()
	var t := 1.0 - exp(-smooth * delta)
	global_position = global_position.lerp(desired, t)
	_aim_at_target()

	var speed_ratio := 0.0
	if target.has_method("speed_ms") and target.has_method("speed_kph"):
		var max_speed := 41.0
		if "max_speed" in target:
			max_speed = float(target.get("max_speed"))
		speed_ratio = clampf(absf(float(target.call("speed_ms"))) / maxf(max_speed, 1.0), 0.0, 1.0)
	fov = lerpf(fov, lerpf(base_fov, max_fov, speed_ratio), 1.0 - exp(-3.0 * delta))

	if SettingsManager.get_value("camera_shake", false) and speed_ratio > 0.25 and not walk_mode:
		_shake_time += delta * (14.0 + speed_ratio * 20.0)
		var amplitude := 0.012 + speed_ratio * 0.02
		h_offset = sin(_shake_time) * amplitude
		v_offset = cos(_shake_time * 1.37) * amplitude
	else:
		h_offset = 0.0
		v_offset = 0.0
