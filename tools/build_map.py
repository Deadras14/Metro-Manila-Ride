#!/usr/bin/env python3
"""Metro Manila Ride - Phase 0 geographic map conversion pipeline.

Reads the BBBike OpenStreetMap GeoPackage (EPSG:4326) and produces:

  assets/map/processed/manifest.json
  assets/map/processed/districts.json
  assets/map/processed/pois.json
  assets/map/processed/nav/<district_id>.json
  assets/map/processed/chunks/<cx>_<cz>.json

All world space positions are converted from WGS84 geodetic coordinates to a
local metric East-North-Up tangent frame anchored at ORIGIN_LAT/LON.
Godot local axes: +X = East (metres), +Y = Up (metres), -Z = North (metres).

Pure Python 3 standard library - no GDAL/QGIS dependency required.

Usage:
    python3 tools/build_map.py                 # build all configured districts
    python3 tools/build_map.py --district manila_core
    python3 tools/build_map.py --stats-only    # validate source and print stats
"""

import argparse
import collections
import hashlib
import json
import math
import os
import re
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gpkg_reader import (
    decode_gpkg_geometry,
    geometry_bbox,
    open_gpkg,
    parse_hstore,
    iter_layer,
    layer_info,
)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE_GPKG = os.path.join(
    ROOT,
    "assets/map/raw/planet_120.651,14.444_121.555,15.081-geopackage",
    "planet_120.651,14.444_121.555,15.081.gpkg",
)
OUT_DIR = os.path.join(ROOT, "assets/map/processed")

PIPELINE_VERSION = "0.1.0"
CHUNK_SIZE = 256.0  # metres
EARTH_A = 6378137.0
EARTH_F = 1.0 / 298.257223563
EARTH_E2 = EARTH_F * (2.0 - EARTH_F)

# Local tangent plane origin: Manila City Hall (Kilometer Zero reference area).
ORIGIN_LAT = 14.5995
ORIGIN_LON = 120.9842

SOURCE_BBOX = (120.651, 14.444, 121.555, 15.081)

# Playable districts share the global local-ENU coordinate system. Chunk file
# names outside Manila Core include the district id because the authored
# district bounds can overlap in the same global chunk coordinates.
DISTRICTS = {
    "manila_core": {
        "name": "Manila Core",
        "description": "Intramuros, Ermita, Malate, Paco, Quiapo, Binondo, Tondo, Sampaloc and Santa Ana.",
        "source_bbox": (120.955, 14.555, 121.025, 14.640),
        "phase": 0,
    },
    "quezon_circle": {
        "name": "Quezon City Circle",
        "description": "Quezon Memorial Circle, Diliman, UP Campus and surrounding barangays.",
        "source_bbox": (120.990, 14.600, 121.090, 14.670),
        "phase": 2,
    },
    "bgc_makati": {
        "name": "BGC - Makati",
        "description": "Bonifacio Global City, Makati CBD and Guadalupe.",
        "source_bbox": (121.010, 14.535, 121.075, 14.585),
        "phase": "future",
    },
    "pasay_bay": {
        "name": "Pasay Bay Area",
        "description": "Pasay, MOA Complex, Entertainment City and NAIA approach.",
        "source_bbox": (120.965, 14.500, 121.015, 14.555),
        "phase": "future",
    },
}
BUILD_DISTRICTS = ["manila_core", "quezon_circle"]

ROAD_CLASSES = {
    "motorway", "motorway_link", "trunk", "trunk_link", "primary", "primary_link",
    "secondary", "secondary_link", "tertiary", "tertiary_link", "unclassified",
    "residential", "service", "living_street",
}
PATH_CLASSES = {"footway", "pedestrian", "path", "cycleway", "steps", "corridor"}
WATERWAY_LINES = {"river", "stream", "canal", "drain", "ditch"}

# Width / design speed defaults. Widths are visual metres; speeds are gameplay
# fallbacks used ONLY when the OSM maxspeed tag is absent.
ROAD_WIDTHS = {
    "motorway": 18.0, "motorway_link": 8.0, "trunk": 16.0, "trunk_link": 8.0,
    "primary": 14.0, "primary_link": 7.0, "secondary": 12.0, "secondary_link": 6.5,
    "tertiary": 10.0, "tertiary_link": 6.0, "unclassified": 8.0, "residential": 7.5,
    "service": 5.0, "living_street": 5.5,
}
PATH_WIDTHS = {"footway": 2.4, "pedestrian": 5.0, "path": 2.0, "cycleway": 2.6, "steps": 2.4, "corridor": 2.0}
DEFAULT_SPEEDS = {
    "motorway": 80, "motorway_link": 50, "trunk": 60, "trunk_link": 40,
    "primary": 60, "primary_link": 40, "secondary": 50, "secondary_link": 35,
    "tertiary": 40, "tertiary_link": 30, "unclassified": 30, "residential": 25,
    "service": 15, "living_street": 15,
}

BUILDING_DEFAULT_HEIGHT = {
    "house": 6.0, "detached": 6.0, "residential": 9.0, "apartments": 18.0,
    "dormitory": 15.0, "commercial": 14.0, "retail": 10.0, "office": 24.0,
    "industrial": 10.0, "warehouse": 10.0, "school": 12.0, "university": 16.0,
    "hospital": 22.0, "church": 14.0, "cathedral": 20.0, "mosque": 12.0,
    "temple": 10.0, "hotel": 24.0, "yes": 9.0,
}
LEVEL_HEIGHT_M = 3.2

TABLE_NAMES = {
    "points": "points",
    "lines": "lines",
    "multilinestrings": "multilinestrings",
    "multipolygons": "multipolygons",
    "other_relations": "other_relations",
}


# --------------------------------------------------------------------------
# Coordinate reference system
# --------------------------------------------------------------------------

def _geodetic_to_ecef(lat, lon, h=0.0):
    lat_r = math.radians(lat)
    lon_r = math.radians(lon)
    n = EARTH_A / math.sqrt(1.0 - EARTH_E2 * math.sin(lat_r) ** 2)
    x = (n + h) * math.cos(lat_r) * math.cos(lon_r)
    y = (n + h) * math.cos(lat_r) * math.sin(lon_r)
    z = (n * (1.0 - EARTH_E2) + h) * math.sin(lat_r)
    return x, y, z


