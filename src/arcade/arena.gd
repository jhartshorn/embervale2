extends Node3D

const Landscape = preload("res://src/world/authored_landscape.gd")
const Progression = preload("res://src/arcade/progression.gd")
const CompanionVisual = preload("res://src/arcade/companion_visual.gd")
const Landmarks = preload("res://src/arcade/landmarks.gd")
const GROUND_SHADER := preload("res://src/arcade/arena_ground.gdshader")
const LEAF_LITTER := preload("res://assets/scenery/ground/cozy_forest_floor.png")
const COBBLESTONE := preload("res://assets/scenery/ground/cozy_cobblestone.png")
const ROCKS := preload("res://assets/scenery/nature/Rock_2_A_Color1.gltf")
const BUSHES := preload("res://assets/scenery/nature/Bush_1_A_Color1.gltf")
const GRASS := preload("res://assets/scenery/nature/Grass_1_A_Color1.gltf")
const FLOOR_HEIGHT := -0.06
const CELL_SIZE := 20.0
# Camera covers 42 × 28 m at 16:9. Keep room for widescreen and dash lag.
const REACH := Vector2i(2, 1)
const SPAN := 2 * REACH + Vector2i.ONE
const CELL_COUNT := SPAN.x * SPAN.y
const BUSHES_PER_CELL := 5
const GRASS_PER_BUSH := 8
const ROCKS_PER_CELL := 7
const ROWS_PER_CELL := 2
const PLANTS_PER_ROW := 3
const BIOMES := [
	{
		"turf": Color("365637"), "meadow": Color("86934e"), "earth": Color("ad885c"),
		"sky": Color("4c5951"), "sun": Color("ffedc8"), "scenery": Color("b1b8a0"),
	},
	{
		"turf": Color("753e41"), "meadow": Color("ab743e"), "earth": Color("c29c6b"),
		"sky": Color("654f54"), "sun": Color("ffe0bf"), "scenery": Color("deb277"),
	},
	{
		"turf": Color("244854"), "meadow": Color("55816b"), "earth": Color("888558"),
		"sky": Color("426168"), "sun": Color("daefe6"), "scenery": Color("9cb5ab"),
	},
	{
		"turf": Color("39364b"), "meadow": Color("6f6376"), "earth": Color("8e8a95"),
		"sky": Color("454254"), "sun": Color("eadfff"), "scenery": Color("a6a4b9"),
	},
]

var arena_name := ""
var _seed: int
var _biome: Dictionary
var _ground: MeshInstance3D
var _rng := RandomNumberGenerator.new()
var _window := Rect2i()
var _pools: Dictionary[StringName, MultiMesh] = {}
var _sites: Dictionary[Vector2, MeshInstance3D] = {}
var _shrines: Dictionary[String, Mesh] = {}


func configure(seed_value: int, stage_id: int) -> void:
	_seed = seed_value
	_rng.seed = seed_value
	_biome = BIOMES[stage_id]
	arena_name = Progression.STAGES[stage_id].name
	_build_light()
	_build_ground()
	_add_pool(&"Grass", _prop_mesh(GRASS), BUSHES_PER_CELL * GRASS_PER_BUSH)
	_add_pool(&"Bushes", _prop_mesh(BUSHES), BUSHES_PER_CELL)
	_add_pool(&"Rocks", _prop_mesh(ROCKS), ROCKS_PER_CELL)
	_add_pool(&"LocalFlora", Landmarks.scenery(stage_id), ROWS_PER_CELL * PLANTS_PER_ROW)
	follow(Vector2.ZERO)


func follow(player: Vector2) -> void:
	var center := Vector2i((player / CELL_SIZE).floor())
	var next := Rect2i(center - REACH, SPAN)
	if _window == next:
		return
	_ground.position = Vector3(center.x * CELL_SIZE, FLOOR_HEIGHT, center.y * CELL_SIZE)
	# A cell's coordinates determine both its contents and its slots in the
	# batches. Only the incoming strip changes when the player crosses a seam.
	for y in range(next.position.y, next.end.y):
		for x in range(next.position.x, next.end.x):
			var cell := Vector2i(x, y)
			if not _window.has_point(cell):
				_fill_cell(cell, posmod(y, SPAN.y) * SPAN.x + posmod(x, SPAN.x))
	_window = next


