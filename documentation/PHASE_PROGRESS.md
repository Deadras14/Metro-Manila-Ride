# Phase Progress — Metro Manila Ride

## Phase 0: Master Foundation & Core Systems
- [x] Repository setup & directory architecture.
- [x] Asset organization (Kenney, Quaternius, Poly Haven, Map GPKG).
- [x] Map conversion pipeline (`tools/build_map.py` & `gpkg_reader.py`).
- [x] Map processed output (`assets/map/processed/` chunks, nav graph, POIs).
- [x] Data resource definitions & `.tres` generation (vehicles, passengers, fares, upgrades, progression).
- [x] Core autoload managers (settings, save, audio, economy, progression, maintenance, vehicle, player, map, navigation, world, booking, ui, game).
- [x] UI Design System (`design_tokens.gd`, `ui_theme_builder.gd`, reusable components).
- [x] Main menu, settings panel, vehicle garage, and in-game HUD.
- [x] World streaming chunk builder, material library, and projection logic.
- [x] Vehicle arcade controller, chase camera, and guidance route ribbon.
- [x] Official game logo and app icon integration (`assets/UI/branding/`, square icons 1024/512/256/128/192, Android adaptive 432 foreground/background, `export_presets.cfg` launcher icons, `BrandingConfig` centralized resource, boot splash + main menu + loading screen verified with rendered screenshots; duplicate `assets/branding/key_art.png` and `icon.svg` removed).
- [x] Documentation suite creation (`GAME_DESIGN.md`, `ARCHITECTURE.md`, `ASSET_INVENTORY.md`, `ASSET_LICENSES.md`, `ASSET_INTEGRATION.md`, `MAP_PIPELINE.md`, `MAP_DATA_DICTIONARY.md`, `SAVE_SYSTEM.md`, `UI_DESIGN_SYSTEM.md`, `PHASE_PROGRESS.md`, `TECHNICAL_DECISIONS.md`).
- [x] Phase 0 & 1 QA validation passed in Godot 4.8 (`phase0_check.tscn`, `runtime_probe.tscn`, `world_probe.tscn`, `drive_probe.tscn`, `branding_probe.tscn`, plus the Phase 1 and test-track probes).

### Verified Fixes & Known Notes
- Renamed `StatusIndicator` → `AppStatusChip` (`scripts/ui/components/status_indicator.gd`) to avoid Godot 4.8 native class collision.
- Fixed `scripts/vehicle/vehicle_base.gd` syntax errors and separated inline GDScript out of `scripts/vehicle/starter_sedan.tscn` into `scripts/vehicle/starter_sedan_setup.gd`.
- Implemented `PlayerCharacter` (`scripts/player/player_character.gd`) and wired `VehicleController` + `PlayerCharacter` spawning and vehicle enter/exit in `scripts/world/game_world.gd`.
- Fixed untyped `Basis` inference in `scripts/world/chase_camera.gd`.
- **Audio note:** `AudioManager` bus routing is active; audio clips are not yet shipped in Phase 0.

