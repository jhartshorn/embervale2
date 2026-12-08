extends RefCounted

# This visual dressing is chunk-local. The global chunk ID seeds each batch,
# while terrain coordinates remain local to the floating origin.
const Generator = preload("res://src/world/generator.gd")
const ValleyDressing = preload("res://src/world/valley_dressing.gd")
const Rocks = preload("res://src/world/countryside_rocks.gd")
const Clutter = preload("res://src/world/countryside_clutter.gd")
const CampaignCoast = preload("res://src/world/campaign_coast.gd")
const WaysideGround = preload("res://src/world/wayside_ground.gd")
const RoadsideHills = preload("res://src/world/roadside_hills.gd")
const NATURE_FILES = [
	"Tree_1_C_Color1.gltf",
	"Tree_4_A_Color1.gltf",
	"Tree_Bare_1_C_Color1.gltf",
	"Rock_2_A_Color1.gltf",
	"Bush_1_A_Color1.gltf",
	"Grass_1_A_Color1.gltf",
	"Grass_2_A_Color1.gltf",
]
const SECTION_LENGTH = 3.2
const SECTIONS_PER_CHUNK = 40
const OUTCROP_CELL = 64.0
const REED_GRID = 32
const REED_BUDGET = 72
const PLANT_CELL = 32.0
const VERGE_CELL = 16.0
const PLANT_ROAD_CLEARANCE = 7.2
const TREE_BUDGET = 65
const GROVE_TREE_BUDGET = 22
const GROVE_ROCK_BUDGET = 8
const GROVE_SHRUB_BUDGET = 16
const ROCK_AND_SHRUB_BUDGET = 48
# Distance is measured to the MultiMesh centre rather than each plant. The
# range covers a chunk corner plus the camera offset and near field of view.
const PLANT_BATCH_RANGE = 120.0
const FLOWER_TINTS = [
	[Color("ffe3a2"), Color("fff6d4")],
	[Color("efdabb"), Color("e4d9f2")],
	[Color("ecaf75"), Color("fff0b1")],
	[Color("deb8ec"), Color("e8e7f6")],
]
const ROCK_TINTS = [
	[Color("e5cda4"), Color("b8beac")],
	[Color("b5c3b6"), Color("dde2cc")],
	[Color("ccb18f"), Color("ddd1ab")],
	[Color("bcbccf"), Color("d9cde0")],
]
enum { STONE = 3, SHRUB, MEADOW_GRASS, MOOR_GRASS, FLOWERS }

static var nature_meshes: Array[Mesh] = []
static var nature_materials: Array[Material] = []
static var regional_materials: Array[Material] = []
static var plant_sizes: Array[Vector3] = []
static var canopy_radii: Array[float] = []
static var reed_material: StandardMaterial3D
static var reed_mesh: ArrayMesh
static var grass_meshes: Array[ArrayMesh] = []
static var fence_mesh: BoxMesh
static var fence_material: StandardMaterial3D

static func _load_nature() -> void:
	if not nature_meshes.is_empty(): return
	for file in NATURE_FILES:
		var source: Node = load("res://assets/scenery/nature/" + file).instantiate()
		var visual: MeshInstance3D = source.get_child(0)
		nature_meshes.append(visual.mesh)
		var bounds: AABB = visual.mesh.get_aabb()
		plant_sizes.append(bounds.size)
		var radius := Vector2(maxf(absf(bounds.position.x), absf(bounds.end.x)), maxf(absf(bounds.position.z), absf(bounds.end.z))).length()
		canopy_radii.append(radius)
		var material: StandardMaterial3D = visual.mesh.surface_get_material(0).duplicate()
		material.albedo_color = Color(0.65, 0.72, 0.61)
		nature_materials.append(material)
		var regional := material.duplicate() as StandardMaterial3D
		regional.vertex_color_use_as_albedo = true
		regional.vertex_color_is_srgb = true
		regional_materials.append(regional)
		source.free()
	reed_material = _material(Color.WHITE)
	reed_material.vertex_color_use_as_albedo = true
	reed_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	reed_mesh = _make_reed_mesh()


static func _make_reed_mesh() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade in 7:
		var angle := float(blade) * 2.399963
		var forward := Vector3(cos(angle), 0.0, sin(angle))
		var across := Vector3(-forward.z, 0.0, forward.x)
		var base := forward * (0.05 + 0.018 * blade)
		var knee := base + forward * (0.16 + 0.02 * blade) + Vector3.UP * (0.47 + 0.045 * blade)
		var tip := knee + forward * 0.16 + Vector3.UP * (0.35 - 0.02 * blade)
		var left := base - across * 0.026
		var right := base + across * 0.026
		var knee_left := knee - across * 0.032
		var knee_right := knee + across * 0.032
		var lower := Color("626f42").lerp(Color("899054"), float(blade) / 6.0)
		var upper := lower.lerp(Color("b9a66a"), 0.38)
		_coloured_triangle(mesh, left, right, knee_left, lower, lower, upper)
		_coloured_triangle(mesh, right, knee_right, knee_left, lower, upper, upper)
		_coloured_triangle(mesh, knee_left, knee_right, tip, upper, upper, Color("b9a66a"))
		if blade % 2 != 0: continue
		var stem_top := base + forward * 0.11 + Vector3.UP * (0.90 + 0.075 * blade)
		var stem := Color("7b7449")
		var head := Color("72513c").lerp(Color("a07849"), float(blade) / 6.0)
		for side in [across, forward]:
			var stem_width: Vector3 = side * 0.013
			_coloured_triangle(mesh, base - stem_width, base + stem_width, stem_top - stem_width, stem, stem, stem)
			_coloured_triangle(mesh, base + stem_width, stem_top + stem_width, stem_top - stem_width, stem, stem, stem)
			var head_width: Vector3 = side * 0.046
			var spike := stem_top + Vector3.UP * 0.21
			_coloured_triangle(mesh, stem_top - head_width, stem_top + head_width, spike - head_width * 0.60, head, head, head)
			_coloured_triangle(mesh, stem_top + head_width, spike + head_width * 0.60, spike - head_width * 0.60, head, head, head)
	mesh.generate_normals()
	return mesh.commit()


