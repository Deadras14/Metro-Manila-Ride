class_name MapProjection
extends RefCounted
## Local metric CRS for Metro Manila Ride. Mirrors tools/build_map.py:
## WGS84 geodetic -> ECEF -> local ENU tangent frame anchored at Manila City Hall.
## Godot axes: +X east, +Y up, -Z north (local 2D helpers use Vector2(x, z)).

const ORIGIN_LAT := 14.5995
const ORIGIN_LON := 120.9842
const EARTH_A := 6378137.0
const EARTH_F := 1.0 / 298.257223563
const EARTH_E2 := EARTH_F * (2.0 - EARTH_F)


static func geodetic_to_ecef(lat_deg: float, lon_deg: float, h: float = 0.0) -> Vector3:
	var lat := deg_to_rad(lat_deg)
	var lon := deg_to_rad(lon_deg)
	var sin_lat := sin(lat)
	var n := EARTH_A / sqrt(1.0 - EARTH_E2 * sin_lat * sin_lat)
	return Vector3(
		(n + h) * cos(lat) * cos(lon),
		(n + h) * cos(lat) * sin(lon),
		(n * (1.0 - EARTH_E2) + h) * sin_lat
	)


static func lonlat_to_local(lon: float, lat: float) -> Vector2:
	var origin := geodetic_to_ecef(ORIGIN_LAT, ORIGIN_LON, 0.0)
	var p := geodetic_to_ecef(lat, lon, 0.0)
	var d := p - origin
	var lat_r := deg_to_rad(ORIGIN_LAT)
	var lon_r := deg_to_rad(ORIGIN_LON)
	var sl := sin(lat_r)
	var cl := cos(lat_r)
	var so := sin(lon_r)
	var co := cos(lon_r)
	var east := -so * d.x + co * d.y
	var north := -sl * co * d.x - sl * so * d.y + cl * d.z
	return Vector2(east, -north)


static func local_to_lonlat(x: float, z: float) -> Vector2:
	## Returns Vector2(lon, lat).
	var origin := geodetic_to_ecef(ORIGIN_LAT, ORIGIN_LON, 0.0)
	var lat_r := deg_to_rad(ORIGIN_LAT)
	var lon_r := deg_to_rad(ORIGIN_LON)
	var sl := sin(lat_r)
	var cl := cos(lat_r)
	var so := sin(lon_r)
	var co := cos(lon_r)
	var east := x
	var north := -z
	var up := 0.0
	var dx := -so * east - sl * co * north + cl * co * up
	var dy := co * east - sl * so * north + cl * so * up
	var dz := cl * north + sl * up
	var px := origin.x + dx
	var py := origin.y + dy
	var pz := origin.z + dz
	var lon := atan2(py, px)
	var p := sqrt(px * px + py * py)
	var lat := atan2(pz, p * (1.0 - EARTH_E2))
	for i in range(8):
		var n := EARTH_A / sqrt(1.0 - EARTH_E2 * sin(lat) * sin(lat))
		lat = atan2(pz + EARTH_E2 * n * sin(lat), p)
	return Vector2(rad_to_deg(lon), rad_to_deg(lat))


static func format_lat_lon(lon: float, lat: float) -> String:
	var ns := "N" if lat >= 0.0 else "S"
	var ew := "E" if lon >= 0.0 else "W"
	return "%.5f°%s  %.5f°%s" % [absf(lat), ns, absf(lon), ew]
