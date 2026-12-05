extends RefCounted

# Building footprints are shared by terrain reservations, roads and the wagon route.
const Generator = preload("res://src/world/generator.gd")
const HOUSE_HALF = Vector2(6.0, 7.0)
const HOUSE_OFFSETS := {
	"inn": Vector3(0, 0, -8), "reeve": Vector3(0, 0, -5),
	"miller": Vector3(0, 0, -6), "recipient": Vector3(0, 0, -6),
}
const CART_CLEARANCE = 3.1
const ENDPOINT_CLEARANCE = 1.8
const CORNER_OFFSET = 0.05
const FRONTAGE_DEPTH = 3.4
const FRONTAGE_CLEARANCE = 0.8

static func house_center(manifest: Dictionary, id: String) -> Vector3:
	return Generator.position(manifest, id) + HOUSE_OFFSETS[id]

static func house_centers(manifest: Dictionary) -> Array[Vector3]:
	var centers: Array[Vector3] = [
		house_center(manifest, "inn"),
		house_center(manifest, "reeve"),
		house_center(manifest, "miller"),
		house_center(manifest, "recipient"),
	]
	var west := Vector3.ZERO
	var east := Vector3.ZERO
	if manifest.get("geography_recipe") == Generator.CAMPAIGN_GEOGRAPHY:
		west = _cottage_offset(manifest.seed, "west")
		east = _cottage_offset(manifest.seed, "east")
	for i in 4: centers.append(Vector3(94 + i * 11, 0, -68 - (i % 2) * 10) + east)
	for i in 3: centers.append(Vector3(-141 - i * 12, 0, -63 - i * 4) + west)
	return centers

static func _cottage_offset(seed: String, bank: String) -> Vector3:
	var roll := Generator.draw(seed, "campaign-sites", "cottages/" + bank)
	return Vector3(roll % 9 - 4, 0, (roll >> 8) % 11 - 5)

static func frontage_depth(door: Vector3, houses: Array[Vector3]) -> float:
	var depth := FRONTAGE_DEPTH
	for house in houses:
		var gap := house.z - HOUSE_HALF.y - door.z
		if gap > 0.0 and gap < FRONTAGE_DEPTH + ENDPOINT_CLEARANCE and absf(house.x - door.x) < HOUSE_HALF.x + ENDPOINT_CLEARANCE:
			# Centre the yard in the passage when a neighbour faces the door.
			depth = minf(depth, gap * 0.5)
	return depth

static func _crosses_box(a: Vector2, b: Vector2, center: Vector2, half: Vector2) -> bool:
	# Clip the segment to the open interior. Corner nodes lie slightly outside
	# these rectangles, allowing edges to follow a safe clearance boundary.
	var direction = b - a
	var t_min = 0.0
	var t_max = 1.0
	for axis in 2:
		var start = a[axis]
		var delta = direction[axis]
		var low = center[axis] - half[axis]
		var high = center[axis] + half[axis]
		if absf(delta) < 0.000001:
			if start <= low or start >= high: return false
		else:
			var t1 = (low - start) / delta
			var t2 = (high - start) / delta
			t_min = maxf(t_min, minf(t1, t2))
			t_max = minf(t_max, maxf(t1, t2))
			if t_min >= t_max: return false
	return t_max > 0.0 and t_min < 1.0

static func _visible(a: Vector2, b: Vector2, centers: Array[Vector3], halves: Array[Vector2]) -> bool:
	for i in centers.size():
		var c = centers[i]
		if _crosses_box(a, b, Vector2(c.x, c.z), halves[i]): return false
	return true

static func cart_route(manifest: Dictionary, start: Vector3, end: Vector3, clearance: float = CART_CLEARANCE) -> Array[Vector3]:
	var centers = house_centers(manifest)
	var a = Vector2(start.x, start.z)
	var b = Vector2(end.x, end.z)
	var halves: Array[Vector2] = []
	for c in centers:
		var half = HOUSE_HALF + Vector2.ONE * clearance
		var center = Vector2(c.x, c.z)
		if (absf(a.x - center.x) < half.x and absf(a.y - center.y) < half.y) or (absf(b.x - center.x) < half.x and absf(b.y - center.y) < half.y):
			half = HOUSE_HALF + Vector2.ONE * minf(clearance, ENDPOINT_CLEARANCE)
		halves.append(half)
	if _visible(a, b, centers, halves): return [start, end]
	# Visibility-graph shortest path about expanded building corners. Fixed
	# corner and tie order ensure the same manifest always gives the same path.
	var points: Array[Vector2] = [a, b]
	for n in centers.size():
		var center = centers[n]
		var half = halves[n]
		for x in [-1, 1]:
			for z in [-1, 1]: points.append(Vector2(center.x + x * (half.x + CORNER_OFFSET), center.z + z * (half.y + CORNER_OFFSET)))
	var costs: Array[float] = []
	var previous: Array[int] = []
	var visited: Array[bool] = []
	for i in points.size(): costs.append(INF); previous.append(-1); visited.append(false)
	costs[0] = 0.0
	for _step in points.size():
		var current = -1
		var best = INF
		for i in points.size():
			if not visited[i] and costs[i] < best:
				best = costs[i]; current = i
		if current == -1 or current == 1: break
		visited[current] = true
		for i in range(1, points.size()):
			if visited[i] or not _visible(points[current], points[i], centers, halves): continue
			var cost = best + points[current].distance_to(points[i])
			if cost < costs[i] - 0.00001: costs[i] = cost; previous[i] = current
	var route: Array[Vector3] = []
	var index = 1
	if previous[index] < 0:
		push_error("Could not route wagon around settlement buildings")
		return []
	while index >= 0:
		route.push_front(Vector3(points[index].x, 0, points[index].y))
		index = previous[index]
	route[0] = start
	route[route.size() - 1] = end
	return route

static func fane_path(manifest: Dictionary) -> Array[Vector3]:
	var bank := Generator.position(manifest, "footbridge") + Vector3.RIGHT * 20.0
	var fane := Generator.position(manifest, "fane")
	var approach := fane + Vector3(-16.0, 0.0, -10.0)
	var path := cart_route(manifest, bank, approach)
	path.append(fane + Vector3(0.0, 0.0, -10.0))
	path.append(fane + Vector3(0.0, 0.0, -6.0))
	return path


static func approach_path(manifest: Dictionary) -> Array[Vector3]:
	return cart_route(manifest, Generator.position(manifest, "cart_staging"), Generator.position(manifest, "cart_approach"))

static func cart_path(manifest: Dictionary, authority: String) -> Array[Vector3]:
	var approach = Generator.position(manifest, "cart_approach")
	var crossing = Generator.position(manifest, "causeway" if authority == "hold" and manifest.profile == 0 else "bridge")
	var anchors: Array[Vector3] = [approach, Vector3(-19, 0, crossing.z), Vector3(19, 0, crossing.z), Generator.position(manifest, "recipient") + Vector3(-6, 0, 3)]
	var path: Array[Vector3] = []
	for i in range(1, anchors.size()):
		var part = cart_route(manifest, anchors[i - 1], anchors[i])
		if part.is_empty(): return []
		if not path.is_empty(): part.remove_at(0)
		path.append_array(part)
	return path
