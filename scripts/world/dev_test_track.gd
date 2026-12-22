extends Node3D
## DEVELOPMENT TEST SCENE (Phase 1) — isolated test track built from Kenney
## City Kit Roads and Suburban assets with static collision barriers.
## Does NOT replace the real Metro Manila map in scenes/game_world.tscn.

const StarterSedanScene := preload("res://scripts/vehicle/starter_sedan.tscn")
const PlayerCharacterScene := preload("res://scripts/player/player_character.tscn")
const ChaseCameraScript := preload("res://scripts/world/chase_camera.gd")
const VehicleAudioScript := preload("res://scripts/vehicle/vehicle_audio.gd")
const HudScript := preload("res://scripts/ui/hud.gd")

const ROAD_STRAIGHT := "res://assets/kenney/city_kit_roads/Models/GLTF format/road_straight.glb"
const ROAD_CROSSROAD := "res://assets/kenney/city_kit_roads/Models/GLTF format/road_crossroad.glb"
const ROAD_BARRIER := "res://assets/kenney/city_kit_roads/Models/GLTF format/construction_barrier.glb"
const LIGHT_SQUARE := "res://assets/kenney/city_kit_roads/Models/GLTF format/light_square.glb"
const TREE_LARGE := "res://assets/kenney/city_kit_suburban/Models/GLB format/tree-large.glb"

var car: Node3D = null
var player: PlayerCharacter = null
var camera_node: Camera3D = null
var vehicle_audio: Node3D = null
var hud: CanvasLayer = null
var _in_vehicle := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if GameManager.state == GameManager.State.MENU or GameManager.state == GameManager.State.BOOT:
		GameManager._set_state(GameManager.State.PLAYING)

	_build_environment()
	_build_track()

	car = StarterSedanScene.instantiate()
	car.name = "PlayerVehicle"
	car.controls_enabled = false
	car.position = Vector3(0.0, 0.0, 0.0)
	add_child(car)
	WorldManager.register_vehicle(car)

	player = PlayerCharacterScene.instantiate() as PlayerCharacter
	player.name = "Player"
	player.position = Vector3(-3.0, 0.0, 0.0)
	add_child(player)
	player.update_vehicle_reference(car)
	player.entered_vehicle.connect(_on_vehicle_entered)
	player.exited_vehicle.connect(_on_vehicle_exited)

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


func _physics_process(_delta: float) -> void:
	if _in_vehicle and GameManager.state == GameManager.State.PLAYING and Input.is_action_just_pressed("interact"):
		if car != null and car.has_method("speed_ms") and absf(float(car.call("speed_ms"))) > 2.0:
			UIManager.show_toast("Slow down before getting out.", "warning", 2.0)
			return
		if vehicle_audio != null:
			vehicle_audio.play_door()
		if player != null and is_instance_valid(player):
			player.exit_vehicle()


func _on_vehicle_entered(_data: VehicleData) -> void:
	_in_vehicle = true
	if car != null:
		car.controls_enabled = true
	if player != null:
		player.set_physics_active(false)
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
	if player != null:
		player.set_physics_active(true)
	if camera_node != null:
		camera_node.target = player
		camera_node.walk_mode = true
		camera_node.snap_now()
	if vehicle_audio != null:
		vehicle_audio.play_door()


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#0C1A33")
	sky_mat.sky_horizon_color = Color("#54739F")
	sky_mat.ground_bottom_color = Color("#16202A")
	sky_mat.ground_horizon_color = Color("#243247")
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.85
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -38.0, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	add_child(sun)


func _build_track() -> void:
	# Ground plane with static collision on layer 1.
	var ground_body := StaticBody3D.new()
	ground_body.name = "GroundBody"
	ground_body.collision_layer = 1
	var ground_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(240.0, 1.0, 240.0)
	ground_shape.shape = box
	ground_shape.position = Vector3(0.0, -0.5, 0.0)
	ground_body.add_child(ground_shape)
	var ground_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(240.0, 240.0)
	ground_mesh.mesh = plane
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color("#1D2A24")
	gmat.roughness = 0.95
	ground_mesh.material_override = gmat
	ground_body.add_child(ground_mesh)
	add_child(ground_body)

	var straight_scene := load(ROAD_STRAIGHT) as PackedScene
	var cross_scene := load(ROAD_CROSSROAD) as PackedScene
	var barrier_scene := load(ROAD_BARRIER) as PackedScene
	var light_scene := load(LIGHT_SQUARE) as PackedScene
	var tree_scene := load(TREE_LARGE) as PackedScene

	# 8m road tile grid along Z and X.
	for i in range(-6, 7):
		if i == 0:
			_place_prop(cross_scene, Vector3(0.0, 0.01, 0.0), 8.0)
		else:
			_place_prop(straight_scene, Vector3(0.0, 0.01, float(i) * 8.0), 8.0)
			_place_prop(straight_scene, Vector3(float(i) * 8.0, 0.01, 0.0), 8.0, PI * 0.5)
		if i % 2 == 0 and i != 0:
			_place_prop(light_scene, Vector3(5.0, 0.0, float(i) * 8.0), 6.0)
			_place_prop(tree_scene, Vector3(-8.5, 0.0, float(i) * 8.0), 1.5)

	# Solid test barriers at track ends (Z = -56, Z = +56, X = ±56) for collision QA.
	for pos in [Vector3(0.0, 0.0, -56.0), Vector3(0.0, 0.0, 56.0), Vector3(-56.0, 0.0, 0.0), Vector3(56.0, 0.0, 0.0)]:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.position = pos
		var cs := CollisionShape3D.new()
		var bshape := BoxShape3D.new()
		bshape.size = Vector3(10.0, 2.0, 2.0) if absf(pos.z) > 1.0 else Vector3(2.0, 2.0, 10.0)
		cs.shape = bshape
		cs.position = Vector3(0.0, 1.0, 0.0)
		sb.add_child(cs)
		if barrier_scene != null:
			var vis := barrier_scene.instantiate() as Node3D
			if vis != null:
				vis.scale = Vector3.ONE * 6.0
				if absf(pos.x) > 1.0:
					vis.rotation.y = PI * 0.5
				sb.add_child(vis)
		add_child(sb)


func _place_prop(scene: PackedScene, pos: Vector3, scale_f: float, yaw: float = 0.0) -> void:
	if scene == null:
		return
	var n := scene.instantiate() as Node3D
	if n == null:
		return
	n.position = pos
	n.scale = Vector3.ONE * scale_f
	n.rotation.y = yaw
	add_child(n)