static func _coloured_triangle(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, first: Color, second: Color, third: Color) -> void:
	mesh.set_color(first)
	mesh.add_vertex(a)
	mesh.set_color(second)
	mesh.add_vertex(b)
	mesh.set_color(third)
	mesh.add_vertex(c)

static func _make_grass_clump(tall: bool) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base_ink := Color("53653b")
	var leaf_ink := Color("a2ad61") if tall else Color("8ea85a")
	var tip_ink := Color("d9c88f") if tall else Color("c8d993")
	for blade in (7 if tall else 6):
		var direction := Vector2.from_angle(blade * 2.39996)
		var outward := Vector3(direction.x, 0.0, direction.y)
		var across := Vector3(-direction.y, 0.0, direction.x)
		var height := (0.46 if tall else 0.31) + 0.085 * (blade % 4)
		var root := outward * (0.035 + 0.018 * blade)
		var knee := root + outward * (0.13 + 0.025 * (blade % 3)) + Vector3.UP * height * 0.58
		var tip := knee + outward * (0.15 if tall else 0.22) + Vector3.UP * height * 0.42
		var base_width := across * 0.050
		var leaf_width := across * (0.049 if tall else 0.074)
		var left := knee - leaf_width
		var right := knee + leaf_width
		_coloured_triangle(mesh, root - base_width, root + base_width, left, base_ink, base_ink, leaf_ink)
		_coloured_triangle(mesh, root + base_width, right, left, base_ink, leaf_ink, leaf_ink)
		_coloured_triangle(mesh, left, right, tip, leaf_ink, leaf_ink, tip_ink)
	mesh.generate_normals()
	return mesh.commit()


static func _allowed(terrain: Node3D, point: Vector3, margin: float, reserved: Callable) -> bool:
	if reserved.is_valid() and reserved.call(point, margin): return false
	var global_x: float = terrain._global_x(point.x)
	var global_z: float = terrain._global_z(point.z)
	var plan: RefCounted = terrain.coastal_plan
	if plan != null:
		return (absf(global_z - plan.road_z(global_x)) > 6.0 + margin
			and point.y - plan.water_height(global_z) > 0.4 + margin * 0.35)
	return _clear_of_towns(terrain, global_x, global_z, margin)


static func _clear_of_towns(terrain: Node3D, global_x: float, global_z: float, margin: float) -> bool:
	var radius := 48.0 + margin
	var radius_squared := radius * radius
	var z_squared := global_z * global_z
	if z_squared >= radius_squared: return true
	for center in terrain._town_centres(global_x):
		var dx = global_x - center
		if dx * dx + z_squared < radius_squared: return false
	return true


static func _plant_ground(terrain: Node3D, x: float, z: float, margin: float, reserved: Callable) -> Vector3:
	var ground := Vector3(x, 0.0, z)
	if terrain.coastal_plan != null:
		ground.y = terrain.height_at(x, z)
		return ground if _allowed(terrain, ground, margin, reserved) else Vector3.INF
	# Town footprints depend only on X and Z. Sample the terrain and check
	# height-dependent reservations only after the footprint has cleared them.
	if not _clear_of_towns(terrain, terrain._global_x(ground.x), terrain._global_z(ground.z), margin):
		return Vector3.INF
	ground.y = terrain.height_at(x, z)
	if reserved.is_valid() and reserved.call(ground, margin): return Vector3.INF
	return ground

static func _batch(parent: Node3D, title: String, mesh: Mesh, material: Material, transforms: Array, distance: float = 0.0, colours: Array = []) -> void:
	if transforms.is_empty(): return
	var batch = MultiMeshInstance3D.new()
	batch.name = title
	batch.add_to_group("campaign_scenery")
	var multi = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = not colours.is_empty()
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for index in transforms.size():
		multi.set_instance_transform(index, transforms[index])
		if multi.use_colors: multi.set_instance_color(index, colours[index])
	batch.multimesh = multi
	batch.material_override = material
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if distance > 0.0:
		batch.visibility_range_end = distance
		batch.visibility_range_end_margin = 12.0
	parent.add_child(batch)

static func _batch_fence(chunk: Node3D, title: String, posts: Array, rails: Array, rail_size: Vector3) -> void:
	if posts.is_empty() and rails.is_empty(): return
	if fence_mesh == null:
		fence_mesh = BoxMesh.new()
		fence_material = _material(Color.WHITE)
		fence_material.vertex_color_use_as_albedo = true
		fence_material.vertex_color_is_srgb = true
	var transforms: Array[Transform3D] = []
	var colours: Array[Color] = []
	var post_basis := Basis.from_scale(Vector3(0.16, 0.9, 0.16))
	var rail_basis := Basis.from_scale(rail_size)
	for piece: Transform3D in posts:
		transforms.append(Transform3D(post_basis, piece.origin))
		colours.append(Color("66543e"))
	for piece: Transform3D in rails:
		transforms.append(Transform3D(rail_basis, piece.origin))
		colours.append(Color("806b4d"))
	_batch(chunk, title, fence_mesh, fence_material, transforms, 0.0, colours)

