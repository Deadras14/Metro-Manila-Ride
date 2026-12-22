extends Node
## Owns the streamed 3D world: environment, sun, ground plane, the map chunk
## container and the spawn point chosen from the navigation graph. Works with
## MapManager (visual streaming), NavigationManager (graph/POI) and the active
## player vehicle.

signal world_prepared(district_id: String)
signal world_cleared
signal vehicle_registered(vehicle: Node3D)

const SKY_TOP := Color("#0C1A33")
const SKY_HORIZON := Color("#54739F")
const GROUND_HORIZON := Color("#243247")
const SUN_COLOR := Color("#FFE8C4")

var world_root: Node3D = null
var environment: Environment = null
var sun: DirectionalLight3D = null
var vehicle = null

var _spawn_local := Vector2.ZERO
var _spawn_yaw := 0.0
var _resume_player_position := Vector2.ZERO
var _resume_player_on_foot := false
var _active := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func is_active() -> bool:
	return _active and world_root != null


func prepare_world(district_id: String) -> bool:
	clear_world()
	if not NavigationManager.load_district(district_id):
		return false
	if not MapManager.load_district(district_id):
		NavigationManager.unload()
		return false
	world_root = Node3D.new()
	world_root.name = "StreamedWorld"
	add_child(world_root)
	_build_environment()
	_build_ground()
	MapManager.set_container(world_root)
	_compute_spawn()
	MapManager.set_focus(_spawn_local)
	_active = true
	world_prepared.emit(district_id)
	return true


func clear_world() -> void:
	if _active or world_root != null:
		MapManager.clear_world()
		NavigationManager.unload()
	if world_root != null and is_instance_valid(world_root):
		world_root.queue_free()
	world_root = null
	environment = null
	sun = null
	vehicle = null
	_active = false
	MapManager.set_container(null)
	world_cleared.emit()


func _compute_spawn() -> void:
	_spawn_local = MapManager.district_center()
	_spawn_yaw = 0.0
	_resume_player_position = Vector2.ZERO
	_resume_player_on_foot = false
	if not NavigationManager.has_graph():
		return
	var idx := NavigationManager.nearest_node(_spawn_local, 2500.0)
	if idx < 0:
		return
	_spawn_local = NavigationManager.nodes[idx]
	for enc in NavigationManager.outgoing[idx]:
		var edge_idx: int = int(enc) if int(enc) >= 0 else -int(enc) - 1
		if edge_idx < 0 or edge_idx >= NavigationManager.edges.size():
			continue
		var e: Dictionary = NavigationManager.edges[edge_idx]
		var pts: Array = e.get("pts", [])
		if pts.size() < 2:
			continue
		var p0 := Vector2(float(pts[0][0]), float(pts[0][1]))
		var p1 := Vector2(float(pts[1][0]), float(pts[1][1]))
		var dir := p1 - p0
		if dir.length() < 0.5:
			continue
		dir = dir.normalized()
		# Vehicle forward is (-sin(yaw), -cos(yaw)) in local (x, z).
		_spawn_yaw = atan2(-dir.x, -dir.y)
		break
	# Restore the last saved car location only when it remains on a road in this
	# loaded district. Old or off-map save data falls back to the safe graph spawn.
	var checkpoint := SaveManager.world_checkpoint(MapManager.active_district_id)
	var saved_position: Variant = checkpoint.get("vehicle_position", [])
	if saved_position is Array and saved_position.size() >= 2:
		var candidate := Vector2(float(saved_position[0]), float(saved_position[1]))
		var road_hit := NavigationManager.nearest_edge(candidate, 35.0)
		if not road_hit.is_empty() and float(road_hit.get("distance", INF)) <= 35.0:
			_spawn_local = candidate
			_spawn_yaw = float(checkpoint.get("vehicle_yaw", _spawn_yaw))
			var saved_player: Variant = checkpoint.get("player_position", [])
			if bool(checkpoint.get("player_on_foot", false)) and saved_player is Array and saved_player.size() >= 2:
				_resume_player_position = Vector2(float(saved_player[0]), float(saved_player[1]))
				_resume_player_on_foot = true


func spawn_position2d() -> Vector2:
	return _spawn_local


func spawn_position() -> Vector3:
	return Vector3(_spawn_local.x, 0.0, _spawn_local.y)


func spawn_yaw() -> float:
	return _spawn_yaw


func has_resume_player_position() -> bool:
	return _resume_player_on_foot


func resume_player_position() -> Vector2:
	return _resume_player_position


func register_vehicle(vehicle_node: Node3D) -> void:
	vehicle = vehicle_node
	vehicle_registered.emit(vehicle_node)


func _process(_delta: float) -> void:
	if not _active or not MapManager.has_world():
		return
	if vehicle != null and is_instance_valid(vehicle):
		var p: Vector3 = vehicle.global_position
		# Keep the streaming focus slightly ahead of the vehicle.
		var ahead := Vector2.ZERO
		if vehicle.has_method("forward_dir_2d"):
			ahead = Vector2(vehicle.forward_dir_2d()) * 48.0
		MapManager.set_focus(Vector2(p.x, p.z) + ahead)


func _build_environment() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = SKY_TOP
	sky_mat.sky_horizon_color = SKY_HORIZON
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color("#0B1220")
	sky_mat.ground_horizon_color = GROUND_HORIZON
	sky_mat.ground_curve = 0.08
	sky_mat.sun_angle_max = 22.0
	sky_mat.sun_curve = 0.08
	sky.sky_material = sky_mat
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.85
	environment.ambient_light_sky_contribution = 1.0
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.05

	environment.fog_enabled = true
	environment.fog_light_color = Color("#7D97BD")
	environment.fog_light_energy = 0.7
	environment.fog_sun_scatter = 0.15
	environment.fog_density = 0.00045
	environment.fog_sky_affect = 0.25

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = environment
	world_root.add_child(we)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = SUN_COLOR
	sun.light_energy = 1.15
	sun.rotation_degrees = Vector3(-48.0, -38.0, 0.0)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 190.0
	sun.directional_shadow_split_1 = 0.3
	sun.shadow_enabled = SettingsManager.quality() != SettingsManager.QUALITY_LOW
	world_root.add_child(sun)


func _build_ground() -> void:
	var bounds := MapManager.district_local_bounds()
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		bounds = Rect2(-5000.0, -5000.0, 10000.0, 10000.0)
	var grown := bounds.grow(1200.0)
	var plane := PlaneMesh.new()
	plane.size = grown.size
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = plane
	ground.material_override = MaterialLibrary.get_material("ground")
	ground.position = Vector3(grown.position.x + grown.size.x * 0.5, 0.0, grown.position.y + grown.size.y * 0.5)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(ground)
