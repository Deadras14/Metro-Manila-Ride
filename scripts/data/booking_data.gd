class_name BookingData
extends Resource
## Serializable booking record shared by Passenger Driver rides and the future
## Delivery Rider careers (food, grocery, parcel). Only the passenger_ride kind
## is active in the initial release; other kinds are reserved values.

enum Kind { PASSENGER_RIDE, FOOD_DELIVERY, GROCERY_DELIVERY, PARCEL_DELIVERY }
enum Status { DRAFT, REQUESTED, ACCEPTED, DRIVER_EN_ROUTE, PICKED_UP, IN_TRANSIT, COMPLETED, CANCELLED }

@export var id: String = ""
@export var kind: int = Kind.PASSENGER_RIDE
@export var status: int = Status.DRAFT
@export var passenger_id: StringName = &""
@export var pickup_location_id: String = ""
@export var dropoff_location_id: String = ""
@export var pickup_point: Vector2 = Vector2.ZERO
@export var dropoff_point: Vector2 = Vector2.ZERO
@export var distance_m: float = 0.0
@export var duration_s: float = 0.0
@export var fare_total: int = 0
@export var fare_breakdown: Dictionary = {}
@export var district: StringName = &""
@export var vehicle_id: StringName = &""
@export var created_unix: int = 0
@export var completed_unix: int = 0
@export var rating: int = 0
@export var cargo_weight_kg: float = 0.0


func to_dict() -> Dictionary:
	return {
		"id": id,
		"kind": kind,
		"status": status,
		"passenger_id": String(passenger_id),
		"pickup_location_id": pickup_location_id,
		"dropoff_location_id": dropoff_location_id,
		"pickup_point": [pickup_point.x, pickup_point.y],
		"dropoff_point": [dropoff_point.x, dropoff_point.y],
		"distance_m": distance_m,
		"duration_s": duration_s,
		"fare_total": fare_total,
		"fare_breakdown": fare_breakdown,
		"district": String(district),
		"vehicle_id": String(vehicle_id),
		"created_unix": created_unix,
		"completed_unix": completed_unix,
		"rating": rating,
		"cargo_weight_kg": cargo_weight_kg,
	}


static func from_dict(data: Dictionary) -> BookingData:
	var b := BookingData.new()
	b.id = str(data.get("id", ""))
	b.kind = int(data.get("kind", Kind.PASSENGER_RIDE))
	b.status = int(data.get("status", Status.DRAFT))
	b.passenger_id = StringName(str(data.get("passenger_id", "")))
	b.pickup_location_id = str(data.get("pickup_location_id", ""))
	b.dropoff_location_id = str(data.get("dropoff_location_id", ""))
	b.pickup_point = _vec2(data.get("pickup_point", [0, 0]))
	b.dropoff_point = _vec2(data.get("dropoff_point", [0, 0]))
	b.distance_m = float(data.get("distance_m", 0.0))
	b.duration_s = float(data.get("duration_s", 0.0))
	b.fare_total = int(data.get("fare_total", 0))
	b.fare_breakdown = data.get("fare_breakdown", {})
	b.district = StringName(str(data.get("district", "")))
	b.vehicle_id = StringName(str(data.get("vehicle_id", "")))
	b.created_unix = int(data.get("created_unix", 0))
	b.completed_unix = int(data.get("completed_unix", 0))
	b.rating = int(data.get("rating", 0))
	b.cargo_weight_kg = float(data.get("cargo_weight_kg", 0.0))
	return b


static func _vec2(value: Variant) -> Vector2:
	if value is Array and value.size() >= 2:
		return Vector2(float(value[0]), float(value[1]))
	if value is Vector2:
		return value
	return Vector2.ZERO