_OX, _OY, _OZ = _geodetic_to_ecef(ORIGIN_LAT, ORIGIN_LON)
_SLAT, _CLAT = math.sin(math.radians(ORIGIN_LAT)), math.cos(math.radians(ORIGIN_LAT))
_SLON, _CLON = math.sin(math.radians(ORIGIN_LON)), math.cos(math.radians(ORIGIN_LON))


def lonlat_to_local(lon, lat, h=0.0):
    """WGS84 geodetic -> local ENU metres. Returns (x_east, y_up, z_south)."""
    x, y, z = _geodetic_to_ecef(lat, lon, h)
    dx, dy, dz = x - _OX, y - _OY, z - _OZ
    east = -_SLON * dx + _CLON * dy
    north = -_SLAT * _CLON * dx - _SLAT * _SLON * dy + _CLAT * dz
    up = _CLAT * _CLON * dx + _CLAT * _SLON * dy + _SLAT * dz
    return (round(east, 3), round(up, 3), round(-north, 3))


def lonlat_2d(lon, lat):
    x, _, z = lonlat_to_local(lon, lat)
    return (x, z)


# --------------------------------------------------------------------------
# Geometry helpers
# --------------------------------------------------------------------------

def ring_to_2d(ring):
    pts = [lonlat_2d(lon, lat) for lon, lat in ring]
    if len(pts) > 1 and pts[0] == pts[-1]:
        pts.pop()
    return pts


def polygon_area(pts):
    a = 0.0
    n = len(pts)
    for i in range(n):
        x1, z1 = pts[i]
        x2, z2 = pts[(i + 1) % n]
        a += x1 * z2 - x2 * z1
    return a * 0.5


def polygon_centroid(pts):
    n = len(pts)
    if n == 0:
        return (0.0, 0.0)
    a = 0.0
    cx = 0.0
    cz = 0.0
    for i in range(n):
        x1, z1 = pts[i]
        x2, z2 = pts[(i + 1) % n]
        cross = x1 * z2 - x2 * z1
        a += cross
        cx += (x1 + x2) * cross
        cz += (z1 + z2) * cross
    if abs(a) < 1e-9:
        return (sum(p[0] for p in pts) / n, sum(p[1] for p in pts) / n)
    a *= 0.5
    return (cx / (6.0 * a), cz / (6.0 * a))


def polyline_length(pts):
    total = 0.0
    for i in range(len(pts) - 1):
        total += math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1])
    return total


def clip_segment_rect(x0, z0, x1, z1, minx, minz, maxx, maxz):
    """Liang-Barsky segment/rect clip. Returns (t0, t1) or None."""
    dx = x1 - x0
    dz = z1 - z0
    t0, t1 = 0.0, 1.0
    for p, q in ((-dx, x0 - minx), (dx, maxx - x0), (-dz, z0 - minz), (dz, maxz - z0)):
        if abs(p) < 1e-12:
            if q < 0:
                return None
            continue
        t = q / p
        if p < 0:
            if t > t1:
                return None
            if t > t0:
                t0 = t
        else:
            if t < t0:
                return None
            if t < t1:
                t1 = t
    if t0 > t1:
        return None
    return (t0, t1)


def clip_polyline_rect(pts, minx, minz, maxx, maxz):
    """Clip a polyline to an axis aligned rect, returning contiguous runs."""
    runs = []
    current = []
    for i in range(len(pts) - 1):
        x0, z0 = pts[i]
        x1, z1 = pts[i + 1]
        clip = clip_segment_rect(x0, z0, x1, z1, minx, minz, maxx, maxz)
        if clip is None:
            if len(current) > 1:
                runs.append(current)
            current = []
            continue
        t0, t1 = clip
        ax = x0 + (x1 - x0) * t0
        az = z0 + (z1 - z0) * t0
        bx = x0 + (x1 - x0) * t1
        bz = z0 + (z1 - z0) * t1
        if not current:
            current = [(round(ax, 2), round(az, 2)), (round(bx, 2), round(bz, 2))]
        else:
            if abs(current[-1][0] - ax) > 0.05 or abs(current[-1][1] - az) > 0.05:
                # gap (segment left and re-entered the rect)
                if len(current) > 1:
                    runs.append(current)
                current = [(round(ax, 2), round(az, 2)), (round(bx, 2), round(bz, 2))]
            else:
                current.append((round(bx, 2), round(bz, 2)))
        if t1 < 1.0 - 1e-12:
            if len(current) > 1:
                runs.append(current)
            current = []
    if len(current) > 1:
        runs.append(current)
    return runs


def clip_polygon_rect(pts, minx, minz, maxx, maxz):
    """Sutherland-Hodgman polygon clip against an axis aligned rectangle."""
    def clip_edge(poly, inside, intersect):
        out = []
        n = len(poly)
        for i in range(n):
            cur = poly[i]
            prev = poly[i - 1]
            cur_in = inside(cur)
            prev_in = inside(prev)
            if cur_in:
                if not prev_in:
                    out.append(intersect(prev, cur))
                out.append(cur)
            elif prev_in:
                out.append(intersect(prev, cur))
        return out

    def ix(x):
        return lambda p1, p2: (x, p1[1] + (p2[1] - p1[1]) * (x - p1[0]) / (p2[0] - p1[0])) if abs(p2[0] - p1[0]) > 1e-12 else (x, p1[1])

    def iz(z):
        return lambda p1, p2: (p1[0] + (p2[0] - p1[0]) * (z - p1[1]) / (p2[1] - p1[1]) if abs(p2[1] - p1[1]) > 1e-12 else p1[0], z)

    poly = list(pts)
    poly = clip_edge(poly, lambda p: p[0] >= minx, ix(minx))
    if not poly:
        return []
    poly = clip_edge(poly, lambda p: p[0] <= maxx, ix(maxx))
    if not poly:
        return []
    poly = clip_edge(poly, lambda p: p[1] >= minz, iz(minz))
    if not poly:
        return []
    poly = clip_edge(poly, lambda p: p[1] <= maxz, iz(maxz))
    # remove near-duplicate vertices
    cleaned = []
    for p in poly:
        p = (round(p[0], 2), round(p[1], 2))
        if not cleaned or abs(cleaned[-1][0] - p[0]) > 0.05 or abs(cleaned[-1][1] - p[1]) > 0.05:
            cleaned.append(p)
    if len(cleaned) > 1 and abs(cleaned[0][0] - cleaned[-1][0]) < 0.05 and abs(cleaned[0][1] - cleaned[-1][1]) < 0.05:
        cleaned.pop()
    return cleaned


