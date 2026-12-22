class_name ChunkBuilder
extends RefCounted
## Converts one processed map chunk (JSON dictionary) into renderable meshes.
## Visual geometry only: navigation data is kept separately in nav/*.json.
## All geometry is authored in world coordinates (metres, +Y up).

const CHUNK_SIZE := 256.0
const TREE_SMALL_SCENE := "res://assets/kenney/nature_kit/Models/GLTF format/tree_default.glb"
const TREE_LARGE_SCENE := "res://assets/kenney/nature_kit/Models/GLTF format/tree_palm.glb"

# Rendering heights (stacked decals above the ground plane to avoid z-fighting).
const Y_AREA := 0.02
const Y_WATER := 0.03
const Y_ROAD := 0.06
const Y_PATH := 0.09

const ROAD_TILE_M := 6.0
const PATH_TILE_M := 3.0
const WALL_TILE_M := 5.0
const ROOF_TILE_M := 4.5

const AREA_COLORS := {
	"green": Color(0.27, 0.42, 0.26),
	"park": Color(0.27, 0.42, 0.26),
	"urban": Color(0.24, 0.27, 0.31),
	"parking": Color(0.37, 0.4, 0.45),
	"institution": Color(0.46, 0.42, 0.36),
	"construction": Color(0.48, 0.4, 0.32),
	"cemetery": Color(0.3, 0.39, 0.3),
	"sand": Color(0.72, 0.66, 0.53),
}

const WARM_FACADES := [
	Color(1.0, 0.95, 0.88), Color(0.98, 0.9, 0.8), Color(0.93, 0.86, 0.78),
	Color(0.88, 0.82, 0.76), Color(1.0, 0.92, 0.84), Color(0.9, 0.88, 0.84),
	Color(0.98, 0.88, 0.78),
]
const COOL_FACADES := [
	Color(0.92, 0.94, 0.97), Color(0.84, 0.87, 0.92), Color(0.96, 0.96, 0.95),
	Color(0.8, 0.84, 0.89), Color(0.89, 0.91, 0.9),
]
const ROOF_TINTS := [
	Color(0.62, 0.5, 0.42), Color(0.55, 0.58, 0.62), Color(0.7, 0.62, 0.54),
	Color(0.5, 0.54, 0.58), Color(0.72, 0.58, 0.48), Color(0.48, 0.5, 0.52),
]

static var _tree_small_mesh: Mesh = null
static var _tree_large_mesh: Mesh = null
static var _tree_loaded := false


static func build(chunk: Dictionary) -> Node3D:
	MaterialLibrary.preload_all()
	var root := Node3D.new()
	var cx := int(chunk.get("cx", 0))
	var cz := int(chunk.get("cz", 0))
	root.name = "Chunk_%d_%d" % [cx, cz]
	root.position = Vector3.ZERO

	_build_areas(root, chunk.get("areas", []))
	_build_roads(root, chunk.get("roads", []))
	_build_street_props(root, chunk.get("props", []))
	_build_paths(root, chunk.get("paths", []))
	_build_buildings(root, chunk.get("buildings", []))
	_build_waterways(root, chunk.get("waterways", []))
	_build_trees(root, chunk)
	return root


# ---------------------------------------------------------------------------
# Areas (landuse / water / parks)
# ---------------------------------------------------------------------------

static func _build_areas(root: Node3D, areas: Array) -> void:
	if areas.is_empty():
		return
	var area_st := _begin_surface()
	var water_st := _begin_surface()
	var has_area := false
	var has_water := false
	for area in areas:
		var kind: String = str(area.get("kind", "urban"))
		var raw_pts: Array = area.get("pts", [])
		if raw_pts.size() < 3:
			continue
		var pts := PackedVector2Array()
		for p in raw_pts:
			pts.append(Vector2(float(p[0]), float(p[1])))
		var indices := Geometry2D.triangulate_polygon(pts)
		if indices.is_empty():
			continue
		if kind == "water":
			has_water = true
			for i in indices:
				_flat_vertex(water_st, pts[i], Y_WATER, Color(1, 1, 1), 10.0)
		else:
			has_area = true
			var col: Color = AREA_COLORS.get(kind, AREA_COLORS["urban"])
			for i in indices:
				_flat_vertex(area_st, pts[i], Y_AREA, col, 8.0)
	if has_area:
		_add_surface(root, "Areas", area_st, "area_fill")
	if has_water:
		_add_surface(root, "Water", water_st, "water")


