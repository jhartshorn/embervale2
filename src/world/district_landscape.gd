extends RefCounted

# Site recipes use local metres. Their campaign placement stays on the same
# four-metre sample grid as the rest of the world.
const OFFSET = Vector2(656.0, -384.0)
# Historical district bounds, also the extent of the original river profile.
const CORE = Vector2(220.0, 180.0)
const SOUTH_GATE = Vector2(-106.0, 180.0)
const HIGHWAY_CONNECTION = Vector2(550.0, -4.0)
const BRANCH_COLOUR = Color("897b60")
const Generator = preload("res://src/world/generator.gd")
const HushWorld = preload("res://src/world/hush_world.gd")
const River = preload("res://src/world/river.gd")
const CELL_SIZE = 32.0
const FLAT_PAD = 6.0
const BLEND = 30.0

var offset := OFFSET
var river_profile: Dictionary = {}
var valley: RefCounted

var _connection: PackedVector2Array
# The site builder records its footprints before workers sample them.
var _reservations: Dictionary = {}


func _init(manifest: Dictionary = {}) -> void:
	offset = offset_for(manifest)
	_connection = connection_points(manifest)
	if not manifest.is_empty():
		river_profile = River.create(manifest)
		var Valley = load("res://src/world/river_valley.gd")
		valley = Valley.new(manifest.seed, river_profile, offset)


static func offset_for(manifest: Dictionary) -> Vector2:
	if manifest.get("geography_recipe") != Generator.CAMPAIGN_GEOGRAPHY: return OFFSET
	var seed: String = manifest.seed
	var x := Generator.draw(seed, "campaign-sites", "district/x") % 33 - 16
	var z := Generator.draw(seed, "campaign-sites", "district/z") % 15 - 7
	return OFFSET + Vector2(x, z) * 4.0


static func connection_points(manifest: Dictionary) -> PackedVector2Array:
	var origin := offset_for(manifest)
	var north := origin + Vector2(SOUTH_GATE.x, -26.0)
	var south := HIGHWAY_CONNECTION
	var points := PackedVector2Array()
	if not manifest.is_empty():
		var inn := Generator.position(manifest, "inn")
		var yard := origin + Vector2(inn.x, inn.z + 7.0)
		if yard.distance_squared_to(north) > 0.01: points.append(yard)
	points.append(north)
	if north.x != south.x: points.append_array(PackedVector2Array([Vector2(north.x, -144.0), Vector2(south.x, -72.0)]))
	points.append(south)
	return points


func world_position(point: Vector3) -> Vector3:
	return point + Vector3(offset.x, 0.0, offset.y)


func district_position(point: Vector3) -> Vector3:
	return point - Vector3(offset.x, 0.0, offset.y)


func prepare(world: Node3D) -> void:
	_reservations.clear()
	var manifest: Dictionary = world.session.manifest
	for house: Vector3 in world.settlement_houses:
		_reserve_box(house, Vector2(7.0, 8.0))
	for yard: Dictionary in world.settlement_yards:
		_reserve_box(yard.center, Vector2(yard.radius_x, yard.radius_z))
	for id in manifest.positions:
		_reserve_point(Generator.position(manifest, id), 5.0)
	for id in ["bridge", "causeway", "footbridge"]:
		_reserve_box(Generator.position(manifest, id), Vector2(24.0, 7.0))
	for anchor_set in [
		["recipient", HushWorld.MERE_ANCHORS], ["fane", HushWorld.FANE_ANCHORS],
		["inn", HushWorld.INN_ANCHORS], ["reeve", HushWorld.MARKET_ANCHORS],
	]:
		var base := Generator.position(manifest, anchor_set[0])
		for anchor: Vector2 in anchor_set[1].values():
			_reserve_point(base + Vector3(anchor.x, 0.0, anchor.y), 4.0)
	# The market arcade and village square enclose several interactables.
	_reserve_box(Generator.position(manifest, "reeve") + Vector3(-9, 0, 13), Vector2(13.0, 12.0))
	_reserve_box(Generator.position(manifest, "recipient") + Vector3(-7, 0, 1), Vector2(13.0, 10.0))
	_reserve_box(Generator.position(manifest, "fane"), Vector2(8.0, 8.0))
	_reserve_box(world.FORT_CENTER, Vector2.ONE * world.FORT_HALF)
	for tower: Vector3 in [world.WEST_WATCHTOWER, world.EAST_WATCHTOWER]:
		_reserve_box(tower + Vector3(0, 0, 2.25), Vector2(3.5, 5.75))
	for fixture: Vector3 in [
		Vector3(44, 0, 49), Vector3(84, 0, 62), Vector3(94, 0, -25),
		Generator.position(manifest, "inn") + Vector3(38, 0, 11),
	]:
		_reserve_point(fixture, 6.0)
	for road: Dictionary in world.road_paths:
		var points: PackedVector3Array = road.points
		# The overlay's seeded bends stay within 1.3 m of each segment.
		_reserve_segment(_point(points[0]), _point(points[-1]), float(road.width) * 0.5 + float(road.verge) + 1.3)
	for item: Dictionary in world.roadside_details:
		_reserve_point(item.position, float(item.length) * 0.5 + 1.0)


