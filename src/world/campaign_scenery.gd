extends RefCounted

# This visual dressing is chunk-local. The global chunk ID seeds each batch,
# while terrain coordinates remain local to the floating origin.
const Generator = preload("res://src/world/generator.gd")
const ValleyDressing = preload("res://src/world/valley_dressing.gd")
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

static var nature_meshes: Array[Mesh] = []
static var nature_materials: Array[Material] = []
static var regional_materials: Array[Material] = []
static var canopy_radii: Array[float] = []
static var outcrop_material: StandardMaterial3D
static var reed_material: StandardMaterial3D
static var reed_mesh: ArrayMesh

static func _load_nature() -> void:
	if not nature_meshes.is_empty(): return
	for file in NATURE_FILES:
		var source: Node = load("res://assets/scenery/nature/" + file).instantiate()
		var visual: MeshInstance3D = source.get_child(0)
		nature_meshes.append(visual.mesh)
		var bounds: AABB = visual.mesh.get_aabb()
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
	outcrop_material = _material(Color("c4c3ae"))
	outcrop_material.vertex_color_use_as_albedo = true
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
		_reed_triangle(mesh, left, right, knee_left, lower, lower, upper)
		_reed_triangle(mesh, right, knee_right, knee_left, lower, upper, upper)
		_reed_triangle(mesh, knee_left, knee_right, tip, upper, upper, Color("b9a66a"))
		if blade % 2 != 0: continue
		var stem_top := base + forward * 0.11 + Vector3.UP * (0.90 + 0.075 * blade)
		var stem := Color("7b7449")
		var head := Color("72513c").lerp(Color("a07849"), float(blade) / 6.0)
		for side in [across, forward]:
			var stem_width: Vector3 = side * 0.013
			_reed_triangle(mesh, base - stem_width, base + stem_width, stem_top - stem_width, stem, stem, stem)
			_reed_triangle(mesh, base + stem_width, stem_top + stem_width, stem_top - stem_width, stem, stem, stem)
			var head_width: Vector3 = side * 0.046
			var spike := stem_top + Vector3.UP * 0.21
			_reed_triangle(mesh, stem_top - head_width, stem_top + head_width, spike - head_width * 0.60, head, head, head)
			_reed_triangle(mesh, stem_top + head_width, spike + head_width * 0.60, spike - head_width * 0.60, head, head, head)
	mesh.generate_normals()
	return mesh.commit()


static func _reed_triangle(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, first: Color, second: Color, third: Color) -> void:
	mesh.set_color(first)
	mesh.add_vertex(a)
	mesh.set_color(second)
	mesh.add_vertex(b)
	mesh.set_color(third)
	mesh.add_vertex(c)

static func _allowed(terrain: Node3D, point: Vector3, margin: float, reserved: Callable) -> bool:
	if reserved.is_valid() and reserved.call(point, margin): return false
	var global_x: float = terrain._global_x(point.x)
	var global_z: float = terrain._global_z(point.z)
	var plan: RefCounted = terrain.coastal_plan
	if plan != null:
		return (absf(global_z - plan.road_z(global_x)) > 6.0 + margin
			and point.y - plan.water_height(global_z) > 0.4 + margin * 0.35)
	for center in terrain._town_centres(global_x):
		var dx = global_x - center
		if dx * dx + global_z * global_z < (48.0 + margin) * (48.0 + margin): return false
	return true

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

static func _box(size: Vector3) -> BoxMesh:
	var shape = BoxMesh.new()
	shape.size = size
	return shape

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
	# More candidates differentiate the wooded patches, but the cap keeps
	# the most populated chunk close to the existing rendering budget.
	var trees := 0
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
		var scale = height / nature_meshes[kind].get_aabb().size.y
		var margin := maxf(4.0, canopy_radii[kind] * scale) if primary else 4.0
		var p = Vector3(x, terrain.height_at(x, z), z)
		if (not coastal and absf(terrain._global_z(z)) < 14.0 + margin) or not _allowed(terrain, p, margin, reserved): continue
		transforms[kind].append(Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * scale), p))
		trees += 1
		if index % 4 == 0:
			var accent = 3 if index % 8 == 0 else 4
			var q = p + Vector3(2.4, 0.0, 1.8)
			q.y = terrain.height_at(q.x, q.z)
			if _allowed(terrain, q, 1.0, reserved):
				var desired_height = 0.45 if accent == 3 else 0.65
				var accent_scale = desired_height / nature_meshes[accent].get_aabb().size.y
				transforms[accent].append(Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * accent_scale), q))
		if trees == 65: break
	# Bias the taller grass toward meadows and let the woodland floor show
	# through between trees. The same distance culling applies to both meshes.
	for index in 260:
		var x = origin.x + random.randf_range(1.0, 127.0)
		var z = origin.y + random.randf_range(1.0, 127.0)
		var kind = 5 + random.randi_range(0, 1)
		var angle = random.randf_range(0.0, TAU)
		var scale = random.randf_range(0.38, 0.62)
		if not coastal and absf(terrain._global_z(z)) < 12.0: continue
		if primary:
			var woodland: float = terrain.woodland_at(x, z)
			if details.randf() > lerpf(1.0, 0.52, woodland): continue
			kind = 5 if details.randf() < lerpf(0.80, 0.25, woodland) else 6
			scale *= lerpf(1.55, 1.0, woodland)
		var p = Vector3(x, terrain.height_at(x, z), z)
		if not _allowed(terrain, p, 1.0, reserved): continue
		transforms[kind].append(Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * scale), p))
	return transforms