# --------------------------------------------------------------------------
# Tag interpretation
# --------------------------------------------------------------------------

def parse_speed(value, cls):
    if value:
        m = re.search(r"(\d+(?:\.\d+)?)", str(value))
        if m:
            v = float(m.group(1))
            if "mph" in str(value):
                v *= 1.609344
            if 5 <= v <= 140:
                return int(round(v))
    return DEFAULT_SPEEDS.get(cls, 25)


def parse_oneway(tags, cls):
    ow = str(tags.get("oneway", "")).lower()
    if ow in ("yes", "true", "1"):
        return 1
    if ow in ("-1", "reverse"):
        return -1
    if ow in ("no", "false", "0"):
        return 0
    if tags.get("junction") in ("roundabout", "circular"):
        return 1
    if cls in ("motorway", "motorway_link") and tags.get("oneway") is None:
        return 1
    return 0


def parse_int(value):
    if value is None:
        return None
    m = re.search(r"-?\d+", str(value))
    return int(m.group(0)) if m else None


def parse_float(value):
    if value is None:
        return None
    m = re.search(r"-?\d+(?:\.\d+)?", str(value))
    return float(m.group(0)) if m else None


def building_height(tags, btype, osm_id):
    h = parse_float(tags.get("height"))
    if h is not None and 2.0 <= h <= 350.0:
        return round(h, 1)
    levels = parse_int(tags.get("building:levels"))
    if levels is not None and 1 <= levels <= 120:
        return round(levels * LEVEL_HEIGHT_M, 1)
    base = BUILDING_DEFAULT_HEIGHT.get(btype or "yes", BUILDING_DEFAULT_HEIGHT["yes"])
    # deterministic micro variation so massing does not look uniform
    jitter = ((int(osm_id or 0) * 2654435761) % 1000) / 1000.0
    return round(base * (0.85 + 0.3 * jitter), 1)


def classify_landuse(tags):
    natural = tags.get("natural")
    landuse = tags.get("landuse")
    leisure = tags.get("leisure")
    amenity = tags.get("amenity")
    waterway = tags.get("waterway")
    if natural == "water" or waterway == "riverbank" or landuse in ("reservoir", "basin"):
        return "water"
    if natural in ("wood", "scrub", "grassland", "wetland", "heath"):
        return "green"
    if natural == "beach" or natural == "sand":
        return "sand"
    if leisure in ("park", "garden", "nature_reserve", "recreation_ground", "pitch", "golf_course"):
        return "green"
    if landuse in ("grass", "forest", "meadow", "village_green", "recreation_ground", "orchard"):
        return "green"
    if landuse == "cemetery" or amenity == "grave_yard":
        return "cemetery"
    if amenity in ("parking", "parking_space"):
        return "parking"
    if amenity in ("school", "university", "college", "kindergarten"):
        return "institution"
    if amenity in ("hospital", "clinic"):
        return "institution"
    if landuse == "construction" or tags.get("construction"):
        return "construction"
    if landuse in ("residential", "commercial", "retail", "industrial", "religious", "military", "railway"):
        return "urban"
    return None


POI_CATEGORY_BY_KEY = [
    ("amenity", {
        "restaurant": "food", "fast_food": "food", "cafe": "food", "bar": "food", "pub": "food",
        "food_court": "food", "ice_cream": "food", "bakery": "food",
        "bank": "finance", "atm": "finance", "bureau_de_change": "finance",
        "pharmacy": "health", "hospital": "health", "clinic": "health", "dentist": "health",
        "doctors": "health", "veterinary": "health",
        "fuel": "transport", "bus_station": "transport", "ferry_terminal": "transport",
        "taxi": "transport", "car_rental": "transport", "parking": "transport",
        "parking_entrance": "transport", "bicycle_parking": "transport",
        "school": "education", "university": "education", "college": "education",
        "library": "education", "kindergarten": "education", "language_school": "education",
        "place_of_worship": "worship", "marketplace": "shopping",
        "police": "services", "fire_station": "services", "post_office": "services",
        "townhall": "services", "courthouse": "services", "community_centre": "services",
        "toilets": "services", "drinking_water": "services",
        "cinema": "leisure", "theatre": "leisure", "nightclub": "leisure", "casino": "leisure",
        "arts_centre": "leisure",
    }),
    ("shop", {
        "convenience": "shopping", "supermarket": "shopping", "mall": "shopping",
        "department_store": "shopping", "bakery": "shopping", "clothes": "shopping",
        "shoes": "shopping", "electronics": "shopping", "hardware": "shopping",
        "car_parts": "shopping", "car_repair": "shopping", "motorcycle": "shopping",
        "bicycle": "shopping", "furniture": "shopping", "hardware": "shopping",
        "jewelry": "shopping", "gift": "shopping", "books": "shopping", "stationery": "shopping",
        "mobile_phone": "shopping", "computer": "shopping", "laundry": "services",
        "dry_cleaning": "services", "hairdresser": "services", "beauty": "services",
        "pawnbroker": "finance", "money_lender": "finance", "bureau_de_change": "finance",
        "optician": "health", "medical_supply": "health", "pet": "shopping",
        "street_vendor": "shopping", "variety_store": "shopping", "general": "shopping",
    }),
    ("tourism", {
        "hotel": "lodging", "hostel": "lodging", "guest_house": "lodging", "motel": "lodging",
        "museum": "culture", "attraction": "culture", "artwork": "culture",
        "gallery": "culture", "viewpoint": "culture", "monument": "culture",
        "memorial": "culture", "information": "services", "camp_site": "leisure",
    }),
    ("leisure", {
        "park": "leisure", "garden": "leisure", "stadium": "leisure", "sports_centre": "leisure",
        "fitness_centre": "leisure", "swimming_pool": "leisure", "playground": "leisure",
    }),
    ("office", {
        "government": "services", "company": "business", "estate_agent": "business",
        "insurance": "finance", "financial": "finance", "lawyer": "business", "it": "business",
        "telecommunication": "business",
    }),
    ("healthcare", {
        "hospital": "health", "clinic": "health", "pharmacy": "health", "dentist": "health",
        "doctors": "health", "laboratory": "health",
    }),
    ("highway", {
        "bus_stop": "transport", "ferry_terminal": "transport",
    }),
    ("railway", {
        "station": "transport", "halt": "transport", "tram_stop": "transport",
        "subway_entrance": "transport",
    }),
    ("place", {
        "neighbourhood": "place", "quarter": "place", "suburb": "place", "city": "place",
        "town": "place", "village": "place", "hamlet": "place",
    }),
    ("man_made", {
        "lighthouse": "landmark", "tower": "landmark", "water_tower": "landmark",
    }),
]

