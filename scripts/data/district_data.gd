class_name DistrictData
extends Resource
## Playable map district metadata. Coordinates are in the shared local metric
## CRS (metres, +X east, -Z north of the Manila City Hall origin).

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var center: Vector2 = Vector2.ZERO
@export var bounds: Rect2 = Rect2()
@export var source_min_lon: float = 0.0
@export var source_min_lat: float = 0.0
@export var source_max_lon: float = 0.0
@export var source_max_lat: float = 0.0
@export var unlock_level: int = 1
@export var map_ready: bool = false
@export var chunk_count: int = 0
@export var building_count: int = 0
@export var poi_count: int = 0
@export var nav_node_count: int = 0
@export var nav_edge_count: int = 0
@export var phase: String = "future"
