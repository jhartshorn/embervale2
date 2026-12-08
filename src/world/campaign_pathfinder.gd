extends RefCounted

# A bounded, local four-neighbour search in the current floating-origin frame.
# It uses the actual streamed collision geometry rather than caching chunk
# coordinates, so the same helper works across seams and after rebases.
const CELL_SIZE = 1.5
const RADIUS = 0.38 # Enemy capsules have radius 0.35; retain a little clearance.
const MAX_STEP = 0.8
const SAMPLE_SPACING = 0.75
const WATER_TOLERANCE = 0.12
const DIRECTIONS = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const SIDE_PROBES = [Vector2(-RADIUS, 0.4), Vector2(0.0, 0.4), Vector2(RADIUS, 0.4), Vector2(0.0, 1.15)]

class CollisionProbe extends RefCounted:
	static var body_shape: CapsuleShape3D
	var space: PhysicsDirectSpaceState3D
	var terrain: Node3D
	var coastal_plan: RefCounted
	var uses_terrain_hazards := false
	var ray := PhysicsRayQueryParameters3D.new()
	var clearance := PhysicsShapeQueryParameters3D.new()

	func _init(physics_space: PhysicsDirectSpaceState3D, terrain_owner: Node3D) -> void:
		space = physics_space
		terrain = terrain_owner
		if is_instance_valid(terrain):
			uses_terrain_hazards = terrain.has_method("is_submerged")
			if not uses_terrain_hazards and "coastal_plan" in terrain:
				coastal_plan = terrain.coastal_plan
		if body_shape == null:
			body_shape = CapsuleShape3D.new()
			body_shape.radius = RADIUS
			body_shape.height = 1.35
		ray.collision_mask = 1
		clearance.collision_mask = 1
		clearance.shape = body_shape

	# Ground height, slope, clearance and coastal water use the physical
	# surface. A bridge deck can therefore be walkable above deep water.
	func ground_at(point: Vector3) -> Vector3:
		ray.from = point + Vector3.UP * 1.5
		ray.to = point - Vector3.UP * 2.0
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y < 0.71: return Vector3.INF
		var ground: Vector3 = hit.position
		if uses_terrain_hazards and (not terrain.is_playable(ground) or terrain.in_district_current(ground)
				or terrain.is_submerged(ground, WATER_TOLERANCE)):
			return Vector3.INF
		if coastal_plan != null and ground.y < coastal_plan.water_height(terrain._global_z(ground.z)) - WATER_TOLERANCE:
			return Vector3.INF
		clearance.transform = Transform3D(Basis.IDENTITY, ground + Vector3.UP * 0.90)
		if not space.intersect_shape(clearance, 1).is_empty(): return Vector3.INF
		return ground + Vector3.UP * 0.06

	# Offset rays account for the width and height of a walking body. Reuse an
	# endpoint only if its ray started at exactly the same height and position.
	func ground_step(from: Vector3, to: Vector3, last: Vector3, tested_endpoint: Vector3 = Vector3.INF) -> Vector3:
		if last == Vector3.INF: return Vector3.INF
		var horizontal := Vector2(to.x - from.x, to.z - from.z)
		var length := horizontal.length()
		var side := Vector3(-horizontal.y, 0, horizontal.x).normalized() if length > 0.001 else Vector3.RIGHT
		var count := maxi(1, ceili(length / SAMPLE_SPACING))
		for i in range(1, count + 1):
			var next := from.lerp(to, float(i) / float(count))
			next.y = last.y
			var grounded := to if next == tested_endpoint else ground_at(next)
			if grounded == Vector3.INF or absf(grounded.y - last.y) > MAX_STEP: return Vector3.INF
			for probe: Vector2 in SIDE_PROBES:
				var offset := side * probe.x
				var height := Vector3.UP * probe.y
				ray.from = last + offset + height
				ray.to = grounded + offset + height
				if not space.intersect_ray(ray).is_empty(): return Vector3.INF
			last = grounded
		return last

