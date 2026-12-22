extends Node
## Booking lifecycle for Passenger Driver rides. Owns active booking state,
## route guidance data and fare settlement. Delivery booking kinds exist in
## BookingData for future careers; Phase 0 only dispatches passenger rides.

signal booking_created(booking: BookingData)
signal booking_state_changed(booking: BookingData)
signal booking_completed(booking: BookingData, summary: Dictionary)
signal booking_cancelled(booking: BookingData)
signal booking_failed(reason: String)

const FARE_RESOURCE := "res://resources/data/fares/standard_fare.tres"
const PASSENGER_DIR := "res://resources/data/passengers"
const PICKUP_RADIUS_M := 22.0
const DROPOFF_RADIUS_M := 26.0
const RECENT_LIMIT := 20
const XP_PER_RIDE := 60
const XP_PER_KM := 8.0

var fare_profile: FareProfile
var active_booking: BookingData = null
var active_route: Dictionary = {}
var _passengers: Array[PassengerData] = []


func _ready() -> void:
	_load_resources()
	if SaveManager.has_signal("profile_loaded"):
		SaveManager.profile_loaded.connect(_restore_from_profile)
	_restore_from_profile()


func _load_resources() -> void:
	fare_profile = load(FARE_RESOURCE) as FareProfile
	if fare_profile == null:
		fare_profile = FareProfile.new()
	_passengers.clear()
	var dir := DirAccess.open(PASSENGER_DIR)
	if dir == null:
		return
	for f in dir.get_files():
		if not f.ends_with(".tres"):
			continue
		var p := load(PASSENGER_DIR.path_join(f)) as PassengerData
		if p != null:
			_passengers.append(p)


func _restore_from_profile() -> void:
	active_booking = null
	active_route = {}
	var saved: Variant = SaveManager.profile.get("bookings", {}).get("active", null)
	if saved is Dictionary:
		var b := BookingData.from_dict(saved)
		if b.status != BookingData.Status.COMPLETED and b.status != BookingData.Status.CANCELLED and not b.id.is_empty():
			active_booking = b


func has_active_booking() -> bool:
	return active_booking != null


func is_loaded_saved_booking() -> bool:
	return active_booking != null and active_route.is_empty()


func passengers() -> Array[PassengerData]:
	return _passengers


func passenger_by_id(passenger_id: String) -> PassengerData:
	for p in _passengers:
		if String(p.id) == passenger_id:
			return p
	return null


func _pick_passenger(rng: RandomNumberGenerator) -> PassengerData:
	if _passengers.is_empty():
		return null
	var total := 0.0
	for p in _passengers:
		total += maxf(p.spawn_weight, 0.01)
	var roll := rng.randf() * total
	for p in _passengers:
		roll -= maxf(p.spawn_weight, 0.01)
		if roll <= 0.0:
			return p
	return _passengers[0]


func _now() -> int:
	return int(Time.get_unix_time_from_system())


func _poi_id(poi: Dictionary) -> String:
	return str(poi.get("id", ""))


func _poi_name(poi: Dictionary) -> String:
	return str(poi.get("name", "Unnamed place"))


func _poi_point(poi: Dictionary) -> Vector2:
	return Vector2(float(poi.get("x", 0.0)), float(poi.get("z", 0.0)))


func estimate_route(pickup: Dictionary, dropoff: Dictionary) -> Dictionary:
	var route := NavigationManager.find_route(_poi_point(pickup), _poi_point(dropoff))
	if not bool(route.get("found", false)):
		return {"found": false, "reason": str(route.get("reason", "unreachable")), "quote": {}}
	var quote := fare_profile.quote(float(route.get("distance_m", 0.0)), 0.0, _is_night())
	quote["total"] = int(round(float(quote["total"])))
	return {"found": true, "route": route, "quote": quote}


func _is_night() -> bool:
	var hour: int = int(Time.get_datetime_dict_from_system().get("hour", 12))
	return int(hour) >= 21 or int(hour) < 5


