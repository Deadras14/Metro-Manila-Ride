extends Node
## Phase 2 district, map asset, streamed geometry and collision smoke test.

func _ready() -> void:
	print("=== PHASE 2 VALIDATION ===")
	var errors := 0
	for district_id in ["manila_core", "quezon_circle"]:
		if not WorldManager.prepare_world(district_id):
			print("FAIL prepare_world: ", district_id)
			errors += 1
			continue
		if MapManager.active_district_id != district_id:
			print("FAIL active district mismatch: ", district_id)
			errors += 1
		if not NavigationManager.has_graph():
			print("FAIL navigation graph: ", district_id)
			errors += 1
		MapManager.pump_streaming(2, 500.0)
		await get_tree().process_frame
		var chunks := _find_chunks(WorldManager.world_root)
		var collision_shapes := 0
		var chunk_metadata_ok := 0
		var prop_batches := 0
		var marking_batches := 0
		for chunk in chunks:
			collision_shapes += _count_nodes_of_type(chunk, "CollisionShape3D")
			if chunk.has_meta("chunk_id") and chunk.has_meta("local_bounds") and chunk.has_meta("neighbor_ids") \
					and chunk.get_meta("stream_status") == "loaded":
				chunk_metadata_ok += 1
			prop_batches += _count_nodes_with_prefix(chunk, "OSM")
			marking_batches += _count_nodes_with_prefix(chunk, "RoadMarkings")
		print("     ", district_id, " chunks=", chunks.size(), " collision_shapes=", collision_shapes,
			" metadata=", chunk_metadata_ok, " OSM_prop_batches=", prop_batches, " road_marking_batches=", marking_batches,
			" nav_nodes=", NavigationManager.nodes.size(), " nav_edges=", NavigationManager.edges.size())
		if chunks.is_empty():
			print("FAIL no streamed chunks: ", district_id)
			errors += 1
		if collision_shapes == 0:
			print("FAIL no streamed map collision: ", district_id)
			errors += 1
		if chunk_metadata_ok != chunks.size():
			print("FAIL streamed chunks missing identity/bounds/neighbors/status: ", district_id)
			errors += 1
		WorldManager.clear_world()
	for model_path in [
		"res://assets/kenney/nature_kit/Models/GLTF format/tree_default.glb",
		"res://assets/kenney/nature_kit/Models/GLTF format/tree_palm.glb",
		"res://assets/kenney/building_kit/Models/GLB format/roof-flat-square.glb",
	]:
		if not ResourceLoader.exists(model_path) or load(model_path) == null:
			print("FAIL asset import: ", model_path)
			errors += 1
		else:
			print("OK   imported asset: ", model_path.get_file())
	print("=== RESULT: ", errors, " error(s) ===")
	get_tree().quit(errors)


func _find_chunks(node: Node) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for child in node.get_children():
		if child is Node3D and child.name.begins_with("Chunk_"):
			found.append(child)
		found.append_array(_find_chunks(child))
	return found


func _count_nodes_of_type(node: Node, type_name: String) -> int:
	var total := 1 if node.get_class() == type_name else 0
	for child in node.get_children():
		total += _count_nodes_of_type(child, type_name)
	return total


func _count_nodes_with_prefix(node: Node, prefix: String) -> int:
	var total := 1 if node.name.begins_with(prefix) else 0
	for child in node.get_children():
		total += _count_nodes_with_prefix(child, prefix)
	return total
