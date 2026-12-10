extends Node3D

const PLAY_RADIUS := 42.0
const FIELD_RADIUS := 5.2
const FIELD_MOVE_MULTIPLIER := 1.18
const FIELD_SPELL_MULTIPLIER := 1.16
const FIELD_PICKUP_BONUS := 1.4
const FIELD_DASH_MULTIPLIER := 1.35
const FLOOR_HEIGHT := -0.06
const TERRAIN_HALF_SIZE := 96.0
const TERRAIN_STEPS := 96
const GROUND_SHADER := preload("res://src/arcade/arena_ground.gdshader")
const LEAF_LITTER := preload("res://assets/scenery/ground/cozy_forest_floor.png")
const COBBLESTONE := preload("res://assets/scenery/ground/cozy_cobblestone.png")
const PINES := preload("res://assets/scenery/nature/Tree_1_C_Color1.gltf")
const ORCHARD_TREES := preload("res://assets/scenery/nature/Tree_4_A_Color1.gltf")
const BARE_TREES := preload("res://assets/scenery/nature/Tree_Bare_1_C_Color1.gltf")
const ROCKS := preload("res://assets/scenery/nature/Rock_2_A_Color1.gltf")
const BUSHES := preload("res://assets/scenery/nature/Bush_1_A_Color1.gltf")
const GRASS := preload("res://assets/scenery/nature/Grass_1_A_Color1.gltf")
const COLUMNS := preload("res://assets/scenery/fane/column.gltf")

enum FieldEffect { NONE, MOVE, SPELL, PICKUP, DASH }

const BIOMES := [
	{
		"name": "The Turnip Commons",
		"ground": Color("4a5a36"), "patch": Color("68734a"), "path": Color("827052"),
		"rim": Color("c4b183"), "sky": Color("4c5951"), "sun": Color("ffedc8"),
		"trees": [PINES, PINES, ORCHARD_TREES], "scenery": Color("b1b8a0"),
		"trails": 3, "detail": LEAF_LITTER, "landmark": BUSHES,
		"field": FieldEffect.MOVE, "field_hint": "Fleetfoot circle · +18% movement speed",
	},
	{
		"name": "The Unlicensed Cemetery",
		"ground": Color("494552"), "patch": Color("67616d"), "path": Color("77717b"),
		"rim": Color("c6ae9c"), "sky": Color("454254"), "sun": Color("eadfff"),
		"trees": [BARE_TREES, BARE_TREES, PINES], "scenery": Color("a6a4b9"),
		"trails": 4, "detail": COBBLESTONE, "landmark": COLUMNS,
		"field": FieldEffect.SPELL, "field_hint": "Chiming circle · +16% spell recharge speed",
	},
	{
		"name": "The Jam Orchard",
		"ground": Color("62483a"), "patch": Color("806554"), "path": Color("947b58"),
		"rim": Color("e4b894"), "sky": Color("654f54"), "sun": Color("ffe0bf"),
		"trees": [ORCHARD_TREES, ORCHARD_TREES, BARE_TREES], "scenery": Color("c6b28a"),
		"trails": 5, "detail": LEAF_LITTER, "landmark": BUSHES,
		"field": FieldEffect.PICKUP, "field_hint": "Forager circle · +1.4 m pickup range",
	},
	{
		"name": "The Soup Fen",
		"ground": Color("364d47"), "patch": Color("526655"), "path": Color("6b6e52"),
		"rim": Color("b9c499"), "sky": Color("426168"), "sun": Color("daefe6"),
		"trees": [BARE_TREES, ORCHARD_TREES, BARE_TREES], "scenery": Color("9cb5ab"),
		"trails": 2, "detail": LEAF_LITTER, "landmark": ROCKS,
		"field": FieldEffect.DASH, "field_hint": "Quickstep circle · +35% dash recharge speed",
	},
]

var arena_name := ""
var _biome: Dictionary
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _trails := PackedVector2Array()
var _clearing_center := Vector2.ZERO
var _clearing_radius := 9.0
var _field_points := PackedVector2Array()