static func _material(colour: Color) -> StandardMaterial3D:
	var material = StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 1.0
	return material

static func _placements(terrain: Node3D, key: Vector2i, origin: Vector2, reserved: Callable) -> Array:
	var global_chunk_x: int = terrain.origin_chunk_x + key.x
	var global_chunk_z: int = terrain.origin_chunk_z + key.y
	var random = RandomNumberGenerator.new()
	random.seed = Generator.fnv("campaign-kaykit|%s|%d|%d" % [terrain.seed, global_chunk_x, global_chunk_z])
	var coastal: bool = terrain.coastal_plan != null
	var primary: bool = terrain.campaign_coast != null
	var details: RandomNumberGenerator
	if primary:
		details = RandomNumberGenerator.new()
		details.seed = Generator.fnv("campaign-woodland|%s|%d|%d" % [terrain.seed, global_chunk_x, global_chunk_z])
	var transforms: Array = [[], [], [], [], [], [], []]
	var groups: Array[RoadsideHills.Group] = []
	if terrain.campaign_coast is CampaignCoast:
		groups = RoadsideHills.groves(terrain, key, origin)
	var grove_stems := _plant_grove_trees(terrain, origin, reserved, groups, transforms)
	var trees := grove_stems.size()
	# Retain some scattered trees around each grove while allowing the new
	# canopies to use part of the existing chunk budget.
	for index in (90 if primary else 65):
		var x = origin.x + random.randf_range(3.0, 125.0)
		var z = origin.y + random.randf_range(3.0, 125.0)
		var kind_roll = random.randi_range(0, 9)
		var kind = 2 if kind_roll == 0 else (0 if kind_roll < 5 else 1)
		var height = random.randf_range(5.5, 8.3)
		var angle = random.randf_range(0.0, TAU)
		if primary:
			var woodland: float = terrain.woodland_at(x, z)
			if details.randf() > lerpf(0.12, 0.84, woodland): continue
			var tall_tree_chance := smoothstep(0.25, 0.86, woodland)
			if kind != 2: kind = 0 if details.randf() < tall_tree_chance else 1
			height *= lerpf(0.76, 1.0, woodland)
		var scale = height / plant_sizes[kind].y
		var margin := maxf(4.0, canopy_radii[kind] * scale) if primary else 4.0
		if not grove_stems.is_empty() and absf(terrain._global_z(z)) >= 24.0:
			if index % 4 == 0 or not _stem_clear(Vector2(x, z), grove_stems): continue
		if not coastal and absf(terrain._global_z(z)) < 14.0 + margin: continue
		var p := _plant_ground(terrain, x, z, margin, reserved)
		if p == Vector3.INF: continue
		transforms[kind].append(Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * scale), p))
		trees += 1
		if not primary and index % 4 == 0:
			var accent = 3 if index % 8 == 0 else 4
			var q = p + Vector3(2.4, 0.0, 1.8)
			q.y = terrain.height_at(q.x, q.z)
			if _allowed(terrain, q, 1.0, reserved):
				var size := Vector3(0.62, 0.45, 0.58)
				if accent == SHRUB:
					size = Vector3.ONE * (0.65 / plant_sizes[SHRUB].y)
				else:
					q.y -= 0.05
				transforms[accent].append(Transform3D(Basis(Vector3.UP, angle).scaled_local(size), q))
		if trees == TREE_BUDGET: break
	if primary:
		transforms.append([])
		_plant_countryside(terrain, key, origin, reserved, transforms)
		_plant_grove_edges(terrain, origin, reserved, groups, transforms)
		return transforms
	for index in 260:
		var x = origin.x + random.randf_range(1.0, 127.0)
		var z = origin.y + random.randf_range(1.0, 127.0)
		var kind = 5 + random.randi_range(0, 1)
		var angle = random.randf_range(0.0, TAU)
		var scale = random.randf_range(0.38, 0.62)
		if not coastal and absf(terrain._global_z(z)) < 12.0: continue
		var p := _plant_ground(terrain, x, z, 1.0, reserved)
		if p == Vector3.INF: continue
		transforms[kind].append(Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * scale), p))
	return transforms


static func _plant_grove_trees(terrain: Node3D, origin: Vector2, reserved: Callable,
		groups: Array[RoadsideHills.Group], plants: Array) -> Array[Vector2]:
	var stems: Array[Vector2] = []
	if groups.is_empty(): return stems
	var bounds := Rect2(origin, Vector2.ONE * float(terrain.CHUNK_SIZE))
	var random := RandomNumberGenerator.new()
	for group in groups:
		random.seed = group.seed
		var leafy := group.profile == RoadsideHills.Profile.COPSE
		var target := 7 if leafy else (5 if group.profile == RoadsideHills.Profile.THICKET else 4)
		var planted := 0
		for attempt in target * 3:
			if stems.size() == GROVE_TREE_BUDGET: return stems
			var point := group.centre
			if attempt > 0:
				var ellipse := Vector2.from_angle(random.randf() * TAU) * sqrt(random.randf_range(0.11, 1.0))
				point += (ellipse * group.spread).rotated(group.heading)
			var kind := 0 if (leafy and planted == 0) or (not leafy and planted == 0 and random.randf() < 0.33) else 1
			var height := random.randf_range(4.0, 7.2) if planted > 0 else random.randf_range(6.7, 8.5)
			var scale := height / plant_sizes[kind].y
			var margin := maxf(4.0, canopy_radii[kind] * scale)
			if not bounds.grow(-margin).has_point(point) or absf(terrain._global_z(point.y)) < 14.0 + margin: continue
			if not _stem_clear(point, stems): continue
			var ground := _plant_ground(terrain, point.x, point.y, margin, reserved)
			if ground == Vector3.INF: continue
			plants[kind].append(Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * scale), ground))
			stems.append(point)
			planted += 1
			if planted == target: break
	return stems


