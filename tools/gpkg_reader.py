"""Pure-Python GeoPackage / OSM (BBBike) reader for Metro Manila Ride.

No third-party dependencies. Decodes the GeoPackage binary geometry header
and the OGC WKB payloads used by GDAL's OSM GeoPackage driver.

Geometry output is a light-weight tuple form:
    ("Point", (lon, lat))
    ("LineString", [(lon, lat), ...])
    ("Polygon", [ring0, ring1, ...])          # ring = [(lon, lat), ...]
    ("MultiLineString", [line, ...])
    ("MultiPolygon", [polygon, ...])
    ("GeometryCollection", [geometry, ...])
"""

import sqlite3
import struct

# OGC WKB geometry type codes (ISO)
WKB_POINT = 1
WKB_LINESTRING = 2
WKB_POLYGON = 3
WKB_MULTIPOINT = 4
WKB_MULTILINESTRING = 5
WKB_MULTIPOLYGON = 6
WKB_GEOMETRYCOLLECTION = 7


class WKBReader:
    __slots__ = ("data", "pos")

    def __init__(self, data, pos=0):
        self.data = data
        self.pos = pos

    def _u32(self):
        v = struct.unpack_from("<I", self.data, self.pos)[0]
        self.pos += 4
        return v

    def _u8(self):
        v = self.data[self.pos]
        self.pos += 1
        return v

    def _doubles(self, n):
        v = struct.unpack_from("<%dd" % n, self.data, self.pos)
        self.pos += 8 * n
        return v

    def read(self):
        order = self._u8()
        if order != 1:
            raise ValueError("Only little-endian WKB is supported")
        gtype = self._u32()
        # EWKB / ISO Z/M flags (GDAL may emit ISO 1001 style types)
        has_z = False
        has_m = False
        base = gtype
        if gtype >= 3000:
            has_z = True
            has_m = True
            base = gtype - 3000
        elif gtype >= 2000:
            has_m = True
            base = gtype - 2000
        elif gtype >= 1000:
            has_z = True
            base = gtype - 1000
        dim = 2 + (1 if has_z else 0) + (1 if has_m else 0)

        if base == WKB_POINT:
            v = self._doubles(dim)
            return ("Point", (v[0], v[1]))
        if base == WKB_LINESTRING:
            n = self._u32()
            v = self._doubles(n * dim)
            return ("LineString", [(v[i * dim], v[i * dim + 1]) for i in range(n)])
        if base == WKB_POLYGON:
            nrings = self._u32()
            rings = []
            for _ in range(nrings):
                n = self._u32()
                v = self._doubles(n * dim)
                rings.append([(v[i * dim], v[i * dim + 1]) for i in range(n)])
            return ("Polygon", rings)
        if base == WKB_MULTIPOINT:
            n = self._u32()
            pts = []
            for _ in range(n):
                g = self.read()
                pts.append(g[1])
            return ("MultiPoint", pts)
        if base == WKB_MULTILINESTRING:
            n = self._u32()
            lines = []
            for _ in range(n):
                g = self.read()
                lines.append(g[1])
            return ("MultiLineString", lines)
        if base == WKB_MULTIPOLYGON:
            n = self._u32()
            polys = []
            for _ in range(n):
                g = self.read()
                polys.append(g[1])
            return ("MultiPolygon", polys)
        if base == WKB_GEOMETRYCOLLECTION:
            n = self._u32()
            geoms = []
            for _ in range(n):
                geoms.append(self.read())
            return ("GeometryCollection", geoms)
        raise ValueError("Unsupported WKB geometry type %d" % gtype)


def decode_gpkg_geometry(blob):
    """Decode a GeoPackage geometry BLOB into the tuple form described above."""
    if blob is None:
        return None
    magic = bytes(blob[0:2])
    if magic != b"GP":
        # Some tables store raw WKB
        return WKBReader(blob).read()
    # flags byte: bit 0 = header byte order, bits 1-3 = envelope indicator
    flags = blob[3]
    env_ind = (flags >> 1) & 0x07
    env_size = {0: 0, 1: 32, 2: 48, 3: 48, 4: 64}[env_ind]
    return WKBReader(blob, 8 + env_size).read()


def geometry_bbox(geom):
    """Compute (min_lon, min_lat, max_lon, max_lat) of a decoded geometry."""
    minx = miny = float("inf")
    maxx = maxy = float("-inf")

    def walk(g):
        nonlocal minx, miny, maxx, maxy
        kind, payload = g
        if kind == "Point":
            x, y = payload
            if x < minx: minx = x
            if x > maxx: maxx = x
            if y < miny: miny = y
            if y > maxy: maxy = y
        elif kind == "LineString":
            for x, y in payload:
                if x < minx: minx = x
                if x > maxx: maxx = x
                if y < miny: miny = y
                if y > maxy: maxy = y
        elif kind == "Polygon":
            for ring in payload:
                for x, y in ring:
                    if x < minx: minx = x
                    if x > maxx: maxx = x
                    if y < miny: miny = y
                    if y > maxy: maxy = y
        elif kind == "MultiPoint":
            for x, y in payload:
                if x < minx: minx = x
                if x > maxx: maxx = x
                if y < miny: miny = y
                if y > maxy: maxy = y
        elif kind in ("MultiLineString", "MultiPolygon"):
            for part in payload:
                walk((kind[5:], part) if kind == "MultiLineString" else ("Polygon", part))
        elif kind == "GeometryCollection":
            for sub in payload:
                walk(sub)

    walk(geom)
    return (minx, miny, maxx, maxy)


def parse_hstore(text):
    """Parse GDAL's OSM 'other_tags' hstore-style string into a dict."""
    out = {}
    if not text:
        return out
    parts = text.split('","')
    for part in parts:
        part = part.strip('"')
        if '=>' not in part:
            continue
        k, v = part.split('=>', 1)
        out[k.strip('"')] = v.strip('"')
    return out


def open_gpkg(path):
    conn = sqlite3.connect(path)
    conn.row_factory = sqlite3.Row
    return conn


def layer_info(conn):
    rows = conn.execute(
        "SELECT table_name, data_type, identifier, min_x, min_y, max_x, max_y, srs_id "
        "FROM gpkg_contents ORDER BY table_name"
    ).fetchall()
    return [dict(r) for r in rows]


def iter_layer(conn, table, columns):
    cols = ", ".join(columns)
    cur = conn.execute("SELECT geom, %s FROM %s" % (cols, table))
    for row in cur:
        geom = decode_gpkg_geometry(row[0])
        if geom is None:
            continue
        yield geom, row
