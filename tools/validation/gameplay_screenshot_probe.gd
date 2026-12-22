extends Node
## Renders the Phase 1 dev test track with the driving HUD + touch controls
## (forced on for desktop QA) and saves screenshots to /tmp.

func _ready() -> void:
	var prev_always := bool(SettingsManager.get_value("touch_always_show", false))
	SettingsManager.set_value("touch_always_show", true)
	var track: Node = (load("res://scenes/dev_test_track.tscn") as PackedScene).instantiate()
	add_child(track)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/mmr_phase1_walk.png")

	var player: PlayerCharacter = track.get_node("Player")
	var car: Node3D = track.get_node("PlayerVehicle")
	player.global_position = car.global_position + Vector3(2.0, 0.0, 0.0)
	await get_tree().physics_frame
	player.enter_vehicle()
	await get_tree().physics_frame
	Input.action_press("accelerate")
	await get_tree().create_timer(1.4).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/mmr_phase1_drive.png")
	Input.action_release("accelerate")
	SettingsManager.set_value("touch_always_show", prev_always)
	print("phase1 screenshots saved")
	get_tree().quit(0)
