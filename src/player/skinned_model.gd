extends RefCounted

# The KayKit character rigs split their skin across several mesh nodes.
# Compatibility performs a skinning pass for every surface, including parts
# that share exactly the same skin and material.
static var _batched_meshes: Dictionary = {}


static func batch(model: Node3D) -> void:
	var groups := {}
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := part.mesh as ArrayMesh
		if part.skin == null or not part.visible or part.get_child_count() != 0 \
				or part.transform != Transform3D.IDENTITY or part.custom_aabb != AABB() \
				or part.visibility_range_begin > 0.0 or part.visibility_range_end > 0.0 \
				or part.transparency > 0.0 or part.material_overlay != null \
				or mesh == null or mesh.shadow_mesh != null \
				or mesh.get_surface_count() != 1 or mesh.get_blend_shape_count() != 0 \
				or mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES \
				or mesh.surface_get_array_index_len(0) <= 0:
			continue
		var material := mesh.surface_get_material(0) as BaseMaterial3D
		if material == null or part.get_active_material(0) != material \
				or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var key := [part.get_parent(), part.skeleton, part.skin, material,
			part.layers, part.cast_shadow, part.lod_bias, mesh.surface_get_format(0)]
		if not groups.has(key): groups[key] = []
		groups[key].append(part)
	for parts: Array in groups.values():
		if parts.size() < 2: continue
		var source_meshes := parts.map(func(part: MeshInstance3D): return part.mesh)
		if not _batched_meshes.has(source_meshes):
			_batched_meshes[source_meshes] = _merge(source_meshes)
		parts[0].mesh = _batched_meshes[source_meshes]
		for index in range(1, parts.size()):
			parts[index].free()


static func _merge(meshes: Array) -> ArrayMesh:
	var combined: Array = meshes[0].surface_get_arrays(0)
	var index_sets: Array[Dictionary] = []
	var distances := {}
	var vertex_offset := 0
	for mesh: ArrayMesh in meshes:
		var arrays := mesh.surface_get_arrays(0)
		if vertex_offset > 0:
			for channel in Mesh.ARRAY_INDEX:
				if combined[channel] != null: combined[channel].append_array(arrays[channel])
		var levels := {0.0: _offset_indices(arrays[Mesh.ARRAY_INDEX], vertex_offset)}
		var surface := RenderingServer.mesh_get_surface(mesh.get_rid(), 0)
		var stride := RenderingServer.mesh_surface_get_format_index_stride(surface.format, surface.vertex_count)
		for lod: Dictionary in surface.get("lods", []):
			var data: PackedByteArray = lod.index_data
			var indices := PackedInt32Array()
			indices.resize(data.size() / stride)
			for entry in indices.size():
				var offset := entry * stride
				var source := data.decode_u16(offset) if stride == 2 else data.decode_u32(offset)
				indices[entry] = source + vertex_offset
			levels[lod.edge_length] = indices
			distances[lod.edge_length] = true
		index_sets.append(levels)
		vertex_offset += mesh.surface_get_array_len(0)

	# At each original detail threshold, use the newest level of each piece.
	var sorted_distances := distances.keys()
	sorted_distances.sort()
	sorted_distances.push_front(0.0)
	var merged_levels := {}
	var piece_indices: Array[PackedInt32Array] = []
	piece_indices.resize(meshes.size())
	for distance: float in sorted_distances:
		var indices := PackedInt32Array()
		for piece in index_sets.size():
			if index_sets[piece].has(distance): piece_indices[piece] = index_sets[piece][distance]
			indices.append_array(piece_indices[piece])
		merged_levels[distance] = indices
	combined[Mesh.ARRAY_INDEX] = merged_levels[0.0]
	merged_levels.erase(0.0)
	var result := ArrayMesh.new()
	var format: int = meshes[0].surface_get_format(0)
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, combined, [], merged_levels, format)
	result.surface_set_material(0, meshes[0].surface_get_material(0))
	return result


static func _offset_indices(source: PackedInt32Array, offset: int) -> PackedInt32Array:
	var result := source.duplicate()
	for index in result.size():
		result[index] += offset
	return result