func request_ride(pickup: Dictionary, dropoff: Dictionary, requested_passenger_id: StringName = &"") -> BookingData:
	if active_booking != null:
		booking_failed.emit("Finish or cancel the current booking first.")
		return null
	if pickup.is_empty() or dropoff.is_empty():
		booking_failed.emit("Pickup and destination are required.")
		return null
	if _poi_id(pickup) == _poi_id(dropoff) and _poi_name(pickup) == _poi_name(dropoff):
		booking_failed.emit("Pickup and destination must be different places.")
		return null
	var route := NavigationManager.find_route(_poi_point(pickup), _poi_point(dropoff))
	if not bool(route.get("found", false)):
		booking_failed.emit("No drivable route found between these places.")
		return null
	var distance := float(route.get("distance_m", 0.0))
	if distance < 40.0:
		booking_failed.emit("Pickup and destination are too close to make a ride.")
		return null

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var passenger := passenger_by_id(String(requested_passenger_id)) if not requested_passenger_id.is_empty() else null
	if passenger == null:
		passenger = _pick_passenger(rng)
	var quote := fare_profile.quote(distance, 0.0, _is_night())
	var passenger_mult := passenger.fare_multiplier if passenger != null else 1.0
	var total := maxi(int(round(float(quote["total"]) * passenger_mult)), int(fare_profile.minimum_fare))
	quote["passenger_multiplier"] = passenger_mult
	quote["total"] = total

	var booking := BookingData.new()
	booking.id = "bk_%d_%d" % [_now(), rng.randi_range(1000, 9999)]
	booking.kind = BookingData.Kind.PASSENGER_RIDE
	booking.status = BookingData.Status.REQUESTED
	booking.passenger_id = passenger.id if passenger != null else &"commuter"
	booking.pickup_location_id = _poi_id(pickup)
	booking.dropoff_location_id = _poi_id(dropoff)
	booking.pickup_point = _poi_point(pickup)
	booking.dropoff_point = _poi_point(dropoff)
	booking.distance_m = distance
	booking.duration_s = float(route.get("duration_s", 0.0))
	booking.fare_total = total
	booking.fare_breakdown = quote
	booking.district = StringName(NavigationManager.district_id)
	booking.vehicle_id = StringName(VehicleManager.active_vehicle_id())
	booking.created_unix = _now()

	active_booking = booking
	active_route = {"points": route.get("points", PackedVector2Array()), "distance_m": distance, "target": "pickup"}
	_persist_active()
	booking_created.emit(booking)
	return booking


func accept_booking(driver_pos: Vector2 = Vector2.INF) -> bool:
	if active_booking == null:
		return false
	if active_booking.status != BookingData.Status.REQUESTED:
		return false
	active_booking.status = BookingData.Status.ACCEPTED
	if driver_pos == Vector2.INF:
		driver_pos = active_booking.pickup_point
	_compute_guidance(driver_pos)
	_persist_active()
	booking_state_changed.emit(active_booking)
	return true


func _compute_guidance(from_pos: Vector2) -> void:
	if active_booking == null:
		return
	if active_booking.status == BookingData.Status.ACCEPTED:
		var route := NavigationManager.find_route(from_pos, active_booking.pickup_point)
		if bool(route.get("found", false)):
			active_route = {"points": route.get("points", PackedVector2Array()), "distance_m": float(route.get("distance_m", 0.0)), "target": "pickup"}
		else:
			active_route = {"points": PackedVector2Array([from_pos, active_booking.pickup_point]), "distance_m": from_pos.distance_to(active_booking.pickup_point), "target": "pickup"}
	elif active_booking.status == BookingData.Status.IN_TRANSIT:
		var route2 := NavigationManager.find_route(from_pos, active_booking.dropoff_point)
		if bool(route2.get("found", false)):
			active_route = {"points": route2.get("points", PackedVector2Array()), "distance_m": float(route2.get("distance_m", 0.0)), "target": "dropoff"}
		else:
			active_route = {"points": PackedVector2Array([from_pos, active_booking.dropoff_point]), "distance_m": from_pos.distance_to(active_booking.dropoff_point), "target": "dropoff"}


func refresh_guidance(from_pos: Vector2) -> void:
	if active_booking == null:
		return
	_compute_guidance(from_pos)


func guidance_points() -> PackedVector2Array:
	return active_route.get("points", PackedVector2Array())


func guidance_target() -> String:
	return str(active_route.get("target", ""))


func guidance_distance_m() -> float:
	return float(active_route.get("distance_m", 0.0))


func target_point() -> Vector2:
	if active_booking == null:
		return Vector2.ZERO
	if active_booking.status == BookingData.Status.IN_TRANSIT:
		return active_booking.dropoff_point
	return active_booking.pickup_point


