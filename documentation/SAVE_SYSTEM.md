# Save System — Metro Manila Ride

Implemented in `scripts/autoload/save_manager.gd` (`SaveManager`).

## Storage & Atomic Writes
- **Directory:** `user://saves/`
- **Files:**
  - `profile.json`: Primary active career profile.
  - `profile.bak.json`: Previous valid save, rotated before replacement.
  - `profile.json.tmp`: Temporary write target flushed before atomic rename.
- **Validation & Recovery:** `_validate(d)` checks `version >= 1`, required dictionaries (`player`, `wallet`, `vehicles`, `progression`), `vehicles.owned`, `vehicles.active`, and numeric `wallet.balance`. If `profile.json` is missing or corrupted, `load_profile()` falls back to `profile.bak.json` before creating a fresh default profile.

## Profile Schema (`SAVE_VERSION = 1`)
- `version`, `created_unix`, `updated_unix`
- `player`: `name` (`"Biyahero"`), `career` (`"passenger_driver"`), `level`, `xp`, `rating`, `rating_count`, `completed_rides`, `total_distance_m`, `total_earnings`
- `wallet`: `balance` (default `25000`), `lifetime_earned`, `lifetime_spent`, `ledger`
- `careers`: `passenger_driver` (`unlocked: true`), `delivery_rider` (`unlocked: false`) — shared career tracking
- `vehicles`: `active` (`"sedan"`), `owned` map (`condition`, `fuel`, component health values, `upgrades`, `odometer_m`, `purchased_unix`)
- `world_state`: last vehicle district/position/yaw and optional player on-foot position.
- `progression`: `achievements`, `unlocked_districts` (`["manila_core"]`)
- `bookings`: `active` (optional in-progress booking), `recent` (capped at 20), `completed_count`
- `stats`: `rides_completed`, `best_rating`, `favorite_district`

## Settings Persistence
User preferences (theme, graphics quality, touch layout, camera shake, audio buses) are stored separately by `SettingsManager` in `user://settings.cfg`.

The same career profile also stores a `world_state` checkpoint with the active district, vehicle position and yaw, and an optional on-foot player position. `WorldManager` restores it only for that district and only when the vehicle location is within 35 metres of the district's navigation graph. Existing version 1 profiles receive the new defaults through the existing migration fill-in path. Checkpoints are written by the normal menu/quit flow, app-pause notification, and vehicle distance autosaves.

For isolated automated saves, set `MMR_GODOT_TEST_SAVE_DIR` to a writable temporary directory. `SaveManager` uses that path only while the environment variable is set; normal game runs continue to use `user://saves/`.
