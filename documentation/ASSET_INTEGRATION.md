# Asset Integration — Metro Manila Ride

## Overview
This document details the asset organization, sourcing, optimization, and integration for Metro Manila Ride.

## Branding & Logo Integration

### Source Artwork
- **Supplied image:** `Metro Manila Ride_ Skyline Drive.png` (1536 × 1024 RGBA PNG, located in `~/Downloads/`, byte-identical to the project copy; no `.webp` source was present in the input directory).
- **Project copy:** `res://assets/UI/branding/Metro Manila Ride_ Skyline Drive.png` — original artwork, colors, text, vehicle, skyline, Philippine-inspired elements and transparency preserved byte-for-byte (SHA-256 `f8d22b18…f956cc6`). No artwork was generated, redrawn or modified.
- **Centralized config:** `res://resources/data/branding.tres` (`BrandingConfig`) accessed through `Branding.logo()`, `Branding.app_icon()`, `Branding.app_icon_small()` in `scripts/ui/branding.gd`. All screens reuse this single resource.

### App Icons (`res://assets/UI/branding/`)
Generated with `tools/build_branding_icons.py` from the original artwork (proportional contain-fit on deep-navy `#0A1020`, never stretched or cropped):
- `app_icon_1024.png`, `app_icon_512.png`, `app_icon_256.png`, `app_icon_128.png` — primary square icons.
- `app_icon_192.png` — Android legacy launcher icon.
- `app_icon_adaptive_foreground_432.png` — full logo inside the central 66 % Android adaptive safe zone (288 × 192 px) on transparent canvas.
- `app_icon_adaptive_background_432.png` — solid deep-navy adaptive background.

### Godot & Android Configuration
- `project.godot`:
  - `application/config/icon = "res://assets/UI/branding/app_icon_512.png"`
  - `application/boot_splash/image = "res://assets/UI/branding/Metro Manila Ride_ Skyline Drive.png"`, `show_image = true`, `stretch_mode = 1` (Keep), navy background.
  - `android/config/launcher_icon = "res://assets/UI/branding/app_icon_1024.png"`
- `export_presets.cfg` (Android preset): `launcher_icons/main_192x192`, `launcher_icons/adaptive_foreground_432x432`, `launcher_icons/adaptive_background_432x432`.
- **iOS / PC future:** `app_icon_1024.png` is ready for iOS AppIcon; `application/config/icon` applies to desktop icons.
- Removed the duplicate `res://assets/branding/key_art.png` and old `res://icon.svg`.

### Screen Usage
- **Main menu (`scripts/ui/main_menu.gd`):** full logo in the hero `BrandLogo` (`STRETCH_KEEP_ASPECT_CENTERED`, deep-navy `BrandPanel`, subtle fade-in) and `app_icon_small` in the top bar.
- **Loading screen (`scripts/ui/components/loading_screen.gd`):** complete logo (`BrandLogo`, 230 × 153, `STRETCH_KEEP_ASPECT_CENTERED`) plus small app icon in the brand row.
- **Splash screen:** project boot splash uses the complete logo on navy.

## 3D Asset Kits
- **Vehicles:** Kenney Car Kit (51 GLBs). Starter vehicle uses `res://assets/kenney/car_kit/Models/GLB format/sedan.glb` (`StarterSedan` scene, `res://resources/data/vehicles/sedan.tres`), with separate wheel nodes (`wheel-front-left`, `wheel-front-right`, `wheel-back-left`, `wheel-back-right`) animated by `VehicleController`.
- **Vehicle dynamics:** The project uses a documented `CharacterBody3D` arcade controller with four road-contact suspension rays, tuned mass response, wheel rotation/steering, and static-world collision. Four wheel contacts and barrier collision are verified in the development test track probe.
- **Roads & City:** Kenney City Kit Roads (`road_straight.glb`, `road_crossroad.glb`, `light_square.glb`, `construction_barrier.glb` used in `scenes/dev_test_track.tscn`) & City Kit Suburban (`tree-small.glb`, `tree-large.glb` in the dev track).
- **Nature:** Kenney Nature Kit 2.1 (329 GLB models). Streamed park/green-space scatter uses its `tree_default.glb` and `tree_palm.glb` models through `ChunkBuilder` MultiMeshes.
- **Modular buildings:** Kenney Building Kit (79 GLB models) is imported and retained for modular authored buildings and façade detail. Existing city building envelopes continue to follow the OSM footprints and heights, rather than substituting arbitrary kit modules for mapped geometry.
- **Downtown & Props:** Quaternius Downtown City MegaKit (335 glTF/GLB files).
- **Characters:** Quaternius Universal Base Characters (`Superhero_Male_FullBody.gltf` used by `PlayerCharacter`). Note: the standard free GLTF ships with 0 embedded skeletal animation clips; `PlayerCharacter` drives walk/idle motion procedurally.
- **Materials:** Poly Haven 1K/512 optimized StandardMaterial3D resources via `MaterialLibrary`.

### Asset Availability and Import Scope
- Kenney Nature Kit and Building Kit archives are retained at `res://assets/kenney_nature-kit.zip` and `res://assets/kenney_building-kit.zip`. Godot-ready GLB models are extracted to `res://assets/kenney/nature_kit/Models/GLTF format/` and `res://assets/kenney/building_kit/Models/GLB format/`; matching CC0 license notices are in `res://assets/licenses/`.
- The original GeoPackage archive and its extracted 550 MB database are retained under `res://assets/`. The extracted file keeps its supplied filename, `planet_120.651,14.444_121.555,15.081.gpkg`, rather than being renamed to `metro_manila.osm.gpkg`; `tools/build_map.py` points to that exact file. `assets/map/raw/.gdignore` prevents Godot from importing the database as a runtime resource.
- `.gitignore` excludes `assets/_archives/` and `assets/map/raw/` because GitHub rejects the supplied individual files above 100 MB. The processed runtime map is tracked; a fresh clone needs the original supplied archive/database restored locally before rerunning map generation.
- Quaternius Unity and Unreal FBX alternatives remain in the asset library, but their directories contain engine-specific duplicate models and case-mismatched texture references. `.gdignore` files keep Godot from importing those alternatives; the Godot-compatible GLTF exports remain available and are used by the project. The Godot import scan was rerun after this change with no case-mismatch warnings.

## Phase 1 Vehicle Audio & Touch Icons
- **Audio (`res://assets/audio/sfx/`):** Procedural placeholder `.wav` clips generated for `engine_idle`, `engine_rev`, `brake`, `horn`, `indicator_tick`, `door_open`, `door_close`, and `collision`, routed through `VehicleAudio` and `AudioManager` (`SFX` bus).
- **Touch Control Icons (`res://assets/icons/`):** Added `accelerator`, `brake`, `camera`, `door`, `handbrake`, `headlight`, `horn`, `indicator_left`, `indicator_right`, `steer_left`, `steer_right` SVGs registered in `DesignTokens.ICON_PATHS`.

## Map Data
- BBBike GeoPackage extract: Manila Core (1,238 chunks, 12,138 POIs, 21,763 nav nodes, 28,252 nav edges) and Quezon City Circle (1,594 chunks, 12,999 POIs, 29,188 nav nodes, 36,222 nav edges). Both districts use the same MetroManilaLocalENU coordinate frame.
- Street fixture nodes (street lamps, traffic signals, bollards) are generated from explicit OSM tags and batched as low-poly geometry in streamed chunks. No fixture is inferred for an untagged position. Kenney Nature Kit trees remain batched in mapped green areas; Kenney Building Kit models stay available for authored structures while real mapped building footprints and generated envelopes remain aligned with OSM.
