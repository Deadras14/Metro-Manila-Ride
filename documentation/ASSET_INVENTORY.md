# Asset Inventory — Metro Manila Ride

All runtime assets reside under `res://assets/`, with original archives retained in `res://assets/_archives/` (`.gdignore` applied) and raw map data in `res://assets/map/raw/` (`.gdignore` applied).

## 1. 3D Asset Kits
| Pack | Location | Model Count | Format(s) | Game Purpose |
| :--- | :--- | :--- | :--- | :--- |
| **Kenney Car Kit (3.1)** | `res://assets/kenney/car_kit/` | 150 files (51 GLBs) | GLB, FBX, OBJ | Drivable & traffic vehicles (starter sedan uses `sedan.glb`) |
| **Kenney City Kit Roads (1.1)** | `res://assets/kenney/city_kit_roads/` | 201 files | GLTF, FBX, OBJ, DAE, STL | Road sections, intersections, traffic props |
| **Kenney City Kit Suburban (2.0)** | `res://assets/kenney/city_kit_suburban/` | 120 files | GLB, FBX, OBJ | Residential houses and neighborhood structures |
| **Kenney Building Kit** | `res://assets/kenney/building_kit/` | 79 GLB models | GLB | Modular walls, windows, roofs and architectural details; available for authored structures |
| **Kenney Nature Kit (2.1)** | `res://assets/kenney/nature_kit/` | 329 GLB models | GLTF/GLB | Tree and nature library; `tree_default.glb` and `tree_palm.glb` used by streamed green areas |
| **Quaternius Downtown City MegaKit** | `res://assets/quaternius/downtown_city_megakit/` | 459 files (335 glTF/GLB) | glTF/GLB | Downtown buildings, street props, urban clutter |
| **Quaternius Universal Base Characters** | `res://assets/quaternius/universal_base_characters/` | 44 files | glTF, FBX | Driver and passenger character foundations (`Superhero_Male_FullBody.gltf` / `Female`) |

*The original Nature Kit and Building Kit zip files are retained in `res://assets/`; extracted Godot-ready models are under `res://assets/kenney/`.*

## 2. Poly Haven PBR Materials (`res://assets/polyhaven/` & `res://resources/materials/`)
Each material uses 1K albedo/normal + 512 roughness/AO textures and is registered in `MaterialLibrary`:
- `clean_asphalt` → `polyhaven_clean_asphalt.tres`
- `asphalt_02` → `polyhaven_asphalt_02.tres`
- `road_damaged_clean` → `polyhaven_road_damaged_clean.tres`
- `concrete_pavement_02` → `polyhaven_concrete_pavement_02.tres`
- `concrete_pavers` → `polyhaven_concrete_pavers.tres`
- `concrete_wall_001` → `polyhaven_concrete_wall_001.tres`
- `brick_wall_04` → `polyhaven_brick_wall_04.tres`

## 3. UI, Fonts & Branding
- **Typography:** Inter (`Regular`, `Medium`, `SemiBold`, `Bold` TTF) in `res://assets/fonts/inter/`
- **Icons:** 23 custom SVG icons in `res://assets/icons/` (generated via `generate_icons.py`)
- **Branding:** `res://assets/UI/branding/` — original logo `Metro Manila Ride_ Skyline Drive.png` (1536×1024), primary square icons `app_icon_{1024,512,256,128}.png`, Android `app_icon_192.png`, adaptive `app_icon_adaptive_{foreground,background}_432.png`; centralized via `res://resources/data/branding.tres` (`BrandingConfig`) and `scripts/ui/branding.gd`

## 4. Geographic Data (`res://assets/map/`)
- **Raw:** `planet_120.651,14.444_121.555,15.081.gpkg` (550 MB BBBike OSM GeoPackage, `.gdignore`d)
- **Processed:** `manifest.json`, `districts.json`, `pois.json` (25,137 POIs), navigation graphs for Manila Core and Quezon City Circle, and 2,832 streamed 256m×256m chunks in `chunks/` (1,238 Manila Core and 1,594 Quezon City Circle).
