extends RefCounted

const Generator = preload("res://src/world/generator.gd")
const ValleyRoutes = preload("res://src/world/valley_routes.gd")
const CHUNK_WIDTH := 128.0
const MAX_GROVES := 4
enum Profile { COPSE, THICKET, STONY_BANK }


class Group extends RefCounted:
	var centre: Vector2
	var heading: float
	var spread: Vector2
	var outward: Vector2
	var profile: Profile
	var seed: int


static var route_banks: Dictionary


static func groves(terrain: Node3D, key: Vector2i, origin: Vector2) -> Array[Group]:
	var column: int = terrain.origin_chunk_x + key.x
	var row: int = terrain.origin_chunk_z + key.y
	var result: Array[Group] = []
	var random := RandomNumberGenerator.new()
	var bounds := Rect2(origin, Vector2.ONE * CHUNK_WIDTH)
	if row in [-1, 0]:
		var side := -1.0 if row == -1 else 1.0
		var road_z := -float(terrain.origin_chunk_z) * CHUNK_WIDTH
		for section in MAX_GROVES:
			random.seed = Generator.fnv("highway-grove|%s|%d|%d|%d" % [terrain.seed, column, row, section])
			for attempt in 4:
				var offset := 22.0 + section * 42.0 + random.randf_range(-11.0, 11.0)
				var depth := random.randf_range(26.0, 46.0)
				if section == MAX_GROVES - 1:
					offset = random.randf_range(23.0, 105.0)
					depth = random.randf_range(56.0, 83.0)
				var centre := Vector2(origin.x + offset, road_z + side * depth)
				if _add_grove(terrain, bounds, centre, Vector2(0.0, side), result, random):
					break
	if result.size() < MAX_GROVES and terrain.samples.valley_routes != null:
		# The authored route index uses Vector2i keys. A far-travelled
		# checkpoint must never wrap back into those finite side roads.
		var route_key := Vector2i(column, row)
		if route_key.x != column or route_key.y != row: return result
		if route_banks.is_empty(): _index_route_banks()
		for bank: Array in route_banks.get(route_key, []):
			var world: Vector2 = bank[0]
			var outward: Vector2 = bank[1]
			random.seed = Generator.fnv("side-road-grove|%s|%d|%d" % [terrain.seed, roundi(world.x), roundi(world.y)])
			var centre := origin + world - Vector2(route_key) * CHUNK_WIDTH
			centre += outward.orthogonal() * random.randf_range(-6.0, 6.0)
			_add_grove(terrain, bounds, centre, outward, result, random)
			if result.size() >= MAX_GROVES: break
	return result


static func _add_grove(terrain: Node3D, bounds: Rect2, centre: Vector2, outward: Vector2,
		groups: Array[Group], random: RandomNumberGenerator) -> bool:
	if not bounds.grow(-9.0).has_point(centre): return false
	for existing in groups:
		if centre.distance_squared_to(existing.centre) < 20.0 * 20.0: return false
	var level: float = terrain.height_at(centre.x, centre.y)
	var ground := Vector3(centre.x, level, centre.y)
	if terrain._scenery_reserved(ground, 2.25): return false
	var world_x: float = terrain._global_x(centre.x)
	for town in terrain._town_centres(world_x):
		if Vector2(world_x - town, terrain._global_z(centre.y)).length_squared() < 53.0 * 53.0: return false
	var gradient := Vector2(
		terrain.height_at(centre.x + 3.0, centre.y) - terrain.height_at(centre.x - 3.0, centre.y),
		terrain.height_at(centre.x, centre.y + 3.0) - terrain.height_at(centre.x, centre.y - 3.0)) / 6.0
	var woodland: float = terrain.woodland_at(centre.x, centre.y)
	var region: int = terrain.region_index(centre.x, centre.y)
	var group := Group.new()
	group.centre = centre
	group.outward = outward
	group.heading = gradient.orthogonal().angle() if gradient.length_squared() > 0.028 else outward.orthogonal().angle()
	group.heading += random.randf_range(-0.58, 0.58)
	group.spread = Vector2(random.randf_range(8.5, 15.5), random.randf_range(5.5, 9.5))
	if woodland > 0.58:
		group.profile = Profile.COPSE
	elif region >= 2 or gradient.length_squared() > 0.16:
		group.profile = Profile.STONY_BANK
	else:
		group.profile = Profile.THICKET
	group.seed = random.randi()
	groups.append(group)
	return true


static func _index_route_banks() -> void:
	for road: Dictionary in ValleyRoutes.ROADS:
		var points: Array = road.points
		for index in range(1, points.size()):
			var from: Vector2 = points[index - 1]
			var to: Vector2 = points[index]
			if from.distance_squared_to(to) < 16.0 * 16.0: continue
			var tangent := (to - from).normalized()
			var outward := tangent.orthogonal() * (1.0 if index % 2 == 0 else -1.0)
			var centre := from.lerp(to, 0.47 + 0.17 * sin(index * 2.4))
			centre += outward * (18.0 if road.trail else 22.0)
			var key := Vector2i((centre / CHUNK_WIDTH).floor())
			if not route_banks.has(key): route_banks[key] = []
			route_banks[key].append([centre, outward])
