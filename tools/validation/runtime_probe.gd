extends Node
## Runtime probe run as a scene (autoloads available). Exercises the full
## Phase 0 runtime: autoloads, profile, world streaming, booking, save.

func _ready() -> void:
	await get_tree().process_frame
	var errors := 0
	print("=== PHASE 0 RUNTIME VALIDATION ===")

	for n in ["SettingsManager","SaveManager","AudioManager","EconomyManager","ProgressionManager","MaintenanceManager","VehicleManager","PlayerManager","MapManager","NavigationManager","WorldManager","BookingManager","UIManager","GameManager"]:
		if get_node_or_null("/root/" + n) == null:
			print("FAIL autoload: ", n)
			errors += 1
	if errors == 0:
		print("OK   all 14 autoloads registered")

	SaveManager.load_profile()
	print("OK   profile loaded, top-level keys: ", SaveManager.profile.keys().size())

	if not WorldManager.prepare_world("manila_core"):
		print("FAIL prepare_world")
		errors += 1
	else:
		print("OK   world prepared, spawn=", WorldManager.spawn_position())
		print("OK   nav graph loaded: ", NavigationManager.has_graph())
		print("OK   streamed chunks active: ", MapManager.pending_count(), " pending")

	# A previously persisted active booking (from an earlier run) must be
	# cancelled first — this also exercises the cancel path.
	if BookingManager.has_active_booking():
		BookingManager.cancel_booking()
		print("OK   stale active booking cancelled")

	# Find two routable POIs: search broader and verify each snaps to the graph.
	var results: Array = NavigationManager.search_pois("Rizal", "", 30)
	var pickup_poi: Dictionary = {}
	var dropoff_poi: Dictionary = {}
	for cand in results:
		var p := Vector2(float(cand.get("x", 0.0)), float(cand.get("z", 0.0)))
		if NavigationManager.nearest_node(p, 300.0) < 0:
			continue
		if pickup_poi.is_empty():
			pickup_poi = cand
		elif p.distance_to(Vector2(float(pickup_poi.get("x", 0.0)), float(pickup_poi.get("z", 0.0)))) > 800.0:
			dropoff_poi = cand
			break
	var booking = BookingManager.request_ride(pickup_poi, dropoff_poi)
	if booking == null:
		print("FAIL request_ride (pickup=", pickup_poi.get("name", "?"), " dropoff=", dropoff_poi.get("name", "?"), ")")
		errors += 1
	else:
		print("OK   booking created: ", booking.id, " fare=", booking.fare_total, " distance_m=", int(booking.distance_m))
		var pts: int = BookingManager.guidance_points().size()
		if pts >= 2:
			print("OK   guidance points: ", pts)
		else:
			print("FAIL guidance points: ", pts)
			errors += 1

	var saved: bool = SaveManager.save_profile()
	if saved:
		print("OK   save_profile")
	else:
		print("FAIL save_profile")
		errors += 1

	print("=== RESULT: ", errors, " error(s) ===")
	get_tree().quit(errors)
