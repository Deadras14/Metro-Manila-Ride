extends Node
## Vehicle catalog, ownership and upgrade installation. All careers share the
## same garage data stored in SaveManager.profile.vehicles.

signal active_vehicle_changed(vehicle: VehicleData)
signal vehicle_purchased(vehicle_id: String)
signal vehicle_upgrade_installed(vehicle_id: String, upgrade_id: String)
signal purchase_failed(vehicle_id: String, reason: String)

const VEHICLE_DIR := "res://resources/data/vehicles"
const UPGRADE_DIR := "res://resources/data/upgrades"

var _catalog: Dictionary = {}      # String -> VehicleData
var _upgrades: Dictionary = {}     # String -> VehicleUpgrade
var _active_id: String = ""


func _ready() -> void:
	_load_catalog()
	if SaveManager.has_signal("profile_loaded"):
		SaveManager.profile_loaded.connect(_sync_from_profile)
	_sync_from_profile()


func _load_catalog() -> void:
	for path in _list_tres(VEHICLE_DIR):
		var res := load(path)
		if res is VehicleData:
			var v: VehicleData = res
			_catalog[String(v.id)] = v
	for path in _list_tres(UPGRADE_DIR):
		var res := load(path)
		if res is VehicleUpgrade:
			var u: VehicleUpgrade = res
			_upgrades[String(u.id)] = u


