extends SceneTree
const Pathfinder = preload("res://src/world/campaign_pathfinder.gd")
const Terrain = preload("res://src/world/campaign_terrain.gd")
var failures: Array[String] = []
var timings = {}

class FixtureTerrain extends Node3D:
	var coastal_plan: Variant = null
	func _global_z(z: float) -> float: return z

class WaterPlan extends RefCounted:
	func water_height(_z: float) -> float: return 1.0

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	if not ok: failures.append(message)
func solid(parent: Node, at: Vector3, size: Vector3) -> StaticBody3D:
	var body = StaticBody3D.new()
	body.position = at
	var collision = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = size
	collision.shape = box
	body.add_child(collision)
	parent.add_child(body)
	return body
func timed_path(actor: Node3D, target: Vector3, terrain: Node3D) -> Array[Vector3]:
	var started = Time.get_ticks_usec()
	var result = Pathfinder.find_path(actor, target, terrain)
	timings[str(timings.size())] = float(Time.get_ticks_usec() - started) / 1000.0
	return result
func run() -> void:
	var world = Node3D.new()
	root.add_child(world)
	var terrain = FixtureTerrain.new()
	world.add_child(terrain)
	solid(world, Vector3(0, -0.25, 0), Vector3(80, 0.5, 80))
	var actor = Node3D.new()
	world.add_child(actor)
	actor.position = Vector3(-5, 0.06, 0)
	await physics_frame
	await physics_frame
	var direct = timed_path(actor, Vector3(5, 0.06, 0), terrain)
	check(direct.size() == 1, "direct route should have one waypoint")
	var wall = solid(world, Vector3(0, 1, 0), Vector3(0.6, 2, 8))
	await physics_frame
	await physics_frame
	check(not Pathfinder.segment_clear(actor, actor.global_position, Vector3(5, 0.06, 0), terrain), "wall blocks direct movement")
	var path = timed_path(actor, Vector3(5, 0.06, 0), terrain)
	check(not path.is_empty(), "route must go around a long wall")
	var last = actor.global_position
	for waypoint in path:
		check(Pathfinder.segment_clear(actor, last, waypoint, terrain), "every path segment must be clear")
		last = waypoint
	if not path.is_empty(): check(last.distance_to(Vector3(5, 0.06, 0)) < 1.5, "path reaches the goal")
	# A wall that extends beyond the bounded search must produce no unsafe
	# shortcut; callers keep the actor idle and can retry when geometry changes.
	wall.queue_free()
	var solid_wall = solid(world, Vector3(0, 1, 0), Vector3(0.6, 2, 80))
	await physics_frame
	await physics_frame
	var blocked = timed_path(actor, Vector3(5, 0.06, 0), terrain)
	check(blocked.is_empty(), "unreachable goal must not return a route through a wall")
	var safe = Pathfinder.nearest_safe_point(actor, Vector3(0, 0.06, 0), terrain, 4.5)
	check(safe != Vector3.INF and absf(safe.x) > 0.5, "blocked starting point finds nearby clear ground")
	solid_wall.queue_free()
	# A narrow gap cannot admit a body of this width.
	solid(world, Vector3(0, 1, -20.125), Vector3(0.6, 2, 39.75))
	solid(world, Vector3(0, 1, 20.125), Vector3(0.6, 2, 39.75))
	await physics_frame
	await physics_frame
	check(not Pathfinder.segment_clear(actor, actor.global_position, Vector3(5, 0.06, 0), terrain), "body does not squeeze through an undersized gap")
	terrain.coastal_plan = WaterPlan.new()
	check(Pathfinder.ground_at(actor, actor.global_position, terrain) == Vector3.INF, "submerged terrain is unsafe")
	solid(world, Vector3(-5, 1.4, 0), Vector3(3, 0.2, 3))
	await physics_frame
	await physics_frame
	check(Pathfinder.ground_at(actor, Vector3(-5, 1.5, 0), terrain) != Vector3.INF, "bridge deck above water is safe")
	world.queue_free()
	await process_frame
	var streamed = Terrain.new()
	root.add_child(streamed)
	var traveller = Node3D.new()
	root.add_child(traveller)
	traveller.position = Vector3(127, 0.06, 0)
	streamed.update_chunks(traveller.position)
	await physics_frame
	await physics_frame
	var across = Vector3(129, 0.06, 0)
	check(Pathfinder.segment_clear(traveller, traveller.position, across, streamed), "path follows connected physical ground across a loaded chunk seam")
	check(not Pathfinder.find_path(traveller, across, streamed).is_empty(), "loaded chunk seam produces route")
	streamed.update_chunks(Vector3(-256, 0, 0))
	await physics_frame
	await physics_frame
	check(not Pathfinder.segment_clear(traveller, traveller.position, across, streamed), "path invalidates when its ground chunk unloads")
	traveller.queue_free()
	streamed.queue_free()
	print("CAMPAIGN_PATHFINDER ", JSON.stringify({"failures": failures, "timings_ms_direct_wall_blocked": timings}))
	await process_frame
	quit(0 if failures.is_empty() else 1)
