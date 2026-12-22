extends Node
## Branding validation: central Branding resource, project settings, Android
## launcher icon config, and logo usage on the main menu + loading screen.

func _ready() -> void:
	await get_tree().process_frame
	print("=== BRANDING VALIDATION ===")
	var errors := 0

	var cfg: BrandingConfig = Branding.config()
	var logo: Texture2D = Branding.logo()
	var icon: Texture2D = Branding.app_icon()
	var icon_small: Texture2D = Branding.app_icon_small()
	if logo == null:
		print("FAIL Branding.logo() is null")
		errors += 1
	else:
		print("OK   logo texture: ", logo.get_size(), " path=", cfg.logo.resource_path)
		if logo.get_size() != Vector2(1536, 1024):
			print("FAIL unexpected logo size")
			errors += 1
	if icon == null or icon.get_size() != Vector2(512, 512):
		print("FAIL app_icon 512")
		errors += 1
	else:
		print("OK   app_icon: ", icon.get_size())
	if icon_small == null or icon_small.get_size() != Vector2(256, 256):
		print("FAIL app_icon_small 256")
		errors += 1

	# Square icon files present + correct sizes.
	for size in [1024, 512, 256, 128, 192]:
		var path := "res://assets/UI/branding/app_icon_%d.png" % size
		var tex: Texture2D = load(path)
		if tex == null or tex.get_size() != Vector2(size, size):
			print("FAIL icon file: ", path)
			errors += 1
		else:
			print("OK   icon file: app_icon_%d.png" % size)

	# Project settings integration.
	var proj_icon := str(ProjectSettings.get_setting("application/config/icon"))
	var splash_image := str(ProjectSettings.get_setting("application/boot_splash/image"))
	var splash_show := bool(ProjectSettings.get_setting("application/boot_splash/show_image"))
	var android_icon := str(ProjectSettings.get_setting("android/config/launcher_icon"))
	print("     project icon = ", proj_icon)
	print("     boot splash = ", splash_image, " show=", splash_show)
	print("     android launcher = ", android_icon)
	if proj_icon != "res://assets/UI/branding/app_icon_512.png":
		print("FAIL project icon setting")
		errors += 1
	if splash_image != "res://assets/UI/branding/Metro Manila Ride_ Skyline Drive.png" or not splash_show:
		print("FAIL boot splash setting")
		errors += 1
	if android_icon != "res://assets/UI/branding/app_icon_1024.png":
		print("FAIL android launcher icon setting")
		errors += 1

	# Android export preset icons.
	var presets := FileAccess.open("res://export_presets.cfg", FileAccess.READ)
	if presets == null:
		print("FAIL export_presets.cfg missing")
		errors += 1
	else:
		var text := presets.get_as_text()
		for opt: String in ["main_192x192", "adaptive_foreground_432x432", "adaptive_background_432x432"]:
			var key: String = "launcher_icons/" + opt + "="
			var idx := text.find(key)
			if idx < 0:
				print("FAIL export preset option missing: ", key)
				errors += 1
				continue
			var line := text.substr(idx).split("\n")[0]
			var val := line.substr(key.length()).strip_edges().trim_prefix("\"").trim_suffix("\"")
			if val.is_empty() or not ResourceLoader.exists(val):
				print("FAIL export preset icon not found: ", opt, " -> ", val)
				errors += 1
			else:
				print("OK   export preset ", opt, " -> ", val)

	# Main menu uses its app icon in the top bar and the rendered low-poly city
	# vignette as its hero. The full brand logo remains on the loading screen.
	var packed: PackedScene = load("res://scenes/main_menu.tscn")
	var menu: Node = packed.instantiate()
	add_child(menu)
	for i in range(4):
		await get_tree().process_frame
	var icon_rect := _find_texture_rect(menu, icon)
	var stage := menu.find_child("LowPolyManilaStage", true, false) as SubViewportContainer
	var stage_viewport := stage.find_child("StageViewport", true, false) as SubViewport if stage != null else null
	var menu_car := stage.find_child("MenuSedan", true, false) if stage != null else null
	var menu_driver := stage.find_child("MenuDriver", true, false) if stage != null else null
	if icon_rect == null:
		print("FAIL main menu app icon TextureRect not found")
		errors += 1
	else:
		print("OK   main menu app icon is configured")
	if stage == null or stage_viewport == null or menu_car == null or menu_driver == null:
		print("FAIL low-poly hero scene incomplete")
		errors += 1
	else:
		print("OK   rendered low-poly hero: viewport, sedan and driver present")

	# Loading screen shows the complete original logo.
	var ls: LoadingScreen = LoadingScreen.new()
	add_child(ls)
	await get_tree().process_frame
	var ls_logo: TextureRect = ls.find_child("BrandLogo", true, false) as TextureRect
	if ls_logo == null or ls_logo.texture != logo or ls_logo.stretch_mode != TextureRect.STRETCH_KEEP_ASPECT_CENTERED:
		print("FAIL loading screen logo")
		errors += 1
	else:
		print("OK   loading screen logo: ", ls_logo.size, " keep_aspect_centered=true")

	print("=== RESULT: ", errors, " error(s) ===")
	get_tree().quit(errors)


func _find_texture_rect(n: Node, texture: Texture2D) -> TextureRect:
	if n is TextureRect and (n as TextureRect).texture == texture:
		return n
	for c in n.get_children():
		var hit := _find_texture_rect(c, texture)
		if hit != null:
			return hit
	return null
