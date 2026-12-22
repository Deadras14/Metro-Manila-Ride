extends CharacterBody3D
## Arcade vehicle controller for the active VehicleData model. Keyboard (WASD /
## arrows) and touch actions feed the same InputMap actions. Handles fuel use,
## odometer and wear against MaintenanceManager, wheel spin, gear indicator,
## headlights, indicators, horn, collision and camera presets.
##
## Physics: custom kinematic character-body model (CharacterBody3D in FLOATING
## mode) rather than VehicleBody3D/VehicleWheel3D — see TECHNICAL_DECISIONS.md.
## It gives stable, tunable arcade handling on Jolt Physics, works with the
## streamed OSM road mesh (no closed track colliders required), and keeps
## mobile CPU cost low.

signal state_changed
signal collided(impact_speed: float)

const VISUAL_YAW_OFFSET := PI
const REVERSE_FRACTION := 0.32
const FUEL_L_PER_M := 0.0001
const WEAR_FLUSH_METERS := 20.0
const SAVE_EVERY_METERS := 160.0
const SUSPENSION_REST_DISTANCE := 0.54
const SUSPENSION_TRAVEL := 0.16
const SUSPENSION_RAY_UP := 0.30
const SUSPENSION_RAY_LENGTH := 0.90

enum Gear { PARK, REVERSE, NEUTRAL, DRIVE }

@export var vehicle_data: VehicleData = null

var vehicle_id: String = ""
var controls_enabled: bool = true
var max_speed: float = 41.0
var acceleration: float = 6.5
var handling: float = 1.0
var brake_power: float = 9.0

var headlights_on := false:
	set(v):
		if headlights_on != v:
			headlights_on = v
			state_changed.emit()
var indicator_left := false:
	set(v):
		if indicator_left != v:
			indicator_left = v
			if v:
				indicator_right = false
			state_changed.emit()
var indicator_right := false:
	set(v):
		if indicator_right != v:
			indicator_right = v
			if v:
				indicator_left = false
			state_changed.emit()

var _speed: float = 0.0
var _gear: Gear = Gear.PARK
var _yaw: float = 0.0
var _steer_smooth: float = 0.0
var _distance_accum: float = 0.0
var _unsaved_m: float = 0.0
var _visual: Node3D = null
var _wheels: Array[MeshInstance3D] = []
var _wheel_rest_positions: Array[Vector3] = []
var _wheel_rest_y: Array[float] = []
var _wheel_suspension_offsets: Array[float] = []
var _wheel_suspension_velocities: Array[float] = []
var _suspension_contacts := 0
var _wheel_spin := 0.0
var _headlight_l: OmniLight3D = null
var _headlight_r: OmniLight3D = null
var _initialized := false
var _horn_playing := false
var _indicator_blink := 0.0
var _collision_cooldown := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_layer = 2
	collision_mask = 1
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var data: VehicleData = vehicle_data if vehicle_data != null else VehicleManager.active_vehicle()
	vehicle_data = data
	if data != null:
		vehicle_id = String(data.id)
		var mass_kg := maxf(data.mass_kg, 500.0)
		var mass_response := sqrt(1250.0 / mass_kg)
		max_speed = clampf(VehicleManager.effective_stat(vehicle_id, "top_speed_kph") / 3.6, 18.0, 55.0)
		acceleration = clampf((1.8 + VehicleManager.effective_stat(vehicle_id, "acceleration") * 0.58) * mass_response, 2.5, 13.0)
		handling = clampf(VehicleManager.effective_stat(vehicle_id, "handling"), 0.5, 1.6)
		brake_power = clampf((6.0 + VehicleManager.effective_stat(vehicle_id, "braking") * 3.0) * sqrt(mass_response), 4.5, 17.0)
	global_position = WorldManager.spawn_position()
	_yaw = WorldManager.spawn_yaw()
	rotation.y = _yaw
	_build_visual(data)
	_build_collision()
	WorldManager.register_vehicle(self)
	_initialized = true


func _build_collision() -> void:
	# Scenes (base_vehicle.tscn / starter_sedan.tscn) already provide a shape;
	# fall back to a runtime box for script-instantiated vehicles.
	for child in get_children():
		if child is CollisionShape3D:
			return
	var col := CollisionShape3D.new()
	col.name = "VehicleCollision"
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 1.25, 2.55)
	col.shape = box
	col.position = Vector3(0.0, 0.65, 0.0)
	add_child(col)


