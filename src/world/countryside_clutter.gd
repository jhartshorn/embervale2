extends RefCounted

const Generator = preload("res://src/world/generator.gd")
const Deadwood = preload("res://src/world/clutter_deadwood.gd")
const Understory = preload("res://src/world/clutter_understory.gd")
const Wayside = preload("res://src/world/clutter_wayside.gd")
const Accents = preload("res://src/world/clutter_wayside_accents.gd")
const Rocks = preload("res://src/world/countryside_rocks.gd")
const PLOT_SIZE = 64.0
const ROAD_CLEARANCE = 7.0
enum Kind { DEADWOOD, UNDERSTORY, WAYSIDE, ROCK, VERGE_PLANT, USE_TRACE }

# Offsets are along and away from the road. Each stop has a different arrangement
# and can leave a slot empty when a bank, fence or existing plant is in the way.
const WAYSIDE_LAYOUTS = [
	[
		{"kind": Kind.VERGE_PLANT, "offset": Vector2(-0.7, 5.9), "size": Vector3.ONE, "backdrop": true},
		{"kind": Kind.USE_TRACE, "offset": Vector2(2.7, 0.25), "size": Vector3.ONE},
		{"kind": Kind.ROCK, "offset": Vector2(-2.7, 0.25), "size": Vector3(1.28, 0.88, 1.02)},
		{"kind": Kind.ROCK, "offset": Vector2(-3.8, 0.7), "size": Vector3(0.67, 0.39, 0.56)},
		{"kind": Kind.VERGE_PLANT, "offset": Vector2(-4.6, 0.20), "size": Vector3(1.2, 1.2, 1.2)},
		{"kind": Kind.VERGE_PLANT, "offset": Vector2(4.25, 0.8), "size": Vector3.ONE},
		{"kind": Kind.VERGE_PLANT, "offset": Vector2(1.7, 2.6), "size": Vector3.ONE},
	],
	[
		{"kind": Kind.VERGE_PLANT, "offset": Vector2(1.4, 5.7), "size": Vector3(1.20, 1.05, 1.10), "backdrop": true},
		{"kind": Kind.USE_TRACE, "offset": Vector2(-2.55, 0.1), "size": Vector3.ONE},
		{"kind": Kind.ROCK, "offset": Vector2(2.25, 0.55), "size": Vector3(1.18, 0.62, 0.74)},
		{"kind": Kind.ROCK, "offset": Vector2(3.45, -0.1), "size": Vector3(0.78, 0.43, 0.60)},
		{"kind": Kind.VERGE_PLANT, "offset": Vector2(4.5, 0.8), "size": Vector3(1.22, 1.1, 1.22)},
		{"kind": Kind.VERGE_PLANT, "offset": Vector2(-4.1, 0.75), "size": Vector3.ONE},
		{"kind": Kind.VERGE_PLANT, "offset": Vector2(0.15, 2.65), "size": Vector3.ONE},
	],
	[
		{"kind": Kind.VERGE_PLANT, "offset": Vector2(-2.0, 5.35), "size": Vector3(1.12, 1.12, 1.05), "backdrop": true},
		{"kind": Kind.USE_TRACE, "offset": Vector2(2.45, -0.12), "size": Vector3.ONE},
		{"kind": Kind.ROCK, "offset": Vector2(-2.6, 0.7), "size": Vector3(1.53, 1.07, 1.15)},
		{"kind": Kind.ROCK, "offset": Vector2(-3.75, -0.2), "size": Vector3(0.71, 0.42, 0.59)},
		{"kind": Kind.VERGE_PLANT, "offset": Vector2(-4.55, 1.0), "size": Vector3(1.25, 1.23, 1.25)},
		{"kind": Kind.VERGE_PLANT, "offset": Vector2(3.95, 0.35), "size": Vector3(1.15, 1.05, 1.15)},
		{"kind": Kind.VERGE_PLANT, "offset": Vector2(-0.2, 2.65), "size": Vector3.ONE},
	],
]

