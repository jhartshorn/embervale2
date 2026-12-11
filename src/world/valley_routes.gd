extends RefCounted

const Generator = preload("res://src/world/generator.gd")

# World-space coordinates keep the roads, sites and signs fixed across seeds
# and floating origins. Each loop has two entrances from the King's Road.
const SITES = {
	"alderbrook": {"title": "Alderbrook", "kind": "hamlet", "position": Vector2(-132, -132), "activity": "dispatch"},
	"pinewatch": {"title": "Pinewatch Fort", "kind": "fort", "position": Vector2(48, -192), "activity": "dispatch"},
	"bracken_stones": {"title": "Bracken Stones", "kind": "ruin", "position": Vector2(-216, -242), "activity": "survey"},
	"millfield": {"title": "Millfield", "kind": "hamlet", "position": Vector2(216, 128), "activity": "dispatch"},
	"kilnward": {"title": "Kilnward Fort", "kind": "fort", "position": Vector2(284, 84), "activity": "dispatch"},
	"flint_kiln": {"title": "Flint Kiln", "kind": "ruin", "position": Vector2(315, 258),
		"activity": "cache", "loot_profile": "wilderness"},
	"dunridge": {"title": "Dunridge", "kind": "hamlet", "position": Vector2(1212, 124),
		"activity": "cache", "loot_profile": "settlement", "supply_box": true},
	"lantern_hold": {"title": "Lantern Hold", "kind": "fort", "position": Vector2(1316, 116), "activity": "dispatch"},
	"moorcross": {"title": "Moorcross", "kind": "hamlet", "position": Vector2(1448, 174), "activity": "dispatch"},
	"bell_cairn": {"title": "Bell Cairn", "kind": "ruin", "position": Vector2(1436, 284), "activity": "survey"},
}

const BRACKEN_IRON_PATH = [
	Vector2(-170, -132), Vector2(-196, -157), Vector2(-209, -201), Vector2(-217, -232),
	SITES.bracken_stones.position,
]
const BRACKEN_RIDGE_PATH = [
	Vector2(-160, -132), Vector2(-161, -156), Vector2(-171, -180), Vector2(-188, -207),
	Vector2(-210, -232), SITES.bracken_stones.position,
]
const BRACKEN_CLUES = {
	"iron_tally": {"position": BRACKEN_IRON_PATH[2], "path": BRACKEN_IRON_PATH, "title": "Iron tally",
		"hint": "Take the signed trail northwest. Look for an iron tally where the path bends."},
	"pine_tag": {"position": BRACKEN_RIDGE_PATH[2], "path": BRACKEN_RIDGE_PATH, "title": "Pine tag",
		"hint": "Take the ridge trail north from Alderbrook. Look for a pine tag at the first turn west."},
}
const BRACKEN_FALLBACK := "signed_trail"
const BRACKEN_SPARE := Vector2(-216, -250)

const ROADS = [
	{"trail": false, "points": [Vector2(-152, 0), Vector2(-152, -40), Vector2(-170, -88),
		Vector2(-170, -132), SITES.alderbrook.position, Vector2(-94, -132), Vector2(-34, -156),
		Vector2(48, -148), Vector2(116, -156), Vector2(202, -144), Vector2(270, -112),
		Vector2(304, -68), Vector2(304, 0)]},
	{"trail": false, "points": [Vector2(48, -148), SITES.pinewatch.position]},
	{"trail": true, "points": [Vector2(-170, -132), Vector2(-196, -157), Vector2(-209, -201), SITES.bracken_stones.position]},
	{"trail": true, "points": BRACKEN_RIDGE_PATH},
	{"trail": false, "points": [Vector2(124, 0), Vector2(124, 48), Vector2(144, 92), Vector2(176, 128),
		SITES.millfield.position, Vector2(284, 128), Vector2(328, 108), Vector2(328, 0)]},
	{"trail": false, "points": [Vector2(284, 128), SITES.kilnward.position]},
	{"trail": true, "points": [Vector2(284, 128), Vector2(278, 164), Vector2(296, 220), SITES.flint_kiln.position]},
	{"trail": false, "points": [Vector2(1136, 0), Vector2(1142, 24), Vector2(1172, 60), Vector2(1172, 104),
		Vector2(1180, 124), SITES.dunridge.position, Vector2(1252, 124), Vector2(1284, 152), Vector2(1316, 168),
		Vector2(1360, 174), SITES.moorcross.position, Vector2(1492, 174), Vector2(1536, 128),
		Vector2(1564, 64), Vector2(1576, 0)]},
	{"trail": false, "points": [Vector2(1316, 168), SITES.lantern_hold.position]},
	{"trail": true, "points": [Vector2(1492, 174), Vector2(1492, 218), Vector2(1456, 248), SITES.bell_cairn.position]},
]

