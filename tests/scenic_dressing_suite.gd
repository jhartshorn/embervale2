extends SceneTree

const Scenery = preload("res://src/world/campaign_scenery.gd")

class Coast extends RefCounted:
	func coast_weight(x: float, z: float) -> float:
		return 1.0 if x > 122.0 and z > 146.0 else 0.0

class TerrainFixture extends Node3D:
	const CHUNK_SIZE = 128.0
	var seed = "00000001"
	var origin_chunk_x = 0
	var origin_chunk_z = 0
	var coastal_plan: RefCounted
	var campaign_coast = Coast.new()
	var district_attachment = RefCounted.new()

	func _global_x(x: float) -> float:
		return float(origin_chunk_x) * CHUNK_SIZE + x

	func _global_z(z: float) -> float:
		return float(origin_chunk_z) * CHUNK_SIZE + z

	func height_at(x: float, z: float) -> float:
		return 7.0 + sin(_global_x(x) * 0.02) + sin(_global_z(z) * 0.03)

	func woodland_at(_x: float, _z: float) -> float:
		return 0.65

	func region_index(_x: float, _z: float) -> int:
		return 0

	func _town_centres(_x: float) -> Array:
		return []

	func river_wetland_at(x: float, _z: float) -> float:
		return 1.0 - smoothstep(8.0, 21.0, absf(_global_x(x) - 63.0))

	func reserved(point: Vector3, margin: float) -> bool:
		return absf(_global_x(point.x) - 32.0) <= 8.0 + margin