static func _stem_clear(point: Vector2, stems: Array[Vector2]) -> bool:
	for stem in stems:
		if stem.distance_squared_to(point) < 3.6 * 3.6: return false
	return true


static func _plant_grove_edges(terrain: Node3D, origin: Vector2, reserved: Callable,
		groups: Array[RoadsideHills.Group], plants: Array) -> void:
	if groups.is_empty(): return
	var bounds := Rect2(origin, Vector2.ONE * float(terrain.CHUNK_SIZE))
	var random := RandomNumberGenerator.new()
	var stones_at_start: int = plants[STONE].size()
	var shrubs_at_start: int = plants[SHRUB].size()
	for group in groups:
		random.seed = group.seed ^ 0x320b
		var bank := group.profile == RoadsideHills.Profile.STONY_BANK
		var tangent := group.outward.orthogonal()
		var flank := -1.0 if random.randf() < 0.5 else 1.0
		# Put fragments on one flank and vary their distance downhill. The
		# heavier stone has room to establish a clear edge to the group.
		var ledge := group.centre + tangent * flank * group.spread.x * random.randf_range(0.38, 0.64)
		ledge -= group.outward * random.randf_range(1.8, 3.9)
		for index in (3 if bank else 2):
			if plants[STONE].size() - stones_at_start >= GROVE_ROCK_BUDGET: break
			var height := random.randf_range(1.15, 1.95) if index == 0 else random.randf_range(0.55, 0.98)
			var shape := Vector3(height * random.randf_range(1.10, 1.65), height, height * random.randf_range(0.82, 1.16))
			var point := ledge + tangent * flank * index * random.randf_range(1.7, 2.35)
			point += group.outward * random.randf_range(-1.1, 1.1)
			_add_grove_detail(terrain, bounds, reserved, plants, point, STONE, shape, group.heading + random.randf())
		var brush := group.centre - group.outward * group.spread.y * random.randf_range(0.44, 0.80)
		for index in (3 if bank else 4):
			if plants[SHRUB].size() - shrubs_at_start >= GROVE_SHRUB_BUDGET: break
			var across := flank * (float(index) - 1.5) * random.randf_range(1.95, 2.8)
			var point := brush + tangent * across + group.outward * random.randf_range(-2.6, 2.9)
			var height := random.randf_range(1.0, 1.75) if index % 3 == 0 else random.randf_range(0.60, 1.18)
			var shape := Vector3(height * random.randf_range(1.35, 1.85), height, height * random.randf_range(1.1, 1.6))
			_add_grove_detail(terrain, bounds, reserved, plants, point, SHRUB, shape, group.heading + random.randf() * PI)


static func _add_grove_detail(terrain: Node3D, bounds: Rect2, reserved: Callable, plants: Array,
		point: Vector2, kind: int, size: Vector3, heading: float) -> void:
	if plants[STONE].size() + plants[SHRUB].size() >= ROCK_AND_SHRUB_BUDGET: return
	var radius := Vector2(size.x, size.z).length() * 0.54
	if not bounds.grow(-radius).has_point(point) or absf(terrain._global_z(point.y)) < 19.0 + radius: return
	# Avoid burying a new rock through a large existing verge prop while
	# letting the leaves and low scrub meet at the edges.
	if kind == STONE:
		for old: Transform3D in plants[STONE]:
			var separation := radius + Vector2(old.basis.x.length(), old.basis.z.length()).length() * 0.49
			if Vector2(old.origin.x, old.origin.z).distance_squared_to(point) < separation * separation: return
	_add_plant(terrain, point, kind, size, heading, reserved, plants)


static func _plant_countryside(terrain: Node3D, key: Vector2i, origin: Vector2, reserved: Callable, plants: Array) -> void:
	if grass_meshes.is_empty():
		grass_meshes.assign([_make_grass_clump(false), _make_grass_clump(true)])
		for kind in [MEADOW_GRASS, MOOR_GRASS]:
			plant_sizes[kind] = grass_meshes[kind - MEADOW_GRASS].get_aabb().size
		plant_sizes.append(ValleyDressing.wildflowers_mesh().get_aabb().size)
	var random := RandomNumberGenerator.new()
	var chunk_x: int = terrain.origin_chunk_x + key.x
	var chunk_z: int = terrain.origin_chunk_z + key.y
	random.seed = Generator.fnv("countryside|%s|%d|%d" % [terrain.seed, chunk_x, chunk_z])
	for row in 4:
		var verge := (chunk_z == -1 and row == 3) or (chunk_z == 0 and row == 0)
		if verge:
			var roadside: float = -float(terrain.origin_chunk_z) * terrain.CHUNK_SIZE
			var side := -1.0 if chunk_z == -1 else 1.0
			for column in 8:
				var x := origin.x + (column + 0.5) * VERGE_CELL + random.randf_range(-1.1, 1.1)
				var z := roadside + side * random.randf_range(9.5, 12.0)
				_plant_patch(terrain, Vector2(x, z), true, random, reserved, plants)
			continue
		for column in 4:
			var centre := origin + Vector2(column, row) * PLANT_CELL
			centre += Vector2(random.randf_range(10.0, 22.0), random.randf_range(10.0, 22.0))
			_plant_patch(terrain, centre, false, random, reserved, plants)
	# Leave the clearings open and use scattered tufts to soften patch edges.
	for index in (32 if chunk_z in [-1, 0] else 48):
		var point := origin + Vector2(random.randf_range(2.0, 126.0), random.randf_range(2.0, 126.0))
		var kind := MEADOW_GRASS if index % 3 != 0 else MOOR_GRASS
		var width := random.randf_range(0.36, 0.66)
		var height := random.randf_range(0.22, 0.43)
		_add_plant(terrain, point, kind, Vector3(width, height, width * 0.68), random.randf() * TAU, reserved, plants)


