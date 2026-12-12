extends RefCounted

# A road shares a node with another road where their surveyed points meet.
# Paths are directed back from the quest destination, so movement only needs
# a nearby segment and a short walk along the already-computed route.
const CELL_SIZE := 96.0
const JOIN_DISTANCE := 2.8
const MAX_CORNER_CUT := 1.10
const LOOKAHEAD := 21.0
const SNAP := 16.0

var points := PackedVector2Array()
var _ids := {}
var _neighbours: Array[Dictionary] = []
var _segments: Array[Vector2i] = []
var _cells := {}
var _destinations := {}


func _init(paths: Array[PackedVector2Array]) -> void:
	for path in paths:
		if path.is_empty(): continue
		var previous := _point_id(path[0])
		for index in range(1, path.size()):
			var current := _point_id(path[index])
			if previous != current: _connect_segment(previous, current)
			previous = current


func route_to(destination: Vector2) -> Dictionary:
	var target: int = _ids.get(_key(destination), -1)
	if target < 0: return {}
	if _destinations.has(target): return _destinations[target]
	var distance := PackedFloat32Array()
	var towards := PackedInt32Array()
	distance.resize(points.size())
	distance.fill(INF)
	towards.resize(points.size())
	towards.fill(-1)
	# Expanding a min-heap from the destination visits each junction in cost order.
	var queue: Array[Vector2] = []
	distance[target] = 0.0
	_push(queue, Vector2(0, target))
	while not queue.is_empty():
		var entry := _pop(queue)
		var id := int(entry.y)
		if entry.x > distance[id] + 0.005: continue
		for next: int in _neighbours[id]:
			var cost := entry.x + float(_neighbours[id][next])
			if cost + 0.005 >= distance[next]: continue
			distance[next] = cost
			towards[next] = id
			_push(queue, Vector2(cost, next))
	var result := {"distance": distance, "towards": towards, "target": target}
	_destinations[target] = result
	return result


func guidance(from: Vector2, destination: Vector2) -> Dictionary:
	var route := route_to(destination)
	if route.is_empty() or _segments.is_empty(): return {}
	var best := _nearest_segment(from, route.distance)
	if best.is_empty(): return {}
	var point: Vector2 = best.point
	var from_a: float = point.distance_to(points[best.edge.x]) + route.distance[best.edge.x]
	var from_b: float = point.distance_to(points[best.edge.y]) + route.distance[best.edge.y]
	var node: int = best.edge.x if from_a < from_b else best.edge.y
	var length := minf(from_a, from_b) + sqrt(float(best.error))
	if best.error < JOIN_DISTANCE * JOIN_DISTANCE:
		point = _ahead(point, node, route.towards)
	return {"point": point, "distance": length}


func distance_between(from: Vector2, destination: Vector2) -> float:
	var route := route_to(destination)
	var id: int = _ids.get(_key(from), -1)
	return route.distance[id] if id >= 0 and not route.is_empty() else INF


# Trace the next stretch by heading, including bends on the mountain road.
# At forks patrols take the straightest exit. They cannot see the quest marker.
func patrol_path(from: Vector2, heading: Vector2, length: float) -> PackedVector2Array:
	var point := from
	var node := -1
	var nearest := 7.0 * 7.0
	var cell := _cell(from)
	for row in range(-1, 2):
		for column in range(-1, 2):
			for edge: Vector2i in _cells.get(cell + Vector2i(column, row), []):
				var projection := Geometry2D.get_closest_point_to_segment(from, points[edge.x], points[edge.y])
				var gap := from.distance_squared_to(projection)
				if gap >= nearest: continue
				var alignment := points[edge.x].direction_to(points[edge.y]).dot(heading)
				if absf(alignment) < 0.65: continue
				nearest = gap
				point = projection
				node = edge.y if alignment > 0 else edge.x
	var result := PackedVector2Array([point])
	while node >= 0 and length > 0.0:
		var step := point.distance_to(points[node])
		if step > 0.01:
			heading = point.direction_to(points[node])
			point = points[node]
			result.append(point)
			length -= step
		var best := 0.25
		var next := -1
		for other: int in _neighbours[node]:
			var dot := heading.dot(point.direction_to(points[other]))
			if dot > best:
				best = dot
				next = other
		node = next
	if length > 0.0: result.append(point + heading * length)
	return result