# Optional reservations exclude terrain-owned sites such as forts or their
# approach roads. All scenery here is cosmetic and leaves collision unchanged.
static func build(terrain: Node3D, chunk: Node3D, key: Vector2i, origin: Vector2, reserved: Callable = Callable(), fort_spurs: Array = []) -> void:
	_load_nature()
	var transforms := _placements(terrain, key, origin, reserved)
	var primary: bool = terrain.campaign_coast != null
	for kind in NATURE_FILES.size():
		var colours := _nature_colours(terrain, transforms[kind]) if primary else []
		var finish := regional_materials[kind] if primary else nature_materials[kind]
		_batch(chunk, "Nature_" + NATURE_FILES[kind].get_basename(), nature_meshes[kind], finish,
			transforms[kind], 80.0 if kind >= 5 else 0.0, colours)
	if primary:
		_build_wildflowers(terrain, chunk, key, origin, reserved)
	if terrain.coastal_plan == null:
		_build_boundaries(terrain, chunk, key, origin, reserved)
		_build_spurs(terrain, chunk, origin, reserved, fort_spurs)
		if terrain.district_attachment != null and terrain.campaign_coast != null:
			var details := _landscape_accents(terrain, key, origin, reserved)
			_batch(chunk, "LandscapeOutcrops", nature_meshes[3], outcrop_material, details.stones, 155.0, details.tints)
			_batch(chunk, "LandscapeReeds", reed_mesh, reed_material, details.reeds, 85.0)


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


static func _build_wildflowers(terrain: Node3D, chunk: Node3D, key: Vector2i, origin: Vector2, reserved: Callable) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = Generator.fnv("wildflowers|%s|%d|%d" % [terrain.seed,
		terrain.origin_chunk_x + key.x, terrain.origin_chunk_z + key.y])
	var transforms: Array[Transform3D] = []
	var colours: Array[Color] = []
	for i in 30:
		var x := origin.x + random.randf_range(2.0, 126.0)
		var z := origin.y + random.randf_range(2.0, 126.0)
		if i < 12 and terrain._global_z(origin.y) in [-128.0, 0.0]:
			var bank := -1.0 if terrain._global_z(origin.y) < 0.0 else 1.0
			z = bank * random.randf_range(8.3, 12.0) - float(terrain.origin_chunk_z) * 128.0
		if absf(terrain._global_z(z)) < 8.0: continue
		var ground := Vector3(x, terrain.height_at(x, z), z)
		if not _allowed(terrain, ground, 0.55, reserved): continue
		var region: int = terrain.region_index(x, z)
		var scale := random.randf_range(0.72, 1.40)
		var rotation := Basis(Vector3.UP, random.randf_range(0.0, TAU))
		transforms.append(Transform3D(rotation.scaled(Vector3.ONE * scale), ground))
		var flowers: Color = ValleyDressing.NATURE[region][1]
		colours.append(flowers.lerp(Color.WHITE, random.randf_range(0, 0.40)))
	_batch(chunk, "ValleyWildflowers", ValleyDressing.wildflowers_mesh(),
		ValleyDressing.wildflowers_material(), transforms, 66.0, colours)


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
			var rock_colour := Color("818c80").lerp(Color("bfb398"), random.randf())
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
				var base := nature_meshes[3].get_aabb().size
				rock.y -= minf(height * 0.20, 0.45)
				stones.append(Transform3D(Basis(Vector3.UP, bearing + random.randf_range(-0.28, 0.28)).scaled_local(size / base), rock))
				tints.append(rock_colour.lerp(Color("887e65"), random.randf_range(0.0, 0.3)))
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

static func _build_boundaries(terrain: Node3D, chunk: Node3D, key: Vector2i, origin: Vector2, reserved: Callable) -> void:
	# The road crosses the two rows containing z=0. Samples use exact global
	# chunk and section IDs so changing load order or origin does not alter them.
	var global_chunk_z: int = terrain.origin_chunk_z + key.y
	if global_chunk_z not in [-1, 0]: return
	var side = -1 if global_chunk_z == -1 else 1
	var global_chunk_x: int = terrain.origin_chunk_x + key.x
	var posts: Array = []
	var post_keys: Dictionary = {}
	var rails: Array = []
	var stones: Array = []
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
		else:
			for piece in 5:
				var draw = Generator.draw(terrain.seed, "campaign", "roadside-stone/%d/%d" % [side, global_section], piece)
				if draw % 100 < 26: continue
				var width = 0.38 + float((draw >> 8) % 26) / 100.0
				var height = 0.22 + float((draw >> 14) % 22) / 100.0
				var length = 0.40 + float((draw >> 20) % 22) / 100.0
				var rock_pos = p + Vector3((piece - 2) * SECTION_LENGTH / 5.0, 0, 0)
				rock_pos.y = terrain.height_at(rock_pos.x, rock_pos.z) + height / 2.0
				stones.append(Transform3D(Basis.from_scale(Vector3(length, height, width)), rock_pos))
	var stone = SphereMesh.new()
	stone.radius = 0.5
	stone.height = 1.0
	stone.radial_segments = 5
	stone.rings = 3
	_batch(chunk, "RoadsideFencePosts", _box(Vector3(0.16, 0.9, 0.16)), _material(Color("66543e")), posts)
	_batch(chunk, "RoadsideFenceRails", _box(Vector3(SECTION_LENGTH, 0.13, 0.12)), _material(Color("806b4d")), rails)
	_batch(chunk, "RoadsideStoneWall", stone, _material(Color("777c6c")), stones)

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
	_batch(chunk, "FortRoadsidePosts", _box(Vector3(0.16, 0.9, 0.16)), _material(Color("66543e")), posts)
	_batch(chunk, "FortRoadsideRails", _box(Vector3(0.12, 0.13, SECTION_LENGTH)), _material(Color("806b4d")), rails)
