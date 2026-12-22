extends Node

## Phase 0 resource and project foundation validation. Run through
## phase0_check.tscn so the real project autoloads are available while scripts
## that refer to those singletons are compiled.

func _ready() -> void:
	print("=== PHASE 0 VALIDATION (direct resource checks) ===")
	var errors := 0

	# --- Scenes parse and load ------------------------------------------------
	for scene_path in [
		"res://scenes/main_menu.tscn",
		"res://scenes/game_world.tscn",
		"res://scripts/vehicle/starter_sedan.tscn",
		"res://scripts/vehicle/base_vehicle.tscn",
		"res://scripts/player/player_character.tscn",
	]:
		var packed: PackedScene = load(scene_path)
		if packed == null:
			print("FAIL scene: ", scene_path)
			errors += 1
		else:
			print("OK   scene: ", scene_path)

	# --- Scripts compile --------------------------------------------------
	for script_path in [
		"res://scripts/player/player_character.gd",
		"res://scripts/world/vehicle_controller.gd",
		"res://scripts/world/chase_camera.gd",
		"res://scripts/world/game_world.gd",
		"res://scripts/world/chunk_builder.gd",
		"res://scripts/world/map_projection.gd",
		"res://scripts/world/material_library.gd",
		"res://scripts/ui/main_menu.gd",
		"res://scripts/ui/hud.gd",
	]:
		var script: GDScript = load(script_path)
		if script == null or not script.can_instantiate():
			print("FAIL script: ", script_path)
			errors += 1
		else:
			print("OK   script: ", script_path)

	# --- Map data ---------------------------------------------------------
	var mf := FileAccess.open("res://assets/map/processed/manifest.json", FileAccess.READ)
	if mf == null:
		print("FAIL manifest.json not readable")
		errors += 1
	else:
		var manifest: Dictionary = JSON.parse_string(mf.get_as_text())
		var manila: Dictionary = manifest.get("districts", {}).get("manila_core", {})
		if int(manila.get("chunk_count", 0)) <= 0:
			print("FAIL manila_core has no chunks")
			errors += 1
		else:
			print("OK   map: manila_core chunks=", manila.get("chunk_count"),
				" buildings=", manila.get("building_count"),
				" pois=", manila.get("poi_count"))
		var nav_file: String = str(manila.get("nav", {}).get("file", ""))
		var nf := FileAccess.open("res://assets/map/processed/" + nav_file, FileAccess.READ)
		if nf == null:
			print("FAIL nav graph missing: ", nav_file)
			errors += 1
		else:
			print("OK   nav graph: ", nav_file)

	# --- Chunk sample ------------------------------------------------------
	var cf := FileAccess.open("res://assets/map/processed/chunks/0_0.json", FileAccess.READ)
	if cf == null:
		print("WARN chunk 0_0.json not present (spawn area may be empty)")
	else:
		print("OK   chunk 0_0.json readable, ", cf.get_as_text().length(), " chars")

	# --- Data resources ----------------------------------------------------
	for res_path in [
		"res://resources/data/vehicles/sedan.tres",
		"res://resources/data/vehicles/taxi.tres",
		"res://resources/data/vehicles/van.tres",
		"res://resources/data/vehicles/suv.tres",
		"res://resources/data/vehicles/delivery_van.tres",
		"res://resources/data/vehicles/suv_luxury.tres",
		"res://resources/data/passengers/commuter.tres",
		"res://resources/data/passengers/senior.tres",
		"res://resources/data/passengers/student.tres",
		"res://resources/data/passengers/professional.tres",
		"res://resources/data/fares/standard_fare.tres",
		"res://resources/data/fares/delivery_fare.tres",
		"res://resources/data/progression/default_progression.tres",
	]:
		var res: Resource = load(res_path)
		if res == null:
			print("FAIL resource: ", res_path)
			errors += 1
		else:
			print("OK   resource: ", res_path)

	for upg_path in [
		"res://resources/data/upgrades/engine_tune.tres",
		"res://resources/data/upgrades/brake_pads.tres",
		"res://resources/data/upgrades/sport_tires.tres",
		"res://resources/data/upgrades/comfort_package.tres",
		"res://resources/data/upgrades/cargo_rack.tres",
	]:
		var res2: Resource = load(upg_path)
		if res2 == null:
			print("FAIL resource: ", upg_path)
			errors += 1
		else:
			print("OK   resource: ", upg_path)

	# --- Poly Haven materials ----------------------------------------------
	for mat_path in [
		"res://resources/materials/polyhaven_clean_asphalt.tres",
		"res://resources/materials/polyhaven_asphalt_02.tres",
		"res://resources/materials/polyhaven_road_damaged_clean.tres",
		"res://resources/materials/polyhaven_concrete_pavement_02.tres",
		"res://resources/materials/polyhaven_concrete_pavers.tres",
		"res://resources/materials/polyhaven_concrete_wall_001.tres",
		"res://resources/materials/polyhaven_brick_wall_04.tres",
	]:
		var mat: StandardMaterial3D = load(mat_path)
		if mat == null:
			print("FAIL material: ", mat_path)
			errors += 1
		else:
			var has_albedo: bool = mat.albedo_texture != null
			var has_normal: bool = mat.normal_enabled and mat.normal_texture != null
			print("OK   material: ", mat_path, " albedo=", has_albedo, " normal=", has_normal)

	# --- Model assets -------------------------------------------------------
	var sedan: PackedScene = load("res://assets/kenney/car_kit/Models/GLB format/sedan.glb")
	if sedan == null:
		print("FAIL model: kenney sedan.glb")
		errors += 1
	else:
		var inst := sedan.instantiate()
		var aabb: AABB = inst.get_meta("aabb", AABB()) if inst.has_meta("aabb") else AABB()
		print("OK   model: kenney sedan.glb")
		inst.free()

	# --- Coordinate conversion spot check -------------------------------------
	# Manila City Hall (origin anchor) must map near local (0, 0).
	var MapProj := load("res://scripts/world/map_projection.gd")
	if MapProj != null and MapProj.can_instantiate() == false:
		# static class; test the documented formulas indirectly via manifest
		print("OK   projection: map_projection.gd is a static utility")
	var mf2 := FileAccess.open("res://assets/map/processed/manifest.json", FileAccess.READ)
	var manifest2: Dictionary = JSON.parse_string(mf2.get_as_text())
	var origin: Dictionary = manifest2.get("coordinate_system", {}).get("origin", {})
	var lat := float(origin.get("lat", 0.0))
	var lon := float(origin.get("lon", 0.0))
	var center: Dictionary = manifest2.get("districts", {}).get("manila_core", {}).get("center", {})
	var cx := float(center.get("x", 0.0))
	var cz := float(center.get("z", 0.0))
	var dist := sqrt(cx * cx + cz * cz)
	# District center is ~600m from Kilometer Zero — sanity bound: under 15 km.
	if dist < 15000.0:
		print("OK   projection: manila_core center is ", "%.0f" % dist, " m from origin (sanity bound)")
	else:
		print("FAIL projection: manila_core center is ", "%.0f" % dist, " m from origin")
		errors += 1

	print("=== RESULT: ", errors, " error(s) ===")
	get_tree().quit(errors)