### Phase 0 Verification Run (2026-12-23)
- Ran `tools/validation/phase0_check.tscn`: **0 errors**. All five core scenes, the checked project scripts, Manila map manifest/navigation/chunk sample, vehicle/passenger/fare/progression/upgrade resources, seven Poly Haven materials, the sedan model, and coordinate sanity check loaded successfully.
- Ran `runtime_probe.tscn`: **0 errors**. All 14 autoloads, profile load/save, `manila_core` preparation, navigation graph, active chunks, booking, and route guidance passed.
- Ran `world_probe.tscn`: **0 errors**. `GameWorld`, player, sedan, camera, HUD, and streamed geometry loaded and simulated.
- Fixed `drive_probe.gd` to enter the sedan through the normal player transition before applying input. The corrected probe passed: 41 chunks streamed, 288 mesh instances built, the sedan moved 31.8 m at 75.8 km/h, and steering changed heading.
- Ran `branding_probe.tscn`: **0 errors**. Logo, app icons, export preset references, main menu logo, and loading-screen logo passed.
- Re-ran `phase1_probe.tscn` after the district/map integration. Fixed its braking setup to isolate speed testing from streamed city collision and made its booking fixture choose a routeable POI pair. The updated run passed walking, entering, driving, steering, braking, reverse, handbrake, wheels, lights, camera, exiting, HUD, booking and audio. The save assertion alone could not pass because this managed run cannot write Godot `user://` data; the direct Phase 0 check passed, but it does not exercise profile persistence.
- Captured and inspected main menu and loading screen frames with the desktop Metal renderer on the M5 Mac. The headless screenshot probe is not valid with Godot's dummy renderer; the desktop screenshot probe completed and saved both frames under `/tmp`.
- Godot's import scan initially reported case mismatches from unused Quaternius Unity/Unreal FBX alternatives. Godot now ignores those alternative-format directories while preserving the source files; the subsequent import scan completed without those warnings. Active Godot GLTF assets and shared textures were reimported.
- The supplied asset set does not contain separate Kenney Nature Kit or Kenney Building Kit archives. This remains recorded as an asset availability limit; the existing Suburban and Quaternius kits provide the available vegetation and building assets.

## Phase 1: Player Controller and Vehicle Driving System
**Status:** Godot runtime and regression probes pass. Full Phase 1 sign-off is pending physical Android touch and multi-aspect-ratio testing, which is not available in this environment.

- [x] Player character (`PlayerCharacter`, CharacterBody3D): walking, running, smooth rotation, procedural idle/walk bob, camera follow when on foot.
- [x] Starter vehicle: reusable `BaseVehicle` (`scripts/vehicle/base_vehicle.tscn`) and `StarterSedan` (`scripts/vehicle/starter_sedan.tscn`) scenes using the Kenney `sedan.glb` model.
- [x] Vehicle physics (`VehicleController`): acceleration, direction-aware braking/reverse, speed-sensitive/tire-health steering, handbrake, four-ray spring suspension, wheel spin + front-wheel steering visuals, body roll, mass response, collision (`move_and_slide()` against static layer 1), speed limit.
- [x] Third-person `ChaseCamera`: smooth follow, adjustable distance/height, walking vs driving modes, 3 driving presets (`C` key / camera button), raycast collision handling, speed-reactive FOV.
- [x] Vehicle interaction: approach prompt, `E` / touch button enter and exit, player hidden and physics disabled while driving, safe exit beside driver door, single-owner transition handling in `GameWorld` (no duplicate input).
- [x] PC InputMap: `W/A/S/D/Arrows`, `Space` handbrake, `E` interact, `H` horn, `C` camera, `L` headlights, `Q`/`R` indicators, `P` Park, `N` Neutral, `Esc` pause.
- [x] Android touch controls: left/right steering buttons OR draggable `VirtualSteeringWheel` (`steering_mode` setting), accelerate/brake pedals, handbrake, horn, camera, headlights, left/right indicators, contextual Enter/Exit button; large touch targets with press states; “Always show touch controls” desktop-testing option.
- [x] Vehicle audio (`VehicleAudio` + `AudioManager`): engine idle/rev loops, braking, horn, indicator tick, door open/close, collision; clips are procedural Phase 1 placeholders in `assets/audio/sfx/`.
- [x] Driving HUD: speed km/h, actual gear `P/R/N/D`, fuel, aggregate condition, engine and tire health, headlight & indicator status, camera/horn/handbrake/pause controls, interaction prompt; wired to the shared managers.
- [x] `VehicleData` extended with `mass_kg`, `transmission_type`, `steering_angle_deg`, `wheel_radius_m`, `fuel_consumption_l_per_100km`, `engine_health`, `tire_health`, `battery_health`, `oil_condition`, `brake_condition`, and ownership.
- [x] Scene integration: `GameWorld` instantiates `StarterSedan` scene; isolated development test track `scenes/dev_test_track.tscn` with Kenney City Kit Roads and `StaticBody3D` barriers.
- [x] Automated QA: `tools/validation/phase1_probe.tscn` (gameplay, checkpoint round-trip, booking and audio) and `tools/validation/dev_track_probe.tscn` (four suspension contacts, solid collision and steering wheel); see current verification below.
- [x] Documentation updated (`ARCHITECTURE.md`, `ASSET_INTEGRATION.md`, `PHASE_PROGRESS.md`, `TECHNICAL_DECISIONS.md`).

