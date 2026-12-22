# Technical Decisions — Metro Manila Ride

## Vehicle Physics (`VehicleController` on `CharacterBody3D`)
- **Why `CharacterBody3D` over `VehicleBody3D`**: The imported Kenney Car Kit GLBs (`sedan.glb`, `taxi.glb`, `suv.glb`, `van.glb`) ship with separate wheel `MeshInstance3D` nodes but no Jolt wheel/suspension rig. The custom arcade solution uses `move_and_slide()`, four downward suspension rays against world layer 1, bounded spring travel and damped chassis pitch, explicit wheel spin (`rotation.x += (speed / radius) * delta`), front-wheel steering, and visual body roll. The four-ray system was exercised on `DevTestTrack`; it keeps the existing mobile-friendly kinematic controller and real static-world collision (`collision_layer = 2`, `collision_mask = 1`).
- **Vehicle mass**: `VehicleData.mass_kg` scales the acceleration and braking response around the sedan's 1,250 kg baseline. This is a tunable arcade response model, not a rigid-body mass simulation.
- **Transmission**: Automatic is the default. W selects Drive, S selects Reverse once stopped, `P` selects Park at a stop, and `N` selects Neutral. W and S first slow a vehicle travelling in the opposite direction before changing direction.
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
- `gear_park`: `P`
- `gear_neutral`: `N`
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
- **Street fixtures and lane marks:** only explicit OSM lamp, signal, and bollard tags generate batched chunk props. Center markings require tagged bidirectional roads with at least two lanes; untagged lane layouts are not guessed. Markings are visual only and add no collision.
- **Chunk metadata:** generated district chunk indexes carry stable IDs, metric bounds, and cardinal neighbor IDs. Loaded roots publish these fields and their lifecycle status through node metadata so future streaming diagnostics can inspect the active world without another registry.
- **Performance scope:** the chunk builder batches road, building, area, water, marking, and prop geometry and limits streaming to two builds per frame with a 7 ms queue budget. Current validation is a headless Godot smoke test; Android frame-time, memory, draw-call, and physical device profiling remain open and block Phase 2 sign-off.

## Audio (`VehicleAudio` & `AudioManager`)
- `AudioManager` owns `Music`, `SFX`, and `UI` buses.
- Phase 1 ships procedural placeholder `.wav` clips in `res://assets/audio/sfx/` (`engine_idle`, `engine_rev`, `brake`, `horn`, `indicator_tick`, `door_open`, `door_close`, `collision`) so all audio hooks execute and are audible in-game; these should be replaced with recorded/licensed SFX in a later polish pass.

## Extensibility (`VehicleData`)
- `VehicleData` (`scripts/data/vehicle_data.gd`) includes `mass_kg`, `wheel_radius_m`, automatic/manual transmission configuration, `fuel_capacity_l`, `fuel_consumption_l_per_100km`, `engine_health`, `tire_health`, `battery_health`, `oil_condition`, `brake_condition`, `daily_upkeep`, and `supported_careers` for Phases 6, 7, and 14.
- **World checkpoint**: The shared `SaveManager` stores district, car position/yaw and the driver's on-foot position. Restore only occurs in the matching district and near a valid navigation edge. Checkpoints are written on normal menu/quit transitions, mobile app pause, and periodic vehicle distance saves.
