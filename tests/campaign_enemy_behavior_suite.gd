extends SceneTree

const Manager = preload("res://src/world/campaign_enemies.gd")
const District = preload("res://src/world/district_encounters.gd")
const Night = preload("res://src/game/night_encounters.gd")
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

class DistrictRules extends Node:
 var shelter = false
 func protected(_position: Vector3) -> bool: return shelter
 func sheltered(_position: Vector3) -> bool: return shelter

class Fixture extends Node3D:
 var app: Node
 var session: RefCounted
 var player: CharacterBody3D
 var terrain: Node3D
 var district_encounters: Node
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
func solid(parent: Node, pos: Vector3, size: Vector3) -> StaticBody3D:
 var body = StaticBody3D.new()
 body.position = pos
 var shape = CollisionShape3D.new()
 var box = BoxShape3D.new()
 box.size = size
 shape.shape = box
 body.add_child(shape)
 parent.add_child(body)
 return body

func check_roaming_profiles(app: Node, district: bool) -> void:
 var label := "district" if district else "campaign"
 var world := Fixture.new()
 if district: world.position = Vector3(178, 0, -24)
 world.app = app
 world.session = Session.new("12345678")
 world.district_encounters = DistrictRules.new()
 world.add_child(world.district_encounters)
 var player := Player.new()
 player.position = Vector3(0, 0.1, 36)
 world.player = player
 world.add_child(player)
 root.add_child(world)
 solid(world, Vector3(0, -0.25, 0), Vector3(100, 0.5, 100))
 var actors: Array[CharacterBody3D] = []
 for kind: String in ["skirmisher", "charger"]:
  var actor: CharacterBody3D = District.Patrol.new() if district else Manager.CampaignEnemy.new()
  actor.world = world
  actor.id = "enemy/0/0/%d" % actors.size()
  actor.kind = kind
  actor.position = Vector3(-2 if actors.is_empty() else 2, 0.1, 0)
  if district: actor.nocturnal = true
  else: actor.roaming = true
  world.add_child(actor)
  if district: actor.home = actor.global_position
  world.enemies.append(actor)
  actors.append(actor)
 var skirmisher := actors[0]
 var charger := actors[1]
 var start_skirmisher: Vector3 = skirmisher.global_position
 var start_charger: Vector3 = charger.global_position
 await frames(110)
 check(skirmisher.phase != "chase" and charger.phase != "chase"
  and flat_distance(skirmisher.global_position, start_skirmisher) > 0.3
  and flat_distance(charger.global_position, start_charger) > 0.3,
  label + " mobs do not notice a distant player and continue wandering")
 var skirmisher_patrol := flat_distance(skirmisher.velocity, Vector3.ZERO)
 var charger_patrol := flat_distance(charger.velocity, Vector3.ZERO)

 # Same clear distance between both configured detection radii, then remove the wall.
 var wall := solid(world, Vector3(0, 1, 6), Vector3(14, 2, 0.5))
 player.position = Vector3(0, 0.1, 13)
 await frames(5)
 check(skirmisher.phase != "chase" and charger.phase != "chase", label + " mobs cannot detect through a wall")
 wall.queue_free()
 await frames(6)
 var towards_player: Vector3 = (player.position - skirmisher.position).normalized()
 check(skirmisher.phase == "chase" and skirmisher.velocity.dot(towards_player) > 3.2 and charger.phase != "chase",
  label + " skirmisher spots the player from farther away and pursues immediately")
 var post: Vector3 = skirmisher.home
 skirmisher.home = skirmisher.global_position - Vector3.BACK * 45.0
 skirmisher.chase_origin = Vector3.INF
 var ahead := skirmisher.global_position + Vector3.BACK * 8.0
 check(skirmisher._can_notice_player(8.0, ahead), label + " spots a traveller after a sweep far from home")
 skirmisher.chase_origin = world.to_local(skirmisher.home)
 check(not skirmisher._can_notice_player(8.0, ahead)
  and skirmisher._can_notice_player(2.0, skirmisher.global_position + Vector3.BACK * 2.0),
  label + " lets a fleeing player escape without abandoning a close fight")
 skirmisher.home = post
 player.position = Vector3(0, 0.1, 8)
 var before_skirmisher := flat_distance(skirmisher.position, player.position)
 var before_charger := flat_distance(charger.position, player.position)
 await frames(12)
 var skirmisher_chase := flat_distance(skirmisher.velocity, Vector3.ZERO)
 var charger_chase := flat_distance(charger.velocity, Vector3.ZERO)
 check(skirmisher.phase == "chase" and charger.phase == "chase" and skirmisher_chase > charger_chase + 0.7
  and skirmisher_chase > skirmisher_patrol + 1.0 and charger_chase > charger_patrol + 1.0
  and flat_distance(skirmisher.position, player.position) < before_skirmisher - 0.2
  and flat_distance(charger.position, player.position) < before_charger - 0.2,
  label + " mobs rush faster than they patrol and the skirmisher outruns the charger")
 check(skirmisher.animator.current_animation == "Running_A" and charger.animator.current_animation == "Running_A",
  label + " plays the running animation for both pursuing archetypes")

 var last_sighting := player.global_position
 wall = solid(world, Vector3(0, 1, 6), Vector3(14, 2, 0.5))
 player.position = Vector3(0, 0.1, 36)
 await frames(5)
 var skirmisher_target: Vector3 = world.to_global(skirmisher.last_seen) if district else skirmisher.last_seen
 var charger_target: Vector3 = world.to_global(charger.last_seen) if district else charger.last_seen
 check(skirmisher.engaged() and charger.engaged() and skirmisher_target.is_equal_approx(last_sighting)
  and charger_target.is_equal_approx(last_sighting), label + " mobs search the last seen position without tracking the hidden player")
 await frames(195 if district else 725)
 check(not skirmisher.engaged() and not charger.engaged(), label + " mobs resume their patrol once the search expires")

 if district:
  wall.queue_free()
  charger.global_position = start_charger
  charger.velocity = Vector3.ZERO
  player.position = Vector3(0, 0.1, 13)
  await frames(5)
  check(charger.phase != "chase", "district charger ignores a player outside its daylight radius")
  world.session.data.tick = Night.DUSK_TICK
  await frames(5)
  check(charger.phase == "chase", "district night charger notices the same player from farther away")

  player.position = charger.position + Vector3(0, 0, 1.2)
  charger.phase = "active"
  charger.phase_tick = 0
  var damage: int = player.damage
  world.district_encounters.shelter = true
  await frames(4)
  check(charger.phase == "return" and not charger.engaged() and player.damage == damage,
   "district shelter cancels pursuit and an already committed swing")

 world.queue_free()
 await process_frame

func flat_distance(a: Vector3, b: Vector3) -> float:
 return Vector2(a.x - b.x, a.z - b.z).length()

func run() -> void:
 var app = DummyApp.new()
 root.add_child(app)
 await check_roaming_profiles(app, false)
 await check_roaming_profiles(app, true)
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