const WAYPOSTS = {
	Vector2(-144, -9): [Vector3.FORWARD], # Alderbrook
	Vector2(312, -8): [Vector3.FORWARD], # Pinewatch Fort
	Vector2(-161, -142): [Vector3(-1, 0, -1)], # Bracken Stones
	Vector2(-154, -137): [Vector3.FORWARD], # Ridge trail
	Vector2(56, -141): [Vector3.FORWARD], # Pinewatch Fort
	Vector2(132, 8): [Vector3.BACK], # Millfield
	Vector2(320, 8): [Vector3.BACK], # Kilnward Fort
	Vector2(292, 136): [Vector3.FORWARD, Vector3.BACK], # Kilnward Fort and Flint Kiln
	Vector2(1128, 8): [Vector3.BACK], # Dunridge
	Vector2(1584, 8): [Vector3(-1, 0, 1)], # Moorcross
	Vector2(1325, 176): [Vector3.FORWARD], # Lantern Hold
	Vector2(1499, 181): [Vector3.BACK], # Bell Cairn
}

const SITE_RADII = {"hamlet": 26.0, "fort": 20.0, "ruin": 13.0}
const ROAD_RADIUS = 6.0
const TRAIL_RADIUS = 3.5
const ROAD_SHOULDER = 9.0
const TRAIL_SHOULDER = 6.0
const ROAD_BLEND = 18.0
const SITE_BLEND = 22.0
const PAD_HEIGHT = 4.8
const CELL_SIZE = 64.0

var _segments: Dictionary = {}
var _sites: Dictionary = {}


func _init() -> void:
	for road: Dictionary in ROADS:
		var points: Array = road.points
		for index in range(1, points.size()):
			var a: Vector2 = points[index - 1]
			var b: Vector2 = points[index]
			var radius := TRAIL_RADIUS if road.trail else ROAD_RADIUS
			var reach := radius + ROAD_BLEND
			_index(_segments, [a, b, radius, road.trail], Rect2(a.min(b), (a - b).abs()).grow(reach))
	for site: Dictionary in SITES.values():
		var position: Vector2 = site.position
		var radius: float = SITE_RADII[site.kind]
		_index(_sites, [position, radius, site.kind != "ruin"], Rect2(position, Vector2.ZERO).grow(radius + SITE_BLEND))


static func bracken_approach(seed: String, usable: Callable) -> String:
	var keys := BRACKEN_CLUES.keys()
	var preferred: String = keys[Generator.draw(seed, "valley-bracken-v1", "approach") % keys.size()]
	return preferred if usable.call(BRACKEN_CLUES[preferred].path) else BRACKEN_FALLBACK


static func dry_approach(points: Array, height_at: Callable, water_at: Callable) -> bool:
	for index in range(1, points.size()):
		var start: Vector2 = points[index - 1]
		var finish: Vector2 = points[index]
		var steps := maxi(1, ceili(start.distance_to(finish) / 4.0))
		var limit := start.distance_to(finish) / steps * 0.5
		var previous: float = height_at.call(start.x, start.y)
		var shoulder := start.direction_to(finish).orthogonal() * 1.6
		for step in steps + 1:
			var point := start.lerp(finish, float(step) / steps)
			for offset in [Vector2.ZERO, shoulder, -shoulder]:
				var sample: Vector2 = point + offset
				if height_at.call(sample.x, sample.y) <= water_at.call(sample.x, sample.y) + 0.3:
					return false
			var height: float = height_at.call(point.x, point.y)
			if not is_finite(height) or absf(height - previous) > limit:
				return false
			previous = height
	return true


