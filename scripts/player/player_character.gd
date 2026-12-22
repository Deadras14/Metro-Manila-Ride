class_name PlayerCharacter
extends CharacterBody3D
## Third-person on-foot player character. Walks and runs on the streamed city
## ground, smoothly rotates toward the movement direction, and handles
## proximity-based vehicle entry/exit via the "interact" action. Emits
## signals the HUD hooks for the interaction prompt and animation state.

signal entered_vehicle(data: VehicleData)
signal exited_vehicle
signal prompt_changed(visible: bool, text: String)

const WALK_SPEED := 4.2
const RUN_SPEED := 7.4
const ACCELERATION := 12.0
const INTERACT_RANGE := 3.6
const CHARACTER_MODEL := "res://assets/quaternius/universal_base_characters/Universal Base Characters[Standard]/Base Characters/Godot - UE/Superhero_Male_FullBody.gltf"

var _vehicle: Node3D = null
var _visual: Node3D = null
var _skeleton: Skeleton3D = null
var _bone_idx: Dictionary = {}
var _bone_rest: Dictionary = {}
var _enabled := true
var _moving := false
var _bob_time := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	# World geometry is layer 1; the vehicle is layer 2.
	collision_layer = 4
	collision_mask = 3
	_build_visual()
	_build_collision()


func _build_collision() -> void:
	var col := CollisionShape3D.new()
	col.name = "PlayerCollision"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.7
	col.shape = cap
	col.position = Vector3(0.0, 0.85, 0.0)
	add_child(col)


func _build_visual() -> void:
	# Try the supplied Quaternius base character; fall back to a simple capsule.
	var packed: PackedScene = load(CHARACTER_MODEL) if ResourceLoader.exists(CHARACTER_MODEL) else null
	if packed != null:
		var instance := packed.instantiate() as Node3D
		if instance != null:
			instance.rotation.y = PI  # Model faces +Z; Godot forward is -Z.
			_visual = instance
			add_child(instance)
			_setup_skeleton(instance)
			return
	_build_fallback_visual()


func _setup_skeleton(root: Node) -> void:
	_skeleton = root.find_child("Skeleton3D", true, false) as Skeleton3D
	if _skeleton == null:
		return
	for bone_name in ["upperarm_l", "upperarm_r", "thigh_l", "thigh_r"]:
		var idx := _skeleton.find_bone(bone_name)
		if idx >= 0:
			_bone_idx[bone_name] = idx
			_bone_rest[bone_name] = _skeleton.get_bone_pose_rotation(idx)
	_apply_procedural_pose(0.0, false)


func _apply_procedural_pose(swing: float, is_running: bool) -> void:
	if _skeleton == null or _bone_idx.is_empty():
		return
	var amp := 0.42 if is_running else 0.25
	if _bone_idx.has("upperarm_l"):
		var q: Quaternion = _bone_rest["upperarm_l"]
		# Drop arm from T-pose down beside torso, plus subtle walk swing.
		var drop := Quaternion(Vector3.FORWARD, -1.18) * Quaternion(Vector3.RIGHT, swing * amp)
		_skeleton.set_bone_pose_rotation(_bone_idx["upperarm_l"], q * drop)
	if _bone_idx.has("upperarm_r"):
		var q2: Quaternion = _bone_rest["upperarm_r"]
		var drop2 := Quaternion(Vector3.FORWARD, 1.18) * Quaternion(Vector3.RIGHT, -swing * amp)
		_skeleton.set_bone_pose_rotation(_bone_idx["upperarm_r"], q2 * drop2)
	if _bone_idx.has("thigh_l"):
		var qt: Quaternion = _bone_rest["thigh_l"]
		_skeleton.set_bone_pose_rotation(_bone_idx["thigh_l"], qt * Quaternion(Vector3.RIGHT, -swing * amp * 0.9))
	if _bone_idx.has("thigh_r"):
		var qt2: Quaternion = _bone_rest["thigh_r"]
		_skeleton.set_bone_pose_rotation(_bone_idx["thigh_r"], qt2 * Quaternion(Vector3.RIGHT, swing * amp * 0.9))


