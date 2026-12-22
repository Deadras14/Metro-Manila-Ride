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
python3 tools/build_map.py --stats-only           # inspect GPKG layers
python3 tools/build_map.py --district manila_core # build Manila Core
```

## Outputs (`res://assets/map/processed/`)
- `manifest.json`: Pipeline metadata, layer inspection stats, CRS definition, district summary.
- `districts.json`: District bounds, centers, chunk counts.
- `pois.json`: 12,138 searchable POIs with both WGS84 (`lat`, `lon`) and local (`x`, `z`) coordinates.
- `nav/manila_core.json`: Directed navigation graph (21,763 nodes, 28,252 edges) separated from visual geometry.
- `chunks/<cx>_<cz>.json`: 1,238 independent 256m × 256m world chunks (roads, paths, waterways, buildings, areas).
