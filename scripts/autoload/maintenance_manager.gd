extends Node
## Vehicle condition, wear and repair. Condition data lives in the shared save
## profile (vehicles.owned[id]) so every career sees the same fleet.

signal condition_changed(vehicle_id: String, condition: float)
signal vehicle_repaired(vehicle_id: String, cost: int)
signal repair_failed(vehicle_id: String, reason: String)

const WEAR_PER_KM := 0.045
const MIN_CONDITION := 0.0
const MAX_CONDITION := 100.0
const FULL_REPAIR_COST := 8000
const BREAKDOWN_THRESHOLD := 15.0


func get_condition(vehicle_id: String) -> float:
	var entry := _owned_entry(vehicle_id)
	if entry.is_empty():
		return 0.0
	return clampf(float(entry.get("condition", 100.0)), MIN_CONDITION, MAX_CONDITION)


func get_odometer(vehicle_id: String) -> float:
	var entry := _owned_entry(vehicle_id)
	return float(entry.get("odometer_m", 0.0)) if not entry.is_empty() else 0.0


func get_fuel(vehicle_id: String) -> float:
	var entry := _owned_entry(vehicle_id)
	return float(entry.get("fuel", 0.0)) if not entry.is_empty() else 0.0


func component_health(vehicle_id: String, component: String) -> float:
	if component not in ["engine_health", "tire_health", "battery_health", "oil_condition", "brake_condition"]:
		return 0.0
	var entry := _owned_entry(vehicle_id)
	if entry.has(component):
		return clampf(float(entry[component]), 0.0, 100.0)
	var data := VehicleManager.get_vehicle(vehicle_id)
	return clampf(float(data.get(component)) if data != null else 0.0, 0.0, 100.0)


func condition_ratio(vehicle_id: String) -> float:
	return get_condition(vehicle_id) / MAX_CONDITION


func apply_wear(vehicle_id: String, distance_m: float) -> void:
	var entry := _owned_entry(vehicle_id)
	if entry.is_empty() or distance_m <= 0.0:
		return
	var km := distance_m / 1000.0
	var new_cond := clampf(float(entry.get("condition", 100.0)) - km * WEAR_PER_KM, MIN_CONDITION, MAX_CONDITION)
	entry["condition"] = snappedf(new_cond, 0.1)
	entry["odometer_m"] = float(entry.get("odometer_m", 0.0)) + distance_m
	condition_changed.emit(vehicle_id, entry["condition"])


func consume_fuel(vehicle_id: String, liters: float) -> void:
	var entry := _owned_entry(vehicle_id)
	if entry.is_empty():
		return
	entry["fuel"] = maxf(0.0, float(entry.get("fuel", 0.0)) - maxf(liters, 0.0))


func repair_cost(vehicle_id: String) -> int:
	if _owned_entry(vehicle_id).is_empty():
		return 0
	var missing := MAX_CONDITION - get_condition(vehicle_id)
	return int(round(FULL_REPAIR_COST * (missing / MAX_CONDITION)))


func repair(vehicle_id: String) -> bool:
	var entry := _owned_entry(vehicle_id)
	if entry.is_empty():
		repair_failed.emit(vehicle_id, "Vehicle is not owned.")
		return false
	var cost := repair_cost(vehicle_id)
	if cost <= 0:
		repair_failed.emit(vehicle_id, "Vehicle is already in perfect condition.")
		return false
	if not EconomyManager.debit(cost, "Repair: %s" % vehicle_id, "maintenance"):
		repair_failed.emit(vehicle_id, "Insufficient balance for repair.")
		return false
	entry["condition"] = MAX_CONDITION
	SaveManager.save_profile()
	condition_changed.emit(vehicle_id, MAX_CONDITION)
	vehicle_repaired.emit(vehicle_id, cost)
	return true


func needs_repair(vehicle_id: String) -> bool:
	return get_condition(vehicle_id) < 60.0


func is_breakdown_risk(vehicle_id: String) -> bool:
	return get_condition(vehicle_id) <= BREAKDOWN_THRESHOLD


func _owned_entry(vehicle_id: String) -> Dictionary:
	var owned: Dictionary = SaveManager.profile.get("vehicles", {}).get("owned", {})
	if not owned.has(vehicle_id):
		return {}
	var entry: Dictionary = owned[vehicle_id]
	return entry
