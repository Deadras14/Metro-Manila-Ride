# Game Design — Metro Manila Ride

## Identity
- **Title:** Metro Manila Ride
- **Genre:** 3D ride-hailing and Filipino city-life driving simulator
- **Engine / Language:** Godot 4.8 (Mobile renderer, Jolt Physics), GDScript
- **Target Platforms:** Android (initial), iOS, Windows, macOS (future)
- **Visual Style:** Modern cozy stylized 3D paired with a minimalist transportation-app UI

## Core Loop (Phase 0 / Passenger Driver)
1. **Main Menu & Garage:** Driver inspects profile level, XP, wallet balance (₱), active vehicle, and Manila Core map readiness; switches between light/dark theme and configures quality/controls.
2. **Trip Dispatch (Explore):** Go online to a Manila Core passenger-request board. Review offers with passenger, pickup, destination, distance, time and fare details, then accept one booking. The route guides the driver to the passenger pickup and onward to the destination; real POIs supply pickup and destination data.
3. **Driving & Navigation:** Spawn in the streamed `manila_core` road network, enter/exit the starter sedan (`PlayerCharacter` + `VehicleController`), follow the real-time A* route ribbon (`NavigationManager` + `GameWorld`), pick up and drop off passengers.
4. **Progression & Economy:** Earn ₱ fares and XP (`EconomyManager`, `ProgressionManager`), unlock vehicles and upgrades (`VehicleManager`), maintain condition/fuel (`MaintenanceManager`), and persist atomically (`SaveManager`).

## Future Expansion (Shared Architecture)
- **Delivery Rider Career:** Food, grocery, and parcel delivery using the same `BookingData` (`Kind.DELIVERY_*`), `Wallet`, `MapManager`, `NavigationManager`, and `SaveManager` profile (`careers.delivery_rider`).
- **Additional Districts:** `quezon_circle`, `bgc_makati`, and `pasay_bay` pre-configured in `tools/build_map.py` and `resources/data/districts/`.
