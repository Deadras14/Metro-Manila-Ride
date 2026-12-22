extends Node
## Validates the Phase 1 development test track (scenes/dev_test_track.tscn),
## real StaticBody3D barrier collision, and virtual SteeringWheel touch mode.

var _collided := false
var _impact := 0.0


func _ready() -> void:
	await get_tree().process_frame
	print("=== DEV TEST TRACK & COLLISION VALIDATION ===")
	var errors := 0

	SettingsManager.set_value("steering_mode", "wheel")
	var packed: PackedScene = load("res://scenes/dev_test_track.tscn")
	var track: Node = packed.instantiate()
	add_child(track)
	for i in range(6):
		await get_tree().process_frame

	var car: Node = track.get_node_or_null("PlayerVehicle")
	var player: PlayerCharacter = track.get_node_or_null("Player")
	var hud: CanvasLayer = track.get_node_or_null("HUD")
	if car == null or player == null or hud == null:
		print("FAIL dev_test_track missing core nodes")
		get_tree().quit(1)
		return
	print("OK   dev_test_track loaded (car, player, hud)")
	var suspension_contacts := int(car.call("suspension_contact_count"))
	if suspension_contacts > 0:
		print("OK   custom suspension is contacting the track (%d/4 wheels)" % suspension_contacts)
	else:
		print("FAIL custom suspension did not contact the test track")
		errors += 1

	var wheel_node := hud.find_child("SteeringWheel", true, false)
	if wheel_node == null:
		# HUD may create SteeringWheel even when touch_layer is hidden on desktop.
		var found_wheel := _find_class(hud, "SteeringWheel")
		print("OK   SteeringWheel control present: ", found_wheel)
		if not found_wheel:
			errors += 1
	else:
		print("OK   SteeringWheel control present")

	car.connect("collided", func(spd: float) -> void:
		_collided = true
		_impact = spd)

	player.global_position = car.global_position + Vector3(2.0, 0.0, 0.0)
	player.enter_vehicle()
	await get_tree().physics_frame

	# Drive straight along -Z toward the Z=-56 barrier.
	Input.action_press("accelerate")
	for i in range(360):
		await get_tree().physics_frame
		if _collided:
			break
	Input.action_release("accelerate")

	if _collided:
		print("OK   vehicle collided with static barrier (impact=%.1f m/s, z=%.1f)" % [_impact, car.global_position.z])
	else:
		print("FAIL vehicle did not collide with barrier (z=%.1f)" % car.global_position.z)
		errors += 1

	SettingsManager.set_value("steering_mode", "buttons")
	print("=== RESULT: ", errors, " error(s) ===")
	get_tree().quit(errors)


func _find_class(n: Node, cname: String) -> bool:
	if n.get_script() != null and n.get_script().get_global_name() == cname:
		return true
	for c in n.get_children():
		if _find_class(c, cname):
			return true
	return false
