extends SceneTree

const Resident = preload("res://src/world/campaign_npcs.gd")
const Session = preload("res://src/game/campaign_session.gd")
const Pathfinder = preload("res://src/world/campaign_pathfinder.gd")

class TestWorld extends Node3D:
	var session = Session.new("01234567")
	var enemies: Array = []
	var player: Node3D

class TestTerrain extends Node3D:
	func height_at(_x: float, _z: float) -> float: return 0.0
	func region_index(_x: float, _z: float) -> int: return 0

var failures: Array[String] = []
var checks = 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition: failures.append(message)

func solid(parent: Node, where: Vector3, size: Vector3) -> StaticBody3D:
	var body = StaticBody3D.new()
	body.position = where
	var shape = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	return body

func resident(terrain: Node3D, home: Vector3, chunk: Node3D = null) -> Node3D:
	var npc = Resident.new()
	npc.terrain = terrain
	npc.home = home
	npc.model_name = "Ranger"
	npc.actor_title = "Villager"
	npc.greeting = "Good day."
	(terrain if chunk == null else chunk).add_child(npc)
	return npc

func run() -> void:
	var world = TestWorld.new()
	root.add_child(world)
	var terrain = TestTerrain.new()
	world.add_child(terrain)
	solid(terrain, Vector3(0, -0.5, 0), Vector3(50, 1, 50))
	solid(terrain, Vector3(0, 1, 0), Vector3(1, 2, 4))
	# An unloaded chunk may detach a resident between its spawn waits.
	var unloaded = resident(terrain, Vector3(-12, 0, 0))
	await process_frame
	await physics_frame
	terrain.remove_child(unloaded)
	unloaded.queue_free()
	for frame in 3: await physics_frame
	check(not is_instance_valid(unloaded), "rapid chunk unload safely cancels pending spawn")
	var npc = resident(terrain, Vector3(-4, 0, 0))
	# At tick zero the patrol starts three metres left and one metre north.
	# Place another resident's desired start inside a physical obstacle.
	solid(terrain, Vector3(-3, 1, 9), Vector3(2, 2, 2))
	var blocked_spawn = resident(terrain, Vector3(0, 0, 10))
	for frame in 5: await physics_frame
	npc.set_physics_process(false)
	blocked_spawn.set_physics_process(false)
	check(blocked_spawn.navigation_ready and blocked_spawn.visible, "blocked spawn is recovered")
	check(blocked_spawn.global_position.distance_to(Vector3(-3, 0, 9)) > 1.0, "resident is not placed inside a building")
	check(Pathfinder.segment_clear(blocked_spawn, blocked_spawn.global_position, blocked_spawn.global_position, terrain), "recovered spawn has full clearance")

	npc.global_position = Vector3(-4, 0.06, 0)
	npc.route.clear()
	npc.route_timer = 0.0
	var stayed_clear = true
	var furthest_z = 0.0
	for frame in 900:
		npc._follow_target(Vector3(4, 0, 0), 1.4, 1.0 / 60.0)
		furthest_z = maxf(furthest_z, absf(npc.position.z))
		if absf(npc.position.x) < 0.8 and absf(npc.position.z) < 2.3: stayed_clear = false
	check(npc.position.distance_to(Vector3(4, 0.06, 0)) < 0.8, "resident routes around a solid wall")
	check(stayed_clear and furthest_z > 2.3, "resident preserves body clearance while detouring")

	# A new obstacle after planning must invalidate the next step; the agent
	# can then recalculate instead of walking through the streamed obstacle.
	npc.global_position = Vector3(-4, 0.06, -8)
	npc.route.clear()
	npc.route_timer = 0.0
	npc._follow_target(Vector3(4, 0, -8), 1.4, 1.0 / 60.0)
	solid(terrain, Vector3(0, 1, -8), Vector3(1, 2, 4))
	for frame in 3: await physics_frame
	var crossed_new_wall = false
	for frame in 900:
		npc._follow_target(Vector3(4, 0, -8), 1.4, 1.0 / 60.0)
		if absf(npc.position.x) < 0.8 and absf(npc.position.z + 8) < 2.3: crossed_new_wall = true
	check(not crossed_new_wall, "new obstacles invalidate an existing route")
	check(npc.position.distance_to(Vector3(4, 0.06, -8)) < 0.8, "resident replans around a newly loaded obstacle")

	# Follow the actual collision surface rather than the terrain's base height.
	solid(terrain, Vector3(0, 1.9, 15), Vector3(10, 0.2, 10))
	for frame in 3: await physics_frame
	npc.home = Vector3(0, 0, 15)
	npc.global_position = Vector3(-2, 2.06, 15)
	npc.previous_position = npc.position
	npc.route.clear()
	npc.route_timer = 0.0
	var stayed_on_deck = true
	for frame in 60:
		world.session.data.tick += 1
		npc._update_position(1.0 / 60.0)
		if absf(npc.position.y - 2.06) > 0.05: stayed_on_deck = false
	check(stayed_on_deck, "resident follows raised collision ground")

	var chunk := Node3D.new()
	terrain.add_child(chunk)
	var shift := Vector3(128.0, 0.0, -128.0)
	var home := shift + Vector3(32.0, 0.0, 0.0)
	solid(chunk, home - Vector3.UP * 0.5, Vector3(16.0, 1.0, 16.0))
	var traveller := resident(terrain, home, chunk)
	for frame in 5: await physics_frame
	traveller.set_physics_process(false)
	check(traveller.navigation_ready, "resident stands on the chunk before rebase")
	var before: Vector3 = traveller.global_position
	var waypoint := before + Vector3.RIGHT
	traveller.route.clear()
	traveller.route.append(waypoint)
	traveller.route_target = waypoint
	chunk.position -= shift
	traveller.shift_origin(shift)
	check(traveller.global_position.is_equal_approx(before - shift)
		and traveller.route[0].is_equal_approx(waypoint - shift) and traveller.route_target.is_equal_approx(waypoint - shift),
		"resident and cached path follow the translated chunk")
	for frame in 3: await physics_frame
	traveller.position = home + Vector3(4.0, 0.06, 0.0)
	traveller.route.clear()
	traveller.route_timer = 0.0
	traveller._update_position(1.0 / 60.0)
	check(traveller.route_target.distance_to(home - shift) < 4.0 and not traveller.route.is_empty(),
		"resident can recalculate its patrol around the translated home")

	print("CAMPAIGN_NPC_PATH_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	world.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