CATEGORY_FALLBACK = {
    "amenity": "services", "shop": "shopping", "tourism": "culture", "leisure": "leisure",
    "office": "business", "healthcare": "health", "place": "place", "man_made": "landmark",
}


def classify_poi(tags, columns):
    """Return a broad searchable category for a POI, or None if not a POI."""
    for key, table in POI_CATEGORY_BY_KEY:
        val = tags.get(key) or columns.get(key)
        if val:
            if val in table:
                return table[val]
            fb = CATEGORY_FALLBACK.get(key)
            if fb:
                return fb
    return None


def parse_tags_for_row(other_tags):
    return parse_hstore(other_tags)


# --------------------------------------------------------------------------
# Source inspection
# --------------------------------------------------------------------------

def inspect_source(conn, verbose=True):
    info = {
        "layers": {},
        "srs": {},
        "extents_observed": {},
    }
    for row in conn.execute(
        "SELECT srs_name, srs_id, organization, organization_coordsys_id, definition FROM gpkg_spatial_ref_sys"
    ):
        if row[1] in (0, 4326):
            info["srs"][str(row[1])] = {
                "name": row[0], "organization": row[2],
                "organization_coordsys_id": row[3],
            }
    for layer in layer_info(conn):
        name = layer["table_name"]
        info["layers"][name] = {
            "data_type": layer["data_type"],
            "srs_id": layer["srs_id"],
            "declared_extent": {
                "min_lon": layer["min_x"], "min_lat": layer["min_y"],
                "max_lon": layer["max_x"], "max_lat": layer["max_y"],
            },
            "feature_count": conn.execute("SELECT COUNT(*) FROM %s" % name).fetchone()[0],
        }
    info["field_mapping"] = {}
    for name in ("points", "lines", "multipolygons"):
        cols = [r[1] for r in conn.execute("PRAGMA table_info(%s)" % name)]
        info["field_mapping"][name] = cols
    return info


# --------------------------------------------------------------------------
# Main builder
# --------------------------------------------------------------------------