var checks := 0
var failures: Array[String] = []

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		printerr("FAIL · " + label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	Scenery._load_nature()
	var terrain := TerrainFixture.new()
	var block := Vector2i(0, 1)
	var start := Vector2(block) * terrain.CHUNK_SIZE
	var sample := Scenery._landscape_accents(terrain, block, start, terrain.reserved)
	check(sample.stones.size() >= 3 and sample.stones.size() <= 24 and sample.stones.size() == sample.tints.size(),
		"seeded outcrops are clustered and bounded")
	check(sample.reeds.size() >= 4 and sample.reeds.size() <= Scenery.REED_BUDGET,
		"reed clumps have a separate visual budget")
	for stone: Transform3D in sample.stones:
		var point := stone.origin
		var radius := Vector2(stone.basis.x.length(), stone.basis.z.length()).length() * 0.55
		check(not terrain.reserved(point, radius) and terrain.river_wetland_at(point.x, point.z) <= 0.28,
			"outcrop extent respects reserved routes and wetland")
		check(point.x > start.x and point.x < start.x + 128.0 and point.z > start.y and point.z < start.y + 128.0,
			"outcrop piece stays within its global chunk")
	for reed: Transform3D in sample.reeds:
		check(not terrain.reserved(reed.origin, 0.5) and terrain.river_wetland_at(reed.origin.x, reed.origin.z) >= 0.35,
			"reed clump stays on an eligible bank")
	var repeated := Scenery._landscape_accents(terrain, block, start, terrain.reserved)
	check(repeated.stones == sample.stones and repeated.reeds == sample.reeds and repeated.tints == sample.tints,
		"repeated generation produces the same forms and tints")
	terrain.seed = "00000002"
	var varied := Scenery._landscape_accents(terrain, block, start, terrain.reserved)
	check(varied.stones != sample.stones and varied.reeds != sample.reeds,
		"another seed changes outcrops and reeds")
	terrain.seed = "00000001"
	terrain.origin_chunk_x = 1
	terrain.origin_chunk_z = -1
	var rebased := Scenery._landscape_accents(terrain, block - Vector2i(1, -1), start - Vector2(128.0, -128.0), terrain.reserved)
	check(rebased.stones.size() == sample.stones.size() and rebased.reeds.size() == sample.reeds.size()
		and rebased.tints == sample.tints, "floating-origin changes preserve counts and colour")
	for layer: String in ["stones", "reeds"]:
		for index in mini(rebased[layer].size(), sample[layer].size()):
			var original: Transform3D = sample[layer][index]
			var shifted: Transform3D = rebased[layer][index]
			shifted.origin += Vector3(128.0, 0.0, -128.0)
			check(shifted.is_equal_approx(original), "floating origin preserves world-space " + layer)
	terrain.origin_chunk_x = 0
	terrain.origin_chunk_z = 0
	terrain.district_attachment = null
	terrain.campaign_coast = null
	var legacy := Node3D.new()
	Scenery.build(terrain, legacy, block, start, terrain.reserved)
	check(legacy.get_node_or_null("LandscapeReeds") == null,
		"legacy terrain has no campaign river reeds")
	legacy.free()
	terrain.campaign_coast = Coast.new()
	terrain.district_attachment = RefCounted.new()
	var decorated := Node3D.new()
	root.add_child(decorated)
	Scenery.build(terrain, decorated, block, start, terrain.reserved)
	var reeds: MultiMeshInstance3D = decorated.get_node_or_null("LandscapeReeds")
	check(reeds != null and reeds.multimesh.mesh == Scenery.reed_mesh and reeds.multimesh.instance_count == sample.reeds.size(),
		"one batch draws the shared reed mesh")
	var expected: Array = Scenery._placements(terrain, block, start, terrain.reserved)[3].duplicate()
	expected.append_array(sample.stones)
	await solid_rocks(decorated, expected)
	decorated.free()
	terrain.free()
	print("SCENIC_DRESSING_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func solid_rocks(chunk: Node3D, expected: Array) -> void:
	var batches := chunk.find_children("CountrysideRocks*", "MultiMeshInstance3D", false, false)
	var visible := 0
	var instanced := batches.size() in [1, 2]
	for batch: MultiMeshInstance3D in batches:
		visible += batch.multimesh.instance_count
		instanced = instanced and batch.multimesh.use_colors and batch.get_child_count() == 0
	check(instanced and visible == expected.size(), "up to two colour-instanced batches draw all planned rocks")
	var rocks := chunk.get_node_or_null("RockObstacles") as StaticBody3D
	var bodies := chunk.find_children("*", "CollisionObject3D", true, false)
	check(rocks != null and bodies.size() == 1 and bodies[0] == rocks
		and rocks.collision_layer == 1 and rocks.collision_mask == 0,
		"the chunk uses one solid body for rocks and leaves reeds and foliage decorative")
	if rocks == null: return

	var owners := rocks.get_shape_owners()
	var matched := owners.size() == expected.size()
	var same_outline := matched
	var remaining := expected.duplicate()
	for owner: int in owners:
		var pose := rocks.shape_owner_get_transform(owner)
		matched = matched and rocks.shape_owner_get_shape_count(owner) == 1
		if rocks.shape_owner_get_shape_count(owner) != 1: continue
		var hull := rocks.shape_owner_get_shape(owner, 0) as ConvexPolygonShape3D
		matched = matched and hull != null
		var index := -1
		for i in remaining.size():
			var visual: Transform3D = remaining[i]
			if visual.origin.is_equal_approx(pose.origin) and visual.basis.orthonormalized().is_equal_approx(pose.basis):
				index = i
				break
		matched = matched and index >= 0
		if index < 0: continue
		var visual: Transform3D = remaining[index]
		var batch := chunk.get_node_or_null("CountrysideRocks%d" % (expected.find(visual) % 2)) as MultiMeshInstance3D
		same_outline = same_outline and hull_matches_mesh(hull, batch, visual.basis.get_scale())
		remaining.remove_at(index)
	check(matched and remaining.is_empty(), "each visual pose has a convex shape at the same origin and rotation")
	check(same_outline, "convex bounds follow both visual shapes at their individual boulder sizes")

	var edge := -INF
	var front := Transform3D.IDENTITY
	for pose: Transform3D in expected:
		var extent := (absf(pose.basis.x.z) + absf(pose.basis.z.z)) * 0.5
		if pose.origin.z + extent <= edge: continue
		edge = pose.origin.z + extent
		front = pose
	if not is_finite(edge): return
	var walker := CharacterBody3D.new()
	walker.collision_layer = 4
	walker.collision_mask = 1
	var body_shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.33
	capsule.height = 1.75
	body_shape.shape = capsule
	body_shape.position.y = 0.875
	walker.add_child(body_shape)
	root.add_child(walker)
	walker.position = Vector3(front.origin.x, front.origin.y + front.basis.y.length() * 0.10, edge + 2.0)
	await physics_frame
	await physics_frame
	var hit := walker.move_and_collide(Vector3.FORWARD * (walker.position.z - front.origin.z + 0.75))
	check(hit != null and hit.get_collider() == rocks and walker.position.z > front.origin.z,
		"a player-sized capsule stops at a boulder instead of walking through")
	walker.position = Vector3(front.origin.x - 2.0, walker.position.y, edge + 0.7)
	var clear := walker.move_and_collide(Vector3.RIGHT * 4.0)
	check(clear == null and walker.position.x >= front.origin.x + 1.9,
		"a player-sized capsule can move beside the rock group")
	walker.free()


func hull_matches_mesh(hull: ConvexPolygonShape3D, batch: MultiMeshInstance3D, size: Vector3) -> bool:
	if hull == null or hull.points.is_empty() or batch == null: return false
	var hull_bounds := AABB(hull.points[0], Vector3.ZERO)
	for point: Vector3 in hull.points: hull_bounds = hull_bounds.expand(point)
	var mesh_bounds := batch.multimesh.mesh.get_aabb()
	return hull_bounds.position.is_equal_approx(mesh_bounds.position * size) and hull_bounds.size.is_equal_approx(mesh_bounds.size * size)
