# Technical Decisions — Metro Manila Ride

## Vehicle Physics (`VehicleController` on `CharacterBody3D`)
- **Why `CharacterBody3D` over `VehicleBody3D`**: The imported Kenney Car Kit GLBs (`sedan.glb`, `taxi.glb`, `suv.glb`, `van.glb`) ship with separate wheel `MeshInstance3D` nodes (`wheel-front-left`, `wheel-front-right`, `wheel-back-left`, `wheel-back-right`) whose origin is at the wheel center, without Jolt suspension rigging. Driving a `CharacterBody3D` with `move_and_slide()`, explicit wheel spin (`rotation.x += (speed / radius) * delta`), front-wheel steering (`rotation.y`), and body roll (`_visual.rotation.z`) gives predictable, tuned mobile arcade handling with zero Jolt suspension jitter on flat/streamed road surfaces while still performing real solid collision (`collision_layer = 2`, `collision_mask = 1`) against `StaticBody3D` world geometry.
- **Speed-sensitive steering**: `turn_rate = 2.05 * handling * clamp(speed / 4.5, 0, 1) * lerp(1.0, 0.42, speed_ratio)`. High speeds damp turn rate to prevent spinning out; handbrake multiplies turn rate by `1.35` and applies `1.5x` braking.
- **Reverse**: Limited to `32%` of `max_speed` (`REVERSE_FRACTION = 0.32`).

## Input Mapping (`GameManager._setup_input_map()`)
- `accelerate`: `W` / `Up`
- `brake`: `S` / `Down`
- `steer_left`: `A` / `Left`
- `steer_right`: `D` / `Right`
- `handbrake`: `Space`
- `interact`: `E` (enter / exit vehicle)
- `horn`: `H`
- `camera`: `C` (cycle camera preset)
- `headlights`: `L`
- `indicator_left`: `Q`
- `indicator_right`: `R`
- `pause`: `Escape`
- Android touch controls feed the same `InputMap` actions via `Input.action_press` / `action_release` and support both left/right buttons and the draggable `SteeringWheel` control (`steering_mode` setting).

## Camera System (`ChaseCamera`)
- Separate walking (`distance = 3.8 m`, `height = 1.85 m`, `fov = 62`) and driving presets (`Normal` 7.2m, `Far` 10.2m, `Hood/Close` 4.6m).
- Exponential damping (`1.0 - exp(-smooth * delta)`) and speed-reactive FOV (`64°` → `72°`).
- Physics raycast (`PhysicsRayQueryParameters3D`, `collision_mask = 1`) pulls the camera forward if world geometry obstructs the line of sight.

## Scene Integration
- `GameWorld` (`scenes/game_world.tscn`) spawns `StarterSedan` (`PlayerVehicle`), `PlayerCharacter` (`Player`), `VehicleAudio`, `ChaseCamera`, and `HUD` inside the streamed Metro Manila world (`WorldManager`).
- `DevTestTrack` (`scenes/dev_test_track.tscn`) provides an isolated Kenney City Kit Roads test environment with `StaticBody3D` perimeter barriers for Phase 1 physics and collision QA without modifying the real geographic map.
- **Overlapping district chunks:** Manila Core keeps its existing `<cx>_<cz>.json` filenames for compatibility. Other districts use `<district>_<cx>_<cz>.json` so overlapping geographic bounds cannot overwrite each other.
- **Streamed city collision:** roads, building walls and roofs each get static trimesh collision inside their chunk body on world layer 1 (vehicle mask 1). This is validated for active chunks in both districts; collision mesh cost still needs profiling on target Android devices before Phase 2 performance is signed off.
- **Kit usage:** Nature Kit trees are used as green-area MultiMeshes. Building Kit parts remain an authored modular library; OSM footprint-derived buildings stay procedural to preserve map alignment.

## Audio (`VehicleAudio` & `AudioManager`)
- `AudioManager` owns `Music`, `SFX`, and `UI` buses.
- Phase 1 ships procedural placeholder `.wav` clips in `res://assets/audio/sfx/` (`engine_idle`, `engine_rev`, `brake`, `horn`, `indicator_tick`, `door_open`, `door_close`, `collision`) so all audio hooks execute and are audible in-game; these should be replaced with recorded/licensed SFX in a later polish pass.

## Extensibility (`VehicleData`)
- `VehicleData` (`scripts/data/vehicle_data.gd`) includes `mass_kg`, `wheel_radius_m`, `fuel_capacity_l`, `fuel_consumption_l_per_km`, `engine_health`, `tire_health`, `battery_health`, `oil_condition`, `daily_upkeep`, and `supported_careers` for Phases 6, 7, and 14.