class DistrictBuilder:
    def __init__(self, conn, district_id, district_cfg):
        self.conn = conn
        self.id = district_id
        self.cfg = district_cfg
        self.bbox = district_cfg["source_bbox"]
        self.min_lon, self.min_lat, self.max_lon, self.max_lat = self.bbox
        c1 = lonlat_2d(self.min_lon, self.max_lat)
        c2 = lonlat_2d(self.max_lon, self.min_lat)
        self.min_x = min(c1[0], c2[0])
        self.max_x = max(c1[0], c2[0])
        self.min_z = min(c1[1], c2[1])
        self.max_z = max(c1[1], c2[1])
        self.chunks = {}
        self.stats = collections.Counter()
        self.pois = []
        self.nav_ways = []
        self._poi_seen = set()

    # -- helpers ---------------------------------------------------------
    def _bbox_intersects(self, bb):
        return not (bb[2] < self.min_lon or bb[0] > self.max_lon or bb[3] < self.min_lat or bb[1] > self.max_lat)

    def _local_intersects(self, pts):
        xs = [p[0] for p in pts]
        zs = [p[1] for p in pts]
        return not (max(xs) < self.min_x or min(xs) > self.max_x or max(zs) < self.min_z or min(zs) > self.max_z)

    def _chunk_range(self, minx, minz, maxx, maxz):
        cx0 = int(math.floor(minx / CHUNK_SIZE))
        cx1 = int(math.floor(maxx / CHUNK_SIZE))
        cz0 = int(math.floor(minz / CHUNK_SIZE))
        cz1 = int(math.floor(maxz / CHUNK_SIZE))
        return cx0, cx1, cz0, cz1

    def _chunk(self, cx, cz):
        key = (cx, cz)
        ch = self.chunks.get(key)
        if ch is None:
            ch = {
                "cx": cx, "cz": cz, "district": self.id,
                "roads": [], "paths": [], "waterways": [], "props": [],
                "buildings": [], "areas": [],
            }
            self.chunks[key] = ch
        return ch

    # -- POIs ------------------------------------------------------------
    def add_poi(self, source, osm_id, name, category, tags, lon, lat, extra=None):
        name = (name or "").strip()
        if not name or not category:
            return
        key = (name.lower(), round(lon, 5), round(lat, 5))
        if key in self._poi_seen:
            return
        self._poi_seen.add(key)
        x, _, z = lonlat_to_local(lon, lat)
        entry = {
            "id": "%s/%s" % (source, osm_id),
            "name": name,
            "category": category,
            "lat": round(lat, 6),
            "lon": round(lon, 6),
            "x": round(x, 2),
            "z": round(z, 2),
        }
        sub = None
        for k in ("amenity", "shop", "tourism", "leisure", "office", "healthcare", "place", "railway", "highway"):
            v = tags.get(k) or (extra or {}).get(k)
            if v:
                sub = "%s=%s" % (k, v)
                break
        if sub:
            entry["kind"] = sub
        addr = tags.get("addr:street")
        if addr:
            entry["street"] = addr
        if tags.get("cuisine"):
            entry["cuisine"] = tags["cuisine"]
        self.pois.append(entry)

    # -- points layer ----------------------------------------------------
    def scan_points(self, conn):
        cols = ["osm_id", "name", "highway", "place", "man_made", "barrier", "other_tags"]
        for geom, row in iter_layer(conn, "points", cols):
            if geom[0] != "Point":
                continue
            lon, lat = geom[1]
            if not (self.min_lon <= lon <= self.max_lon and self.min_lat <= lat <= self.max_lat):
                continue
            self.stats["points_in_district"] += 1
            tags = parse_tags_for_row(row["other_tags"])
            for key in ("highway", "man_made", "barrier"):
                if row[key] and key not in tags:
                    tags[key] = row[key]
            # Keep a small set of physical street fixtures as map props even
            # when OSM has no label. Their positions remain source-derived.
            prop_kind = None
            if tags.get("highway") == "street_lamp" or tags.get("man_made") == "street_lamp":
                prop_kind = "street_lamp"
            elif tags.get("highway") == "traffic_signals":
                prop_kind = "traffic_signal"
            elif tags.get("barrier") == "bollard":
                prop_kind = "bollard"
            if prop_kind:
                x, _, z = lonlat_to_local(lon, lat)
                cx = int(math.floor(x / CHUNK_SIZE))
                cz = int(math.floor(z / CHUNK_SIZE))
                self._chunk(cx, cz)["props"].append({
                    "id": "node/%s" % row["osm_id"], "kind": prop_kind,
                    "x": round(x, 2), "z": round(z, 2),
                })
                self.stats["props_" + prop_kind] += 1
            name = row["name"]
            if not name:
                continue
            category = classify_poi(tags, {"highway": row["highway"], "place": row["place"], "man_made": row["man_made"]})
            if category is None:
                continue
            self.add_poi("node", row["osm_id"], name, category, tags, lon, lat,
                         extra={"highway": row["highway"], "place": row["place"], "man_made": row["man_made"]})
            self.stats["pois_points"] += 1

    # -- multipolygons ---------------------------------------------------
    def scan_multipolygons(self, conn):
        cols = [
            "osm_id", "name", "type", "building", "amenity", "landuse", "leisure",
            "natural", "shop", "tourism", "office", "place", "other_tags",
        ]
        for geom, row in iter_layer(conn, "multipolygons", cols):
            bb = geometry_bbox(geom)
            if bb[2] < self.min_lon or bb[0] > self.max_lon or bb[3] < self.min_lat or bb[1] > self.max_lat:
                continue
            self.stats["multipolygons_intersecting"] += 1
            tags = parse_tags_for_row(row["other_tags"])
            cols_map = {k: row[k] for k in cols if k not in ("geom", "osm_id", "name", "other_tags")}
            for k, v in cols_map.items():
                if v and k not in tags:
                    tags[k] = v

            is_building = bool(row["building"] or row["type"] == "building")
            if is_building:
                self._add_building(geom, row, tags)
                continue

            kind = classify_landuse(tags)
            if kind:
                self._add_area(geom, row, tags, kind)
            category = classify_poi(tags, {})
            if row["name"] and category:
                c = polygon_centroid([lonlat_2d(lon, lat) for lon, lat in geom[1][0][0]]) if geom[0] == "MultiPolygon" else (0, 0)
                # POI position is derived from the projected centroid, convert back to lon/lat
                lon, lat = local_to_lonlat(c[0], c[1])
                self.add_poi("way", row["osm_id"], row["name"], category, tags, lon, lat)
                self.stats["pois_areas"] += 1

    def _add_building(self, geom, row, tags):
        kind = geom[0]
        if kind == "Polygon":
            polys = [geom[1]]
        elif kind == "MultiPolygon":
            polys = geom[1]
        else:
            return
        btype = tags.get("building") or tags.get("type") or "yes"
        name = row["name"]
        for pi, rings in enumerate(polys):
            if not rings:
                continue
            outer = ring_to_2d(rings[0])
            if len(outer) < 3:
                continue
            area = abs(polygon_area(outer))
            if area < 4.0:
                continue
            if not self._local_intersects(outer):
                continue
            cx, cz = polygon_centroid(outer)
            ccx = int(math.floor(cx / CHUNK_SIZE))
            ccz = int(math.floor(cz / CHUNK_SIZE))
            height = building_height(tags, btype, row["osm_id"])
            entry = {
                "id": str(row["osm_id"]) + ("" if pi == 0 else "-%d" % pi),
                "type": btype,
                "h": height,
                "pts": [[p[0], p[1]] for p in outer],
            }
            if name:
                entry["name"] = name
            if tags.get("building:levels"):
                lv = parse_int(tags.get("building:levels"))
                if lv:
                    entry["levels"] = lv
            self._chunk(ccx, ccz)["buildings"].append(entry)
            self.stats["buildings"] += 1
            if name:
                self.stats["named_buildings"] += 1

    def _add_area(self, geom, row, tags, kind):
        if geom[0] == "Polygon":
            polys = [geom[1]]
        elif geom[0] == "MultiPolygon":
            polys = geom[1]
        else:
            return
        for rings in polys:
            if not rings:
                continue
            outer = ring_to_2d(rings[0])
            if len(outer) < 3:
                continue
            area = abs(polygon_area(outer))
            if area < 120.0:
                continue
            if not self._local_intersects(outer):
                continue
            xs = [p[0] for p in outer]
            zs = [p[1] for p in outer]
            cx0, cx1, cz0, cz1 = self._chunk_range(min(xs), min(zs), max(xs), max(zs))
            # Guard against pathological huge relations spanning the globe.
            if (cx1 - cx0 + 1) * (cz1 - cz0 + 1) > 400:
                cx, cz = polygon_centroid(outer)
                cx0 = cx1 = int(math.floor(cx / CHUNK_SIZE))
                cz0 = cz1 = int(math.floor(cz / CHUNK_SIZE))
                clipped = outer
                self._chunk(cx0, cz0)["areas"].append({
                    "kind": kind, "name": row["name"] or None,
                    "pts": [[p[0], p[1]] for p in clipped],
                })
                self.stats["areas"] += 1
                continue
            chunks_written = 0
            for cxx in range(cx0, cx1 + 1):
                for czz in range(cz0, cz1 + 1):
                    rect = (cxx * CHUNK_SIZE, czz * CHUNK_SIZE, (cxx + 1) * CHUNK_SIZE, (czz + 1) * CHUNK_SIZE)
                    clipped = clip_polygon_rect(outer, *rect)
                    if len(clipped) < 3:
                        continue
                    if abs(polygon_area(clipped)) < 30.0:
                        continue
                    self._chunk(cxx, czz)["areas"].append({
                        "kind": kind,
                        "name": row["name"] or None,
                        "pts": [[p[0], p[1]] for p in clipped],
                    })
                    chunks_written += 1
            if chunks_written:
                self.stats["areas"] += 1

    # -- lines -----------------------------------------------------------
    def scan_lines(self, conn):
        cols = ["osm_id", "name", "highway", "waterway", "barrier", "man_made", "railway", "z_order", "other_tags"]
        for geom, row in iter_layer(conn, "lines", cols):
            if geom[0] != "LineString":
                continue
            bb = geometry_bbox(geom)
            if bb[2] < self.min_lon or bb[0] > self.max_lon or bb[3] < self.min_lat or bb[1] > self.max_lat:
                continue
            hw = row["highway"]
            ww = row["waterway"]
            pts_ll = geom[1]
            if hw in ROAD_CLASSES or hw in PATH_CLASSES:
                pts = [lonlat_2d(lon, lat) for lon, lat in pts_ll]
                if len(pts) < 2:
                    continue
                tags = parse_tags_for_row(row["other_tags"])
                name = row["name"] or None
                if hw in ROAD_CLASSES:
                    oneway = parse_oneway(tags, hw)
                    speed = parse_speed(tags.get("maxspeed"), hw)
                    lanes = parse_int(tags.get("lanes"))
                    entry = {
                        "id": str(row["osm_id"]), "cls": hw, "name": name,
                        "ow": oneway, "kmh": speed,
                        "w": ROAD_WIDTHS.get(hw, 8.0),
                    }
                    if lanes and 1 <= lanes <= 12:
                        entry["lanes"] = lanes
                    self._write_polyline_to_chunks(pts, "roads", entry)
                    self.stats["roads"] += 1
                    self.stats["road_m"] += polyline_length(pts)
                    self.nav_ways.append({
                        "id": str(row["osm_id"]), "name": name, "cls": hw,
                        "oneway": oneway, "speed": speed, "lanes": lanes,
                        "pts_ll": pts_ll,
                    })
                else:
                    entry = {
                        "id": str(row["osm_id"]), "cls": hw, "name": name,
                        "w": PATH_WIDTHS.get(hw, 2.2),
                    }
                    self._write_polyline_to_chunks(pts, "paths", entry)
                    self.stats["paths"] += 1
            elif ww in WATERWAY_LINES:
                if ww in ("river", "canal", "stream"):
                    pts = [lonlat_2d(lon, lat) for lon, lat in pts_ll]
                    if len(pts) < 2:
                        continue
                    entry = {"id": str(row["osm_id"]), "cls": ww, "name": row["name"] or None}
                    self._write_polyline_to_chunks(pts, "waterways", entry)
                    self.stats["waterways"] += 1

    def _write_polyline_to_chunks(self, pts, bucket, entry):
        xs = [p[0] for p in pts]
        zs = [p[1] for p in pts]
        cx0, cx1, cz0, cz1 = self._chunk_range(min(xs), min(zs), max(xs), max(zs))
        if (cx1 - cx0 + 1) * (cz1 - cz0 + 1) > 900:
            # Long feature; only write chunks actually touched by vertices/segments.
            cx0 = max(cx0, int(math.floor(self.min_x / CHUNK_SIZE)) - 1)
            cx1 = min(cx1, int(math.floor(self.max_x / CHUNK_SIZE)) + 1)
            cz0 = max(cz0, int(math.floor(self.min_z / CHUNK_SIZE)) - 1)
            cz1 = min(cz1, int(math.floor(self.max_z / CHUNK_SIZE)) + 1)
        for cxx in range(cx0, cx1 + 1):
            for czz in range(cz0, cz1 + 1):
                rect = (cxx * CHUNK_SIZE, czz * CHUNK_SIZE, (cxx + 1) * CHUNK_SIZE, (czz + 1) * CHUNK_SIZE)
                runs = clip_polyline_rect(pts, *rect)
                for run in runs:
                    if len(run) < 2:
                        continue
                    e = dict(entry)
                    e["pts"] = [[p[0], p[1]] for p in run]
                    self._chunk(cxx, czz)[bucket].append(e)

    # -- navigation graph -------------------------------------------------
    def build_nav_graph(self):
        ways = []
        # Clip ways to district bbox (lon/lat) so each district graph is self contained.
        for w in self.nav_ways:
            pts_ll = w["pts_ll"]
            local_pts = [lonlat_2d(lon, lat) for lon, lat in pts_ll]
            # Clip polyline to district rect in local space
            runs = clip_polyline_rect(local_pts, self.min_x, self.min_z, self.max_x, self.max_z)
            if not runs:
                continue
            for run in runs:
                if len(run) >= 2 and polyline_length(run) > 1.0:
                    ways.append({
                        "id": w["id"], "name": w["name"], "cls": w["cls"],
                        "oneway": w["oneway"], "speed": w["speed"], "lanes": w["lanes"],
                        "pts": run,
                    })

        # Detect junctions by exact (quantised) vertex keys shared across ways.
        key = lambda p: (int(round(p[0] * 100)), int(round(p[1] * 100)))  # 1 cm quantisation
        occ = collections.Counter()
        for w in ways:
            for p in w["pts"]:
                occ[key(p)] += 1

        nodes = []
        node_index = {}
        edges = []
        seen_edges = set()
        junction_nodes = 0
        for w in ways:
            pts = w["pts"]
            if w["oneway"] == -1:
                pts = list(reversed(pts))
                ow = 1
            else:
                ow = 1 if w["oneway"] == 1 else 0
            # split points
            split_idx = [0]
            for i in range(1, len(pts) - 1):
                if occ[key(pts[i])] >= 2:
                    split_idx.append(i)
            if len(pts) - 1 > 0:
                split_idx.append(len(pts) - 1)
            # Remove consecutive duplicate indices
            clean = []
            for i in split_idx:
                if not clean or clean[-1] != i:
                    clean.append(i)
            for si in range(len(clean) - 1):
                seg = pts[clean[si]:clean[si + 1] + 1]
                if len(seg) < 2:
                    continue
                a_key = key(seg[0])
                b_key = key(seg[-1])
                if a_key == b_key:
                    continue
                if a_key not in node_index:
                    node_index[a_key] = len(nodes)
                    nodes.append([round(seg[0][0], 2), round(seg[0][1], 2)])
                if b_key not in node_index:
                    node_index[b_key] = len(nodes)
                    nodes.append([round(seg[-1][0], 2), round(seg[-1][1], 2)])
                a = node_index[a_key]
                b = node_index[b_key]
                dedup = (a, b, w["id"], round(polyline_length(seg), 1))
                if dedup in seen_edges:
                    continue
                seen_edges.add(dedup)
                edge = {
                    "a": a, "b": b, "way": w["id"], "cls": w["cls"],
                    "len": round(polyline_length(seg), 1), "kmh": w["speed"], "ow": ow,
                    "pts": [[round(p[0], 2), round(p[1], 2)] for p in seg],
                }
                if w["name"]:
                    edge["name"] = w["name"]
                if w["lanes"]:
                    edge["lanes"] = w["lanes"]
                edges.append(edge)

        self.stats["nav_ways"] = len(ways)
        self.stats["nav_nodes"] = len(nodes)
        self.stats["nav_edges"] = len(edges)
        self.stats["nav_junction_nodes"] = sum(1 for k, v in occ.items() if v >= 2 and k in node_index)
        return {
            "district": self.id,
            "crs": "local-enu",
            "nodes": nodes,
            "edges": edges,
        }

    # -- output -----------------------------------------------------------
    def write(self, out_dir, source_info):
        chunks_dir = os.path.join(out_dir, "chunks")
        nav_dir = os.path.join(out_dir, "nav")
        os.makedirs(chunks_dir, exist_ok=True)
        os.makedirs(nav_dir, exist_ok=True)

        chunk_index = []
        total_buildings = 0
        total_roads = 0
        total_paths = 0
        total_areas = 0
        for (cx, cz), ch in sorted(self.chunks.items()):
            empty = not (ch["roads"] or ch["paths"] or ch["buildings"] or ch["areas"] or ch["waterways"] or ch["props"])
            if empty:
                continue
            if self.id == "manila_core":
                fname = "%d_%d.json" % (cx, cz)
            else:
                fname = "%s_%d_%d.json" % (self.id, cx, cz)
            path = os.path.join(chunks_dir, fname)
            with open(path, "w", encoding="utf-8") as f:
                json.dump(ch, f, separators=(",", ":"), ensure_ascii=False)
            total_buildings += len(ch["buildings"])
            total_roads += len(ch["roads"])
            total_paths += len(ch["paths"])
            total_areas += len(ch["areas"])
            chunk_index.append({
                "id": "%s:%d:%d" % (self.id, cx, cz),
                "file": "chunks/" + fname,
                "cx": cx, "cz": cz,
                "bounds": {"min_x": cx * CHUNK_SIZE, "max_x": (cx + 1) * CHUNK_SIZE,
                           "min_z": cz * CHUNK_SIZE, "max_z": (cz + 1) * CHUNK_SIZE},
                "neighbors": ["%s:%d:%d" % (self.id, cx + dx, cz + dz)
                              for dx, dz in ((-1, 0), (1, 0), (0, -1), (0, 1))
                              if (cx + dx, cz + dz) in self.chunks],
                "district": self.id,
                "roads": len(ch["roads"]),
                "paths": len(ch["paths"]),
                "buildings": len(ch["buildings"]),
                "areas": len(ch["areas"]),
                "waterways": len(ch["waterways"]),
                "props": len(ch["props"]),
                "bytes": os.path.getsize(path),
            })

        nav = self.build_nav_graph()
        nav_path = os.path.join(nav_dir, "%s.json" % self.id)
        with open(nav_path, "w", encoding="utf-8") as f:
            json.dump(nav, f, separators=(",", ":"), ensure_ascii=False)

        self.pois.sort(key=lambda p: p["name"].lower())
        return {
            "id": self.id,
            "name": self.cfg["name"],
            "description": self.cfg["description"],
            "phase": self.cfg.get("phase", "future"),
            "source_bbox": {
                "min_lon": self.min_lon, "min_lat": self.min_lat,
                "max_lon": self.max_lon, "max_lat": self.max_lat,
            },
            "local_bounds": {
                "min_x": round(self.min_x, 2), "max_x": round(self.max_x, 2),
                "min_z": round(self.min_z, 2), "max_z": round(self.max_z, 2),
            },
            "center": self._center(),
            "chunk_size": CHUNK_SIZE,
            "chunk_bounds": self._chunk_bounds(),
            "chunk_count": len(chunk_index),
            "building_count": total_buildings,
            "road_segment_count": total_roads,
            "path_segment_count": total_paths,
            "area_segment_count": total_areas,
            "poi_count": len(self.pois),
            "nav": {
                "file": "nav/%s.json" % self.id,
                "nodes": len(nav["nodes"]),
                "edges": len(nav["edges"]),
            },
            "stats": dict(self.stats),
            "chunks": chunk_index,
        }

    def _center(self):
        cx = (self.min_x + self.max_x) * 0.5
        cz = (self.min_z + self.max_z) * 0.5
        lon, lat = local_to_lonlat(cx, cz)
        return {"lat": round(lat, 6), "lon": round(lon, 6), "x": round(cx, 2), "z": round(cz, 2)}

    def _chunk_bounds(self):
        xs = [c["cx"] for c in self.chunks.values()]
        zs = [c["cz"] for c in self.chunks.values()]
        if not xs:
            return None
        return {"min_cx": min(xs), "max_cx": max(xs), "min_cz": min(zs), "max_cz": max(zs)}


