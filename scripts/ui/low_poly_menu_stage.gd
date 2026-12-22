extends SubViewportContainer
## Lightweight stylized 3D hero vignette for the main menu.

const CAR_SCENE := "res://assets/kenney/car_kit/Models/GLB format/sedan.glb"
const PLAYER_SCENE := "res://assets/quaternius/universal_base_characters/Universal Base Characters[Standard]/Base Characters/Godot - UE/Superhero_Male_FullBody.gltf"

var _spin: Node3D

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = 350
	var viewport := SubViewport.new()
	viewport.name = "StageViewport"
	viewport.size = Vector2i(1200, 520)
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var world := World3D.new()
	world.environment = _environment()
	viewport.world_3d = world
	var root := Node3D.new()
	root.name = "CityStage"
	viewport.add_child(root)
	_spin = Node3D.new()
	root.add_child(_spin)
	_build_stage(_spin)
	var camera := Camera3D.new()
	camera.position = Vector3(8.5, 7.0, 11.0)
	camera.fov = 43.0
	root.add_child(camera)
	camera.look_at(Vector3(0.0, 1.25, 0.0), Vector3.UP)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-48, -35, 0)
	key.light_energy = 1.35
	key.shadow_enabled = true
	root.add_child(key)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-5.0, 5.5, 2.0)
	fill.light_color = Color(0.24, 0.55, 1.0)
	fill.light_energy = 2.0
	fill.omni_range = 14.0
	root.add_child(fill)
	var rim := OmniLight3D.new()
	rim.position = Vector3(3.0, 4.0, -5.0)
	rim.light_color = Color(1.0, 0.48, 0.2)
	rim.light_energy = 2.2
	rim.omni_range = 12.0
	root.add_child(rim)
	var tween := create_tween().set_loops()
	tween.tween_property(_spin, "rotation:y", deg_to_rad(3.0), 5.0).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_spin, "rotation:y", deg_to_rad(-3.0), 5.0).set_trans(Tween.TRANS_SINE)

func _environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var material := ProceduralSkyMaterial.new()
	material.sky_top_color = Color("101b35")
	material.sky_horizon_color = Color("31526c")
	material.ground_bottom_color = Color("111827")
	material.ground_horizon_color = Color("29394b")
	material.sun_angle_max = 0.0
	sky.sky_material = material
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("7893b4")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	return env

func _build_stage(root: Node3D) -> void:
	var asphalt := _mat("182331", 0.92)
	var sidewalk := _mat("536270", 0.85)
	var lane := _mat("e8c568", 0.8)
	_add_box(root, Vector3(0, -0.18, 0), Vector3(18, 0.3, 14), _mat("233242", 0.9))
	_add_box(root, Vector3(0, 0.0, 1.2), Vector3(18, 0.08, 6.0), asphalt)
	_add_box(root, Vector3(0, 0.06, -2.45), Vector3(18, 0.16, 1.15), sidewalk)
	_add_box(root, Vector3(0, 0.06, 4.8), Vector3(18, 0.16, 1.15), sidewalk)
	for x in range(-8, 9, 2):
		_add_box(root, Vector3(float(x), 0.055, 1.2), Vector3(0.9, 0.025, 0.065), lane)
	# Manila-style high rises and vivid low-rise blocks frame the street.
	var towers := [
		Vector3(-6.0, 1.4, -4.5), Vector3(-4.3, 2.1, -5.5), Vector3(-2.5, 1.1, -5.2),
		Vector3(4.4, 1.6, -5.3), Vector3(6.1, 2.4, -4.6), Vector3(7.8, 1.2, -5.0),
		Vector3(-7.5, 0.8, 0.0), Vector3(7.6, 0.9, 0.0)
	]
	var colors := ["244263", "31566a", "a15f48", "d18a54", "3d6472", "6d536d", "4b6e61"]
	for i in towers.size():
		var t: Vector3 = towers[i]
		var h := t.y * 2.0
		var w := 1.15 if absf(t.x) > 7.0 else 1.35
		_add_box(root, Vector3(t.x, h * 0.5, t.z), Vector3(w, h, 1.3), _mat(colors[i % colors.size()], 0.8))
		if h > 2.5:
			_add_box(root, Vector3(t.x, h + 0.12, t.z), Vector3(w * 0.58, 0.24, 0.92), _mat("e9b866", 0.75, 0.14))
	_add_palm(root, Vector3(-7.4, 0.12, 3.8))
	_add_palm(root, Vector3(7.35, 0.12, 3.45))
	# Use the actual available low-poly sedan model as the scene focal point.
	var car: Node3D = load(CAR_SCENE).instantiate()
	car.name = "MenuSedan"
	car.position = Vector3(-0.3, 0.16, 1.05)
	car.rotation.y = deg_to_rad(205.0)
	car.scale = Vector3.ONE * 1.4
	root.add_child(car)
	# A faceted driver silhouette complements the real player asset without animation dependencies.
	var player: Node3D = load(PLAYER_SCENE).instantiate()
	player.name = "MenuDriver"
	player.position = Vector3(3.15, 0.12, 2.5)
	player.rotation.y = deg_to_rad(-28.0)
	player.scale = Vector3.ONE * 0.92
	root.add_child(player)
	# Elevated road sign provides a recognizable Manila destination cue.
	_add_box(root, Vector3(-3.9, 2.0, -2.8), Vector3(0.12, 3.8, 0.12), _mat("798998", 0.85))
	_add_box(root, Vector3(-3.9, 3.55, -2.8), Vector3(2.45, 0.82, 0.14), _mat("177f7c", 0.7))

func _add_box(parent: Node3D, pos: Vector3, dimensions: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	mesh.mesh = box
	mesh.position = pos
	mesh.material_override = material
	parent.add_child(mesh)

func _add_palm(parent: Node3D, pos: Vector3) -> void:
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.13
	trunk_mesh.bottom_radius = 0.21
	trunk_mesh.height = 2.6
	trunk_mesh.radial_segments = 6
	trunk.mesh = trunk_mesh
	trunk.material_override = _mat("ac8053", 0.9)
	trunk.position = pos + Vector3(0, 1.3, 0)
	trunk.rotation.z = deg_to_rad(-7.0)
	parent.add_child(trunk)
	for i in range(7):
		var angle := TAU * float(i) / 7.0
		var leaf := MeshInstance3D.new()
		var leaf_mesh := BoxMesh.new()
		leaf_mesh.size = Vector3(0.18, 1.55, 0.42)
		leaf.mesh = leaf_mesh
		leaf.material_override = _mat("58a878" if i % 2 == 0 else "397c67", 0.85)
		leaf.position = pos + Vector3(cos(angle) * 0.7, 2.48, sin(angle) * 0.7)
		leaf.rotation = Vector3(deg_to_rad(-34.0), -angle, deg_to_rad(26.0))
		parent.add_child(leaf)

func _mat(color: String, roughness: float, emission := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = roughness
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = Color(color)
		mat.emission_energy_multiplier = emission
	return mat