class Prop extends RefCounted:
	var kind: Kind
	var variant: int
	var model: Mesh
	var pose: Transform3D
	var radius: float
	var stop: Prop

	func hulls() -> Array[PackedVector3Array]:
		match kind:
			Kind.DEADWOOD: return Deadwood.hulls(variant)
			Kind.WAYSIDE: return Wayside.hulls(variant)
			Kind.ROCK: return [Rocks.hull_points(variant)]
		return []


static func plan(terrain: Node3D, key: Vector2i, origin: Vector2, allowed: Callable, trees: Array, rocks: Array,
		low_growth: Array = []) -> Array[Prop]:
	var chunk_id := Vector2i(int(terrain.origin_chunk_x), int(terrain.origin_chunk_z)) + key
	var random := RandomNumberGenerator.new()
	var placements: Array[Prop] = []
	var occupied: Array[Vector3] = []
	for kind: Array in trees:
		for tree: Transform3D in kind:
			occupied.append(Vector3(tree.origin.x, 0.72 * tree.basis.x.length(), tree.origin.z))
	for rock: Transform3D in rocks:
		var size := rock.basis.get_scale()
		occupied.append(Vector3(rock.origin.x, Vector2(size.x, size.z).length() * 0.46, rock.origin.z))
	var used := [0, 0, 0]
	var borders_highway := chunk_id.y in [-1, 0]
	for row in 2:
		for column in 2:
			var plot := chunk_id * 2 + Vector2i(column, row)
			random.seed = Generator.fnv("countryside-plot|%s|%d|%d" % [terrain.seed, plot.x, plot.y])
			var corner := origin + Vector2(column, row) * PLOT_SIZE
			var road_side := borders_highway and row == (1 if chunk_id.y == -1 else 0)
			_plan_nature(terrain, allowed, placements, occupied, used, corner, road_side, random)
	if borders_highway:
		var stops := _plan_wayside(terrain, allowed, placements, occupied, used, origin, chunk_id, random, low_growth)
		for stop in stops:
			var x := floori(terrain._global_x(stop.pose.origin.x) / PLOT_SIZE)
			random.seed = Generator.fnv("wayside-group|%s|%d|%d" % [terrain.seed, x, chunk_id.y])
			_group_stop(terrain, allowed, placements, occupied, origin, stop, random, low_growth)
	return placements


static func _plan_nature(terrain: Node3D, allowed: Callable, placements: Array[Prop], occupied: Array[Vector3],
		used: Array, corner: Vector2, road_side: bool, random: RandomNumberGenerator) -> void:
	var habitat_roll := random.randf()
	for attempt in 4:
		var point := corner + Vector2(random.randf_range(10.0, 54.0), random.randf_range(10.0, 54.0))
		if road_side and attempt < 2:
			var road_z := -float(terrain.origin_chunk_z) * PLOT_SIZE * 2.0
			var side := signf(terrain._global_z(corner.y + PLOT_SIZE * 0.5))
			point.y = road_z + side * random.randf_range(16.0, 24.0)
		var canopy: float = terrain.woodland_at(point.x, point.y)
		var wet := _is_bank(terrain, point)
		if not wet and habitat_roll > lerpf(0.24, 0.94, canopy): continue
		var timber := canopy > 0.46 and habitat_roll < 0.62 and not wet
		var kind := Kind.DEADWOOD if timber else Kind.UNDERSTORY
		var variant := _choose(Deadwood.VARIANT_COUNT, used[kind], random) if timber else _understory(wet, used[kind], random)
		var size := random.randf_range(0.87, 1.24)
		var turn := random.randf_range(0.0, TAU)
		var prop := _fit(terrain, allowed, placements, occupied, point, kind, variant, Vector3.ONE * size, turn)
		if prop == null: continue
		_accept(placements, used, prop)
		if timber:
			_add_companion(terrain, allowed, placements, occupied, used, prop, random)
		return