static func _plant_patch(terrain: Node3D, centre: Vector2, verge: bool, random: RandomNumberGenerator, reserved: Callable, plants: Array) -> void:
	var woodland: float = terrain.woodland_at(centre.x, centre.y)
	var region: int = terrain.region_index(centre.x, centre.y)
	var wooded := woodland > 0.63
	var stony := not wooded and random.randf() < (0.55 if region >= 2 else 0.25)
	var direction := random.randf_range(-0.24, 0.24) if verge else random.randf() * TAU
	var axis := Vector2.from_angle(direction)
	var count := 6 if verge or wooded or stony else 8
	for index in count:
		# Make the clumps broad along the road and shallow across its shoulder.
		var curl := index * 2.39996
		var radius := sqrt((index + 0.45) / float(count))
		var offset := axis * cos(curl) * radius * 6.35
		offset += axis.orthogonal() * sin(curl) * radius * (2.7 if verge else 4.8)
		var kind := MOOR_GRASS if stony or (wooded and index % 3 != 0) else MEADOW_GRASS
		var width := random.randf_range(0.75, 1.25)
		var height := random.randf_range(0.42, 0.76)
		_add_plant(terrain, centre + offset, kind, Vector3(width, height, width * 0.72),
			direction + random.randf_range(-0.95, 0.95), reserved, plants)
	var smaller := centre + axis * random.randf_range(2.0, 3.2)
	if stony:
		var height := random.randf_range(0.85, 1.35)
		_add_plant(terrain, centre, STONE, Vector3(1.7, 1.0, 1.23) * height, direction, reserved, plants)
		if not verge:
			_add_plant(terrain, smaller, STONE, Vector3(0.85, 0.48, 0.70), direction + 0.8, reserved, plants)
	elif wooded and (not verge or random.randf() < 0.67):
		var height := random.randf_range(0.86, 1.2)
		_add_plant(terrain, centre, SHRUB, Vector3(1.8, 0.95, 1.28) * height, direction, reserved, plants)
		if not verge:
			_add_plant(terrain, smaller, SHRUB, Vector3(1.15, 0.62, 0.85), direction + 1.1, reserved, plants)
	else:
		_add_plant(terrain, centre - axis * 2.2, FLOWERS, Vector3(1.68, 0.65, 1.34), direction, reserved, plants)
		if not verge:
			_add_plant(terrain, smaller, FLOWERS, Vector3(1.20, 0.46, 0.96), direction + 1.5, reserved, plants)


static func _add_plant(terrain: Node3D, point: Vector2, kind: int, size: Vector3, angle: float, reserved: Callable, plants: Array) -> void:
	var footprint := maxf(size.x, size.z) * 0.80
	var roadside_limit := 9.0 if kind <= SHRUB else PLANT_ROAD_CLEARANCE
	if absf(terrain._global_z(point.y)) < roadside_limit + footprint: return
	var ground := _plant_ground(terrain, point.x, point.y, footprint, reserved)
	if ground == Vector3.INF: return
	var scale := size / plant_sizes[kind]
	if kind == STONE:
		ground.y -= size.y * 0.16
		scale = size
	plants[kind].append(Transform3D(Basis(Vector3.UP, angle).scaled_local(scale), ground))


