# Map Data Dictionary — Metro Manila Ride

## 1. Visual Chunk (`assets/map/processed/chunks/<cx>_<cz>.json`)
Chunk coordinates `(cx, cz)` map to local meters `[cx * 256, (cx + 1) * 256)` × `[cz * 256, (cz + 1) * 256)`.

- `cx`, `cz` (`int`): Chunk grid indices.
- `district` (`string`): District ID (e.g. `"manila_core"`).
- `roads` (`Array[Dictionary]`):
  - `id` (`string`), `cls` (`string`: `primary`, `secondary`, `residential`, etc.), `name` (`string | null`)
  - `ow` (`int`: `1` one-way, `0` bidirectional), `kmh` (`int`), `w` (`float` width m), `lanes` (`int`)
  - `pts` (`Array[[x, z]]`): Clipped local-ENU polyline vertices.
- `paths` (`Array[Dictionary]`): Footways/paths (`id`, `cls`, `name`, `w`, `pts`).
- `waterways` (`Array[Dictionary]`): Rivers/esteros (`id`, `cls`, `name`, `pts`).
- `buildings` (`Array[Dictionary]`):
  - `id` (`string`), `type` (`string`), `h` (`float` height m), `levels` (`int`), `pts` (`Array[[x, z]]` footprint).
- `areas` (`Array[Dictionary]`): Landuse/water/park polygons (`kind`, `name`, `pts`).

## 2. Navigation Graph (`assets/map/processed/nav/<district_id>.json`)
- `district` (`string`), `crs` (`"local-enu"`)
- `nodes` (`Array[[x, z]]`): Indexed graph vertices (21,763 in `manila_core`).
- `edges` (`Array[Dictionary]`, 28,252 in `manila_core`):
  - `a`, `b` (`int`): Start and end node indices.
  - `way` (`string`), `cls` (`string`), `name` (`string | null`)
  - `len` (`float` meters), `kmh` (`int`), `ow` (`int`), `lanes` (`int`), `pts` (`Array[[x, z]]`).

## 3. Points of Interest (`assets/map/processed/pois.json`)
Top-level `{ "count": int, "pois": Array[Dictionary] }` where each POI has:
- `id` (`string`, e.g. `"node/9953742723"`), `name` (`string`), `category` (`string`), `kind` (`string`), `district` (`string`)
- `lat`, `lon` (`float`, EPSG:4326), `x`, `z` (`float`, local ENU meters).
