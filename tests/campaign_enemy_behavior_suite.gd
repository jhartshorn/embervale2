extends SceneTree

const Manager = preload("res://src/world/campaign_enemies.gd")
const Session = preload("res://src/game/campaign_session.gd")
const Pathfinder = preload("res://src/world/campaign_pathfinder.gd")

class DummyApp extends Node:
 var audio: Node
 var autosave_pending = false
 func playing() -> bool: return true
 func toast(_message: String) -> void: pass

class Player extends CharacterBody3D:
 var damage = 0
 func receive_damage(amount: int, _origin: Vector3) -> void: damage += amount

class DummyEnemy extends Node3D:
 var hp = 55
 var phase = "chase"
 var search_ticks = 60

class WaterPlan extends RefCounted:
 func water_height(_z: float) -> float: return 1.0

class WaterTerrain extends Node3D:
 var chunks: Dictionary = {}
 var origin_chunk_x = 0
 var origin_chunk_z = 0
 var coastal_plan = WaterPlan.new()
 func _global_z(z: float) -> float: return z

class Fixture extends Node3D:
 var app: Node
 var session: RefCounted
 var player: CharacterBody3D
 var terrain: Node3D
 var enemies: Array = []
 var spawn_checked = true
 var navigation_ready = false
 func visible_between(a: Vector3, b: Vector3) -> bool:
  return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()
 func _physics_process(_delta: float) -> void: session.advance()

var errors: Array[String] = []
func check(ok: bool, text: String) -> void:
 if not ok: errors.append(text)
func _initialize() -> void: call_deferred("run")
func frames(count: int) -> void:
 for i in count: await physics_frame
func solid(parent: Node, pos: Vector3, size: Vector3) -> void:
 var body = StaticBody3D.new()
 body.position = pos
 var shape = CollisionShape3D.new()
 var box = BoxShape3D.new()
 box.size = size
 shape.shape = box
 body.add_child(shape)
 parent.add_child(body)
func run() -> void:
 var app = DummyApp.new()
 root.add_child(app)
 var world = Fixture.new()
 world.app = app
 world.session = Session.new("12345678")
 root.add_child(world)
 solid(world, Vector3(0, -0.25, 0), Vector3(100, 0.5, 100))
 solid(world, Vector3(0, 1.0, -4), Vector3(12, 2, 0.5))
 var player = Player.new()
 player.position = Vector3(0, 0, -8)
 world.player = player
 world.add_child(player)
 var enemy = Manager.CampaignEnemy.new()
 enemy.world = world
 enemy.id = "enemy/0/0/0"
 enemy.position = Vector3(0, 0.1, 0)
 world.add_child(enemy)
 world.enemies.append(enemy)
 var start = enemy.global_position
 await frames(100)
 check(enemy.search_ticks == 0 and enemy.phase != "chase", "enemy detected player through a wall")
 check(enemy.global_position.distance_to(start) > 0.4, "enemy did not patrol")
 player.position = Vector3(0, 0, 8)
 await frames(6)
 check(enemy.search_ticks > 0 and enemy.phase == "chase", "enemy did not pursue visible player")
 player.position = Vector3(0, 0, -8)
 await frames(4)
 var remembered = enemy.search_ticks
 check(remembered > 0 and remembered < enemy.SEARCH_TICKS, "enemy did not remember last seen player")
 await frames(enemy.MAX_SEARCH_TICKS + 5)
 check(enemy.search_ticks == 0 and enemy.phase != "chase", "enemy did not end its bounded search")
 # A submerged surface must stop movement, but a bridge over it is usable.
 var terrain = WaterTerrain.new()
 world.terrain = terrain
 world.add_child(terrain)
 enemy.position = Vector3(20, 0.1, 20)
 await frames(2)
 check(not Pathfinder.segment_clear(enemy, enemy.global_position, enemy.global_position + Vector3.FORWARD, terrain), "enemy would step into deep water")
 solid(world, Vector3(20, 1.4, 18.95), Vector3(4, 0.2, 4))
 enemy.position = Vector3(20, 1.6, 19)
 await frames(2)
 check(Pathfinder.segment_clear(enemy, enemy.global_position, enemy.global_position + Vector3.FORWARD, terrain), "enemy cannot use a bridge above water")
 # An ongoing fight must not vanish when the home chunk streams out.
 player.position = enemy.position + Vector3(0, 0, 3)
 enemy.phase = "chase"
 enemy.search_ticks = 60
 var manager = Manager.new()
 manager.world = world
 world.add_child(manager)
 manager.active[enemy.id] = {"node": enemy, "key": Vector2i(5, 5)}
 manager._refresh_spawns()
 check(manager.active.has(enemy.id) and enemy in world.enemies, "pursuer disappeared when its home chunk unloaded")
 enemy.search_ticks = 0
 enemy.phase = "return"
 manager._refresh_spawns()
 check(not manager.active.has(enemy.id), "enemy remained after pursuit ended beyond its home chunk")
 # Even retained pursuers are bounded by the same active-actor cap.
 for index in 7:
  var actor = DummyEnemy.new()
  actor.position = player.position + Vector3(index + 1, 0, 0)
  world.add_child(actor)
  world.enemies.append(actor)
  manager.active["retained/%d" % index] = {"node": actor, "key": Vector2i(5, 5)}
 manager._refresh_spawns()
 check(manager.active.size() == Manager.MAX_ACTIVE and world.enemies.size() == Manager.MAX_ACTIVE, "retained pursuers exceeded the active cap")
 print("CAMPAIGN_ENEMY_BEHAVIOR ", JSON.stringify({"errors": errors}))
 world.queue_free()
 app.queue_free()
 await process_frame
 quit(0 if errors.is_empty() else 1)
