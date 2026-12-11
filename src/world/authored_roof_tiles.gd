extends RefCounted

# Batched roof panels and the opening inn share the same overlapping slates.
# Keep StandardMaterial3D so the inn's existing cutaway can fade its roof.
static var _tiles: Texture2D
static var _kits := {}


static func material(colour: Color) -> StandardMaterial3D:
	if _tiles == null: _tiles = _paint_slates()
	var result := StandardMaterial3D.new()
	result.albedo_texture = _tiles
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
	image.fill(Color("686366"))
	# Four courses with alternate half-bonds, clipped corners and a thin sunlit lip.
	var tints := [0.87, 0.96, 0.82, 0.94, 0.97, 0.86, 0.92, 0.89,
		0.93, 0.88, 0.98, 0.85, 0.84, 0.94, 0.89, 0.97]
	for row in 4:
		for col in range(-1, 4):
			var x := col * 32 + (row % 2) * 16
			var seed := (row * 4 + posmod(col, 4))
			for y in 31:
				var corner := maxi(0, y - (26 + seed % 3))
				var value: float = tints[seed] * (0.70 + minf(y * 0.024, 0.29))
				if y >= 28: value += 0.08 if y < 30 else -0.14
				var shade := Color(value, value, value)
				image.fill_rect(Rect2i(x + corner, row * 32 + y, 31 - corner * 2, 1), shade)
				if y <= 8 + seed:
					image.fill_rect(Rect2i(x + 4 + seed, row * 32 + y, 2, 1), shade.darkened(0.08))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
