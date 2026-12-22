extends Node
## Phase 1 validation: player walking, vehicle enter/exit, full driving
## controls, wheel rotation, gear, lights, indicators, camera presets,
## collision, HUD wiring, vehicle audio and Phase 0 regression.

var errors := 0
var gw: Node
var car: Node3D
var player: PlayerCharacter
var camera: Camera3D


func _ready() -> void:
	await get_tree().process_frame
	print("=== PHASE 1 VALIDATION ===")
	if not WorldManager.prepare_world("manila_core"):
		print("FAIL prepare_world")
		_finish()
		return
	GameManager._set_state(GameManager.State.PLAYING)
	var packed: PackedScene = load("res://scenes/game_world.tscn")
	gw = packed.instantiate()
	add_child(gw)
	for i in range(8):
		await get_tree().process_frame
	car = gw.get_node_or_null("PlayerVehicle")
	player = gw.get_node_or_null("Player")
	camera = gw.get_node_or_null("ChaseCamera")
	if car == null or player == null or camera == null:
		print("FAIL scene nodes missing")
		errors += 1
		_finish()
		return

	await _test_walk()
	await _test_enter()
	await _test_drive()
	await _test_brake_reverse()
	await _test_handbrake_stop()
	await _test_wheel_rotation()
	await _test_gear_lights()
	await _test_transmission_and_touch()
	await _test_camera()
	await _test_exit()
	await _test_collision_and_hud()
	await _test_audio()
	_finish()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _press(action: String) -> void:
	Input.action_press(action)


func _release_all() -> void:
	for a in ["accelerate", "brake", "steer_left", "steer_right", "handbrake", "horn", "interact"]:
		Input.action_release(a)


func _test_walk() -> void:
	# 1. Player walks when outside the car.
	var start := player.global_position
	_press("accelerate")
	await _frames(50)
	_release_all()
	var moved := player.global_position.distance_to(start)
	_report("player walks (moved %.1f m)" % moved, moved > 1.0)


func _test_enter() -> void:
	# 2. Player teleports near the car and enters with the interact action.
	player.global_position = car.global_position + Vector3(2.5, 0, 0)
	await _frames(2)
	_press("interact")
	await get_tree().process_frame
	await get_tree().process_frame
	_release_all()
	await _frames(2)
	var in_car: bool = player.is_in_vehicle()
	_report("enter vehicle with E/touch", in_car)
	if not in_car:
		# Fallback: call directly so the remaining driving tests still run.
		player.enter_vehicle()
		await _frames(2)


func _test_drive() -> void:
	# 3. Acceleration in a collision-free straight so map geometry cannot
	# introduce speed-dependent contact variance in this controller test.
	var old_mask: int = car.collision_mask
	car.collision_mask = 0
	car.global_position = WorldManager.spawn_position() + Vector3(0.0, 0.0, -100.0)
	car.set("_speed", 0.0)
	car.velocity = Vector3.ZERO
	var start: Vector3 = car.global_position
	_press("accelerate")
	await _frames(120)
	var moved: float = car.global_position.distance_to(start)
	var kph := float(car.call("speed_kph") as float)
	_release_all()
	_report("acceleration (moved %.1f m, %.0f kph)" % [moved, kph], moved > 5.0 and kph > 10.0)
	# 4. Steering.
	var yaw_before: float = car.rotation.y
	_press("accelerate")
	_press("steer_right")
	await _frames(40)
	_release_all()
	var yaw_after: float = car.rotation.y
	_report("steering (yaw %.2f -> %.2f)" % [yaw_before, yaw_after], absf(yaw_after - yaw_before) > 0.1)
	car.collision_mask = old_mask


func _test_brake_reverse() -> void:
	# 5. Braking decelerates quickly. Remove map collision during this isolated
	# speed test so nearby city geometry cannot cancel the starting velocity.
	var old_mask: int = car.collision_mask
	car.collision_mask = 0
	car.global_position = WorldManager.spawn_position() + Vector3(0.0, 0.0, -100.0)
	car.set("_speed", 0.0)
	_press("accelerate")
	await _frames(60)
	var v_fast: float = absf(float(car.call("speed_ms")))
	_release_all()
	_press("brake")
	await _frames(40)
	var v_slow: float = absf(float(car.call("speed_ms")))
	_release_all()
	_report("braking (%.1f -> %.1f m/s)" % [v_fast, v_slow], v_slow < v_fast)
	# 6. Reverse.
	_press("handbrake")
	await _frames(160)
	_release_all()
	_press("brake")
	await _frames(80)
	var reverse_speed: float = float(car.call("speed_ms"))
	_release_all()
	_report("reverse (%.1f m/s, gear=%s)" % [reverse_speed, str(car.call("gear_label"))], reverse_speed < -1.0 and str(car.call("gear_label")) == "R")
	_press("accelerate")
	await _frames(40)
	var slowed_reverse := absf(float(car.call("speed_ms"))) < absf(reverse_speed)
	_release_all()
	_report("brake while reversing reduces speed", slowed_reverse)
	car.collision_mask = old_mask


