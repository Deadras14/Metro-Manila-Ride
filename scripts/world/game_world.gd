extends Node3D
## Runtime scene for driving in the streamed city. Creates the player vehicle,
## chase camera, player character, vehicle audio rig, HUD, and projects the
## active booking's guidance route onto the road network as a ribbon.

const STARTER_VEHICLE_SCENE := preload("res://scripts/vehicle/starter_sedan.tscn")
const ChaseCameraScript := preload("res://scripts/world/chase_camera.gd")
const HudScript := preload("res://scripts/ui/hud.gd")
const PlayerCharacterScript := preload("res://scripts/player/player_character.gd")
const VehicleAudioScript := preload("res://scripts/vehicle/vehicle_audio.gd")

const ROUTE_Y := 0.115
const ROUTE_HALF_WIDTH := 2.4

var car: Node3D = null
var camera_node: Camera3D = null
var hud: CanvasLayer = null
var player: Node = null
var vehicle_audio: Node3D = null

var _route_mesh: MeshInstance3D = null
var _route_material: StandardMaterial3D = null
var _in_vehicle := false
var _interact_was_pressed := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	MaterialLibrary.preload_all()

	if not WorldManager.is_active():
		WorldManager.prepare_world(GameManager.current_district_id)
		if GameManager.state == GameManager.State.MENU:
			GameManager._set_state(GameManager.State.PLAYING)

	# Create the drivable vehicle from the reusable StarterSedan scene. If the
	# profile's active vehicle differs (future garage), override its data.
	car = STARTER_VEHICLE_SCENE.instantiate() as Node3D
	car.name = "PlayerVehicle"
	car.controls_enabled = false
	var active_data := VehicleManager.active_vehicle()
	var scene_data: Variant = car.get("vehicle_data")
	if active_data != null and scene_data is VehicleData and String((scene_data as VehicleData).id) != String(active_data.id):
		car.set("vehicle_data", active_data)
	add_child(car)

	# Create the player character (outside vehicle, beside driver door).
	player = PlayerCharacter.new()
	player.name = "Player"
	add_child(player)
	player.global_position = car.global_position + car.global_transform.basis.x * 2.2
	if WorldManager.has_resume_player_position():
		var saved_player_pos := WorldManager.resume_player_position()
		var on_foot_road := NavigationManager.nearest_edge(saved_player_pos, 20.0)
		if not on_foot_road.is_empty():
			player.global_position = Vector3(saved_player_pos.x, 0.0, saved_player_pos.y)
	player.global_position.y = 0.0
	player.rotation.y = car.rotation.y
	player.update_vehicle_reference(car)

	# Vehicle audio rig follows the car.
	vehicle_audio = VehicleAudioScript.new()
	vehicle_audio.name = "VehicleAudio"
	add_child(vehicle_audio)
	vehicle_audio.attach(car)

	camera_node = Camera3D.new()
	camera_node.name = "ChaseCamera"
	camera_node.set_script(ChaseCameraScript)
	add_child(camera_node)
	camera_node.target = player
	camera_node.walk_mode = true
	camera_node.snap_now()

	hud = CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(HudScript)
	add_child(hud)

	UIManager.theme_changed.connect(_on_theme_changed)
	BookingManager.booking_created.connect(_on_booking_changed)
	BookingManager.booking_state_changed.connect(_on_booking_changed)
	BookingManager.booking_cancelled.connect(_on_booking_cleared)
	BookingManager.booking_completed.connect(_on_booking_completed)
	_update_route_mesh()
	_bind_player_signals()


func save_checkpoint() -> bool:
	if car == null or not is_instance_valid(car) or not MapManager.has_world():
		return false
	if car.has_method("flush_wear"):
		car.call("flush_wear")
	var player_on_foot := player is PlayerCharacter and is_instance_valid(player) and not (player as PlayerCharacter).is_in_vehicle()
	var player_position := Vector2.ZERO
	if player_on_foot:
		var player_3d_pos: Vector3 = player.global_position
		player_position = Vector2(player_3d_pos.x, player_3d_pos.z)
	return SaveManager.update_world_checkpoint(MapManager.active_district_id,
		Vector2(car.global_position.x, car.global_position.z), car.rotation.y,
		player_position, player_on_foot)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_checkpoint()