func _build_fallback_visual() -> void:
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.24
	cap.height = 1.7
	body.mesh = cap
	body.position.y = 0.85
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#2F6FED")
	mat.roughness = 0.65
	body.material_override = mat
	add_child(body)
	_visual = body


func update_vehicle_reference(vehicle: Node3D) -> void:
	_vehicle = vehicle


func set_physics_active(active: bool) -> void:
	_enabled = active
	if not active:
		velocity = Vector3.ZERO
		_moving = false
		prompt_changed.emit(false, "")


func is_in_vehicle() -> bool:
	return _vehicle != null and is_instance_valid(_vehicle) and _enabled == false


func near_vehicle() -> bool:
	return _vehicle != null and is_instance_valid(_vehicle) and _flat_distance_to(_vehicle) <= INTERACT_RANGE


func _flat_distance_to(n: Node3D) -> float:
	var d := n.global_position - global_position
	d.y = 0.0
	return d.length()


func _physics_process(delta: float) -> void:
	if not _enabled:
		return
	if not GameManager.is_playing() or GameManager.state != GameManager.State.PLAYING:
		return

	var input_dir := Vector2(
		Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left"),
		Input.get_action_strength("brake") - Input.get_action_strength("accelerate")
	)
	var running := Input.is_action_pressed("handbrake")
	var target_speed := RUN_SPEED if running else WALK_SPEED

	_moving = input_dir.length() > 0.05
	if _moving:
		var move_dir := Vector3(input_dir.x, 0.0, input_dir.y).normalized()
		velocity.x = move_dir.x * target_speed
		velocity.z = move_dir.z * target_speed
		var target_yaw := atan2(-move_dir.x, -move_dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 10.0, 0.0, 1.0))
	else:
		velocity.x = move_toward(velocity.x, 0.0, ACCELERATION * delta)
		velocity.z = move_toward(velocity.z, 0.0, ACCELERATION * delta)

	if not is_on_floor():
		velocity.y -= 14.0 * delta
	else:
		velocity.y = 0.0

	move_and_slide()
	if is_on_floor():
		global_position.y = 0.0

	# Walk-cycle bob and procedural arm/leg swing; settles when idle.
	if _visual != null and is_instance_valid(_visual):
		if _moving:
			_bob_time += delta * (9.0 if running else 6.5)
			var bob_amount := 0.045 if running else 0.03
			_visual.position.y = sin(_bob_time) * bob_amount
			_visual.rotation.x = sin(_bob_time * 0.5) * 0.04
			_apply_procedural_pose(sin(_bob_time * 0.5), running)
		else:
			_visual.position.y = lerpf(_visual.position.y, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			_visual.rotation.x = lerpf(_visual.rotation.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			_apply_procedural_pose(0.0, false)

	# Interaction prompt. Enter/exit transitions are owned by GameWorld so the
	# "interact" action is handled exactly once (keyboard, gamepad or touch).
	var can_enter := near_vehicle()
	prompt_changed.emit(can_enter, "E — Enter vehicle" if can_enter else "")


func enter_vehicle() -> void:
	if _vehicle == null or not is_instance_valid(_vehicle):
		return
	if not _enabled:
		return
	var data: VehicleData = null
	if _vehicle.has_method("get_vehicle_data"):
		data = _vehicle.call("get_vehicle_data")
	elif "vehicle_data" in _vehicle:
		data = _vehicle.get("vehicle_data")
	if _visual != null:
		_visual.visible = false
	set_physics_active(false)
	entered_vehicle.emit(data)


func exit_vehicle() -> void:
	if _vehicle != null and is_instance_valid(_vehicle):
		var forward: Vector3 = _vehicle.global_transform.basis.z
		var side := _vehicle.global_transform.basis.x
		# Choose the side away from the streamed geometry risk; place beside
		# the driver's door, slightly behind the cabin.
		global_position = _vehicle.global_position - forward * 0.2 + side * 2.1
		global_position.y = 0.0
		rotation.y = atan2(-forward.x, -forward.z)
	if _visual != null:
		_visual.visible = true
		_visual.position.y = 0.0
	set_physics_active(true)
	exited_vehicle.emit()