# Inverse projection (local ENU -> WGS84), used for district centres and POI metadata.
def local_to_lonlat(x, z, y=0.0):
    north = -z
    east = x
    up = y
    dx = -_SLON * east - _SLAT * _CLON * north + _CLAT * _CLON * up
    dy = _CLON * east - _SLAT * _SLON * north + _CLAT * _SLON * up
    dz = _CLAT * north + _SLAT * up
    px, py, pz = _OX + dx, _OY + dy, _OZ + dz
    lon = math.atan2(py, px)
    p = math.hypot(px, py)
    lat = math.atan2(pz, p * (1.0 - EARTH_E2))
    for _ in range(8):
        n = EARTH_A / math.sqrt(1.0 - EARTH_E2 * math.sin(lat) ** 2)
        lat = math.atan2(pz + EARTH_E2 * n * math.sin(lat), p)
    return (math.degrees(lon), math.degrees(lat))


def file_sha256(path, limit=None):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while True:
            b = f.read(1024 * 1024)
            if not b:
                break
            h.update(b)
    return h.hexdigest()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--district", action="append", default=None)
    ap.add_argument("--stats-only", action="store_true")
    ap.add_argument("--out", default=OUT_DIR)
    args = ap.parse_args()

    if not os.path.exists(SOURCE_GPKG):
        print("Source GeoPackage missing:", SOURCE_GPKG, file=sys.stderr)
        sys.exit(1)

    t0 = time.time()
    conn = open_gpkg(SOURCE_GPKG)
    source_info = inspect_source(conn)
    print("Source layers:")
    for name, info in source_info["layers"].items():
        print("  %-18s %9d features  srs=%s" % (name, info["feature_count"], info["srs_id"]))
    print("Declared extents:")
    for name, info in source_info["layers"].items():
        e = info["declared_extent"]
        print("  %-18s lon %.4f..%.4f  lat %.4f..%.4f" % (name, e["min_lon"], e["max_lon"], e["min_lat"], e["max_lat"]))
    if args.stats_only:
        return

    district_ids = args.district or BUILD_DISTRICTS
    out_dir = args.out
    os.makedirs(out_dir, exist_ok=True)

    all_pois = []
    districts_out = []
    for did in district_ids:
        if did not in DISTRICTS:
            print("Unknown district:", did, file=sys.stderr)
            sys.exit(2)
        t1 = time.time()
        print("Building district:", did)
        builder = DistrictBuilder(conn, did, DISTRICTS[did])
        builder.scan_points(conn)
        print("  points/POIs scanned (%.1fs)" % (time.time() - t1))
        builder.scan_multipolygons(conn)
        print("  multipolygons scanned (%.1fs)" % (time.time() - t1))
        builder.scan_lines(conn)
        print("  lines scanned (%.1fs)" % (time.time() - t1))
        d_out = builder.write(out_dir, source_info)
        d_out["density"] = {
            "buildings_per_km2": round(d_out["building_count"] / max(0.01, self_area_km2(builder)), 1),
        }
        for p in builder.pois:
            p["district"] = did
        all_pois.extend(builder.pois)
        districts_out.append(d_out)
        print("  chunks=%d buildings=%d roads=%d paths=%d areas=%d nav_nodes=%d nav_edges=%d pois=%d (%.1fs)" % (
            d_out["chunk_count"], d_out["building_count"], d_out["road_segment_count"],
            d_out["path_segment_count"], d_out["area_segment_count"],
            d_out["nav"]["nodes"], d_out["nav"]["edges"], d_out["poi_count"], time.time() - t1))

    # add future district presets (not generated yet) to the district registry
    for did, cfg in DISTRICTS.items():
        if did in district_ids:
            continue
        mnl, mlt, mxl, mlt2 = cfg["source_bbox"]
        c = lonlat_2d((mnl + mxl) * 0.5, (mlt + mlt2) * 0.5)
        districts_out.append({
            "id": did, "name": cfg["name"], "description": cfg["description"],
            "phase": cfg.get("phase", "future"), "available": False,
            "source_bbox": {"min_lon": mnl, "min_lat": mlt, "max_lon": mxl, "max_lat": mlt2},
            "center": {"x": c[0], "z": c[1], "lat": round((mlt + mlt2) * 0.5, 6), "lon": round((mnl + mxl) * 0.5, 6)},
        })
    for d in districts_out:
        d.setdefault("available", True)

    with open(os.path.join(out_dir, "districts.json"), "w", encoding="utf-8") as f:
        json.dump({"districts": districts_out}, f, indent=1, ensure_ascii=False)
    with open(os.path.join(out_dir, "pois.json"), "w", encoding="utf-8") as f:
        json.dump({"count": len(all_pois), "pois": all_pois}, f, separators=(",", ":"), ensure_ascii=False)

    manifest = {
        "pipeline_version": PIPELINE_VERSION,
        "generated_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "source": {
            "file": "res://assets/map/raw/planet_120.651,14.444_121.555,15.081-geopackage/planet_120.651,14.444_121.555,15.081.gpkg",
            "format": "OpenStreetMap GeoPackage (BBBike extract, GDAL)",
            "crs": "EPSG:4326 (WGS 84 geographic)",
            "source_bbox": {"min_lon": SOURCE_BBOX[0], "min_lat": SOURCE_BBOX[1], "max_lon": SOURCE_BBOX[2], "max_lat": SOURCE_BBOX[3]},
            "attribution": "Map data (c) OpenStreetMap contributors, ODbL 1.0",
            "layers": source_info["layers"],
            "field_mapping": source_info["field_mapping"],
        },
        "coordinate_system": {
            "name": "MetroManilaLocalENU",
            "type": "local tangent plane ENU anchored on WGS84 ellipsoid",
            "origin": {"lat": ORIGIN_LAT, "lon": ORIGIN_LON, "description": "Manila City Hall / Kilometer Zero reference"},
            "earth_model": {"a": EARTH_A, "f": EARTH_F},
            "godot_axes": {"+X": "East (m)", "+Y": "Up (m)", "-Z": "North (m)"},
            "notes": "Converted with WGS84 geodetic -> ECEF -> ENU; no raw lat/lon is used as a world coordinate.",
        },
        "chunking": {"chunk_size_m": CHUNK_SIZE, "grid_origin": "local (0,0)", "format": "res://assets/map/processed/chunks/<cx>_<cz>.json"},
        "district_ids": district_ids,
        "districts": {d["id"]: {k: d[k] for k in ("name", "chunk_count", "building_count", "poi_count", "nav", "center") if k in d} for d in districts_out},
        "poi_count": len(all_pois),
        "stats": {
            "districts_generated": len(district_ids),
            "chunks_total": sum(d.get("chunk_count", 0) for d in districts_out if d.get("available")),
        },
        "license": "OpenStreetMap data is (c) OpenStreetMap contributors, licensed under ODbL 1.0.",
    }
    with open(os.path.join(out_dir, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=1, ensure_ascii=False)
    print("Done in %.1fs -> %s" % (time.time() - t0, out_dir))


def self_area_km2(builder):
    return ((builder.max_x - builder.min_x) * (builder.max_z - builder.min_z)) / 1_000_000.0


if __name__ == "__main__":
    main()