# ---------------------------------------------------------------------------
# Roads and paths (ribbon geometry)
# ---------------------------------------------------------------------------

static func _build_roads(root: Node3D, roads: Array) -> void:
	if roads.is_empty():
		return
	var st := _begin_surface()
	var marking_st := _begin_surface()
	var count := 0
	var marked := false
	for road in roads:
		var pts: Array = road.get("pts", [])
		var width: float = float(road.get("w", 8.0))
		if pts.size() < 2:
			continue
		var shade: float = 0.82 + 0.18 * _hash01(str(road.get("id", "")))
		var col := Color(shade, shade, shade * 1.02)
		_ribbon(st, pts, width, Y_ROAD, col, ROAD_TILE_M)
		# Wide two-way roads use a restrained yellow dashed centre line. Keep
		# this as a separate uncollided batch so vehicle physics stays unchanged.
		if int(road.get("lanes", 0)) >= 2 and int(road.get("ow", 0)) == 0:
			_add_dashes(marking_st, pts, 4.0, 4.0, 0.14, Color(0.95, 0.69, 0.18, 0.9))
			marked = true
		count += 1
	if count > 0:
		_add_surface(root, "Roads", st, "asphalt_02", true)
	if marked:
		_add_surface(root, "RoadMarkings", marking_st, "road_marking")


