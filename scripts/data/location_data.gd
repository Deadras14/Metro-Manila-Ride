class_name LocationData
extends Resource
## A named, searchable point of interest in the shared geographic database.

@export var id: String = ""
@export var display_name: String = ""
@export var category: String = "services"
@export var kind: String = ""
@export var district: StringName = &""
@export var position: Vector2 = Vector2.ZERO
@export var lat: float = 0.0
@export var lon: float = 0.0
@export var street: String = ""