func configure(seed_value: int) -> void:
	_rng.seed = seed_value
	_noise.seed = seed_value % 2147483647
	_noise.frequency = 0.058
	_biome = BIOMES[_rng.randi_range(0, BIOMES.size() - 1)]
	arena_name = _biome.name
	_clearing_center = Vector2.from_angle(_rng.randf_range(0.0, TAU)) * _rng.randf_range(1.0, 5.0)
	_clearing_radius = _rng.randf_range(6.5, 10.0)
	var heading := _rng.randf_range(0.0, TAU)
	for index in int(_biome.trails):
		var angle := heading + TAU * index / int(_biome.trails) + _rng.randf_range(-0.2, 0.2)
		_trails.append(Vector2(angle, _rng.randf_range(0.0, TAU)))
	_field_points = field_locations(seed_value)
	_build_light()
	_build_ground()
	_place_scenery()
	_build_field_marks()


static func field_locations(seed_value: int) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0xFE1D
	var angle := rng.randf_range(0.0, TAU)
	return PackedVector2Array([
		Vector2.from_angle(angle) * rng.randf_range(15.0, 19.0),
		Vector2.from_angle(angle + rng.randf_range(2.6, 3.7)) * rng.randf_range(15.0, 19.0),
	])


func field_effect_at(player: Vector2) -> FieldEffect:
	for point in _field_points:
		if player.distance_squared_to(point) <= FIELD_RADIUS * FIELD_RADIUS:
			return _biome.field
	return FieldEffect.NONE


func field_hint() -> String:
	return _biome.get("field_hint", "")


func _build_field_marks() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color("9ce2c4")
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for point in _field_points:
		for segment in 40:
			var start := Vector2.from_angle(TAU * segment / 40.0)
			var end := Vector2.from_angle(TAU * (segment + 0.65) / 40.0)
			var outer_start := point + start * FIELD_RADIUS
			var outer_end := point + end * FIELD_RADIUS
			var inner_start := point + start * (FIELD_RADIUS - 0.17)
			var inner_end := point + end * (FIELD_RADIUS - 0.17)
			for corner in [outer_start, outer_end, inner_start, inner_start, outer_end, inner_end]:
				mesh.surface_add_vertex(Vector3(corner.x, FLOOR_HEIGHT + 0.025, corner.y))
	mesh.surface_end()
	var marks := MeshInstance3D.new()
	marks.name = "TerrainCircles"
	marks.mesh = mesh
	marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marks)


func _build_light() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = _biome.sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("dfddd6")
	environment.ambient_light_energy = 0.76
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-56.0, -42.0, 0.0)
	sun.light_color = _biome.sun
	sun.light_energy = 0.68
	add_child(sun)


func _build_ground() -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var stride := TERRAIN_STEPS + 1
	var step := 2.0 * TERRAIN_HALF_SIZE / TERRAIN_STEPS
	var linear_output := RenderingServer.get_current_rendering_method() != "gl_compatibility"
	for row in stride:
		for column in stride:
			var point := Vector2(column * step, row * step) - Vector2.ONE * TERRAIN_HALF_SIZE
			vertices.append(Vector3(point.x, _height(point), point.y))
			normals.append(_normal(point))
			var color := _ground_color(point)
			colors.append(color.srgb_to_linear() if linear_output else color)

	for row in TERRAIN_STEPS:
		for column in TERRAIN_STEPS:
			var corner := row * stride + column
			indices.append_array(PackedInt32Array([
				corner, corner + 1, corner + stride,
				corner + 1, corner + stride + 1, corner + stride,
			]))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = GROUND_SHADER
	material.set_shader_parameter("detail", _biome.detail)
	material.set_shader_parameter("path_detail", COBBLESTONE)
	material.set_shader_parameter("field_limit", PLAY_RADIUS)
	material.set_shader_parameter("rim_color", _biome.rim)
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = mesh
	ground.material_override = material
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)


func _height(point: Vector2) -> float:
	# Keep the entire combat surface flat, including the terrain cells that cross the rim.
	var hills := smoothstep(PLAY_RADIUS + 5.0, PLAY_RADIUS + 24.0, point.length())
	return FLOOR_HEIGHT + hills * (_noise.get_noise_2dv(point * 0.66) * 5.0 - 1.0)


func _normal(point: Vector2) -> Vector3:
	return Vector3(
		_height(point - Vector2(0.5, 0.0)) - _height(point + Vector2(0.5, 0.0)),
		1.0,
		_height(point - Vector2(0.0, 0.5)) - _height(point + Vector2(0.0, 0.5))
	).normalized()