func show_sites(sites: Array[Dictionary]) -> void:
	var next: Dictionary[Vector2, MeshInstance3D] = {}
	for site in sites:
		var point: Vector2 = site.point
		if not _sites.has(point):
			var kind: String = site.kind
			var shrine := MeshInstance3D.new()
			shrine.name = kind.capitalize()
			if site.has("form"):
				CompanionVisual.altar(shrine, kind)
			else:
				if not _shrines.has(kind):
					_shrines[kind] = Landmarks.shrine(kind, site.color)
				shrine.mesh = _shrines[kind]
			shrine.position = Vector3(point.x, FLOOR_HEIGHT, point.y)
			shrine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(shrine, true)
			_sites[point] = shrine
		next[point] = _sites[point]
	for point in _sites:
		if not next.has(point):
			_sites[point].free()
	_sites = next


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
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 160.0
	var material := ShaderMaterial.new()
	material.shader = GROUND_SHADER
	material.set_shader_parameter("grain", Landscape.grain())
	material.set_shader_parameter("litter", LEAF_LITTER)
	material.set_shader_parameter("cobbles", COBBLESTONE)
	material.set_shader_parameter("heading", Vector2.from_angle(_rng.randf_range(0.0, TAU)))
	material.set_shader_parameter("offset", Vector2(_rng.randf(), _rng.randf()) * 100.0)
	for key in ["turf", "meadow", "earth"]:
		material.set_shader_parameter(key, _biome[key])
	_ground = MeshInstance3D.new()
	_ground.name = "Ground"
	_ground.mesh = plane
	_ground.material_override = material
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground)


func _prop_mesh(scene: PackedScene) -> Mesh:
	var imported := scene.instantiate()
	var source := imported.get_child(0) as MeshInstance3D
	var bounds := source.mesh.get_aabb()
	var normalize := Transform3D(Basis.IDENTITY, Vector3(0.0, -bounds.position.y, 0.0))
	var surface := SurfaceTool.new()
	surface.append_from(source.mesh, 0, normalize.scaled(Vector3.ONE / bounds.size.y))
	var material: StandardMaterial3D = source.mesh.surface_get_material(0).duplicate()
	material.albedo_color *= _biome.scenery
	surface.set_material(material)
	imported.free()
	return surface.commit()


func _add_pool(label: StringName, mesh: Mesh, count: int) -> void:
	var pool := MultiMesh.new()
	pool.transform_format = MultiMesh.TRANSFORM_3D
	pool.mesh = mesh
	pool.instance_count = CELL_COUNT * count
	var batch := MultiMeshInstance3D.new()
	batch.name = label
	batch.multimesh = pool
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	_pools[label] = pool


func _fill_cell(cell: Vector2i, slot: int) -> void:
	_rng.seed = _seed ^ hash(cell)
	var origin := Vector2(cell) * CELL_SIZE
	for index in BUSHES_PER_CELL:
		var center := origin + Vector2(_rng.randf(), _rng.randf()) * CELL_SIZE
		_place(&"Bushes", slot, index, center, _rng.randf_range(0.30, 0.52))
		for stem in GRASS_PER_BUSH:
			var point := center + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.35, 1.9)
			_place(&"Grass", slot, index * GRASS_PER_BUSH + stem, point, _rng.randf_range(0.16, 0.39))
	for index in ROCKS_PER_CELL:
		var point := origin + Vector2(_rng.randf(), _rng.randf()) * CELL_SIZE
		_place(&"Rocks", slot, index, point, _rng.randf_range(0.1, 0.28))
	# Small groups of crops, lilies and graves punctuate the otherwise open field.
	for row in ROWS_PER_CELL:
		var point := origin + Vector2(_rng.randf(), _rng.randf()) * CELL_SIZE
		var stride := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.75, 1.35)
		for index in PLANTS_PER_ROW:
			_place(&"LocalFlora", slot, row * PLANTS_PER_ROW + index,
				point + stride * index, _rng.randf_range(0.68, 1.08))


func _place(label: StringName, slot: int, index: int, point: Vector2, scale_factor: float) -> void:
	var pool := _pools[label]
	@warning_ignore("integer_division")
	var count := pool.instance_count / CELL_COUNT
	var rotation := Basis(Vector3.UP, _rng.randf_range(-0.42, 0.42) if label == &"LocalFlora" else _rng.randf() * TAU)
	var at := Vector3(point.x, FLOOR_HEIGHT, point.y)
	var width := scale_factor * (1.0 if label == &"LocalFlora" else 1.55)
	var size := Vector3(width, scale_factor, width)
	pool.set_instance_transform(slot * count + index, Transform3D(rotation.scaled(size), at))
