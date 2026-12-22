extends Node
## Renders the main menu and loading screen and saves screenshots for QA.

func _ready() -> void:
	var packed: PackedScene = load("res://scenes/main_menu.tscn")
	var menu: Node = packed.instantiate()
	add_child(menu)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/mmr_main_menu.png")
	UIManager.show_loading("Preparing your ride", "Loading Manila Core from OpenStreetMap data...")
	UIManager.set_loading_status("Raising Manila...", 0.45)
	await get_tree().create_timer(0.7).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/mmr_loading.png")
	print("screenshots saved")
	get_tree().quit(0)