func _ground_color(point: Vector2) -> Color:
	var grass: Color = _biome.ground
	var drift := smoothstep(-0.42, 0.55, _noise.get_noise_2dv(point))
	var verge := smoothstep(PLAY_RADIUS + 1.0, PLAY_RADIUS + 15.0, point.length())
	var path_weight := _path_weight(point)
	var color := grass.lerp(_biome.patch, drift).lerp(_biome.path, path_weight * 0.88)
	color = color.darkened(verge * 0.19)
	color.a = path_weight
	return color


func _path_weight(point: Vector2) -> float:
	var radius := point.length()
	var path := (1.0 - smoothstep(
		_clearing_radius - 3.0, _clearing_radius + 2.0, point.distance_to(_clearing_center)
	)) * 0.6
	for trail in _trails:
		var heading := trail.x + sin(radius * 0.074 + trail.y) * 0.24
		var width := 1.7 + sin(radius * 0.39 + trail.y) * 0.5
		var distance := absf(angle_difference(heading, point.angle())) * radius
		path = maxf(path, (1.0 - smoothstep(width * 0.25, width + 1.7, distance)) * 0.87)
	return path


func _place_scenery() -> void:
	var batches := {}
	for _patch in 54:
		var center := _random_point(5.5, PLAY_RADIUS - 1.5)
		if _path_weight(center) > 0.36:
			continue
		for stem in _rng.randi_range(7, 13):
			var point := center + _random_point(0.0, 1.55)
			var prop := BUSHES if stem == 0 else GRASS
			_queue_prop(batches, prop, point, _rng.randf_range(0.13, 0.31), 1.8)

	# Keep tall props back from the rim so they can't cover fighters at the boundary.
	for _tree in 112:
		var point := _random_point(PLAY_RADIUS + 9.0, PLAY_RADIUS + 31.0)
		if _path_weight(point) < 0.2 and _noise.get_noise_2dv(point * 1.6) > -0.25:
			var tree: PackedScene = _biome.trees[_rng.randi_range(0, _biome.trees.size() - 1)]
			_queue_prop(batches, tree, point, _rng.randf_range(3.0, 6.4))

	for index in 68:
		var point := _random_point(PLAY_RADIUS + 1.4, PLAY_RADIUS + 13.0)
		if _path_weight(point) < 0.32:
			var prop := ROCKS if index % 4 == 0 else GRASS
			_queue_prop(batches, prop, point, _rng.randf_range(0.22, 0.62))

	# Leave each generated trail a gate framed by its biome's landmarks.
	var gate_radius := PLAY_RADIUS + 5.8
	for trail in _trails:
		var heading := trail.x + sin(gate_radius * 0.074 + trail.y) * 0.24
		for side in [-1, 1]:
			var point := Vector2.from_angle(heading + float(side) * 0.073) * gate_radius
			_queue_prop(batches, _biome.landmark, point, _rng.randf_range(0.95, 1.65))

	for scene: PackedScene in batches:
		_build_batch(scene, batches[scene])


func _random_point(min_radius: float, max_radius: float) -> Vector2:
	return Vector2.from_angle(_rng.randf_range(0.0, TAU)) * _rng.randf_range(min_radius, max_radius)


func _queue_prop(batches: Dictionary, scene: PackedScene, point: Vector2, height: float, spread: float = 1.0) -> void:
	if not batches.has(scene):
		batches[scene] = []
	var place := Vector3(point.x, _height(point), point.y)
	var size := Vector3(spread, 1.0, spread) * height
	var rotation := Basis(Vector3.UP, _rng.randf_range(0.0, TAU))
	batches[scene].append(Transform3D(rotation.scaled(size), place))


func _build_batch(scene: PackedScene, transforms: Array) -> void:
	var imported := scene.instantiate()
	var source := imported.get_child(0) as MeshInstance3D
	var bounds := source.mesh.get_aabb()
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = source.mesh
	multimesh.instance_count = transforms.size()
	var normalize_mesh := Transform3D(Basis.IDENTITY, Vector3(0.0, -bounds.position.y, 0.0))
	normalize_mesh = normalize_mesh.scaled(Vector3.ONE / bounds.size.y)
	for index in transforms.size():
		multimesh.set_instance_transform(index, transforms[index] * normalize_mesh)
	var batch := MultiMeshInstance3D.new()
	batch.name = source.name
	batch.multimesh = multimesh
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material: StandardMaterial3D = source.mesh.surface_get_material(0).duplicate()
	material.albedo_color *= _biome.scenery
	batch.material_override = material
	add_child(batch)
	imported.free()