static func _add_dashes(st: SurfaceTool, raw_pts: Array, dash_len: float, gap_len: float,
		line_width: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for p in raw_pts:
		pts.append(Vector2(float(p[0]), float(p[1])))
	var phase := fposmod(absf(pts[0].x * 0.37 + pts[0].y * 0.61), dash_len + gap_len)
	var carry := phase
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var delta := b - a
		var length := delta.length()
		if length < 0.05:
			continue
		var direction := delta / length
		var cursor := 0.0
		while cursor < length:
			var cycle_pos := fposmod(carry, dash_len + gap_len)
			var drawing := cycle_pos < dash_len
			var remaining := (dash_len - cycle_pos) if drawing else (dash_len + gap_len - cycle_pos)
			var next_cursor := minf(length, cursor + remaining)
			if drawing and next_cursor > cursor:
				var p0 := a + direction * cursor
				var p1 := a + direction * next_cursor
				_ribbon(st, [[p0.x, p0.y], [p1.x, p1.y]], line_width, Y_ROAD + 0.025, color, 1.0)
			carry += next_cursor - cursor
			cursor = next_cursor


static func _build_street_props(root: Node3D, props: Array) -> void:
	if props.is_empty():
		return
	var lamps := _begin_surface()
	var signals := _begin_surface()
	var bollards := _begin_surface()
	var lamp_count := 0
	var signal_count := 0
	var bollard_count := 0
	for prop in props:
		var x := float(prop.get("x", 0.0))
		var z := float(prop.get("z", 0.0))
		match str(prop.get("kind", "")):
			"street_lamp":
				_prop_box(lamps, x - 0.045, z - 0.045, 0.09, 4.2, 0.09, Y_AREA, Color(0.23, 0.27, 0.3))
				_prop_box(lamps, x, z, 1.05, 0.07, 0.07, Y_AREA + 4.08, Color(0.23, 0.27, 0.3))
				lamp_count += 1
			"traffic_signal":
				_prop_box(signals, x - 0.07, z - 0.07, 0.14, 3.0, 0.14, Y_AREA, Color(0.18, 0.21, 0.24))
				_prop_box(signals, x - 0.18, z - 0.18, 0.36, 0.64, 0.36, Y_AREA + 2.8, Color(0.17, 0.2, 0.22))
				signal_count += 1
			"bollard":
				_prop_box(bollards, x - 0.1, z - 0.1, 0.2, 0.8, 0.2, Y_AREA, Color(0.93, 0.62, 0.15))
				bollard_count += 1
	if lamp_count > 0:
		_add_surface(root, "OSMStreetLamps", lamps, "street_prop")
	if signal_count > 0:
		_add_surface(root, "OSMTrafficSignals", signals, "street_prop")
	if bollard_count > 0:
		_add_surface(root, "OSMBollards", bollards, "street_prop")


static func _prop_box(st: SurfaceTool, x: float, z: float, width: float, height: float,
		depth: float, y: float, color: Color) -> void:
	var a := Vector3(x, y, z)
	var b := Vector3(x + width, y, z)
	var c := Vector3(x + width, y, z + depth)
	var d := Vector3(x, y, z + depth)
	var A := a + Vector3.UP * height
	var B := b + Vector3.UP * height
	var C := c + Vector3.UP * height
	var D := d + Vector3.UP * height
	_quad(st, a, b, B, A, Vector3(0, 0, -1), color, Vector2.ZERO, Vector2.ONE, Vector2.ONE, Vector2.ZERO)
	_quad(st, b, c, C, B, Vector3(1, 0, 0), color, Vector2.ZERO, Vector2.ONE, Vector2.ONE, Vector2.ZERO)
	_quad(st, c, d, D, C, Vector3(0, 0, 1), color, Vector2.ZERO, Vector2.ONE, Vector2.ONE, Vector2.ZERO)
	_quad(st, d, a, A, D, Vector3(-1, 0, 0), color, Vector2.ZERO, Vector2.ONE, Vector2.ONE, Vector2.ZERO)
	_quad(st, A, B, C, D, Vector3.UP, color, Vector2.ZERO, Vector2.ONE, Vector2.ONE, Vector2.ZERO)


static func _build_paths(root: Node3D, paths: Array) -> void:
	if paths.is_empty():
		return
	var st := _begin_surface()
	var count := 0
	for path in paths:
		var pts: Array = path.get("pts", [])
		var width: float = float(path.get("w", 2.4))
		if pts.size() < 2:
			continue
		var cls: String = str(path.get("cls", "footway"))
		var col := Color(0.95, 0.94, 0.9)
		if cls == "path" or cls == "steps":
			col = Color(0.86, 0.82, 0.74)
		_ribbon(st, pts, width, Y_PATH, col, PATH_TILE_M)
		count += 1
	if count > 0:
		_add_surface(root, "Paths", st, "concrete_pavers")


static func _build_waterways(root: Node3D, waterways: Array) -> void:
	if waterways.is_empty():
		return
	var st := _begin_surface()
	var count := 0
	for w in waterways:
		var pts: Array = w.get("pts", [])
		if pts.size() < 2:
			continue
		var cls: String = str(w.get("cls", "stream"))
		var width := 4.0
		if cls == "river":
			width = 18.0
		elif cls == "canal":
			width = 7.0
		_ribbon(st, pts, width, Y_WATER, Color(1, 1, 1), 10.0)
		count += 1
	if count > 0:
		_add_surface(root, "Waterways", st, "water")


# ---------------------------------------------------------------------------
# Buildings (extruded footprints with metric UVs)
# ---------------------------------------------------------------------------

static func _build_buildings(root: Node3D, buildings: Array) -> void:
	if buildings.is_empty():
		return
	var brick_st := _begin_surface()
	var concrete_st := _begin_surface()
	var roof_st := _begin_surface()
	var has_brick := false
	var has_concrete := false
	var has_roof := false
	for b in buildings:
		var raw: Array = b.get("pts", [])
		if raw.size() < 3:
			continue
		var pts := PackedVector2Array()
		for p in raw:
			pts.append(Vector2(float(p[0]), float(p[1])))
		var height: float = clampf(float(b.get("h", 9.0)), 3.0, 260.0)
		var id_text: String = str(b.get("id", ""))
		var hv := _hash01(id_text)
		var hv2 := _hash01(id_text + "roof")
		var use_concrete := height > 12.0
		var facade_col: Color
		if use_concrete:
			facade_col = COOL_FACADES[int(hv * COOL_FACADES.size()) % COOL_FACADES.size()]
		else:
			facade_col = WARM_FACADES[int(hv * WARM_FACADES.size()) % WARM_FACADES.size()]
		var roof_col: Color = ROOF_TINTS[int(hv2 * ROOF_TINTS.size()) % ROOF_TINTS.size()]
		var area_signed := _signed_area(pts)
		var wall_st := concrete_st if use_concrete else brick_st
		if use_concrete:
			has_concrete = true
		else:
			has_brick = true
		var perimeter := 0.0
		var n := pts.size()
		for i in range(n):
			var p0 := pts[i]
			var p1 := pts[(i + 1) % n]
			var ex := p1.x - p0.x
			var ez := p1.y - p0.y
			var seg_len := sqrt(ex * ex + ez * ez)
			if seg_len < 0.05:
				continue
			# Outward normal in XZ depending on ring orientation.
			var nx: float
			var nz: float
			if area_signed > 0.0:
				nx = ez / seg_len
				nz = -ex / seg_len
			else:
				nx = -ez / seg_len
				nz = ex / seg_len
			var normal := Vector3(nx, 0.0, nz)
			var shade := 0.9 + 0.1 * absf(normal.x * 0.6 + normal.z * 0.8)
			var col := Color(facade_col.r * shade, facade_col.g * shade, facade_col.b * shade)
			var u0 := perimeter / WALL_TILE_M
			var u1 := (perimeter + seg_len) / WALL_TILE_M
			var v0 := 0.0
			var v1 := height / WALL_TILE_M
			_quad(wall_st,
				Vector3(p0.x, 0.0, p0.y), Vector3(p1.x, 0.0, p1.y),
				Vector3(p1.x, height, p1.y), Vector3(p0.x, height, p0.y),
				normal, col, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))
			perimeter += seg_len
		# Roof
		var tri := Geometry2D.triangulate_polygon(pts)
		if not tri.is_empty():
			has_roof = true
			for idx in tri:
				var p := pts[idx]
				roof_st.set_normal(Vector3.UP)
				roof_st.set_color(roof_col)
				roof_st.set_uv(Vector2(p.x / ROOF_TILE_M, p.y / ROOF_TILE_M))
				roof_st.add_vertex(Vector3(p.x, height + 0.02, p.y))
	if has_brick:
		_add_surface(root, "BuildingsBrick", brick_st, "brick_wall", true)
	if has_concrete:
		_add_surface(root, "BuildingsConcrete", concrete_st, "concrete_wall", true)
	if has_roof:
		_add_surface(root, "BuildingRoofs", roof_st, "building_roof", true)