func _nearest_segment(from: Vector2, distance: PackedFloat32Array) -> Dictionary:
	var cell := _cell(from)
	var result := {}
	var error := INF
	for row in range(-1, 2):
		for column in range(-1, 2):
			for edge: Vector2i in _cells.get(cell + Vector2i(column, row), []):
				if is_inf(distance[edge.x]): continue
				var on_road := Geometry2D.get_closest_point_to_segment(from, points[edge.x], points[edge.y])
				var gap := on_road.distance_squared_to(from)
				if gap >= error: continue
				error = gap
				result = {"edge": edge, "error": gap, "point": on_road}
	if error < CELL_SIZE * CELL_SIZE: return result
	# Exploration can take the player farther than the adjacent road cells.
	for edge in _segments:
		if is_inf(distance[edge.x]): continue
		var on_road := Geometry2D.get_closest_point_to_segment(from, points[edge.x], points[edge.y])
		var gap := on_road.distance_squared_to(from)
		if gap >= error: continue
		error = gap
		result = {"edge": edge, "error": gap, "point": on_road}
	return result


func _ahead(start: Vector2, node: int, towards: PackedInt32Array) -> Vector2:
	var point := start
	var remaining := LOOKAHEAD
	var corners := PackedVector2Array()
	while node >= 0:
		var step := points[node] - point
		var distance := step.length()
		var candidate := point.move_toward(points[node], remaining)
		# A long chord through the next two bends can leave a mountain shelf
		# even when each individual road segment is wide and gently graded.
		for corner in corners:
			var projected := Geometry2D.get_closest_point_to_segment(corner, start, candidate)
			if corner.distance_squared_to(projected) > MAX_CORNER_CUT * MAX_CORNER_CUT:
				return point
		if distance >= remaining: return candidate
		remaining -= distance
		point = points[node]
		corners.append(point)
		node = towards[node]
	return point


func _point_id(point: Vector2) -> int:
	var key := _key(point)
	if _ids.has(key): return _ids[key]
	var id := points.size()
	_ids[key] = id
	points.append(point)
	_neighbours.append({})
	return id


func _connect_segment(a: int, b: int) -> void:
	if _neighbours[a].has(b): return
	var length := points[a].distance_to(points[b])
	_neighbours[a][b] = length
	_neighbours[b][a] = length
	var edge := Vector2i(a, b)
	_segments.append(edge)
	var first := _cell(points[a].min(points[b]))
	var last := _cell(points[a].max(points[b]))
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var key := Vector2i(x, y)
			if not _cells.has(key): _cells[key] = []
			_cells[key].append(edge)


func _key(point: Vector2) -> Vector2i:
	return Vector2i(roundi(point.x * SNAP), roundi(point.y * SNAP))


func _cell(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.y / CELL_SIZE))


func _push(queue: Array[Vector2], item: Vector2) -> void:
	var index := queue.size()
	queue.append(item)
	while index > 0:
		var parent := (index - 1) / 2
		if queue[parent].x <= item.x: break
		queue[index] = queue[parent]
		index = parent
	queue[index] = item


func _pop(queue: Array[Vector2]) -> Vector2:
	var result := queue[0]
	var last: Vector2 = queue.pop_back()
	if queue.is_empty(): return result
	var index := 0
	var child := 1
	while child < queue.size():
		if child + 1 < queue.size() and queue[child + 1].x < queue[child].x: child += 1
		if queue[child].x >= last.x: break
		queue[index] = queue[child]
		index = child
		child = index * 2 + 1
	queue[index] = last
	return result