# Optional reservations keep rocks and plants out of terrain-owned sites.
static func build(terrain: Node3D, chunk: Node3D, key: Vector2i, origin: Vector2, reserved: Callable = Callable(),
		fort_spurs: Array = [], record_stage: Callable = Callable()) -> void:
	var started := Time.get_ticks_usec() if record_stage.is_valid() else 0
	_load_nature()
	var transforms := _placements(terrain, key, origin, reserved)
	if started != 0: started = record_stage.call(&"scenery_plant_plan", started)
	var primary: bool = terrain.campaign_coast != null
	for kind in NATURE_FILES.size():
		if kind == STONE: continue
		var colours := _nature_colours(terrain, transforms[kind]) if primary else []
		var mesh := nature_meshes[kind]
		var finish := regional_materials[kind] if primary else nature_materials[kind]
		var distance := 0.0
		if kind >= MEADOW_GRASS:
			distance = PLANT_BATCH_RANGE if primary else 80.0
			if primary:
				mesh = grass_meshes[kind - MEADOW_GRASS]
				finish = ValleyDressing.wildflowers_material()
		_batch(chunk, "Nature_" + NATURE_FILES[kind].get_basename(), mesh, finish, transforms[kind], distance, colours)
	if primary:
		_batch(chunk, "ValleyWildflowers", ValleyDressing.wildflowers_mesh(), ValleyDressing.wildflowers_material(),
			transforms[FLOWERS], PLANT_BATCH_RANGE, _flower_colours(terrain, transforms[FLOWERS]))
	if started != 0: started = record_stage.call(&"scenery_plant_install", started)
	var rocks: Array = transforms[STONE]
	var tints := _rock_colours(terrain, rocks)
	if terrain.coastal_plan == null:
		var roadside := _build_boundaries(terrain, chunk, key, origin, reserved)
		rocks.append_array(roadside)
		tints.append_array(_rock_colours(terrain, roadside))
		_build_spurs(terrain, chunk, origin, reserved, fort_spurs)
		if terrain.district_attachment != null and primary:
			var details := _landscape_accents(terrain, key, origin, reserved)
			rocks.append_array(details.stones)
			tints.append_array(details.tints)
			_batch(chunk, "LandscapeReeds", reed_mesh, reed_material, details.reeds, 85.0)
	if started != 0: started = record_stage.call(&"scenery_boundaries", started)
	var preview: bool = "map_preview" in terrain and terrain.map_preview
	_build_rocks(chunk, rocks, tints, not preview)
	if started != 0: started = record_stage.call(&"scenery_rocks", started)
	if terrain.campaign_coast is CampaignCoast:
		var allowed := func(point: Vector3, margin: float) -> bool: return _allowed(terrain, point, margin, reserved)
		var props := Clutter.plan(terrain, key, origin, allowed, transforms.slice(0, STONE), rocks, transforms.slice(SHRUB))
		if started != 0: started = record_stage.call(&"scenery_clutter_plan", started)
		_build_clutter(chunk, props, not preview)
		var stops := props.filter(func(prop: Clutter.Prop) -> bool: return prop.kind == Clutter.Kind.WAYSIDE)
		WaysideGround.build(terrain, chunk, stops)
		if started != 0: record_stage.call(&"scenery_clutter_install", started)


static func _build_clutter(chunk: Node3D, props: Array, physical: bool) -> void:
	if props.is_empty(): return
	var surface := SurfaceTool.new()
	var body: StaticBody3D
	for prop: Clutter.Prop in props:
		surface.append_from(prop.model, 0, prop.pose)
		if not physical: continue
		for hull in prop.hulls():
			if body == null:
				body = StaticBody3D.new()
				body.name = "ClutterObstacles"
				body.add_to_group("countryside_clutter_obstacle")
				body.collision_layer = 1
				body.collision_mask = 0
			_add_hull(body, prop.pose, hull)
	var visual := MeshInstance3D.new()
	visual.name = "CountrysideClutter"
	visual.add_to_group("campaign_scenery")
	visual.mesh = surface.commit()
	visual.material_override = ValleyDressing.wildflowers_material()
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.add_child(visual)
	if body != null: chunk.add_child(body)


static func _build_rocks(chunk: Node3D, rocks: Array, tints: Array[Color], physical: bool) -> void:
	if rocks.is_empty(): return
	var body: StaticBody3D
	if physical:
		body = StaticBody3D.new()
		body.name = "RockObstacles"
		body.add_to_group("rock_obstacle")
		body.collision_layer = 1
		body.collision_mask = 0
	var poses := [[], []]
	var colours := [[], []]
	var hulls := [Rocks.hull_points(0), Rocks.hull_points(1)]
	for index in rocks.size():
		var variant := index % 2
		var pose: Transform3D = rocks[index]
		poses[variant].append(pose)
		colours[variant].append(tints[index])
		if body == null: continue
		_add_hull(body, pose, hulls[variant])
	for variant in poses.size():
		_batch(chunk, "CountrysideRocks%d" % variant, Rocks.mesh(variant), Rocks.material(), poses[variant], 0.0, colours[variant])
	if body != null: chunk.add_child(body)


static func _add_hull(body: StaticBody3D, pose: Transform3D, hull: PackedVector3Array) -> void:
	var points := hull.duplicate()
	var size := pose.basis.get_scale()
	for vertex in points.size():
		points[vertex] *= size
	# Bake dimensions into the convex shape so physics uses an unscaled pose.
	var shape := ConvexPolygonShape3D.new()
	shape.margin = 0.015
	shape.points = points
	var owner := body.create_shape_owner(body)
	body.shape_owner_set_transform(owner, Transform3D(pose.basis.orthonormalized(), pose.origin))
	body.shape_owner_add_shape(owner, shape)


static func _rock_colours(terrain: Node3D, rocks: Array) -> Array[Color]:
	var colours: Array[Color] = []
	for pose: Transform3D in rocks:
		var point := pose.origin
		var region: int = terrain.region_index(point.x, point.z)
		var vein := 0.5 + 0.5 * sin(terrain._global_x(point.x) * 0.79 + terrain._global_z(point.z) * 0.63)
		colours.append(ROCK_TINTS[region][0].lerp(ROCK_TINTS[region][1], vein))
	return colours


static func _nature_colours(terrain: Node3D, transforms: Array) -> Array:
	var colours: Array[Color] = []
	for piece: Transform3D in transforms:
		var point := piece.origin
		var region: int = terrain.region_index(point.x, point.z)
		var x: float = terrain._global_x(point.x)
		var z: float = terrain._global_z(point.z)
		var patch := 0.20 + 0.16 * sin(x * 0.019 + z * 0.028)
		var colour: Color = ValleyDressing.NATURE[region][0]
		colours.append(colour.lerp(ValleyDressing.NATURE[region][1], patch))
	return colours