# ---------------------------------------------------------------------------
# Trees scattered inside green areas (Kenney City Kit Suburban trees)
# ---------------------------------------------------------------------------

static func _build_trees(root: Node3D, chunk: Dictionary) -> void:
	var areas: Array = chunk.get("areas", [])
	var small_transforms: Array[Transform3D] = []
	var large_transforms: Array[Transform3D] = []
	var chunk_salt := "%s_%s" % [str(chunk.get("cx", 0)), str(chunk.get("cz", 0))]
	var area_index := 0
	for area in areas:
		area_index += 1
		var kind: String = str(area.get("kind", ""))
		if kind != "green" and kind != "park" and kind != "cemetery":
			continue
		var raw: Array = area.get("pts", [])
		if raw.size() < 3:
			continue
		var poly := PackedVector2Array()
		var min_x := INF
		var max_x := -INF
		var min_z := INF
		var max_z := -INF
		for p in raw:
			var v := Vector2(float(p[0]), float(p[1]))
			poly.append(v)
			min_x = minf(min_x, v.x)
			max_x = maxf(max_x, v.x)
			min_z = minf(min_z, v.y)
			max_z = maxf(max_z, v.y)
		var area_m2 := absf(_signed_area(poly))
		if area_m2 < 90.0:
			continue
		var desired := clampi(int(area_m2 / 380.0), 1, 8)
		var placed := 0
		var attempts := 0
		while placed < desired and attempts < desired * 5:
			attempts += 1
			var rx := _hash01("%s|%d|%d|x" % [chunk_salt, area_index, attempts])
			var rz := _hash01("%s|%d|%d|z" % [chunk_salt, area_index, attempts])
			var pt := Vector2(lerpf(min_x, max_x, rx), lerpf(min_z, max_z, rz))
			if not Geometry2D.is_point_in_polygon(pt, poly):
				continue
			var scale_f := 0.85 + 0.4 * _hash01("%s|%d|%d|s" % [chunk_salt, area_index, attempts])
			var yaw := _hash01("%s|%d|%d|r" % [chunk_salt, area_index, attempts]) * TAU
			var xform := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(scale_f, scale_f, scale_f)), Vector3(pt.x, Y_AREA, pt.y))
			if placed % 3 == 2:
				large_transforms.append(xform)
			else:
				small_transforms.append(xform)
			placed += 1
	if not small_transforms.is_empty():
		_add_multimesh(root, "TreesSmall", _get_tree_mesh(false), small_transforms)
	if not large_transforms.is_empty():
		_add_multimesh(root, "TreesLarge", _get_tree_mesh(true), large_transforms)


static func _get_tree_mesh(large: bool) -> Mesh:
	if not _tree_loaded:
		_tree_small_mesh = _extract_first_mesh(TREE_SMALL_SCENE)
		_tree_large_mesh = _extract_first_mesh(TREE_LARGE_SCENE)
		_tree_loaded = true
	return _tree_large_mesh if large else _tree_small_mesh


static func _extract_first_mesh(scene_path: String) -> Mesh:
	if not ResourceLoader.exists(scene_path):
		return null
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate()
	var mesh := _find_mesh(inst)
	if inst != null:
		inst.free()
	return mesh


