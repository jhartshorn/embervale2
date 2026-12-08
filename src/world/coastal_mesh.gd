extends RefCounted

static func add_water(chunk: Node3D, land: PackedVector3Array, indices: PackedInt32Array, plan: RefCounted,
		world_z_offset: float, material: Material, level_at: Callable = Callable()) -> void:
	install_water(chunk, water_arrays(land, indices, plan, world_z_offset, level_at), material)


# Clip the water against the same triangles that form the land collider.
# A shared edge uses its vertices in the same order in either chunk.
static func water_arrays(land: PackedVector3Array, indices: PackedInt32Array, plan: RefCounted,
		world_z_offset: float, level_at: Callable = Callable()) -> Array:
	var surface := PackedVector3Array()
	var depths := PackedFloat32Array()
	for point in land:
		var level: float = level_at.call(point.x, point.z) if level_at.is_valid() else plan.water_height(point.z + world_z_offset)
		surface.append(Vector3(point.x, level, point.z))
		depths.append(level - point.y)

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var shore_detail := PackedVector2Array()
	for index in range(0, indices.size(), 3):
		var a := indices[index]
		var b := indices[index + 1]
		var c := indices[index + 2]
		if maxf(depths[a], maxf(depths[b], depths[c])) <= 0.0: continue
		var polygon := PackedVector3Array()
		var polygon_depths := PackedFloat32Array()
		var previous := c
		for current in [a, b, c]:
			var wet := depths[current] > 0.0
			if wet != (depths[previous] > 0.0):
				var low := mini(previous, current)
				var high := maxi(previous, current)
				var t := depths[low] / (depths[low] - depths[high])
				polygon.append(surface[low].lerp(surface[high], t))
				polygon_depths.append(0.0)
			if wet:
				polygon.append(surface[current])
				polygon_depths.append(depths[current])
			previous = current

		for corner in range(1, polygon.size() - 1):
			var area := (polygon[corner + 1] - polygon[0]).cross(polygon[corner] - polygon[0])
			if area.y == 0.0: continue
			for vertex in [0, corner, corner + 1]:
				var point := polygon[vertex]
				var world_z := point.z + world_z_offset
				var normal: Vector3
				if level_at.is_valid():
					var across: float = level_at.call(point.x + 0.5, point.z) - level_at.call(point.x - 0.5, point.z)
					var along: float = level_at.call(point.x, point.z + 0.5) - level_at.call(point.x, point.z - 0.5)
					normal = Vector3(-across, 1.0, -along).normalized()
				else:
					var slope: float = plan.water_height(world_z + 0.5) - plan.water_height(world_z - 0.5)
					normal = Vector3(0.0, 1.0, -slope).normalized()
				vertices.append(point)
				normals.append(normal)
				var ocean := smoothstep(150.0, 230.0, world_z)
				var deep := Color("326e69").lerp(Color("255971"), ocean)
				var depth := polygon_depths[vertex]
				colors.append(Color("6e9f91").lerp(deep, smoothstep(0.0, 4.0, depth)))
				shore_detail.append(Vector2(minf(depth, 6.0), ocean))

	if vertices.is_empty(): return []
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = shore_detail
	return arrays


static func install_water(chunk: Node3D, arrays: Array, material: Material) -> void:
	if arrays.is_empty(): return
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var visual := MeshInstance3D.new()
	visual.name = "Water"
	visual.mesh = mesh
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.add_child(visual)

static func land_color(plan: RefCounted, x: float, z: float, height: float, slope: float) -> Color:
	var level: float = plan.water_height(z)
	var shore: float = plan.shore_z(x)
	var distance: float = absf(z - plan.road_z(x))
	var tint := 0.94 + 0.04 * sin(x * 0.12 + z * 0.18) + 0.02 * sin(z * 0.36 - x * 0.21)
	var upland := Color("728a54").lerp(Color("8d9271"), smoothstep(0.25, 0.8, slope))
	var sand := Color("b9ad82") if absf(z - shore) < 38.0 else Color("9b9070")
	var bank := sand.lerp(upland, smoothstep(0.1, 2.0, height - level))
	var road := (1.0 - smoothstep(3.2, 6.5, distance)) * smoothstep(0.1, 1.5, height - level)
	return bank.lerp(Color("a7997b"), road) * Color(tint, tint, tint)