func status_label() -> String:
	if active_booking == null:
		return "Free roam"
	match active_booking.status:
		BookingData.Status.REQUESTED:
			return "Booking requested"
		BookingData.Status.ACCEPTED:
			return "Head to pickup"
		BookingData.Status.PICKED_UP:
			return "Passenger onboard"
		BookingData.Status.IN_TRANSIT:
			return "Drive to destination"
		BookingData.Status.COMPLETED:
			return "Ride completed"
		BookingData.Status.CANCELLED:
			return "Ride cancelled"
	return "Free roam"


func target_location_name() -> String:
	if active_booking == null:
		return ""
	if active_booking.status == BookingData.Status.IN_TRANSIT:
		return _location_name(active_booking.dropoff_location_id, "Destination")
	return _location_name(active_booking.pickup_location_id, "Pickup")


func passenger_display_name() -> String:
	if active_booking == null:
		return ""
	return _passenger_name(String(active_booking.passenger_id))


func update_driver_position(pos: Vector2) -> void:
	if active_booking == null:
		return
	var b := active_booking
	if b.status == BookingData.Status.REQUESTED:
		return
	if b.status == BookingData.Status.ACCEPTED:
		if pos.distance_to(b.pickup_point) <= PICKUP_RADIUS_M:
			b.status = BookingData.Status.IN_TRANSIT
			_compute_guidance(pos)
			_persist_active()
			booking_state_changed.emit(b)
	elif b.status == BookingData.Status.IN_TRANSIT:
		if pos.distance_to(b.dropoff_point) <= DROPOFF_RADIUS_M:
			complete_ride()


func complete_ride() -> void:
	if active_booking == null:
		return
	var b := active_booking
	b.status = BookingData.Status.COMPLETED
	b.completed_unix = _now()
	b.rating = 5
	b.fare_total = maxi(b.fare_total, int(fare_profile.minimum_fare))
	EconomyManager.credit(b.fare_total, "Ride fare: %s to %s" % [_location_name(b.pickup_location_id, "Pickup"), _location_name(b.dropoff_location_id, "Destination")], "fare")
	var xp_gained := XP_PER_RIDE + int(round(b.distance_m / 1000.0 * XP_PER_KM))
	ProgressionManager.add_xp(xp_gained, "Passenger ride completed")
	PlayerManager.record_ride_result(b.rating, b.distance_m, b.fare_total, String(b.district))
	_append_recent(b)
	var summary := {
		"fare_total": b.fare_total,
		"distance_m": b.distance_m,
		"duration_s": b.duration_s,
		"rating": b.rating,
		"xp_gained": xp_gained,
		"passenger": _passenger_name(String(b.passenger_id)),
		"pickup_name": _location_name(b.pickup_location_id, "Pickup"),
		"dropoff_name": _location_name(b.dropoff_location_id, "Destination"),
	}
	active_booking = null
	active_route = {}
	_clear_persisted_active()
	SaveManager.profile["stats"]["rides_completed"] = int(SaveManager.profile.get("stats", {}).get("rides_completed", 0)) + 1
	SaveManager.profile["stats"]["best_rating"] = maxi(int(SaveManager.profile.get("stats", {}).get("best_rating", 0)), b.rating)
	SaveManager.save_profile()
	booking_completed.emit(b, summary)


func cancel_booking() -> void:
	if active_booking == null:
		return
	var b := active_booking
	b.status = BookingData.Status.CANCELLED
	active_booking = null
	active_route = {}
	_clear_persisted_active()
	SaveManager.save_profile()
	booking_cancelled.emit(b)


func _location_name(location_id: String, fallback: String) -> String:
	var poi := NavigationManager.get_poi_by_id(location_id)
	if poi.is_empty():
		return fallback
	return _poi_name(poi)


func _passenger_name(passenger_id: String) -> String:
	var p := passenger_by_id(passenger_id)
	return p.display_name if p != null else passenger_id.capitalize()


func _append_recent(booking: BookingData) -> void:
	var bookings: Dictionary = SaveManager.profile.get("bookings", {})
	var recent: Array = bookings.get("recent", [])
	recent.push_front(booking.to_dict())
	if recent.size() > RECENT_LIMIT:
		recent.resize(RECENT_LIMIT)
	bookings["recent"] = recent
	SaveManager.profile["bookings"] = bookings


func _persist_active() -> void:
	if active_booking == null:
		return
	if not SaveManager.profile.has("bookings"):
		SaveManager.profile["bookings"] = {"recent": [], "completed_count": 0}
	SaveManager.profile["bookings"]["active"] = active_booking.to_dict()
	SaveManager.save_profile()


func _clear_persisted_active() -> void:
	if SaveManager.profile.has("bookings"):
		SaveManager.profile["bookings"].erase("active")
