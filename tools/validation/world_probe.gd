extends Node
## Boots the real game world scene and verifies the full node tree:
## vehicle, chase camera, HUD, player character, streamed chunks.
func _ready() -> void:
	await get_tree().process_frame
	print("=== WORLD SCENE VALIDATION ===")
	var errors := 0
	if not WorldManager.prepare_world("manila_core"):
		print("FAIL prepare_world")
		get_tree().quit(1)
		return
	GameManager._set_state(GameManager.State.PLAYING)
	var packed: PackedScene = load("res://scenes/game_world.tscn")
	if packed == null:
		print("FAIL game_world.tscn did not load")
		get_tree().quit(1)
		return
	var gw: Node = packed.instantiate()
	add_child(gw)
	# Give the scene a few frames to build.
	for i in range(6):
		await get_tree().process_frame
	if not gw.name.begins_with("GameWorld"):
		print("FAIL unexpected scene root name: ", gw.name)
		errors += 1
	else:
		print("OK   GameWorld instanced")
	var car: Node = gw.get_node_or_null("PlayerVehicle")
	var cam: Node = gw.get_node_or_null("ChaseCamera")
	var hud: Node = gw.get_node_or_null("HUD")
	var player: Node = gw.get_node_or_null("Player")
	print("     car=", car != null, " camera=", cam != null, " hud=", hud != null, " player=", player != null)
	if car == null: errors += 1
	if cam == null: errors += 1
	if hud == null: errors += 1
	if player == null: errors += 1
	if car != null:
		var mesh_count := _count_meshes(car)
		var vis_count := _count_visuals(car)
		print("     vehicle mesh instances=", mesh_count, " visual nodes=", vis_count, " speed_kph=", car.has_method("speed_kph"))
		if vis_count == 0: errors += 1
	if player != null:
		print("     player enter_vehicle=", player.has_method("enter_vehicle"), " update_vehicle_reference=", player.has_method("update_vehicle_reference"))
		if not player.has_method("enter_vehicle"): errors += 1
	var streamed := WorldManager.world_root.get_child_count() if WorldManager.world_root != null else 0
	print("     world_root children (env/ground/chunks): ", streamed)
	for i in range(10):
		await get_tree().process_frame
	print("OK   simulated 10 frames after load")
	print("=== RESULT: ", errors, " error(s) ===")
	get_tree().quit(errors)


func _count_meshes(n: Node) -> int:
	var total := 0
	if n is MeshInstance3D:
		total += 1
	for c in n.get_children():
		total += _count_meshes(c)
	return total


func _count_visuals(n: Node) -> int:
	var total := 0
	if n is VisualInstance3D:
		total += 1
	for c in n.get_children():
		total += _count_visuals(c)
	return total
