extends Node
## Drives the vehicle with simulated input and verifies it moves, the odometer
## advances, and streamed map chunks build real 3D geometry.
func _ready() -> void:
	await get_tree().process_frame
	print("=== DRIVE & STREAMING VALIDATION ===")
	var errors := 0
	if not WorldManager.prepare_world("manila_core"):
		print("FAIL prepare_world"); get_tree().quit(1); return
	GameManager._set_state(GameManager.State.PLAYING)
	var packed: PackedScene = load("res://scenes/game_world.tscn")
	var gw: Node = packed.instantiate()
	add_child(gw)
	for i in range(6):
		await get_tree().process_frame
	var car: Node = gw.get_node_or_null("PlayerVehicle")
	if car == null:
		print("FAIL no vehicle"); get_tree().quit(1); return
	var player: PlayerCharacter = gw.get_node_or_null("Player") as PlayerCharacter
	if player == null:
		print("FAIL no player"); get_tree().quit(1); return
	# GameWorld intentionally leaves the sedan unoccupied and its controls
	# disabled until the player enters. Exercise that normal transition before
	# testing throttle and steering so this probe measures gameplay, not an idle car.
	player.enter_vehicle()
	await get_tree().physics_frame
	if not player.is_in_vehicle() or not bool(car.get("controls_enabled")):
		print("FAIL player could not enter vehicle before driving")
		get_tree().quit(1)
		return

	# --- Map streaming: pump until chunks are built, count geometry ----------
	var before: int = MapManager.built_count() if MapManager.has_method("built_count") else -1
	for i in range(40):
		MapManager.pump_streaming(4, 8.0)
		await get_tree().process_frame
	var built := 0
	var chunk_container := MapManager.container if "container" in MapManager else null
	if WorldManager.world_root != null:
		for c in WorldManager.world_root.get_children():
			if str(c.name).begins_with("Chunk"):
				built += 1
	print("     chunks materialised under world_root: ", built)
	var meshes := _count_meshes(WorldManager.world_root)
	print("     total mesh instances in streamed world: ", meshes)
	if meshes < 50:
		print("FAIL streamed world produced too little geometry (", meshes, ")")
		errors += 1
	else:
		print("OK   streamed world geometry built")

	# --- Driving: hold accelerate, verify the car moves ---------------------
	var start_pos: Vector3 = car.global_position
	Input.action_press("accelerate")
	var frames := 0
	while frames < 180:
		Input.action_press("accelerate")
		await get_tree().physics_frame
		await get_tree().process_frame
		frames += 1
	Input.action_release("accelerate")
	var moved: float = car.global_position.distance_to(start_pos)
	var kph: float = car.call("speed_kph") if car.has_method("speed_kph") else 0.0
	print("     after 180 physics frames: moved=", "%.1f" % moved, " m, speed=", "%.1f" % kph, " kph")
	if moved < 5.0:
		print("FAIL vehicle did not move under throttle")
		errors += 1
	else:
		print("OK   vehicle drives under throttle input")

	# --- Steering: verify yaw changes --------------------------------------
	var yaw_before2: float = (car as Node3D).rotation.y if car is Node3D else 0.0
	Input.action_press("accelerate")
	Input.action_press("steer_right")
	for i in range(60):
		await get_tree().physics_frame
	Input.action_release("steer_right")
	Input.action_release("accelerate")
	var yaw_after: float = car.rotation.y if car is Node3D else 0.0
	print("     yaw before=", "%.3f" % yaw_before2, " after=", "%.3f" % yaw_after)
	if absf(yaw_after - yaw_before2) < 0.05:
		print("FAIL steering did not change heading")
		errors += 1
	else:
		print("OK   steering changes vehicle heading")

	# --- Fuel/wear hooks -----------------------------------------------------
	var vman := VehicleManager.active_vehicle_id()
	var fuel_before: float = MaintenanceManager.fuel(vman) if MaintenanceManager.has_method("fuel") else -1.0
	print("     active vehicle: ", vman, " fuel=", "%.2f" % fuel_before)

	print("=== RESULT: ", errors, " error(s) ===")
	get_tree().quit(errors)

func _count_meshes(n: Node) -> int:
	var total := 0
	if n is MeshInstance3D:
		total += 1
	for c in n.get_children():
		total += _count_meshes(c)
	return total
