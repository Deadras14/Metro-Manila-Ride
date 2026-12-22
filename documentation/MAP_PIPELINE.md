# Map Conversion Pipeline — Metro Manila Ride

## Source Data
- **Archive:** `res://assets/_archives/planet_120.651,14.444_121.555,15.081.osm.geopackage.zip`
- **Extracted GeoPackage:** `res://assets/map/raw/planet_120.651,14.444_121.555,15.081-geopackage/planet_120.651,14.444_121.555,15.081.gpkg`
- **CRS:** `EPSG:4326` (WGS 84)
- **Inspected Layers:**
  - `points`: 230,339 features
  - `lines`: 309,671 features
  - `multilinestrings`: 1,201 features
  - `multipolygons`: 1,921,661 features
  - `other_relations`: 3,465 features
- **Note on Layer Extents:** The GeoPackage's declared layer extents span wider than the target Metro Manila bounding box `(120.651, 14.444, 121.555, 15.081)` (up to `119.38..126.68` lon, `6.22..15.99` lat); `tools/build_map.py` clips strictly to each district's `source_bbox`.

## Coordinate Conversion (`MetroManilaLocalENU`)
Implemented identically in `tools/build_map.py` and `scripts/world/map_projection.gd`:
1. **Origin:** `14.5995° N, 120.9842° E` (Manila City Hall / Kilometer Zero).
2. **Transform:** WGS84 geodetic (`a = 6378137.0`, `f = 1/298.257223563`) → ECEF → local tangent plane ENU.
3. **Godot Axes:** `+X` = East (m), `+Y` = Up (m), `-Z` = North (m).

## Pipeline Execution
`tools/gpkg_reader.py` + `tools/build_map.py` use pure Python 3 stdlib (SQLite + WKB/GPKG geometry decoding, no external GDAL binary required):
```bash
python3 tools/build_map.py --stats-only                  # inspect GPKG layers
python3 tools/build_map.py                               # build all configured districts
python3 tools/build_map.py --district manila_core        # build one district
python3 tools/build_map.py --district quezon_circle      # build Quezon City Circle
```

## Outputs (`res://assets/map/processed/`)
- `manifest.json`: Pipeline metadata, layer inspection stats, CRS definition, district summary.
- `districts.json`: District bounds, centers, chunk counts.
- `pois.json`: 25,137 searchable POIs with both WGS84 (`lat`, `lon`) and local (`x`, `z`) coordinates, including a district ID.
- `nav/manila_core.json`: Directed Manila Core navigation graph (21,763 nodes, 28,252 edges).
- `nav/quezon_circle.json`: Directed Quezon City Circle graph (29,188 nodes, 36,222 edges).
- Manila Core retains legacy `chunks/<cx>_<cz>.json` names. Quezon City uses `chunks/quezon_circle_<cx>_<cz>.json` because its bounding box overlaps Manila Core; district-prefixed chunk paths prevent collisions.
- Manila Core has 1,238 chunks (152,758 buildings); Quezon City Circle has 1,594 chunks (198,658 buildings). The Quezon City bbox covers Quezon Memorial Circle, Diliman and the UP area with nearby neighborhoods: `(120.990, 14.600, 121.090, 14.670)`.
- Chunk index entries now carry stable district-scoped IDs, exact 256 m local bounds, and cardinal neighbor IDs. Loaded scene roots expose these fields and their `loaded` streaming status as metadata for runtime inspection.
- Unnamed OSM point fixtures are retained when tagged as street lamps, traffic signals, or bollards. Current extracted fixture counts are 709 lamps, 941 traffic signals, and 104 bollards across the two playable districts. They are batched into chunk meshes. Wide, tagged, bidirectional roads with at least two lanes receive a dashed yellow center marking; untagged roads do not gain invented lane counts.
- Fixture positions and road centerlines are source-derived, but road width defaults and building heights without OSM height/level tags remain estimates. Generated building walls and roofs preserve source footprints; Kenney Building Kit modular parts remain available for authored structures.
- Roads are clipped into local-ENU chunk geometry from the same source polylines. Neighbor metadata is an index of generated chunks, not a guarantee that each pair has a road crossing its shared boundary.