func _physics_process(_delta: float) -> void:
	# Single owner of enter/exit transitions. A manual rising-edge detector on
	# the shared "interact" action works for keyboard, gamepad and virtual
	# touch buttons alike and guarantees one toggle per press.
	var pressed := Input.is_action_pressed("interact")
	var just_pressed := pressed and not _interact_was_pressed
	_interact_was_pressed = pressed
	if not just_pressed or GameManager.state != GameManager.State.PLAYING:
		return
	if _in_vehicle:
		_exit_vehicle()
	elif player is PlayerCharacter and (player as PlayerCharacter).near_vehicle():
		(player as PlayerCharacter).enter_vehicle()


func _exit_vehicle() -> void:
	if player == null or not is_instance_valid(player):
		return
	# Only allow exit at a near-stop for safety.
	if car != null and car.has_method("speed_ms") and absf(float(car.call("speed_ms"))) > 2.0:
		UIManager.show_toast("Slow down before getting out.", "warning", 2.0)
		return
	if vehicle_audio != null:
		vehicle_audio.play_door()
	(player as PlayerCharacter).exit_vehicle()


func _on_vehicle_entered(_data: VehicleData) -> void:
	_in_vehicle = true
	if car != null:
		car.controls_enabled = true
	if player != null and is_instance_valid(player):
		(player as PlayerCharacter).set_physics_active(false)
	if camera_node != null:
		camera_node.target = car
		camera_node.walk_mode = false
		camera_node.snap_now()
	if vehicle_audio != null:
		vehicle_audio.play_door()


func _on_vehicle_exited() -> void:
	_in_vehicle = false
	if car != null:
		car.controls_enabled = false
		if car.has_method("select_park"):
			car.call("select_park")
	if player != null and is_instance_valid(player):
		(player as PlayerCharacter).set_physics_active(true)
	if camera_node != null:
		camera_node.target = player
		camera_node.walk_mode = true
		camera_node.snap_now()
	if vehicle_audio != null:
		vehicle_audio.play_door()


func _bind_player_signals() -> void:
	if player != null and is_instance_valid(player):
		(player as PlayerCharacter).entered_vehicle.connect(_on_vehicle_entered)
		(player as PlayerCharacter).exited_vehicle.connect(_on_vehicle_exited)


func _on_booking_changed(_booking: BookingData) -> void:
	_update_route_mesh()


func _on_booking_cleared(_booking: BookingData) -> void:
	_update_route_mesh()


func _on_booking_completed(_booking: BookingData, _summary: Dictionary) -> void:
	_update_route_mesh()


func _update_route_mesh() -> void:
	if _route_mesh == null:
		_route_mesh = MeshInstance3D.new()
		_route_mesh.name = "GuidanceRoute"
		_route_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_route_material = StandardMaterial3D.new()
		_route_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_route_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_route_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_route_material.albedo_color = Color(0.35, 0.62, 1.0, 0.78)
		_route_mesh.material_override = _route_material
		add_child(_route_mesh)
	_route_material.albedo_color = Color(0.35, 0.62, 1.0, 0.8) if UIManager.dark() else Color(0.145, 0.388, 0.922, 0.8)
	var pts := BookingManager.guidance_points()
	if pts.size() < 2:
		_route_mesh.visible = false
		_route_mesh.mesh = null
		return
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(pts.size() - 1):
		var a := Vector3(pts[i].x, ROUTE_Y, pts[i].y)
		var b := Vector3(pts[i + 1].x, ROUTE_Y, pts[i + 1].y)
		var d := b - a
		if d.length() < 0.08:
			continue
		var side := Vector3(-d.z, 0.0, d.x).normalized() * ROUTE_HALF_WIDTH
		var v0 := a - side
		var v1 := a + side
		var v2 := b + side
		var v3 := b - side
		mesh.surface_add_vertex(v0)
		mesh.surface_add_vertex(v1)
		mesh.surface_add_vertex(v2)
		mesh.surface_add_vertex(v0)
		mesh.surface_add_vertex(v2)
		mesh.surface_add_vertex(v3)
	mesh.surface_end()
	_route_mesh.mesh = mesh
	_route_mesh.visible = true


func _on_theme_changed(_theme: Theme) -> void:
	if _route_material != null:
		_route_material.albedo_color = Color(0.35, 0.62, 1.0, 0.8) if UIManager.dark() else Color(0.145, 0.388, 0.922, 0.8)
