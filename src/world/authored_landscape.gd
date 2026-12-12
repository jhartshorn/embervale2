extends RefCounted

# Two small mipmapped fields shared across ground, water, joinery and every streaming
# window. Building them once avoids doing noise or cell searches per fragment.
static var _grain: ImageTexture
static var _fractures: ImageTexture


static func ground(leaves: Texture2D) -> ShaderMaterial:
	var material := _material(preload("res://src/world/authored_ground.gdshader"))
	material.set_shader_parameter("leaf_litter", leaves)
	return material


static func yard_paths(paving: Texture2D) -> ShaderMaterial:
	var material := _material(preload("res://src/world/authored_yard_paths.gdshader"))
	material.set_shader_parameter("paving", paving)
	return material


static func shore_trail() -> ShaderMaterial:
	return _material(preload("res://src/world/authored_shore_trail.gdshader"))


static func water() -> ShaderMaterial:
	return _material(preload("res://src/world/authored_water.gdshader"))


static func grain() -> ImageTexture:
	_ensure_fields()
	return _grain


static func _material(shader: Shader) -> ShaderMaterial:
	_ensure_fields()
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("grain", _grain)
	material.set_shader_parameter("fractures", _fractures)
	return material


static func _ensure_fields() -> void:
	if _grain == null:
		var noise := FastNoiseLite.new()
		noise.seed = 367
		noise.frequency = 0.052
		noise.fractal_octaves = 4
		_grain = _tile(noise)
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		noise.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
		_fractures = _tile(noise)


static func _tile(noise: FastNoiseLite) -> ImageTexture:
	var data := noise.get_seamless_image(256, 256)
	data.generate_mipmaps()
	return ImageTexture.create_from_image(data)
