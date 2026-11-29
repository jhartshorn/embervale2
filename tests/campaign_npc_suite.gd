extends SceneTree

const Resident = preload("res://src/world/campaign_npcs.gd")
const Session = preload("res://src/game/campaign_session.gd")

class TestWorld extends Node3D:
	var session = Session.new("01234567")
	var enemies: Array = []
	var player: Node3D

class TestTerrain extends Node3D:
	func height_at(_x: float, _z: float) -> float: return 0.0
	func _ready() -> void:
		var body = StaticBody3D.new()
		body.position.y = -0.5
		var collision = CollisionShape3D.new()
		var box = BoxShape3D.new()
		box.size = Vector3(100, 1, 100)
		collision.shape = box
		body.add_child(collision)
		add_child(body)

class Threat extends Node3D:
	var hp = 10

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var failures: Array[String] = []
	var world = TestWorld.new()
	root.add_child(world)
	var terrain = TestTerrain.new()
	world.add_child(terrain)
	var npc = Resident.new()
	npc.terrain = terrain
	npc.home = Vector3(0, 0, 18)
	npc.actor_id = "test-resident"
	npc.actor_title = "Villager"
	npc.model_name = "Ranger"
	npc.greeting = "Good day."
	terrain.add_child(npc)
	for frame in 4: await physics_frame
	npc.set_physics_process(false)
	if not npc.navigation_ready: failures.append("resident failed to find grounded spawn")
	var saw_walk = false
	var saw_idle = false
	for tick in 1200:
		world.session.data.tick += 1
		npc._update_position(1.0 / 60.0)
		saw_walk = saw_walk or npc.animator.current_animation == "Walking_A"
		saw_idle = saw_idle or npc.animator.current_animation == "Idle_A"
		if absf(npc.position.x - npc.home.x) > 5.01 or absf(npc.position.z - npc.home.z) > 3.01:
			failures.append("patrol left the safe square")
			break
	if not saw_walk or not saw_idle: failures.append("patrol must include movement and pauses")
	var threat = Threat.new()
	world.add_child(threat)
	threat.position = npc.position + Vector3(1, 0, 0)
	world.enemies.append(threat)
	var previous = npc.position.distance_to(threat.position)
	for tick in 60:
		world.session.data.tick += 1
		npc._update_position(1.0 / 60.0)
	if npc.position.distance_to(threat.position) <= previous: failures.append("resident did not move away from threat")
	if not npc.interaction.get_meta("interaction").message.contains("danger"): failures.append("missing threat greeting")
	world.enemies.clear()
	npc._update_position(1.0 / 60.0)
	if npc.interaction.get_meta("interaction").message.contains("danger"): failures.append("danger greeting persisted after threat")
	var other = Resident.new()
	other.terrain = terrain
	other.home = npc.home
	other.actor_id = "other"
	other.actor_title = "Villager"
	other.model_name = "Ranger"
	other.greeting = "Good day."
	terrain.add_child(other)
	var third = Resident.new()
	third.terrain = terrain
	third.home = npc.home
	third.actor_id = "third"
	third.actor_title = "Villager"
	third.model_name = "Ranger"
	third.greeting = "Good day."
	terrain.add_child(third)
	for frame in 4: await physics_frame
	if other.position.distance_to(third.position) > 0.001: failures.append("saved clock did not reproduce patrol position")
	print("CAMPAIGN_NPCS ", JSON.stringify({"failures": failures}))
	world.queue_free()
	quit(0 if failures.is_empty() else 1)