func _build_visual(data: VehicleData) -> void:
	if data != null and data.model_scene != null:
		var instance := data.model_scene.instantiate() as Node3D
		if instance != null:
			instance.rotation.y = VISUAL_YAW_OFFSET
			instance.scale = Vector3.ONE * maxf(data.model_scale, 0.1)
			add_child(instance)
			_visual = instance
			_collect_wheels(instance)
			_attach_lights(instance)
			return
	# Fallback visual if the model scene failed to load.
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.8, 1.2, 4.2)
	body.mesh = box
	body.position.y = 0.7
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#3B82F6")
	mat.roughness = 0.4
	mat.metallic = 0.2
	body.material_override = mat
	add_child(body)
	_visual = body


func _collect_wheels(root: Node3D) -> void:
	_wheels.clear()
	_wheel_rest_positions.clear()
	_wheel_rest_y.clear()
	_wheel_suspension_offsets.clear()
	_wheel_suspension_velocities.clear()
	for name in ["wheel-front-left", "wheel-front-right", "wheel-back-left", "wheel-back-right"]:
		var w := root.find_child(name, true, false) as MeshInstance3D
		if w != null and w is MeshInstance3D:
			_wheels.append(w)
			_wheel_rest_positions.append(to_local(w.global_position))
			_wheel_rest_y.append(w.position.y)
			_wheel_suspension_offsets.append(0.0)
			_wheel_suspension_velocities.append(0.0)


func _update_suspension(delta: float) -> void:
	_suspension_contacts = 0
	if _wheels.is_empty() or not is_inside_tree():
		global_position.y = move_toward(global_position.y, 0.0, delta)
		return
	var space := get_world_3d().direct_space_state
	var offsets: Array[float] = []
	var excluded: Array[RID] = [get_rid()]
	var sum := 0.0
	for i in _wheels.size():
		var wheel := _wheels[i]
		var mount := global_transform * _wheel_rest_positions[i]
		var ray_origin := mount + Vector3.UP * SUSPENSION_RAY_UP
		var ray_end := ray_origin - Vector3.UP * SUSPENSION_RAY_LENGTH
		var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_end, 1, excluded)
		query.collide_with_areas = false
		var hit := space.intersect_ray(query)
		var offset := 0.0
		if not hit.is_empty():
			var distance := ray_origin.distance_to(hit["position"] as Vector3)
			offset = clampf(SUSPENSION_REST_DISTANCE - distance, -SUSPENSION_TRAVEL, SUSPENSION_TRAVEL)
			_suspension_contacts += 1
		# A damped spring moves the wheel toward its raycast target without a
		# hard snap when the surface height changes between streamed road pieces.
		var spring_accel := (offset - _wheel_suspension_offsets[i]) * 46.0 - _wheel_suspension_velocities[i] * 12.0
		_wheel_suspension_velocities[i] += spring_accel * delta
		_wheel_suspension_offsets[i] = clampf(_wheel_suspension_offsets[i] + _wheel_suspension_velocities[i] * delta, -SUSPENSION_TRAVEL, SUSPENSION_TRAVEL)
		var wheel_offset: float = _wheel_suspension_offsets[i]
		wheel.position.y = _wheel_rest_y[i] + wheel_offset
		offsets.append(wheel_offset)
		sum += wheel_offset
	var average := sum / float(offsets.size())
	global_position.y = move_toward(global_position.y, average * 0.28, delta * 0.7)
	if _visual != null and offsets.size() >= 4:
		var front := (offsets[0] + offsets[1]) * 0.5
		var rear := (offsets[2] + offsets[3]) * 0.5
		var pitch := clampf((rear - front) * 0.45, -0.08, 0.08)
		_visual.rotation.x = lerpf(_visual.rotation.x, pitch, clampf(delta * 8.0, 0.0, 1.0))


func _attach_lights(root: Node3D) -> void:
	_headlight_l = OmniLight3D.new()
	_headlight_l.omni_range = 14.0
	_headlight_l.light_energy = 0.0
	_headlight_l.light_color = Color(1.0, 0.95, 0.85)
	_headlight_l.position = Vector3(-0.55, 0.75, -1.25)
	_headlight_l.visible = true
	root.add_child(_headlight_l)
	_headlight_r = OmniLight3D.new()
	_headlight_r.omni_range = 14.0
	_headlight_r.light_energy = 0.0
	_headlight_r.light_color = Color(1.0, 0.95, 0.85)
	_headlight_r.position = Vector3(0.55, 0.75, -1.25)
	_headlight_r.visible = true
	root.add_child(_headlight_r)