func ground_weight(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var clearance := minf(_site_clearance(point), _branch_distance(point) - 3.0)
	return smoothstep(0.0, BLEND, clearance - FLAT_PAD)


func site_reserved(x: float, z: float, margin: float) -> bool:
	return _site_clearance(Vector2(x, z)) <= FLAT_PAD + margin


func scenery_reserved(x: float, z: float, margin: float) -> bool:
	return site_reserved(x, z, margin) or branch_distance(x, z) <= 9.0 + margin


func branch_stain(x: float, z: float) -> float:
	return 1.0 - smoothstep(4.0, 10.0, _branch_distance(Vector2(x, z)))


func branch_distance(x: float, z: float) -> float:
	return _branch_distance(Vector2(x, z))


func _branch_distance(point: Vector2) -> float:
	# Early out for remote chunks, while keeping the widening at the highway.
	if point.x < offset.x - 146.0 and point.x < HIGHWAY_CONNECTION.x - 40.0: return INF
	if point.x > offset.x - 66.0 and point.x > HIGHWAY_CONNECTION.x + 40.0: return INF
	if point.y < offset.y - 66.0 or point.y > 36.0: return INF
	var nearest := INF
	for index in range(1, _connection.size()):
		var closest := Geometry2D.get_closest_point_to_segment(point, _connection[index - 1], _connection[index])
		nearest = minf(nearest, point.distance_squared_to(closest))
	return sqrt(nearest)


func _site_clearance(point: Vector2) -> float:
	var cell := Vector2i(floori(point.x / CELL_SIZE), floori(point.y / CELL_SIZE))
	var nearest := INF
	for record: Array in _reservations.get(cell, []):
		var a: Vector2 = record[0]
		var b: Vector2 = record[1]
		var radius: float = record[2]
		var gap: float
		if radius < 0.0:
			var sides := ((point - a).abs() - b).max(Vector2.ZERO)
			gap = sides.length()
		elif a == b:
			gap = point.distance_to(a) - radius
		else:
			gap = point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b)) - radius
		nearest = minf(nearest, gap)
		if nearest <= 0.0: return nearest
	return nearest


func _reserve_box(center: Vector3, half: Vector2) -> void:
	var point := _point(center)
	_record([point, half, -1.0], Rect2(point - half, half * 2.0))


func _reserve_point(position: Vector3, radius: float) -> void:
	var point := _point(position)
	_reserve_segment(point, point, radius)


func _reserve_segment(a: Vector2, b: Vector2, radius: float) -> void:
	_record([a, b, radius], Rect2(a.min(b), (a - b).abs()).grow(radius))


func _record(shape: Array, bounds: Rect2) -> void:
	var reach := bounds.grow(FLAT_PAD + BLEND)
	for x in range(floori(reach.position.x / CELL_SIZE), floori(reach.end.x / CELL_SIZE) + 1):
		for z in range(floori(reach.position.y / CELL_SIZE), floori(reach.end.y / CELL_SIZE) + 1):
			var cell := Vector2i(x, z)
			if not _reservations.has(cell): _reservations[cell] = []
			_reservations[cell].append(shape)


func _point(position: Vector3) -> Vector2:
	return offset + Vector2(position.x, position.z)
