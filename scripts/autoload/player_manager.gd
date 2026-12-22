extends Node
## Player identity, career selection and aggregated career results. Owns the
## player-facing profile facade; wallet/XP/condition stay in their managers.

signal career_changed(career_id: String)
signal profile_updated

const CAREER_PASSENGER := "passenger_driver"
const CAREER_DELIVERY := "delivery_rider"
const CAREER_NAMES := {
	"passenger_driver": "Passenger Driver",
	"delivery_rider": "Delivery Rider",
}


func _ready() -> void:
	if SaveManager.has_signal("profile_loaded"):
		SaveManager.profile_loaded.connect(_on_profile_loaded)


func _on_profile_loaded() -> void:
	profile_updated.emit()
	career_changed.emit(active_career())


func player_name() -> String:
	return str(SaveManager.profile.get("player", {}).get("name", "Biyahero"))


func set_player_name(new_name: String) -> void:
	var clean := new_name.strip_edges().substr(0, 24)
	if clean.is_empty():
		return
	SaveManager.profile["player"]["name"] = clean
	SaveManager.save_profile()
	profile_updated.emit()


func active_career() -> String:
	return str(SaveManager.profile.get("player", {}).get("career", CAREER_PASSENGER))


func career_display_name(career_id: String = "") -> String:
	var cid := career_id if not career_id.is_empty() else active_career()
	return str(CAREER_NAMES.get(cid, cid.capitalize()))


func is_career_unlocked(career_id: String) -> bool:
	return bool(SaveManager.profile.get("careers", {}).get(career_id, {}).get("unlocked", false))


func set_active_career(career_id: String) -> bool:
	if not is_career_unlocked(career_id):
		return false
	if SaveManager.profile["player"].get("career", "") == career_id:
		return true
	SaveManager.profile["player"]["career"] = career_id
	SaveManager.save_profile()
	career_changed.emit(career_id)
	profile_updated.emit()
	return true


func rating() -> float:
	return float(SaveManager.profile.get("player", {}).get("rating", 5.0))


func completed_rides() -> int:
	return int(SaveManager.profile.get("player", {}).get("completed_rides", 0))


func total_distance_m() -> float:
	return float(SaveManager.profile.get("player", {}).get("total_distance_m", 0.0))


func reserve_starting_credits() -> int:
	return SaveManager.STARTING_BALANCE


func record_ride_result(rating_value: int, distance_m: float, fare_earned: int, district_id: String = "manila_core") -> void:
	var p: Dictionary = SaveManager.profile["player"]
	var count := int(p.get("rating_count", 0))
	var current := float(p.get("rating", 5.0))
	var clamped := clampi(rating_value, 1, 5)
	if count <= 0:
		p["rating"] = float(clamped)
	else:
		p["rating"] = snappedf((current * count + clamped) / float(count + 1), 0.01)
	p["rating_count"] = count + 1
	p["completed_rides"] = int(p.get("completed_rides", 0)) + 1
	p["total_distance_m"] = float(p.get("total_distance_m", 0.0)) + maxf(distance_m, 0.0)
	p["total_earnings"] = int(p.get("total_earnings", 0)) + maxi(fare_earned, 0)

	var careers: Dictionary = SaveManager.profile.get("careers", {})
	var cid := active_career()
	if not careers.has(cid):
		careers[cid] = {"unlocked": true, "completed": 0, "earnings": 0}
	careers[cid]["completed"] = int(careers[cid].get("completed", 0)) + 1
	careers[cid]["earnings"] = int(careers[cid].get("earnings", 0)) + maxi(fare_earned, 0)
	SaveManager.profile["careers"] = careers

	var bookings: Dictionary = SaveManager.profile.get("bookings", {})
	bookings["completed_count"] = int(bookings.get("completed_count", 0)) + 1
	SaveManager.profile["bookings"] = bookings
	if not district_id.is_empty():
		SaveManager.profile["stats"]["favorite_district"] = district_id
	SaveManager.save_profile()
	profile_updated.emit()


func summary() -> Dictionary:
	return {
		"name": player_name(),
		"career": active_career(),
		"career_name": career_display_name(),
		"level": ProgressionManager.level(),
		"title": ProgressionManager.title(),
		"xp": ProgressionManager.total_xp(),
		"xp_next": ProgressionManager.xp_for_next_level(),
		"xp_into": ProgressionManager.xp_into_level(),
		"rating": rating(),
		"completed_rides": completed_rides(),
		"balance": EconomyManager.balance(),
		"balance_text": EconomyManager.format_money(EconomyManager.balance()),
		"vehicle": VehicleManager.active_vehicle(),
	}
