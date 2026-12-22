class_name VehicleUpgrade
extends Resource
## A purchasable vehicle upgrade. `effects` holds additive modifiers keyed by
## VehicleData stat name (for example {"handling": 0.1, "acceleration": 0.8}).

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var slot: String = "performance" # performance, tires, brakes, comfort, utility
@export var cost: int = 0
@export var required_level: int = 1
@export var effects: Dictionary = {}
@export var compatible_categories: PackedStringArray = PackedStringArray()
@export var icon_name: String = "wrench"