### Phase 1 Known Notes / Limitations
- **Skeletal animation:** the free Quaternius `Superhero_Male_FullBody.gltf` ships with 0 animation clips; idle/walk/run are currently expressed procedurally (bob/sway). Real locomotion clips can be added without changing `PlayerCharacter`'s interface.
- **Streamed map colliders:** Phase 2 now creates static trimesh shapes for roads and mapped building surfaces per streamed chunk; both district smoke tests found collision shapes. Android collision cost has not yet been profiled.
- **Transmission:** Automatic is active by default with tested `P`/`R`/`N`/`D`; optional manual configuration is represented in `VehicleData` but manual shifting is not implemented.
- **Placeholder audio:** sound effects are procedurally generated WAV placeholders; replace with licensed recordings in a later polish pass.
- **Touch controls on desktop:** hidden unless a touchscreen is detected or “Always show touch controls” is enabled in Settings.

### Phase 1 Verification Run (2026-12-22)
- Ran `tools/validation/phase1_probe.tscn` in Godot 4.8 headless against the project autoloads and real `game_world.tscn`: **19 checks passed, 0 errors**. This covered walking, entry/exit, acceleration, braking, reverse, steering, handbrake, wheel rotation, gear/lights/indicator state, camera follow, collision configuration, HUD and audio stream presence, plus booking/save regressions.
- Ran `tools/validation/dev_track_probe.tscn`: **0 errors**; confirmed solid barrier collision and the virtual steering wheel is instantiated in wheel mode.
- Ran `tools/validation/runtime_probe.tscn`: **0 errors**; all 14 autoloads, profile load/save, world preparation, navigation graph, booking and guidance points passed.
- The touch layout was validated through the instantiated controls and wheel-mode probe. Physical Android device input and visual comfort across device aspect ratios were not tested in this run.
- Initial sandboxed run could not write Godot `user://` files; rerunning with writable Godot user data passed save validation. This was an execution permission issue, not a project save failure.

### Phase 1 Foundation Verification Update (2026-12-23)
- Ran `phase1_probe.tscn` with `MMR_GODOT_TEST_SAVE_DIR=/private/tmp/mmr_phase1_qa_saves`: **0 errors**. This tests player movement and entry/exit, acceleration/braking/reverse and braking while reversing, steering, handbrake, wheel rotation, P/R/N/D, synthetic touch steering, camera, HUD, world checkpoint profile/file round-trip, safe-position restore, older-profile defaults, booking, and audio. The isolated test directory keeps the existing player profile untouched.
- Ran `dev_track_probe.tscn`: **0 errors**. All four suspension rays contacted the test track, and the sedan collided with its static barrier.
- Physical Android device input, multi-aspect-ratio touch layout QA, and target-device performance profiling have not been performed.

### Main Menu Visual Refresh (2026-12-23)
- Replaced the flat logo/map hero with a live 3D low-poly Manila street vignette using the existing sedan and character models, custom city blocks, tropical palms, lane marks, and stylized lighting. Kept the passenger/driver profile and existing ride, Explore, Garage, and Settings flows.
- Expanded the hero and retained portrait-aware stacking in the shared responsive container.
- Rendered in Godot at 1280×720 and 390×844 window sizes. Both scene loads completed without logged script errors. Portrait stacking was observed; the small-window screenshot is scaled by the project's 1280×720 canvas setup and does not establish physical Android readability or touch comfort.

