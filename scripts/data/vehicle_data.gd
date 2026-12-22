class_name VehicleData
extends Resource
## Static definition of a drivable vehicle. Shared by every career
## (Passenger Driver now, Delivery Rider and future careers later).
## Fields added for later phases (fuel, condition, health) have sensible
## defaults so existing .tres files remain valid without edits.

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var category: String = "sedan" # sedan, suv, van, taxi, delivery
@export var brand_line: String = ""
@export var model_scene: PackedScene
@export var model_scale: float = 1.0

# --- Driving / physics tuning ---------------------------------------------
@export var mass_kg: float = 1250.0
@export var seats: int = 4
@export var trunk_capacity_kg: float = 60.0
@export var top_speed_kph: float = 150.0
@export var acceleration: float = 9.0
@export var handling: float = 1.0
@export var braking: float = 1.0
@export var steering_angle_deg: float = 32.0
@export var wheel_radius_m: float = 0.3
@export_enum("Automatic", "Manual") var transmission_type: String = "Automatic"

# --- Ownership / economy ---------------------------------------------------
@export var base_price: int = 0
@export var unlock_level: int = 1
@export var default_owned: bool = false
@export var supported_careers: PackedStringArray = PackedStringArray(["passenger_driver", "delivery_rider"])
@export var daily_upkeep: int = 0

# --- Fuel & condition (Phase 6 hooks, initialized here) --------------------
@export var base_condition: float = 100.0
@export var fuel_capacity_l: float = 45.0
@export var fuel_consumption_l_per_100km: float = 7.5
@export var engine_health: float = 100.0
@export var tire_health: float = 100.0
@export var battery_health: float = 100.0
@export var oil_condition: float = 100.0
@export var brake_condition: float = 100.0
