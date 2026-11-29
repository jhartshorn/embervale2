extends RefCounted

# A bounded, local four-neighbour search in the current floating-origin frame.
# It uses the actual streamed collision geometry rather than caching chunk
# coordinates, so the same helper works across seams and after rebases.
const CELL_SIZE = 1.5
const RADIUS = 0.38 # Enemy capsules have radius 0.35; retain a little clearance.
const MAX_STEP = 0.8
const SAMPLE_SPACING = 0.75
const DIRECTIONS = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
static var body_shape: CapsuleShape3D

static func _space(actor: Node3D) -> PhysicsDirectSpaceState3D:
	if not is_instance_valid(actor) or not actor.is_inside_tree(): return null
	return actor.get_world_3d().direct_space_state

# Ground height, walkable slope, full body clearance, and coastal water all
# use the same physical surface. This recognises bridge decks over water.
static func _ground(actor: Node3D, point: Vector3, terrain: Node3D) -> Vector3:
	var space = _space(actor)
	if space == null: return Vector3.INF
	var ray = PhysicsRayQueryParameters3D.create(point + Vector3.UP * 1.5, point - Vector3.UP * 2.0, 1)
	var hit = space.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < 0.71: return Vector3.INF
	var ground: Vector3 = hit.position
	if is_instance_valid(terrain) and "coastal_plan" in terrain and terrain.coastal_plan != null:
		if ground.y < terrain.coastal_plan.water_height(terrain._global_z(ground.z)) - 0.12: return Vector3.INF
	if body_shape == null:
		body_shape = CapsuleShape3D.new()
		body_shape.radius = RADIUS
		body_shape.height = 1.35
	var query = PhysicsShapeQueryParameters3D.new()
	query.shape = body_shape
	query.transform = Transform3D(Basis.IDENTITY, ground + Vector3.UP * 0.90)
	query.collision_mask = 1
	if not space.intersect_shape(query, 1).is_empty(): return Vector3.INF
	return ground + Vector3.UP * 0.06

static func ground_at(actor: Node3D, position: Vector3, terrain: Node3D) -> Vector3:
	return _ground(actor, position, terrain)

# The segment test never treats unloaded terrain, walls, sharp drops or deep
# water as walkable. Offset rays account for actor width as well as its centre.
static func segment_clear(actor: Node3D, from: Vector3, to: Vector3, terrain: Node3D) -> bool:
	var space = _space(actor)
	if space == null: return false
	var horizontal = Vector2(to.x - from.x, to.z - from.z)
	var length = horizontal.length()
	var side = Vector3(-horizontal.y, 0, horizontal.x).normalized() if length > 0.001 else Vector3.RIGHT
	var last = _ground(actor, from, terrain)
	if last == Vector3.INF: return false
	var count = maxi(1, ceili(length / SAMPLE_SPACING))
	for i in range(1, count + 1):
		var next = from.lerp(to, float(i) / float(count))
		next.y = last.y
		var grounded = _ground(actor, next, terrain)
		if grounded == Vector3.INF or absf(grounded.y - last.y) > MAX_STEP: return false
		for probe in [[-RADIUS, 0.4], [0.0, 0.4], [RADIUS, 0.4], [0.0, 1.15]]:
			var a = last + side * float(probe[0]) + Vector3.UP * float(probe[1])
			var b = grounded + side * float(probe[0]) + Vector3.UP * float(probe[1])
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty(): return false
		last = grounded
	return true

static func nearest_safe_point(actor: Node3D, position: Vector3, terrain: Node3D, radius: float = 6.0) -> Vector3:
	var point = _ground(actor, position, terrain)
	if point != Vector3.INF: return point
	var rings = maxi(0, floori(radius / CELL_SIZE))
	for ring in range(1, rings + 1):
		for i in range(ring * 8):
			var angle = TAU * float(i) / float(ring * 8)
			var candidate = position + Vector3(cos(angle), 0, sin(angle)) * float(ring) * CELL_SIZE
			point = _ground(actor, candidate, terrain)
			if point != Vector3.INF: return point
	return Vector3.INF

static func find_path(actor: Node3D, target: Vector3, terrain: Node3D, max_distance: float = 24.0, max_nodes: int = 256) -> Array[Vector3]:
	var result: Array[Vector3] = []
	if _space(actor) == null or max_distance <= 0.0 or max_nodes <= 0: return result
	var start = _ground(actor, actor.global_position, terrain)
	if start == Vector3.INF: return result
	var offset = Vector2(target.x - start.x, target.z - start.z)
	if offset.length() > max_distance:
		offset = offset.normalized() * max_distance
		target.x = start.x + offset.x
		target.z = start.z + offset.y
	if segment_clear(actor, start, target, terrain):
		result.append(target)
		return result
	var goal = Vector2i(roundi(offset.x / CELL_SIZE), roundi(offset.y / CELL_SIZE))
	var open: Array[Vector2i] = [Vector2i.ZERO]
	var costs = {Vector2i.ZERO: 0.0}
	var parents: Dictionary = {}
	var points = {Vector2i.ZERO: start}
	var closed: Dictionary = {}
	var iterations = 0
	while not open.is_empty() and iterations < max_nodes:
		var best_index = 0
		var best_score = INF
		for i in open.size():
			var p: Vector2i = open[i]
			var h = absf(float(goal.x - p.x)) + absf(float(goal.y - p.y))
			var score = float(costs[p]) + h
			if score < best_score:
				best_score = score
				best_index = i
		var current = open.pop_at(best_index)
		if closed.has(current): continue
		closed[current] = true
		iterations += 1
		if current == goal:
			var cursor = current
			while cursor != Vector2i.ZERO:
				result.push_front(points[cursor])
				cursor = parents[cursor]
			# The final cell is already a valid body-sized arrival position.
			return result
		for direction in DIRECTIONS:
			var next: Vector2i = current + direction
			if closed.has(next) or costs.has(next): continue
			if Vector2(next).length() * CELL_SIZE > max_distance + CELL_SIZE: continue
			var previous: Vector3 = points[current]
			var sample = Vector3(start.x + next.x * CELL_SIZE, previous.y, start.z + next.y * CELL_SIZE)
			var ground = _ground(actor, sample, terrain)
			if ground == Vector3.INF or absf(ground.y - previous.y) > MAX_STEP: continue
			if not segment_clear(actor, previous, ground, terrain): continue
			points[next] = ground
			costs[next] = float(costs[current]) + 1.0
			parents[next] = current
			open.append(next)
	return result
