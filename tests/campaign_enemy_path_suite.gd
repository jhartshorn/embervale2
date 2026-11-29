extends SceneTree

const Manager = preload("res://src/world/campaign_enemies.gd")
const Session = preload("res://src/game/campaign_session.gd")

class DummyApp extends Node:
 var audio: Node
 var autosave_pending = false
 func playing() -> bool: return true
 func toast(_message: String) -> void: pass

class DummyPlayer extends CharacterBody3D:
 var damage = 0
 func receive_damage(amount: int, _origin: Vector3) -> void: damage += amount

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

var failures: Array[String] = []
func check(ok: bool, label: String) -> void:
 if not ok: failures.append(label)
func _initialize() -> void: call_deferred("run")
func frames(count: int) -> void:
 for i in count: await physics_frame
func solid(parent: Node, pos: Vector3, size: Vector3) -> void:
 var body = StaticBody3D.new()
 body.position = pos
 var collider = CollisionShape3D.new()
 var box = BoxShape3D.new()
 box.size = size
 collider.shape = box
 body.add_child(collider)
 parent.add_child(body)

func run() -> void:
 var app = DummyApp.new()
 root.add_child(app)
 var world = Fixture.new()
 world.app = app
 world.session = Session.new("12345678")
 root.add_child(world)
 solid(world, Vector3(0, -0.25, 0), Vector3(80, 0.5, 80))
 # U open to the south: the remembered target is north behind three walls.
 solid(world, Vector3(0, 1, -4), Vector3(7, 2, 0.5))
 solid(world, Vector3(-3.5, 1, -1), Vector3(0.5, 2, 6))
 solid(world, Vector3(3.5, 1, -1), Vector3(0.5, 2, 6))
 var player = DummyPlayer.new()
 player.position = Vector3(0, 0.1, -7)
 world.player = player
 world.add_child(player)
 var enemy = Manager.CampaignEnemy.new()
 enemy.world = world
 enemy.id = "enemy/0/0/0"
 enemy.position = Vector3(0, 0.1, 0)
 world.add_child(enemy)
 world.enemies.append(enemy)
 await frames(3)
 enemy.last_seen = player.position
 enemy.search_ticks = enemy.SEARCH_TICKS
 enemy.phase = "chase"
 var max_x = 0.0
 for i in 660:
  await physics_frame
  max_x = maxf(max_x, absf(enemy.position.x))
 check(max_x > 3.8 and enemy.position.z < -4.5, "pursuer did not go around the U-shaped obstacle")
 # Moving a destination should trigger a later bounded replan.
 player.position = Vector3(8, 0.1, -7)
 enemy.last_seen = player.position
 enemy.search_ticks = enemy.SEARCH_TICKS
 enemy.search_elapsed = 0
 await frames(160)
 check(enemy.route_target != Vector3.INF and Vector2(enemy.route_target.x - player.position.x, enemy.route_target.z - player.position.z).length() < 2.1, "moving target did not update route")
 # An enclosed goal is unreachable. An enemy must not walk through its walls.
 var blocked = Vector3(18, 0.1, 0)
 solid(world, blocked + Vector3(-2, 1, 0), Vector3(0.5, 2, 4.5))
 solid(world, blocked + Vector3(2, 1, 0), Vector3(0.5, 2, 4.5))
 solid(world, blocked + Vector3(0, 1, -2), Vector3(4.5, 2, 0.5))
 solid(world, blocked + Vector3(0, 1, 2), Vector3(4.5, 2, 0.5))
 player.position = blocked
 enemy.position = Vector3(13.5, 0.1, 0)
 enemy.last_seen = blocked
 enemy.search_ticks = enemy.SEARCH_TICKS
 enemy.search_elapsed = 0
 enemy.route.clear()
 enemy.route_target = Vector3.INF
 enemy.replan_delay = 0
 await frames(210)
 check(enemy.position.x < 15.9 and enemy.position.distance_to(blocked) > 2.0, "enemy crossed the wall around an unreachable target")
 # Insert an obstacle after a direct route was already computed.
 enemy.position = Vector3(-18, 0.1, 10)
 player.position = Vector3(-7, 0.1, 10)
 enemy.last_seen = player.position
 enemy.search_ticks = enemy.SEARCH_TICKS
 enemy.search_elapsed = 0
 enemy.route.clear()
 enemy.route_target = Vector3.INF
 enemy.replan_delay = 0
 await frames(35)
 var had_route = not enemy.route.is_empty()
 solid(world, Vector3(-12, 1, 10), Vector3(0.6, 2, 5))
 var lateral = 0.0
 for i in 400:
  await physics_frame
  lateral = maxf(lateral, absf(enemy.position.z - 10.0))
 check(had_route and enemy.position.x > -11.0 and lateral > 2.6, "enemy did not replan around a newly blocked route")
 print("CAMPAIGN_ENEMY_PATH ", JSON.stringify({"failures": failures}))
 world.queue_free()
 app.queue_free()
 await process_frame
 quit(0 if failures.is_empty() else 1)