static func _is_bank(terrain: Node3D, point: Vector2) -> bool:
	if terrain.river_wetland_at(point.x, point.y) > 0.28: return true
	var coast: RefCounted = terrain.campaign_coast
	var world := Vector2(terrain._global_x(point.x), terrain._global_z(point.y))
	if coast.coast_weight(world.x, world.y) < 0.62: return false
	var local: Vector2 = world - coast.CENTER
	var shore: float = coast.plan.shore_z(local.x) - local.y
	var channel: float = absf(local.x - coast.plan.river_x(local.y)) - coast.plan.river_half_width(local.y)
	return (shore > 0.0 and shore < 19.0) or (channel > 0.0 and channel < 12.0)


static func _add_companion(terrain: Node3D, allowed: Callable, placements: Array[Prop], occupied: Array[Vector3],
		used: Array, timber: Prop, random: RandomNumberGenerator) -> void:
	var across := Vector2(timber.pose.basis.z.x, timber.pose.basis.z.z).normalized()
	var along := Vector2(across.y, -across.x)
	var origin := Vector2(timber.pose.origin.x, timber.pose.origin.z)
	var flank := 1.0 if random.randf() < 0.5 else -1.0
	var gap := timber.model.get_aabb().size.z * timber.pose.basis.z.length() * 0.5 + 0.97
	var variant := _understory(false, used[Kind.UNDERSTORY], random)
	for side: float in [flank, -flank]:
		var point := origin + across * gap * side + along * random.randf_range(-1.0, 1.0)
		var detail := _fit(terrain, allowed, placements, occupied, point, Kind.UNDERSTORY, variant,
			Vector3.ONE * random.randf_range(0.82, 1.16), random.randf_range(0.0, TAU), timber)
		if detail == null: continue
		_accept(placements, used, detail)
		return


static func _plan_wayside(terrain: Node3D, allowed: Callable, placements: Array[Prop], occupied: Array[Vector3],
		used: Array, origin: Vector2, chunk_id: Vector2i, random: RandomNumberGenerator, low_growth: Array) -> Array[Prop]:
	var stops: Array[Prop] = []
	var road_z := -float(terrain.origin_chunk_z) * PLOT_SIZE * 2.0
	var side := -1.0 if chunk_id.y == -1 else 1.0
	# Space the travellers' stops independently of the forest plots. A blocked
	# shoulder can move its stop farther along the run or leave it empty.
	for section in 2:
		var road_cell := chunk_id.x * 2 + section
		random.seed = Generator.fnv("wayside-stop|%s|%d|%d" % [terrain.seed, road_cell, chunk_id.y])
		if random.randf() > 0.62: continue
		var variant := _choose(Wayside.VARIANT_COUNT, used[Kind.WAYSIDE], random)
		var turn := (0.0 if side < 0.0 else PI) + random.randf_range(-0.40, 0.40)
		var size := random.randf_range(0.94, 1.12)
		var face_road := random.randf() < 0.70
		for attempt in 4:
			var x := origin.x + section * PLOT_SIZE + random.randf_range(8.0, 56.0)
			var near := (attempt % 2 == 0) == face_road
			var setback := random.randf_range(9.35, 10.75) if near else random.randf_range(15.3, 19.0)
			var z := road_z + side * setback
			var prop := _fit(terrain, allowed, placements, occupied, Vector2(x, z), Kind.WAYSIDE, variant, Vector3.ONE * size, turn)
			if prop == null or _grown_over(prop, low_growth): continue
			_accept(placements, used, prop)
			stops.append(prop)
			break
	return stops


