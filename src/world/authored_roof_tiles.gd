extends RefCounted

# Batched roof panels and the opening inn share the same overlapping slates.
# Keep StandardMaterial3D so the inn's existing cutaway can fade its roof.
static var _tiles: Texture2D
static var _kits := {}


static func material(colour: Color) -> StandardMaterial3D:
	if _tiles == null: _tiles = _paint_slates()
	var result := StandardMaterial3D.new()
	result.albedo_texture = _tiles
	# Eight courses in the same atlas, with the same physical tile size.
	result.uv1_scale = Vector3(0.5, 0.5, 1.0)
	result.albedo_color = colour.lightened(0.12)
	result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	result.roughness = 0.92
	result.cull_mode = BaseMaterial3D.CULL_DISABLED
	return result


static func dress_kit(house: Node3D, colour: Color) -> void:
	var roof := house.get_node("KenneyTownKit/TownRoof") as MeshInstance3D
	if not _kits.has(roof.mesh):
		var arrays := roof.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var coords := PackedVector2Array()
		for n in points.size():
			var p := points[n] * 3.0
			var normal := normals[n]
			var run := p.x if absf(normal.z) > 0.8 else p.z
			var slope := maxf(0.6, absf(normal.x))
			coords.append(Vector2(run / 2.2, -p.y / (1.55 * slope)))
		arrays[Mesh.ARRAY_TEX_UV] = coords
		var tiled := ArrayMesh.new()
		tiled.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_kits[roof.mesh] = tiled
	roof.mesh = _kits[roof.mesh]
	roof.material_override = material(colour)


static func _paint_slates() -> Texture2D:
	var image := Image.create(128, 128, false, Image.FORMAT_RGB8)
	image.fill(Color("736b68"))
	# Offset each course by half a slate. The clipped slate at the left
	# edge must have the same cut and tone as its other half on the right.
	for row in 8:
		for col in range(-1, 8):
			var x := col * 16 + (row % 2) * 8
			var cut := posmod(col, 8)
			var seed := (row * 31 + cut * 17 + row * cut * 11) % 67
			var tone := 0.85 + (seed % 11) * 0.014
			var tint := Color(1.0, 0.99, 0.96) if seed % 3 else Color(0.94, 0.97, 1.0)
			for y in 15:
				var corner := maxi(0, y - (11 + seed % 3))
				var value := tone * (0.73 + minf(y * 0.044, 0.26))
				# Catch the light on the lip above the next course's shadow.
				if y == 13: value += 0.10
				if y == 14: value -= 0.12
				var shade := tint * value
				image.fill_rect(Rect2i(x + corner, row * 16 + y, 15 - corner * 2, 1), shade)
				if y < 5 + seed % 7:
					image.fill_rect(Rect2i(x + 2 + seed % 11, row * 16 + y, 1, 1), shade.darkened(0.12))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
