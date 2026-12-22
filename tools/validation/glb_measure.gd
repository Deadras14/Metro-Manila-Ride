extends SceneTree
func _init() -> void:
	for p in ["res://assets/kenney/city_kit_roads/Models/GLTF format/road_straight.glb", "res://assets/kenney/city_kit_roads/Models/GLTF format/road_crossroad.glb", "res://assets/kenney/city_kit_roads/Models/GLTF format/light_square.glb"]:
		if not ResourceLoader.exists(p):
			print("missing ", p); continue
		var inst: Node3D = (load(p) as PackedScene).instantiate()
		var aabb := _aabb(inst, Transform3D.IDENTITY)
		print(p.get_file(), " pos=", aabb.position, " size=", aabb.size)
		inst.free()
	quit(0)
func _aabb(n: Node, xf: Transform3D) -> AABB:
	var r := AABB(); var has := false
	if n is Node3D: xf = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		r = xf * (n as MeshInstance3D).get_aabb(); has = true
	for c in n.get_children():
		var ca := _aabb(c, xf)
		if ca.size != Vector3.ZERO:
			r = r.merge(ca) if has else ca; has = true
	return r