func _test_handbrake_stop() -> void:
	# 7. Handbrake stops the car.
	_press("accelerate")
	await _frames(60)
	_release_all()
	_press("handbrake")
	await _frames(50)
	var v: float = absf(float(car.call("speed_ms")))
	_release_all()
	_report("handbrake stops car (%.2f m/s)" % v, v < 1.0)


func _test_wheel_rotation() -> void:
	# 8. Wheels rotate while driving.
	var wheel := car.find_child("wheel-front-left", true, false)
	if wheel == null:
		_report("wheel node found", false)
		return
	var rot0: float = wheel.rotation.x
	_press("accelerate")
	await _frames(40)
	_release_all()
	var rot1: float = wheel.rotation.x
	_report("wheel rotation (%.3f -> %.3f rad)" % [rot0, rot1], absf(rot1 - rot0) > 0.05)


func _test_gear_lights() -> void:
	# 9. Gear indicator.
	_press("accelerate")
	await _frames(30)
	var gear_d: String = str(car.call("gear_label"))
	_release_all()
	_report("gear indicator D", gear_d == "D")
	# 10. Headlights toggle.
	var lights_before: bool = car.get("headlights_on")
	Input.action_press("headlights")
	await _frames(1)
	Input.action_release("headlights")
	await _frames(1)
	var lights_after: bool = car.get("headlights_on")
	_report("headlights toggle (on=%s)" % str(lights_after), lights_after != lights_before)
	# 11. Indicators.
	Input.action_press("indicator_left")
	await _frames(1)
	Input.action_release("indicator_left")
	await _frames(1)
	var ind_left: bool = car.get("indicator_left")
	Input.action_press("indicator_left")
	await _frames(1)
	Input.action_release("indicator_left")
	await _frames(1)
	_report("left indicator toggles (on=%s)" % str(ind_left), ind_left)


func _test_transmission_and_touch() -> void:
	# Park and Neutral are explicit automatic-transmission states; input is
	# released between actions to verify the actual gear label transitions.
	car.set("_speed", 0.0)
	car.velocity = Vector3.ZERO
	Input.action_press("gear_neutral")
	await _frames(2)
	Input.action_release("gear_neutral")
	var neutral_label := str(car.call("gear_label"))
	_report("neutral gear state (%s)" % neutral_label, neutral_label == "N")
	Input.action_press("gear_park")
	await _frames(2)
	Input.action_release("gear_park")
	var park_label := str(car.call("gear_label"))
	_report("park gear state (%s)" % park_label, park_label == "P")

	# Feed the same ScreenTouch/ScreenDrag events received by the virtual
	# steering wheel and assert that they reach the vehicle InputMap action.
	var wheel := VirtualSteeringWheel.new()
	wheel.size = Vector2(168, 168)
	add_child(wheel)
	wheel.steering_changed.connect(func(value: float) -> void: gw.get_node("HUD")._on_wheel_steering(value))
	var touch_down := InputEventScreenTouch.new()
	touch_down.pressed = true
	touch_down.position = Vector2(84, 84)
	wheel._on_gui_input(touch_down)
	var touch_drag := InputEventScreenDrag.new()
	touch_drag.position = Vector2(120, 84)
	wheel._on_gui_input(touch_drag)
	_report("virtual touch steering maps to vehicle input", Input.get_action_strength("steer_right") > 0.2)
	var touch_up := InputEventScreenTouch.new()
	touch_up.pressed = false
	touch_up.position = Vector2(120, 84)
	wheel._on_gui_input(touch_up)
	wheel.queue_free()
	Input.action_release("steer_left")
	Input.action_release("steer_right")


func _test_camera() -> void:
	# 12. Camera follows and cycles presets.
	var cam_dist_before: float = camera.global_position.distance_to(car.global_position)
	Input.action_press("camera")
	await get_tree().process_frame
	Input.action_release("camera")
	await _frames(20)
	var cam_dist_after: float = camera.global_position.distance_to(car.global_position)
	var behind: bool = (camera.global_position - car.global_position).dot(car.global_transform.basis.z) > 0.0
	_report("camera follows behind car (d=%.1f -> %.1f m, behind=%s)" % [cam_dist_before, cam_dist_after, str(behind)], behind)


func _test_exit() -> void:
	# 13. Exit at low speed places the player outside beside the car.
	_press("handbrake")
	await _frames(60)
	_release_all()
	var in_car_before: bool = player.is_in_vehicle()
	Input.action_press("interact")
	await _frames(1)
	Input.action_release("interact")
	await _frames(2)
	var outside: bool = not player.is_in_vehicle()
	var visible: bool = player._visual.visible if "_visual" in player else true
	_report("exit vehicle (outside=%s, visible=%s)" % [str(outside), str(visible)], outside and in_car_before)