static func _space(actor: Node3D) -> PhysicsDirectSpaceState3D:
	if not is_instance_valid(actor) or not actor.is_inside_tree(): return null
	return actor.get_world_3d().direct_space_state

static func ground_at(actor: Node3D, position: Vector3, terrain: Node3D) -> Vector3:
	var space := _space(actor)
	if space == null: return Vector3.INF
	return CollisionProbe.new(space, terrain).ground_at(position)

static func segment_clear(actor: Node3D, from: Vector3, to: Vector3, terrain: Node3D) -> bool:
	return ground_step(actor, from, to, terrain) != Vector3.INF

static func ground_step(actor: Node3D, from: Vector3, to: Vector3, terrain: Node3D) -> Vector3:
	var space := _space(actor)
	if space == null: return Vector3.INF
	var probe := CollisionProbe.new(space, terrain)
	return probe.ground_step(from, to, probe.ground_at(from))

static func nearest_safe_point(actor: Node3D, position: Vector3, terrain: Node3D, radius: float = 6.0) -> Vector3:
	var space := _space(actor)
	if space == null: return Vector3.INF
	var probe := CollisionProbe.new(space, terrain)
	var point := probe.ground_at(position)
	if point != Vector3.INF: return point
	var rings = maxi(0, floori(radius / CELL_SIZE))
	for ring in range(1, rings + 1):
		for i in range(ring * 8):
			var angle = TAU * float(i) / float(ring * 8)
			var candidate = position + Vector3(cos(angle), 0, sin(angle)) * float(ring) * CELL_SIZE
			point = probe.ground_at(candidate)
			if point != Vector3.INF: return point
	return Vector3.INF

static func find_path(actor: Node3D, target: Vector3, terrain: Node3D, max_distance: float = 24.0, max_nodes: int = 256) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var space := _space(actor)
	if space == null or max_distance <= 0.0 or max_nodes <= 0: return result
	var probe := CollisionProbe.new(space, terrain)
	var start := probe.ground_at(actor.global_position)
	if start == Vector3.INF: return result
	var offset = Vector2(target.x - start.x, target.z - start.z)
	if offset.length() > max_distance:
		offset = offset.normalized() * max_distance
		target.x = start.x + offset.x
		target.z = start.z + offset.y
	var start_ground := probe.ground_at(start)
	var direct := probe.ground_step(start, target, start_ground)
	if direct != Vector3.INF:
		result.append(direct)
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
		var current: Vector2i = open.pop_at(best_index)
		if closed.has(current): continue
		closed[current] = true
		iterations += 1
		if current == goal:
			var cursor = current
			while cursor != Vector2i.ZERO:
				result.push_front(points[cursor])
				cursor = parents[cursor]
			# Join the true destination if the final grid cell has clear access.
			# A target against a wall can still be approached from the safe cell.
			var end: Vector3 = points[current]
			var arrival := probe.ground_step(end, target, end)
			if arrival != Vector3.INF and not end.is_equal_approx(arrival):
				result.append(arrival)
			return result
		var previous: Vector3 = points[current]
		var start_tested := current == Vector2i.ZERO
		var segment_start := start_ground if start_tested else Vector3.INF
		for direction in DIRECTIONS:
			var next: Vector2i = current + direction
			if closed.has(next) or costs.has(next): continue
			if Vector2(next).length() * CELL_SIZE > max_distance + CELL_SIZE: continue
			var sample = Vector3(start.x + next.x * CELL_SIZE, previous.y, start.z + next.y * CELL_SIZE)
			var ground := probe.ground_at(sample)
			if ground == Vector3.INF or absf(ground.y - previous.y) > MAX_STEP: continue
			if not start_tested:
				segment_start = probe.ground_at(previous)
				start_tested = true
			if probe.ground_step(previous, ground, segment_start, sample) == Vector3.INF: continue
			points[next] = ground
			costs[next] = float(costs[current]) + 1.0
			parents[next] = current
			open.append(next)
	return result
