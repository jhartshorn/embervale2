extends RefCounted

const Terrain = preload("res://src/world/terrain.gd")
const CobblestoneShader = preload("res://src/world/inn_cobblestone.gdshader")
const COBBLESTONE = "res://assets/scenery/ground/cozy_cobblestone.png"
const FOREST_FLOOR = "res://assets/scenery/ground/cozy_forest_floor.png"
const INN_PLANKS = "res://assets/scenery/ground/stylized_wood_planks_002.png"
const LEAF_MASK_SIZE := 128
const LEAF_RADIUS := 6.5
const DISTRICT_MIN := Vector2(Terrain.X_MIN, Terrain.Z_MIN)
const DISTRICT_SIZE := Vector2(Terrain.X_MAX, Terrain.Z_MAX) - DISTRICT_MIN

static var yard_material: ShaderMaterial
static var plank_material: StandardMaterial3D

static func _texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path, "Texture2D"): return null
	return load(path) as Texture2D

static func inn_yard(fallback: Material) -> Material:
	if yard_material == null:
		var cobblestone := _texture(COBBLESTONE)
		if cobblestone == null: return fallback
		yard_material = ShaderMaterial.new()
		yard_material.shader = CobblestoneShader
		yard_material.set_shader_parameter("cobblestone", cobblestone)
	return yard_material

static func apply_inn_floor(piece: Node3D) -> void:
	if plank_material == null:
		var planks := _texture(INN_PLANKS)
		if planks == null: return
		plank_material = StandardMaterial3D.new()
		plank_material.albedo_texture = planks
		plank_material.albedo_color = Color(0.90, 0.91, 0.92)
		plank_material.roughness = 0.94
		plank_material.uv1_triplanar = true
		plank_material.uv1_world_triplanar = true
		plank_material.uv1_scale = Vector3(0.20, 0.28, 0.28)
		plank_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for mesh in piece.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = plank_material

static func apply_leaf_litter(material: ShaderMaterial, tree_batches: Array) -> void:
	var leaves := _texture(FOREST_FLOOR)
	if leaves == null: return
	var pixels := PackedByteArray()
	pixels.resize(LEAF_MASK_SIZE * LEAF_MASK_SIZE)
	var texel := DISTRICT_SIZE / float(LEAF_MASK_SIZE)
	var radius_in_texels := Vector2(LEAF_RADIUS, LEAF_RADIUS) / texel
	for batch in tree_batches:
		for tree: Transform3D in batch:
			var center := (Vector2(tree.origin.x, tree.origin.z) - DISTRICT_MIN) / texel - Vector2(0.5, 0.5)
			var minimum := Vector2i((center - radius_in_texels).floor()).max(Vector2i.ZERO)
			var maximum := Vector2i((center + radius_in_texels).ceil()).min(Vector2i.ONE * (LEAF_MASK_SIZE - 1))
			for y in range(minimum.y, maximum.y + 1):
				for x in range(minimum.x, maximum.x + 1):
					var distance := ((Vector2(x, y) - center) * texel).length()
					var coverage := roundi((1.0 - smoothstep(1.4, LEAF_RADIUS, distance)) * 255.0)
					var index := y * LEAF_MASK_SIZE + x
					pixels[index] = maxi(pixels[index], coverage)
	var image := Image.create_from_data(LEAF_MASK_SIZE, LEAF_MASK_SIZE, false, Image.FORMAT_R8, pixels)
	material.set_shader_parameter("leaf_litter_mask", ImageTexture.create_from_image(image))
	material.set_shader_parameter("leaf_litter_base", leaves)
	material.set_shader_parameter("leaf_litter_extent", Vector4(DISTRICT_MIN.x, DISTRICT_MIN.y, DISTRICT_SIZE.x, DISTRICT_SIZE.y))
	material.set_shader_parameter("leaf_litter_enabled", true)
