class_name MaterialLibrary
extends RefCounted
## Registry for the shared Poly Haven StandardMaterial3D resources plus
## lightweight procedural materials used by streamed map geometry.

const MATERIAL_DIR := "res://resources/materials"
const POLYHAVEN_NAMES := {
	"clean_asphalt": "res://resources/materials/polyhaven_clean_asphalt.tres",
	"asphalt_02": "res://resources/materials/polyhaven_asphalt_02.tres",
	"road_damaged": "res://resources/materials/polyhaven_road_damaged_clean.tres",
	"concrete_pavement": "res://resources/materials/polyhaven_concrete_pavement_02.tres",
	"concrete_pavers": "res://resources/materials/polyhaven_concrete_pavers.tres",
	"concrete_wall": "res://resources/materials/polyhaven_concrete_wall_001.tres",
	"brick_wall": "res://resources/materials/polyhaven_brick_wall_04.tres",
}

static var _cache: Dictionary = {}


static func register(name: String, material: Material) -> void:
	_cache[name] = material


static func get_material(name: String) -> Material:
	if _cache.has(name):
		return _cache[name]
	var mat: Material = null
	if POLYHAVEN_NAMES.has(name):
		mat = load(POLYHAVEN_NAMES[name]) as Material
	else:
		mat = _procedural(name)
	if mat == null:
		push_warning("MaterialLibrary: unknown material '%s'" % name)
		return null
	_cache[name] = mat
	return mat


static func preload_all() -> void:
	for name in POLYHAVEN_NAMES.keys():
		get_material(name)
	# Procedural helper materials for map ground cover.
	get_material("area_fill")
	get_material("water")
	get_material("tree_canopy")
	get_material("building_roof")


static func _vertex_color_material(color: Color, roughness: float = 0.9, specular: float = 0.3) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true
	m.roughness = roughness
	m.metallic = 0.0
	m.metallic_specular = specular
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _procedural(name: String) -> Material:
	match name:
		"area_fill":
			return _vertex_color_material(Color(1, 1, 1, 1), 0.95, 0.15)
		"water":
			var w := _vertex_color_material(Color(0.22, 0.45, 0.62, 1.0), 0.18, 0.55)
			return w
		"tree_canopy":
			return _vertex_color_material(Color(0.34, 0.55, 0.32, 1.0), 0.9, 0.2)
		"building_roof":
			return _vertex_color_material(Color(1, 1, 1, 1), 0.85, 0.25)
		"road_marking":
			return _vertex_color_material(Color(1.0, 0.78, 0.3, 0.9), 0.8, 0.1)
		"street_prop":
			return _vertex_color_material(Color(1, 1, 1, 1), 0.75, 0.2)
		"ground":
			return _vertex_color_material(Color(0.16, 0.2, 0.22, 1.0), 1.0, 0.1)
	return null