static func _group_stop(terrain: Node3D, allowed: Callable, placements: Array[Prop], occupied: Array[Vector3],
		origin: Vector2, stop: Prop, random: RandomNumberGenerator, low_growth: Array) -> void:
	var point := Vector2(stop.pose.origin.x, stop.pose.origin.z)
	var along := Vector2(stop.pose.basis.x.x, stop.pose.basis.x.z).normalized()
	var outward := Vector2(along.y, -along.x)
	var mirror := -1.0 if random.randf() < 0.5 else 1.0
	var type_of_rock := random.randi_range(0, 1)
	var woodland: float = terrain.woodland_at(point.x, point.y)
	var region: int = terrain.region_index(point.x, point.y)
	var backdrop_variant := 6 if woodland > 0.62 or region < 2 else 7
	var first_plant := 4
	if woodland > 0.62:
		first_plant = 3
	elif region >= 2:
		first_plant = 5
	if random.randf() < 0.20: first_plant = random.randi_range(3, 5)
	var close_to_road := absf(terrain._global_z(point.y)) < 12.9
	var chunk_bounds := Rect2(origin, Vector2.ONE * PLOT_SIZE * 2.0)
	for slot: Dictionary in WAYSIDE_LAYOUTS[stop.variant]:
		var kind: Kind = slot.kind
		var offset: Vector2 = slot.offset
		var size: Vector3 = slot.size * random.randf_range(0.88, 1.20)
		var backdrop: bool = slot.get("backdrop", false)
		var variant := stop.variant
		match kind:
			Kind.ROCK:
				variant = type_of_rock
				type_of_rock = 1 - type_of_rock
			Kind.VERGE_PLANT:
				variant = backdrop_variant if backdrop else first_plant
				if not backdrop: first_plant = 3 + (first_plant - 2) % 3
		var heading := -along.angle() + random.randf_range(-0.62, 0.62)
		# Try the planned spot, then relax to the open shoulder or the other end.
		for attempt in (6 if backdrop else 4):
			var spread := mirror * (offset.x + random.randf_range(-0.28, 0.28))
			if attempt >= 2: spread *= -1.0
			var setback := offset.y + random.randf_range(-0.26, 0.26)
			if backdrop:
				setback += (0.75 * (attempt % 3)) - (1.45 if not close_to_road else 0.0)
				if attempt % 2 == 1: spread += mirror * 1.65
			elif close_to_road and kind == Kind.VERGE_PLANT and offset.y > 2.0:
				setback += 2.55 + 0.55 * (attempt % 2)
			elif attempt % 2 == 1:
				setback = random.randf_range(-0.5, 0.45)
				spread += signf(spread) * 0.66
			var landing := point + along * spread + outward * setback
			var prop := _fit(terrain, allowed, placements, occupied, landing, kind, variant, size, heading)
			if prop == null or not chunk_bounds.grow(-prop.radius).has_point(landing): continue
			if kind == Kind.USE_TRACE and _grown_over(prop, low_growth): continue
			prop.stop = stop
			placements.append(prop)
			break


static func _grown_over(prop: Prop, low_growth: Array) -> bool:
	var to_prop := prop.pose.affine_inverse()
	var bounds := prop.model.get_aabb()
	var footprint := Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z).grow(0.16)
	for batch: Array in low_growth:
		for cover: Transform3D in batch:
			var local := to_prop * cover.origin
			if footprint.has_point(Vector2(local.x, local.z)): return true
	return false