func _physics_process(delta: float) -> void:
	if not GameManager.is_playing() or GameManager.state != GameManager.State.PLAYING:
		return
	var throttle := Input.get_action_strength("accelerate") if controls_enabled else 0.0
	var brake := Input.get_action_strength("brake") if controls_enabled else 0.0
	var steer := (Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left")) if controls_enabled else 0.0
	var handbrake := Input.is_action_pressed("handbrake") if controls_enabled else true
	if controls_enabled and Input.is_action_just_pressed("gear_neutral"):
		_gear = Gear.NEUTRAL
	if controls_enabled and Input.is_action_just_pressed("gear_park") and absf(_speed) < 0.4:
		_gear = Gear.PARK
		_speed = 0.0

	if throttle > 0.01:
		if _gear in [Gear.PARK, Gear.NEUTRAL] and absf(_speed) < 0.4:
			_gear = Gear.DRIVE
		if _gear in [Gear.PARK, Gear.NEUTRAL]:
			_speed = move_toward(_speed, 0.0, brake_power * delta)
		elif _gear == Gear.REVERSE and _speed < -0.4:
			_speed += brake_power * throttle * delta
			if _speed >= -0.4:
				_gear = Gear.DRIVE
		else:
			if _gear == Gear.REVERSE:
				_gear = Gear.DRIVE
			_speed += acceleration * throttle * delta
	elif brake > 0.01:
		if _gear == Gear.PARK:
			_speed = move_toward(_speed, 0.0, brake_power * delta)
		elif _gear == Gear.NEUTRAL:
			_speed = move_toward(_speed, 0.0, brake_power * delta)
		elif _speed > 0.4:
			_speed -= brake_power * brake * delta
		elif _gear == Gear.REVERSE:
			_speed -= acceleration * 0.55 * brake * delta
		elif _speed < -0.4:
			_speed += brake_power * brake * delta
		else:
			_gear = Gear.REVERSE
			_speed -= acceleration * 0.55 * brake * delta
	else:
		_speed = move_toward(_speed, 0.0, (1.6 + absf(_speed) * 0.14) * delta)
	if handbrake:
		_speed = move_toward(_speed, 0.0, brake_power * 1.5 * delta)

	var max_reverse := -max_speed * REVERSE_FRACTION
	if _speed > max_speed:
		_speed = move_toward(_speed, max_speed, 7.0 * delta)
	if _speed < max_reverse:
		_speed = move_toward(_speed, max_reverse, 7.0 * delta)

	_steer_smooth = lerpf(_steer_smooth, steer, clampf(delta * 7.5, 0.0, 1.0))
	var speed_ratio := clampf(absf(_speed) / max_speed, 0.0, 1.0)
	var speed_grip := clampf(absf(_speed) / 4.5, 0.0, 1.0)
	var tire_grip := lerpf(0.55, 1.0, MaintenanceManager.component_health(vehicle_id, "tire_health") / 100.0)
	var high_speed_damp := lerpf(1.0, 0.42, speed_ratio)
	var turn_rate := 2.05 * handling * speed_grip * tire_grip * high_speed_damp
	if handbrake:
		turn_rate *= 1.35
	var direction_sign := 1.0 if _speed >= 0.0 else -1.0
	_yaw -= _steer_smooth * turn_rate * delta * direction_sign
	_yaw = wrapf(_yaw, -PI, PI)
	rotation.y = _yaw

	var forward := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	velocity = forward * _speed
	velocity.y = 0.0
	move_and_slide()
	_update_suspension(delta)
	if _collision_cooldown > 0.0:
		_collision_cooldown -= delta
	# Solid collision with world geometry (static layer 1).
	if get_slide_collision_count() > 0 and absf(_speed) > 0.8:
		var impact := absf(_speed)
		if impact > 1.5 and _collision_cooldown <= 0.0:
			_collision_cooldown = 0.7
			AudioManager.play_ui("collision", clampf(-3.0 - impact * 0.35, -16.0, -1.0))
			collided.emit(impact)
			_flush_distance(false)
		_speed = -_speed * 0.12

	# Wheel spin + front wheel steer visual.
	if not _wheels.is_empty():
		var radius := 0.3
		if vehicle_data != null:
			radius = maxf(vehicle_data.wheel_radius_m, 0.15)
		_wheel_spin += (_speed / radius) * delta
		for i in _wheels.size():
			var w := _wheels[i]
			w.rotation.x = _wheel_spin
			if i < 2:
				w.rotation.y = _steer_smooth * 0.42

	if _visual != null and is_instance_valid(_visual):
		var target_roll := -_steer_smooth * speed_ratio * 0.05
		_visual.rotation.z = lerpf(_visual.rotation.z, target_roll, clampf(delta * 6.0, 0.0, 1.0))

	# Aux controls: headlights / indicators / horn.
	if controls_enabled:
		if Input.is_action_just_pressed("headlights"):
			headlights_on = not headlights_on
			AudioManager.play_ui("click", -10.0)
		if Input.is_action_just_pressed("indicator_left"):
			if indicator_left:
				indicator_left = false
			else:
				indicator_left = true
			AudioManager.play_ui("click", -10.0)
		if Input.is_action_just_pressed("indicator_right"):
			if indicator_right:
				indicator_right = false
			else:
				indicator_right = true
			AudioManager.play_ui("click", -10.0)
		var horn := Input.is_action_pressed("horn")
		if horn and not _horn_playing:
			_horn_playing = true
			AudioManager.play_ui("horn", -5.0)
		elif not horn:
			_horn_playing = false

	_apply_lights(delta)

	var travelled := absf(_speed) * delta
	if travelled > 0.0:
		_distance_accum += travelled
		_unsaved_m += travelled
		if _distance_accum >= WEAR_FLUSH_METERS:
			_flush_distance(false)


func _apply_lights(delta: float) -> void:
	var energy := 1.4 if headlights_on else 0.0
	if _headlight_l != null:
		_headlight_l.light_energy = lerpf(_headlight_l.light_energy, energy, 6.0 * delta)
	if _headlight_r != null:
		_headlight_r.light_energy = lerpf(_headlight_r.light_energy, energy, 6.0 * delta)
	if indicator_left or indicator_right:
		_indicator_blink = fmod(_indicator_blink + delta, 0.9)
	else:
		_indicator_blink = 0.0


func indicator_blink_on() -> bool:
	return (indicator_left or indicator_right) and _indicator_blink < 0.45


func gear() -> int:
	return _gear


func suspension_contact_count() -> int:
	return _suspension_contacts


func select_park() -> bool:
	if absf(_speed) >= 0.4:
		return false
	_gear = Gear.PARK
	_speed = 0.0
	return true


func gear_label() -> String:
	match gear():
		Gear.DRIVE:
			return "D"
		Gear.REVERSE:
			return "R"
		Gear.NEUTRAL:
			return "N"
	return "P"


func _flush_distance(save_now: bool) -> void:
	if _distance_accum <= 0.0 or vehicle_id.is_empty():
		return
	var d := _distance_accum
	_distance_accum = 0.0
	MaintenanceManager.apply_wear(vehicle_id, d)
	MaintenanceManager.consume_fuel(vehicle_id, d * FUEL_L_PER_M)
	if save_now or _unsaved_m >= SAVE_EVERY_METERS:
		_unsaved_m = 0.0
		if MapManager.has_world():
			SaveManager.update_world_checkpoint(MapManager.active_district_id, pos2d(), _yaw, Vector2.ZERO, false, false)
		SaveManager.save_profile()


func flush_wear() -> void:
	_flush_distance(true)


func speed_kph() -> float:
	if not _initialized:
		return 0.0
	return _speed * 3.6


func speed_ms() -> float:
	return _speed if _initialized else 0.0


func heading() -> float:
	return _yaw


func pos2d() -> Vector2:
	return Vector2(global_position.x, global_position.z)


func forward_dir_2d() -> Vector2:
	return Vector2(-sin(_yaw), -cos(_yaw))


func get_vehicle_data() -> VehicleData:
	if vehicle_data != null:
		return vehicle_data
	return VehicleManager.get_vehicle(vehicle_id)


func _exit_tree() -> void:
	if _initialized and _distance_accum > 0.0:
		_flush_distance(true)
