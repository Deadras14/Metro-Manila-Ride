class_name FareProfile
extends Resource
## Fare calculation profile. The same structure supports ride-hailing now and
## delivery fee profiles in future phases.

@export var id: StringName = &"standard_fare"
@export var display_name: String = "Standard Fare"
@export var currency: String = "PHP"
@export var currency_symbol: String = "₱"
@export var base_fare: float = 45.0
@export var per_km: float = 15.0
@export var per_minute: float = 2.0
@export var minimum_fare: float = 65.0
@export var platform_fee_percent: float = 0.12
@export var night_multiplier: float = 1.15
@export var surge_multiplier: float = 1.0
@export var average_speed_kph: float = 22.0
@export var included_waiting_minutes: float = 3.0
@export var waiting_per_minute: float = 3.0


func quote(distance_m: float, waiting_minutes: float = 0.0, is_night: bool = false) -> Dictionary:
	var km := maxf(distance_m, 0.0) / 1000.0
	var travel_minutes := (km / maxf(average_speed_kph, 1.0)) * 60.0
	var time_fare := travel_minutes * per_minute
	var distance_fare := km * per_km
	var subtotal := base_fare + distance_fare + time_fare
	subtotal = maxf(subtotal, minimum_fare)
	var extra_wait := maxf(waiting_minutes - included_waiting_minutes, 0.0) * waiting_per_minute
	subtotal += extra_wait
	var multiplier := surge_multiplier * (night_multiplier if is_night else 1.0)
	subtotal *= multiplier
	var platform_fee := subtotal * platform_fee_percent
	var total := subtotal + platform_fee
	return {
		"profile": String(id),
		"currency": currency,
		"distance_m": distance_m,
		"distance_km": snappedf(km, 0.01),
		"travel_minutes": snappedf(travel_minutes, 0.1),
		"base_fare": int(round(base_fare)),
		"distance_fare": int(round(distance_fare)),
		"time_fare": int(round(time_fare)),
		"waiting_fare": int(round(extra_wait)),
		"multiplier": multiplier,
		"platform_fee": int(round(platform_fee)),
		"total": int(round(total)),
	}