func _list_tres(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.ends_with(".tres") or f.ends_with(".res"):
			out.append(dir_path.path_join(f))
	out.sort()
	return out


func _sync_from_profile() -> void:
	var id := str(SaveManager.profile.get("vehicles", {}).get("active", ""))
	if _active_id != id:
		_active_id = id
		active_vehicle_changed.emit(active_vehicle())


func catalog() -> Array[VehicleData]:
	var out: Array[VehicleData] = []
	for id in _catalog.keys():
		out.append(_catalog[id])
	return out


func upgrades_catalog() -> Array[VehicleUpgrade]:
	var out: Array[VehicleUpgrade] = []
	for id in _upgrades.keys():
		out.append(_upgrades[id])
	return out


func get_vehicle(vehicle_id: String) -> VehicleData:
	return _catalog.get(vehicle_id, null)


func get_upgrade(upgrade_id: String) -> VehicleUpgrade:
	return _upgrades.get(upgrade_id, null)


func owned_ids() -> Array[String]:
	var out: Array[String] = []
	var owned: Dictionary = SaveManager.profile.get("vehicles", {}).get("owned", {})
	var keys := owned.keys()
	keys.sort()
	for k in keys:
		out.append(str(k))
	return out


func is_owned(vehicle_id: String) -> bool:
	var owned: Dictionary = SaveManager.profile.get("vehicles", {}).get("owned", {})
	return owned.has(vehicle_id)


func active_vehicle_id() -> String:
	return _active_id


func active_vehicle() -> VehicleData:
	if _catalog.has(_active_id):
		return _catalog[_active_id]
	if not _catalog.is_empty():
		return _catalog[_catalog.keys()[0]]
	return null


func set_active_vehicle(vehicle_id: String) -> bool:
	if not is_owned(vehicle_id):
		return false
	SaveManager.profile["vehicles"]["active"] = vehicle_id
	_active_id = vehicle_id
	SaveManager.save_profile()
	active_vehicle_changed.emit(active_vehicle())
	return true


func can_purchase(vehicle_id: String) -> Dictionary:
	if not _catalog.has(vehicle_id):
		return {"ok": false, "reason": "Unknown vehicle."}
	if is_owned(vehicle_id):
		return {"ok": false, "reason": "Vehicle already owned."}
	var v: VehicleData = _catalog[vehicle_id]
	if ProgressionManager.level() < v.unlock_level:
		return {"ok": false, "reason": "Requires driver level %d." % v.unlock_level}
	if not EconomyManager.can_afford(v.base_price):
		return {"ok": false, "reason": "Insufficient balance."}
	return {"ok": true, "reason": ""}


func purchase(vehicle_id: String) -> bool:
	var check := can_purchase(vehicle_id)
	if not check["ok"]:
		purchase_failed.emit(vehicle_id, check["reason"])
		return false
	var v: VehicleData = _catalog[vehicle_id]
	if not EconomyManager.debit(v.base_price, "Vehicle purchase: %s" % v.display_name, "vehicle"):
		purchase_failed.emit(vehicle_id, "Insufficient balance.")
		return false
	var owned: Dictionary = SaveManager.profile["vehicles"]["owned"]
	owned[vehicle_id] = {
		"condition": v.base_condition,
		"fuel": v.fuel_capacity_l,
		"engine_health": v.engine_health,
		"tire_health": v.tire_health,
		"battery_health": v.battery_health,
		"oil_condition": v.oil_condition,
		"brake_condition": v.brake_condition,
		"upgrades": [],
		"odometer_m": 0.0,
		"purchased_unix": int(Time.get_unix_time_from_system()),
	}
	SaveManager.profile["vehicles"]["owned"] = owned
	SaveManager.save_profile()
	vehicle_purchased.emit(vehicle_id)
	return true


func installed_upgrades(vehicle_id: String) -> Array[String]:
	var out: Array[String] = []
	var entry := _owned_entry(vehicle_id)
	for u in entry.get("upgrades", []):
		out.append(str(u))
	return out


func can_install_upgrade(vehicle_id: String, upgrade_id: String) -> Dictionary:
	if not is_owned(vehicle_id):
		return {"ok": false, "reason": "Vehicle not owned."}
	if not _upgrades.has(upgrade_id):
		return {"ok": false, "reason": "Unknown upgrade."}
	if installed_upgrades(vehicle_id).has(upgrade_id):
		return {"ok": false, "reason": "Upgrade already installed."}
	var u: VehicleUpgrade = _upgrades[upgrade_id]
	var v: VehicleData = _catalog.get(vehicle_id)
	if v == null:
		return {"ok": false, "reason": "Unknown vehicle."}
	if not u.compatible_categories.is_empty() and not u.compatible_categories.has(v.category):
		return {"ok": false, "reason": "Not compatible with this vehicle."}
	if ProgressionManager.level() < u.required_level:
		return {"ok": false, "reason": "Requires driver level %d." % u.required_level}
	if not EconomyManager.can_afford(u.cost):
		return {"ok": false, "reason": "Insufficient balance."}
	return {"ok": true, "reason": ""}


func install_upgrade(vehicle_id: String, upgrade_id: String) -> bool:
	var check := can_install_upgrade(vehicle_id, upgrade_id)
	if not check["ok"]:
		purchase_failed.emit(vehicle_id, check["reason"])
		return false
	var u: VehicleUpgrade = _upgrades[upgrade_id]
	if not EconomyManager.debit(u.cost, "Upgrade: %s" % u.display_name, "upgrade"):
		return false
	var entry := _owned_entry(vehicle_id)
	var list: Array = entry.get("upgrades", [])
	list.append(upgrade_id)
	entry["upgrades"] = list
	SaveManager.save_profile()
	vehicle_upgrade_installed.emit(vehicle_id, upgrade_id)
	return true


func effective_stat(vehicle_id: String, stat_name: String) -> float:
	var v: VehicleData = _catalog.get(vehicle_id)
	if v == null:
		return 0.0
	var base_value := float(v.get(stat_name)) if stat_name in ["top_speed_kph", "acceleration", "handling", "braking", "trunk_capacity_kg", "seats"] else 0.0
	for upgrade_id in installed_upgrades(vehicle_id):
		if _upgrades.has(upgrade_id):
			var u: VehicleUpgrade = _upgrades[upgrade_id]
			if u.effects.has(stat_name):
				base_value += float(u.effects[stat_name])
	return base_value


func _owned_entry(vehicle_id: String) -> Dictionary:
	var owned: Dictionary = SaveManager.profile.get("vehicles", {}).get("owned", {})
	if not owned.has(vehicle_id):
		return {}
	return owned[vehicle_id]