func _index(index: Dictionary, record: Array, bounds: Rect2) -> void:
	var first := _cell(bounds.position)
	var last := _cell(bounds.end)
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var cell := Vector2i(x, z)
			if not index.has(cell): index[cell] = []
			index[cell].append(record)


func ground_weight(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var cell := _cell(point)
	var weight := 1.0
	for site: Array in _sites.get(cell, []):
		var gap := point.distance_to(site[0]) - float(site[1])
		if gap <= 0.0: return 0.0
		weight = minf(weight, smoothstep(0.0, SITE_BLEND, gap))
	for segment: Array in _segments.get(cell, []):
		var gap := sqrt(_segment_distance_squared(point, segment)) - float(segment[2])
		if gap <= 0.0: return 0.0
		weight = minf(weight, smoothstep(0.0, ROAD_BLEND, gap))
	return weight


func ground_height(z: float) -> float:
	return PAD_HEIGHT * smoothstep(10.0, 60.0, absf(z))


func road_weight(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var weight := 0.0
	for segment: Array in _segments.get(_cell(point), []):
		var trail: bool = segment[3]
		var shoulder := TRAIL_SHOULDER if trail else ROAD_SHOULDER
		var distance := sqrt(_segment_distance_squared(point, segment))
		var stain := 1.0 - smoothstep(float(segment[2]) - 1.0, shoulder, distance)
		weight = maxf(weight, stain * 0.72 if trail else stain)
		if weight >= 1.0: return 1.0
	return weight


func is_reserved(x: float, z: float, margin: float = 0.0) -> bool:
	var point := Vector2(x, z)
	var cell := _cell(point)
	for site: Array in _sites.get(cell, []):
		if point.distance_squared_to(site[0]) <= (float(site[1]) + margin) ** 2: return true
	for segment: Array in _segments.get(cell, []):
		if _segment_distance_squared(point, segment) <= (float(segment[2]) + margin + 1.0) ** 2: return true
	return false


func is_sheltered(x: float, z: float, margin: float = 0.0) -> bool:
	var point := Vector2(x, z)
	for site: Array in _sites.get(_cell(point), []):
		if site[2] and point.distance_squared_to(site[0]) <= (float(site[1]) + margin) ** 2: return true
	return false


# Ruins remain exposed to ordinary enemies. Do not stage an intercept at
# a survey, cache or beacon where the player needs a quiet moment to save.
func near_ruin(x: float, z: float) -> bool:
	var point := Vector2(x, z)
	for site: Array in _sites.get(_cell(point), []):
		if not site[2] and point.distance_squared_to(site[0]) <= (float(site[1]) + 10.0) ** 2: return true
	return false


func is_road(x: float, z: float, margin: float = 0.0) -> bool:
	var point := Vector2(x, z)
	for segment: Array in _segments.get(_cell(point), []):
		if not segment[3] and _segment_distance_squared(point, segment) <= (ROAD_RADIUS + margin) ** 2: return true
	return false


# Look through a bend instead of extrapolating the traveller's last step
# into the trees. A turn away from the road keeps its original heading.
func road_heading(start: Vector2, direction: Vector2, ahead: float) -> Vector2:
	if not is_road(start.x, start.y): return direction
	var best := direction
	var nearest := ROAD_RADIUS * ROAD_RADIUS
	for road: Dictionary in ROADS:
		if road.trail: continue
		var path: Array = road.points
		for index in range(1, path.size()):
			var a: Vector2 = path[index - 1]
			var b: Vector2 = path[index]
			var along := a.direction_to(b).dot(direction)
			if absf(along) < 0.65: continue
			var point := Geometry2D.get_closest_point_to_segment(start, a, b)
			var gap := start.distance_squared_to(point)
			if gap >= nearest: continue
			var next := index if along > 0.0 else index - 1
			var remaining := ahead
			while next >= 0 and next < path.size() and remaining > 0.0:
				var step := point.move_toward(path[next], remaining)
				remaining -= point.distance_to(step)
				point = step
				next += 1 if along > 0.0 else -1
			if point.distance_to(start) < ahead * 0.6: continue
			nearest = gap
			best = start.direction_to(point)
	return best


static func _segment_distance_squared(point: Vector2, segment: Array) -> float:
	return point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1]))


static func _cell(point: Vector2) -> Vector2i:
	return Vector2i((point / CELL_SIZE).floor())