### Passenger Request Board (2026-12-23)
- Replaced manual pickup/destination setup in Explore with passenger ride offer cards built from real Manila Core POIs. Offers show passenger identity, pickup, destination, estimated fare, pickup distance and trip time; accepting starts the existing booking flow with the displayed passenger, then guides the driver to pickup and onward to drop-off.
- Home/Explore navigation now uses car/route icons and distinct selected, hover and focus states. The HUD free-roam hint points drivers to passenger requests.
- The current booking lifecycle marks pickup when the driver enters the pickup radius. Visible passenger spawning and the full passenger interaction remain future booking-system work; this UI does not claim those features are implemented.

### Bright Theme Pass (2026-12-23)
- Set warm white/soft mint to the first-launch default, with high-contrast teal actions and warm coral/amber status accents. Dark mode remains selectable in Settings.
- Rendered Home and passenger requests at 1280×720 in Godot; both screens used the bright palette and the project logged no script errors.

## Phase 2: Real Metro Manila 3D World (in progress)
- [x] Import and retain user-supplied Kenney Nature Kit 2.1 and Building Kit archives, Godot GLB models, and CC0 license notices.
- [x] Use Nature Kit default trees and palms in streamed green areas; preserve OSM footprint-based city geometry and retain Building Kit parts for authored modular structures.
- [x] Generate Quezon City Circle processed map and navigation data alongside Manila Core using the shared MetroManilaLocalENU frame.
- [x] Namespace non-Manila chunk filenames so overlapping district bounds do not overwrite existing Manila data.
- [x] Add a saved district selector to the menu and connect ride-offer/navigation data to the selected district.
- [x] Add static chunk collision for generated roads and building surfaces.
- [x] Add stable district-scoped chunk IDs, 256 m bounds, cardinal neighbor IDs, and loaded-root metadata.
- [x] Preserve source-tagged OSM street-lamp, traffic-signal and bollard points as batched streamed props; add center dashes only to tagged bidirectional roads with 2+ lanes.
- [x] Run Godot 4.8 Phase 2 runtime probe for both districts and imported assets: **0 errors**. Current run streamed 2 Manila Core chunks (8 collision shapes) and 4 Quezon City chunks (16 collision shapes); all loaded chunks had identity/bounds/neighbors/status metadata.
- [x] Run Phase 0 regression probe after Phase 2 changes: **0 errors**.
- [x] Run Phase 1 gameplay, save round-trip, booking, audio, touch steering and dev track probes: **0 probe errors** in each run. The dev track reports two ObjectDB instances and one resource still in use at process exit; gameplay and collision assertions pass, but the cleanup diagnostic remains open.
- [ ] Profile streamed collider/draw performance on an Android target device and measure rendered frame time, memory, and draw calls. Headless probe checks chunk/collider creation only and is not a performance benchmark.
- [ ] Perform visual drive-through and ride-flow QA in both districts, including road-edge/chunk-boundary review. Do not mark Phase 2 complete before these checks.

### Phase 2 Map Output (2026-12-23)
- Manila Core retained: 1,238 chunks, 152,758 buildings, 12,138 POIs, 21,763 navigation nodes, 28,252 edges.
- Quezon City Circle added: 1,594 chunks, 198,658 buildings, 12,999 POIs, 29,188 navigation nodes, 36,222 edges.
- Combined processed map: 2,832 chunks and 25,137 POIs. Quezon City coverage includes the Quezon Memorial Circle/Diliman/UP area and nearby neighborhoods.
- Regenerated from the 525 MB local GeoPackage on 2026-12-23. The generated data contains 709 tagged street lamps, 941 traffic signals, and 104 bollards across both districts. OSM road widths and building heights remain estimates when the source lacks explicit values.
- A first Godot runtime smoke check confirms streamed map collisions and chunk metadata in both districts; it does not establish performance or visual quality on Android hardware.
