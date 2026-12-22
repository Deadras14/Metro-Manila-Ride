# Architecture — Metro Manila Ride

## System Overview
Metro Manila Ride is structured around a modular Godot 4.8 architecture utilizing autoload managers for global state, streaming map chunks for real-world geography, separate navigation graphs for routing, and a clean UI theme system.

## Autoload Managers (`scripts/autoload/`)
1. `SettingsManager` — Theme, graphics quality, audio bus volumes, touch controls, steering mode (`buttons` / `wheel`), selected district, camera shake, and route guidance preferences (`user://settings.cfg`).
2. `SaveManager` — Versioned atomic career profile (`user://saves/profile.json` + `.bak.json`), vehicle ownership/condition, and district-validated world checkpoints (vehicle and on-foot position).
3. `AudioManager` — Audio buses (`Master`, `Music`, `SFX`, `UI`) and pooled UI/SFX playback.
4. `EconomyManager` — Wallet balance, credits/debits, and transaction ledger.
5. `ProgressionManager` — Driver level, XP, and unlock progression.
6. `MaintenanceManager` — Vehicle condition, wear, fuel, and repair costs.
7. `VehicleManager` — Vehicle catalog (`res://resources/data/vehicles/`), ownership, upgrades, and effective stats.
8. `PlayerManager` — Player profile, active career (`passenger_driver`, future `delivery_rider`), and trip statistics.
9. `MapManager` — 256m×256m streamed chunk loading and instancing around the active focus.
10. `NavigationManager` — Road graph A* pathfinding and POI search (`assets/map/processed/nav/`).
11. `WorldManager` — Streamed 3D world environment, sun, ground plane, and spawn point resolution.
12. `BookingManager` — Passenger ride lifecycle, fare quotes, and route guidance.
13. `UIManager` — Shared `Theme`, modal host, toasts, and loading screen.
14. `GameManager` — Top-level state machine (`BOOT`, `MENU`, `LOADING`, `PLAYING`, `PAUSED`), `InputMap` registration, and scene transitions.

## Phase 1 Additions
- **Player Character (`PlayerCharacter`, `scripts/player/player_character.gd`, `scripts/player/player_character.tscn`)**: `CharacterBody3D` handling walking, running, smooth orientation, walk-cycle bob, proximity vehicle detection, and `interact` (`E`) entry/exit.
- **Starter Vehicle (`StarterSedan`, `scripts/vehicle/starter_sedan.tscn`, `BaseVehicle`, `scripts/vehicle/base_vehicle.tscn`)**: `CharacterBody3D`-based `VehicleController` (`scripts/world/vehicle_controller.gd`) bound to `VehicleData` (`res://resources/data/vehicles/sedan.tres`), providing mass-tuned acceleration/braking, speed-sensitive steering, direction-aware reverse, handbrake, four-ray suspension, wheel spin/steering visuals, collision with `StaticBody3D` obstacles, and actual `P`/`R`/`N`/`D` gear state.
- **Vehicle Audio (`VehicleAudio`, `scripts/vehicle/vehicle_audio.gd`)**: 3D audio rig attached to the active vehicle for engine idle/rev crossfade, braking, horn, indicator tick, door open/close, and collision impact sounds.
- **Chase Camera (`ChaseCamera`, `scripts/world/chase_camera.gd`)**: Smooth third-person camera with separate walking and driving modes, 3 driving camera presets (`C` / camera button), raycast collision avoidance, and speed-reactive FOV.
- **Driving HUD (`HUD`, `scripts/ui/hud.gd`)**: Displays speed (km/h), actual gear (`P`/`R`/`N`/`D`), fuel, aggregate condition, engine and tire health, headlight/indicator status, interaction prompt, street name, wallet balance, trip card, pause menu, and touch controls (steering buttons or virtual `SteeringWheel`, pedals, handbrake, horn, camera, headlights, and indicators).
- **Development Test Scene (`scenes/dev_test_track.tscn`)**: Isolated Phase 1 test track using Kenney City Kit Roads, Suburban trees, and `StaticBody3D` barriers; kept separate from `scenes/game_world.tscn` (the real Metro Manila streamed map).
- **District selection:** the Home hero selects an available district from `MapManager.district_index`, persists it through `SettingsManager`, and loads its navigation graph. Quezon City Circle is available alongside Manila Core; an active passenger booking locks district changes to its own district.
- **Streamed world:** Manila Core and Quezon City Circle share the MetroManilaLocalENU coordinate frame. Nature Kit palms and broadleaf trees are batched in streamed green areas; OSM roads/building footprints are generated from district data and receive static chunk collision. Building Kit remains available for authored modular structures without replacing real footprints.
- **Chunk identity and props:** the district index provides stable district-scoped chunk IDs, 256 m bounds, and generated cardinal neighbors. `MapManager` exposes these on each loaded chunk root together with stream status. OSM-tagged street lamps, traffic signals, and bollards are batched per chunk; road markings are drawn only where OSM provides multi-lane, bidirectional metadata.