static func _flower_colours(terrain: Node3D, plants: Array) -> Array[Color]:
	var colours: Array[Color] = []
	for plant: Transform3D in plants:
		var point := plant.origin
		var region: int = terrain.region_index(point.x, point.z)
		var mixture := 0.5 + 0.5 * sin(terrain._global_x(point.x) * 0.56 + terrain._global_z(point.z) * 0.39)
		colours.append(FLOWER_TINTS[region][0].lerp(FLOWER_TINTS[region][1], mixture))
	return colours


static func _landscape_accents(terrain: Node3D, key: Vector2i, origin: Vector2, reserved: Callable) -> Dictionary:
	var chunk_x: int = terrain.origin_chunk_x + key.x
	var chunk_z: int = terrain.origin_chunk_z + key.y
	var random := RandomNumberGenerator.new()
	var stones: Array[Transform3D] = []
	var tints: Array[Color] = []
	# A whole 64 m cell belongs to one 128 m chunk. Keep every stone and its
	# footprint inside that cell so neighbouring chunk install order is irrelevant.
	for row in 2:
		for column in 2:
			var cell_x := chunk_x * 2 + column
			var cell_z := chunk_z * 2 + row
			random.seed = Generator.fnv("valley-outcrop|%s|%d|%d" % [terrain.seed, cell_x, cell_z])
			if random.randf() < 0.42: continue
			var centre := origin + Vector2(column, row) * OUTCROP_CELL + Vector2(random.randf_range(15.0, 49.0), random.randf_range(15.0, 49.0))
			var bearing := random.randf() * TAU
			var direction := Vector2.from_angle(bearing)
			var region: int = terrain.region_index(centre.x, centre.y)
			var rock_colour: Color = ROCK_TINTS[region][0].lerp(ROCK_TINTS[region][1], random.randf())
			for index in 6:
				var position := centre + direction * float(index - 2) * 2.1
				position += direction.orthogonal() * random.randf_range(-2.0, 2.0)
				var height := random.randf_range(2.1, 3.15) if index in [1, 2] else random.randf_range(0.48, 1.5)
				var size := Vector3(height * random.randf_range(0.85, 1.5), height, height * random.randf_range(0.72, 1.2))
				var x := position.x
				var z := position.y
				var rock := Vector3(x, terrain.height_at(x, z), z)
				var radius := Vector2(size.x, size.z).length() * 0.55
				if not _accent_allowed(terrain, rock, radius, reserved): continue
				if terrain.has_method("river_wetland_at") and terrain.river_wetland_at(x, z) > 0.28: continue
				rock.y -= minf(height * 0.20, 0.45)
				stones.append(Transform3D(Basis(Vector3.UP, bearing + random.randf_range(-0.28, 0.28)).scaled_local(size), rock))
				tints.append(rock_colour.lerp(Color("b7b5aa"), random.randf_range(0.0, 0.32)))
	var reeds: Array[Transform3D] = []
	var valley: RefCounted = terrain.district_attachment.get("valley")
	var world_start := Vector2(terrain._global_x(origin.x), terrain._global_z(origin.y))
	if terrain.has_method("river_wetland_at") and (valley == null or valley.intersects_block(world_start, terrain.CHUNK_SIZE)):
		random.seed = Generator.fnv("valley-reeds|%s|%d|%d" % [terrain.seed, chunk_x, chunk_z])
		var bank := Callable(terrain, "bank_scenery_reserved") if terrain.has_method("bank_scenery_reserved") else reserved
		_add_reed_clumps(terrain, origin, bank, random, reeds)
	return {"stones": stones, "tints": tints, "reeds": reeds}


static func _accent_allowed(terrain: Node3D, point: Vector3, radius: float, reserved: Callable) -> bool:
	var gx: float = terrain._global_x(point.x)
	var gz: float = terrain._global_z(point.z)
	if absf(gz) < 16.0 + radius: return false
	if terrain.campaign_coast.coast_weight(gx, gz) > 0.2: return false
	return _allowed(terrain, point, radius, reserved)


static func _add_reed_clumps(terrain: Node3D, origin: Vector2, reserved: Callable, random: RandomNumberGenerator, reeds: Array[Transform3D]) -> void:
	var step := float(terrain.CHUNK_SIZE) / REED_GRID
	var cell_count := REED_GRID * REED_GRID
	var start := random.randi_range(0, cell_count - 1)
	# An odd stride visits the power-of-two grid evenly before the cap can
	# fill. Dry margin checks let denser clumps trace both sides of a bend.
	for candidate in cell_count:
		var index := (start + candidate * 137) % cell_count
		var cell := Vector2(index % REED_GRID, index / REED_GRID)
		var j := Vector2(random.randf_range(0.32, 0.68), random.randf_range(0.32, 0.68))
		var centre := origin + (cell + j) * step
		if terrain.river_wetland_at(centre.x, centre.y) < 0.45: continue
		var gx: float = terrain._global_x(centre.x)
		var gz: float = terrain._global_z(centre.y)
		var cover := sin(gx * 0.071 + gz * 0.043) * sin(gx * 0.024 - gz * 0.103)
		if random.randf() > lerpf(0.20, 0.88, smoothstep(-0.5, 0.65, cover)): continue
		var angle := random.randf() * TAU
		for tuft in 4:
			var point := centre + Vector2.from_angle(angle + float(tuft) * TAU / 4.0) * random.randf_range(0.3, 1.2)
			var wetland: float = terrain.river_wetland_at(point.x, point.y)
			if wetland < 0.35: continue
			var shoot := Vector3(point.x, terrain.height_at(point.x, point.y), point.y)
			if not _accent_allowed(terrain, shoot, 0.5, reserved): continue
			var size := Vector3(random.randf_range(0.95, 1.45), random.randf_range(0.90, 1.45), random.randf_range(1.05, 1.40))
			reeds.append(Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled_local(size), shoot))
			if reeds.size() == REED_BUDGET: return

