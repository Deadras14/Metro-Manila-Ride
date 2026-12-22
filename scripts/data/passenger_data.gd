class_name PassengerData
extends Resource
## Passenger archetype. Passenger generation uses these weights so the same
## pool can later serve ride-hailing and parcel/delivery recipients.

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var archetype: String = "commuter"
@export var fare_multiplier: float = 1.0
@export var patience_seconds: float = 120.0
@export var rating_sensitivity: float = 1.0
@export var prefers_quiet: bool = false
@export var luggage_kg: float = 5.0
@export var preferred_districts: PackedStringArray = PackedStringArray()
@export var active_hours: PackedStringArray = PackedStringArray(["morning", "afternoon", "evening"])
@export_range(0.0, 1.0) var spawn_weight: float = 0.5
@export var character_model: PackedScene