static func _find_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D:
		return (node as MeshInstance3D).mesh
	for child in node.get_children():
		var found := _find_mesh(child)
		if found != null:
			return found
	return null


static func _add_multimesh(root: Node3D, node_name: String, mesh: Mesh, transforms: Array[Transform3D]) -> void:
	if mesh == null or transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	root.add_child(mmi)


# ---------------------------------------------------------------------------
# Low level mesh helpers
# ---------------------------------------------------------------------------

static func _begin_surface() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _add_surface(root: Node3D, node_name: String, st: SurfaceTool, material_name: String, add_collision := false) -> void:
	var material := MaterialLibrary.get_material(material_name)
	if material == null:
		return
	st.generate_tangents()
	var mesh := st.commit()
	if mesh == null:
		return
	if material is StandardMaterial3D:
		var sm := material as StandardMaterial3D
		# Ensure the mesh receives vertex colors even when material files omit it.
		sm.vertex_color_use_as_albedo = true
	mesh.surface_set_material(0, material)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	if add_collision:
		_add_static_mesh_collision(root, mesh)


static func _add_static_mesh_collision(root: Node3D, mesh: Mesh) -> void:
	var body := root.get_node_or_null("ChunkCollision") as StaticBody3D
	if body == null:
		body = StaticBody3D.new()
		body.name = "ChunkCollision"
		body.collision_layer = 1
		body.collision_mask = 0
		root.add_child(body)
	var shape := mesh.create_trimesh_shape()
	if shape == null:
		return
	shape.backface_collision = true
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)


static func _flat_vertex(st: SurfaceTool, p: Vector2, y: float, color: Color, tile: float) -> void:
	st.set_normal(Vector3.UP)
	st.set_color(color)
	st.set_uv(Vector2(p.x / tile, p.y / tile))
	st.add_vertex(Vector3(p.x, y, p.y))


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		normal: Vector3, color: Color, uva: Vector2, uvb: Vector2, uvc: Vector2, uvd: Vector2) -> void:
	# Triangle 1: a, b, c
	st.set_normal(normal); st.set_color(color); st.set_uv(uva); st.add_vertex(a)
	st.set_normal(normal); st.set_color(color); st.set_uv(uvb); st.add_vertex(b)
	st.set_normal(normal); st.set_color(color); st.set_uv(uvc); st.add_vertex(c)
	# Triangle 2: a, c, d
	st.set_normal(normal); st.set_color(color); st.set_uv(uva); st.add_vertex(a)
	st.set_normal(normal); st.set_color(color); st.set_uv(uvc); st.add_vertex(c)
	st.set_normal(normal); st.set_color(color); st.set_uv(uvd); st.add_vertex(d)


static func _ribbon(st: SurfaceTool, raw_pts: Array, width: float, y: float, color: Color, tile: float) -> void:
	var half := width * 0.5
	var dist := 0.0
	for i in range(raw_pts.size() - 1):
		var a := Vector2(float(raw_pts[i][0]), float(raw_pts[i][1]))
		var b := Vector2(float(raw_pts[i + 1][0]), float(raw_pts[i + 1][1]))
		var dx := b.x - a.x
		var dz := b.y - a.y
		var seg_len := sqrt(dx * dx + dz * dz)
		if seg_len < 0.05:
			continue
		var px := dz / seg_len * half
		var pz := -dx / seg_len * half
		var a_left := Vector3(a.x + px, y, a.y + pz)
		var a_right := Vector3(a.x - px, y, a.y - pz)
		var b_left := Vector3(b.x + px, y, b.y + pz)
		var b_right := Vector3(b.x - px, y, b.y - pz)
		var u0 := 0.0
		var u1 := width / tile
		var v0 := dist / tile
		var v1 := (dist + seg_len) / tile
		# Two triangles, slightly overlapping edges are avoided through exact
		# shared segment endpoints. Normals face up; material is double sided.
		_quad(st, a_left, b_left, b_right, a_right, Vector3.UP, color,
			Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0))
		dist += seg_len


static func _signed_area(pts: PackedVector2Array) -> float:
	var a := 0.0
	var n := pts.size()
	for i in range(n):
		var p0 := pts[i]
		var p1 := pts[(i + 1) % n]
		a += p0.x * p1.y - p1.x * p0.y
	return a * 0.5


static func _hash01(text: String) -> float:
	var h := text.hash()
	var v := (h & 0x7fffffff) % 100000
	return float(v) / 100000.0