static func _build_boundaries(terrain: Node3D, chunk: Node3D, key: Vector2i, origin: Vector2, reserved: Callable) -> Array[Transform3D]:
	# The road crosses the two rows containing z=0. Samples use exact global
	# chunk and section IDs so changing load order or origin does not alter them.
	var global_chunk_z: int = terrain.origin_chunk_z + key.y
	if global_chunk_z not in [-1, 0]: return []
	var side = -1 if global_chunk_z == -1 else 1
	var global_chunk_x: int = terrain.origin_chunk_x + key.x
	var posts: Array = []
	var post_keys: Dictionary = {}
	var rails: Array = []
	var stones: Array[Transform3D] = []
	for index in SECTIONS_PER_CHUNK:
		var global_section = global_chunk_x * SECTIONS_PER_CHUNK + index
		var run = floori(float(global_section) / 5.0)
		var run_roll = Generator.draw(terrain.seed, "campaign", "roadside/%d/%d" % [side, run])
		if run_roll % 100 >= 56: continue
		var style = (run_roll >> 8) % 100
		var offset = 12.4 + float((run_roll >> 16) % 100) / 100.0
		var x = origin.x + (index + 0.5) * SECTION_LENGTH
		var z = -float(terrain.origin_chunk_z) * terrain.CHUNK_SIZE + side * offset
		var p = Vector3(x, terrain.height_at(x, z), z)
		if not _allowed(terrain, p, 2.0, reserved): continue
		if style < 68:
			for end in [-1.0, 1.0]:
				var post = p + Vector3(end * SECTION_LENGTH / 2.0, 0, 0)
				post.y = terrain.height_at(post.x, post.z) + 0.45
				var post_key = Vector2i(roundi(post.x * 100.0), roundi(post.z * 100.0))
				if not post_keys.has(post_key):
					post_keys[post_key] = true
					posts.append(Transform3D(Basis.IDENTITY, post))
			for height in [0.38, 0.73]:
				rails.append(Transform3D(Basis.IDENTITY, p + Vector3.UP * height))
		elif posmod(global_section, 5) != 2:
			# Leave a visible walk-through gap in every stone run.
			for piece in 5:
				var draw = Generator.draw(terrain.seed, "campaign", "roadside-stone/%d/%d" % [side, global_section], piece)
				if draw % 100 < 26: continue
				var width = 0.38 + float((draw >> 8) % 26) / 100.0
				var height = 0.28 + float((draw >> 14) % 24) / 100.0
				var length = 0.40 + float((draw >> 20) % 22) / 100.0
				var rock_pos = p + Vector3((piece - 2) * SECTION_LENGTH / 5.0, 0, 0)
				rock_pos.y = terrain.height_at(rock_pos.x, rock_pos.z) - height * 0.14
				var yaw := float((draw >> 25) % 31) * 0.025 - 0.375
				stones.append(Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(length, height, width)), rock_pos))
	_batch_fence(chunk, "RoadsideFence", posts, rails, Vector3(SECTION_LENGTH, 0.13, 0.12))
	return stones

static func _build_spurs(terrain: Node3D, chunk: Node3D, origin: Vector2, reserved: Callable, fort_spurs: Array) -> void:
	# Preserve open road intersections and the last stretch before the gate.
	var posts: Array = []
	var post_keys: Dictionary = {}
	var rails: Array = []
	for fort_x in fort_spurs:
		var global_fort_x = int(terrain.origin_chunk_x) * int(terrain.CHUNK_SIZE) + roundi(float(fort_x))
		for side in [-1, 1]:
			for index in 12:
				var global_z = -18.0 - (index + 0.5) * SECTION_LENGTH
				var x = float(fort_x) + side * 9.0
				var z = global_z - float(terrain.origin_chunk_z) * terrain.CHUNK_SIZE
				if x < origin.x or x >= origin.x + terrain.CHUNK_SIZE or z < origin.y or z >= origin.y + terrain.CHUNK_SIZE: continue
				var roll = Generator.draw(terrain.seed, "campaign", "fort-verge/%d/%d/%d" % [global_fort_x, side, index / 4])
				if roll % 100 >= 65: continue
				var p = Vector3(x, terrain.height_at(x, z), z)
				if not _allowed(terrain, p, 1.0, reserved): continue
				for end in [-1.0, 1.0]:
					var post = p + Vector3(0, 0, end * SECTION_LENGTH / 2.0)
					post.y = terrain.height_at(post.x, post.z) + 0.45
					var post_key = Vector2i(roundi(post.x * 100.0), roundi(post.z * 100.0))
					if not post_keys.has(post_key):
						post_keys[post_key] = true
						posts.append(Transform3D(Basis.IDENTITY, post))
				for height in [0.38, 0.73]:
					rails.append(Transform3D(Basis.IDENTITY, p + Vector3.UP * height))
	_batch_fence(chunk, "FortRoadsideFence", posts, rails, Vector3(0.12, 0.13, SECTION_LENGTH))