static func _fit(terrain: Node3D, allowed: Callable, placements: Array[Prop], occupied: Array[Vector3], point: Vector2,
		kind: Kind, variant: int, size: Vector3, heading: float, companion_to: Prop = null) -> Prop:
	var model: Mesh
	match kind:
		Kind.DEADWOOD: model = Deadwood.mesh(variant)
		Kind.UNDERSTORY: model = Understory.mesh(variant)
		Kind.WAYSIDE: model = Wayside.mesh(variant)
		Kind.ROCK: model = Rocks.mesh(variant)
		Kind.VERGE_PLANT, Kind.USE_TRACE: model = Accents.mesh(variant)
	var bounds := model.get_aabb()
	var half := Vector2(maxf(absf(bounds.position.x), absf(bounds.end.x)),
		maxf(absf(bounds.position.z), absf(bounds.end.z))) * Vector2(size.x, size.z)
	var radius := half.length() + 0.17
	var from_road := absf(terrain._global_z(point.y))
	if from_road < ROAD_CLEARANCE + radius: return null
	var heading_basis := Basis(Vector3.UP, heading)
	if kind in [Kind.WAYSIDE, Kind.ROCK, Kind.VERGE_PLANT, Kind.USE_TRACE]:
		# Some highway verges have rails or dry stone runs in this band.
		var reach := absf(heading_basis.x.z) * half.x + absf(heading_basis.z.z) * half.y
		if absf(from_road - 12.9) < 0.8 + reach: return null
	for hole in occupied:
		var clearance := radius * (0.82 if kind == Kind.VERGE_PLANT else 1.0) + hole.y
		if point.distance_squared_to(Vector2(hole.x, hole.z)) < clearance * clearance: return null
	for other in placements:
		if other == companion_to: continue
		var clearance := radius + other.radius
		if kind == Kind.VERGE_PLANT and other.kind in [Kind.ROCK, Kind.VERGE_PLANT]:
			# Leaves can brush a stone or another plant and keep the roots clear.
			clearance *= 0.74
		elif kind == Kind.ROCK and other.kind == Kind.ROCK:
			clearance *= 0.86
		if point.distance_squared_to(Vector2(other.pose.origin.x, other.pose.origin.z)) < clearance * clearance:
			return null
	var height: float = terrain.height_at(point.x, point.y)
	var ground := Vector3(point.x, height, point.y)
	if not allowed.call(ground, radius): return null
	var extent_x := heading_basis.x * half.x
	var extent_z := heading_basis.z * half.y
	var left := _height(terrain, ground - extent_x)
	var right := _height(terrain, ground + extent_x)
	var front := _height(terrain, ground - extent_z)
	var back := _height(terrain, ground + extent_z)
	var support_height := (left + right + front + back) * 0.25
	# Keep footprints grounded while following a bank or a gentle hillside.
	if absf(support_height - height) > 0.30: return null
	var up := (Vector3.UP - heading_basis.x * (right - left) / maxf(0.6, half.x * 2.0)
		- heading_basis.z * (back - front) / maxf(0.6, half.y * 2.0)).normalized()
	if up.y < (0.85 if kind in [Kind.UNDERSTORY, Kind.VERGE_PLANT] else 0.91): return null
	var axis := heading_basis.x.slide(up).normalized()
	ground.y = minf(height, support_height) - 0.035
	if kind == Kind.ROCK: ground.y -= size.y * 0.16
	var prop := Prop.new()
	prop.kind = kind
	prop.variant = variant
	prop.model = model
	prop.pose = Transform3D(Basis(axis, up, axis.cross(up)).scaled_local(size), ground)
	prop.radius = radius
	return prop


static func _height(terrain: Node3D, point: Vector3) -> float:
	return terrain.height_at(point.x, point.z)


static func _choose(count: int, used: int, random: RandomNumberGenerator) -> int:
	var start := random.randi_range(0, count - 1)
	for offset in count:
		var variant := (start + offset) % count
		if (used & (1 << variant)) == 0: return variant
	return start


static func _understory(wet: bool, used: int, random: RandomNumberGenerator) -> int:
	# The last variant is the water-edge palette. Keep it out of dry woods.
	if wet and (used & (1 << (Understory.VARIANT_COUNT - 1))) == 0:
		return Understory.VARIANT_COUNT - 1
	return _choose(Understory.VARIANT_COUNT - 1, used, random)


static func _accept(placements: Array[Prop], used: Array, prop: Prop) -> void:
	placements.append(prop)
	used[prop.kind] |= 1 << prop.variant