func _test_collision_and_hud() -> void:
	# 14. HUD exists with the new status readouts.
	var hud: CanvasLayer = gw.get_node_or_null("HUD")
	var has_hud: bool = hud != null
	_report("driving HUD present", has_hud)
	if hud != null:
		hud.call("_update_vehicle_status")
		var hud_gear: Label = hud.get("_gear_label") as Label
		var hud_condition: Label = hud.get("_condition_label") as Label
		_report("HUD gear reflects vehicle state", hud_gear != null and hud_gear.text == str(car.call("gear_label")))
		_report("HUD shows engine and tire health", hud_condition != null and hud_condition.text.contains("Eng") and hud_condition.text.contains("Tyres"))
	# 15. Vehicle collision layer & shape set.
	var layer: int = car.get("collision_layer")
	var col_shape: CollisionShape3D = null
	for child in car.get_children():
		if child is CollisionShape3D:
			col_shape = child
			break
	_report("vehicle collision configured (layer=%d, shape=%s)" % [layer, str(col_shape != null and col_shape.shape != null)], layer == 2 and col_shape != null and col_shape.shape != null)
	var vehicle_data: VehicleData = VehicleManager.active_vehicle()
	_report("vehicle config has automatic transmission and brake condition",
		vehicle_data != null and vehicle_data.transmission_type == "Automatic" and vehicle_data.brake_condition >= 0.0)
	var previous_world_state: Dictionary = SaveManager.profile.get("world_state", {}).duplicate(true)
	var checkpoint_ok := SaveManager.update_world_checkpoint("manila_core", car.pos2d(), car.heading(), Vector2.ZERO, false, false)
	var checkpoint := SaveManager.world_checkpoint("manila_core")
	_report("world checkpoint integrates with SaveManager profile",
		checkpoint_ok and checkpoint.has("vehicle_position") and checkpoint.has("vehicle_yaw"))
	var isolated_save_dir := OS.get_environment("MMR_GODOT_TEST_SAVE_DIR")
	var checkpoint_round_trip := false
	if not isolated_save_dir.is_empty():
		var expected_spawn := WorldManager.spawn_position2d()
		checkpoint_round_trip = SaveManager.update_world_checkpoint("manila_core", expected_spawn,
			car.heading(), Vector2(player.global_position.x, player.global_position.z), true, true)
		WorldManager._compute_spawn()
		var restored_spawn := WorldManager.spawn_position2d()
		var restore_ok := restored_spawn.distance_to(expected_spawn) < 0.1 and WorldManager.has_resume_player_position()
		_report("valid saved vehicle and on-foot positions restore", restore_ok)
		var profile_file := FileAccess.open(SaveManager._profile_path(), FileAccess.READ)
		if profile_file != null:
			var saved_profile: Variant = JSON.parse_string(profile_file.get_as_text())
			profile_file.close()
			if saved_profile is Dictionary:
				var saved_world: Dictionary = saved_profile.get("world_state", {})
				checkpoint_round_trip = checkpoint_round_trip and str(saved_world.get("district_id", "")) == "manila_core" and bool(saved_world.get("player_on_foot", false))
			else:
				checkpoint_round_trip = false
		else:
			checkpoint_round_trip = false
	_report("world checkpoint disk round trip in isolated QA save", checkpoint_round_trip)
	SaveManager.profile["world_state"] = previous_world_state
	WorldManager._compute_spawn()
	var legacy_profile := SaveManager.profile.duplicate(true)
	legacy_profile.erase("world_state")
	var migrated_profile: Dictionary = SaveManager._migrate(legacy_profile)
	_report("older save schema receives checkpoint defaults", migrated_profile.has("world_state"))
	# 16. Phase 0 regression: booking + save still work.
	if BookingManager.has_active_booking():
		BookingManager.cancel_booking()
	var results: Array = NavigationManager.search_pois("", "", 100, "manila_core")
	var pickup: Dictionary = {}
	var dropoff: Dictionary = {}
	for i in mini(results.size(), 30):
		for j in range(i + 1, mini(results.size(), 50)):
			var route := NavigationManager.find_route(Vector2(float(results[i].get("x", 0.0)), float(results[i].get("z", 0.0))), Vector2(float(results[j].get("x", 0.0)), float(results[j].get("z", 0.0))))
			if bool(route.get("found", false)) and float(route.get("distance_m", 0.0)) >= 40.0:
				pickup = results[i]
				dropoff = results[j]
				break
		if not pickup.is_empty():
			break
	var booking: BookingData = BookingManager.request_ride(pickup, dropoff)
	_report("Phase 0 booking regression", booking != null)
	if booking != null:
		BookingManager.cancel_booking()
	var saved: bool = SaveManager.save_profile()
	_report("Phase 0 save regression", saved)


func _test_audio() -> void:
	# 17. Vehicle audio rig exists with loaded streams.
	var rig: Node = gw.get_node_or_null("VehicleAudio")
	if rig == null:
		_report("vehicle audio rig present", false)
		return
	_report("vehicle audio rig present", true)
	var idle: AudioStreamPlayer3D = rig.get("engine_idle")
	var has_stream: bool = idle != null and idle.stream != null
	_report("engine audio stream loaded", has_stream)


func _report(label: String, ok: bool) -> void:
	if ok:
		print("OK   ", label)
	else:
		print("FAIL ", label)
		errors += 1


func _finish() -> void:
	print("=== RESULT: ", errors, " error(s) ===")
	get_tree().quit(errors)
