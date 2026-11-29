extends SceneTree
const Terrain = preload("res://src/world/campaign_terrain.gd")
const Manager = preload("res://src/world/campaign_enemies.gd")
const Session = preload("res://src/game/campaign_session.gd")
class DummyApp extends Node:
 var audio: Node
 var autosave_pending = false
 func playing(): return true
 func toast(_message): pass
class Fixture extends Node3D:
 var app: Node
 var session: RefCounted
 var terrain: Node3D
 var player: CharacterBody3D
 var enemies: Array = []
 var spawn_checked = true
 var navigation_ready = false
 func visible_between(_a:Vector3,_b:Vector3): return true

func _initialize(): call_deferred("run")
func run():
 var errors=[]
 var app=DummyApp.new()
 root.add_child(app)
 var world=Fixture.new()
 world.app=app
 world.session=Session.new("12345678")
 world.add_child(Terrain.new())
 world.terrain=world.get_child(0)
 root.add_child(world)
 var player=CharacterBody3D.new()
 player.position=Vector3(0,0,0)
 world.player=player
 world.add_child(player)
 var manager=Manager.new()
 manager.world=world
 world.add_child(manager)
 for i in 25: await physics_frame
 if world.enemies.is_empty(): errors.append("none spawned")
 if world.enemies.size()>6: errors.append("too many")
 if not world.enemies.is_empty():
  var enemy=world.enemies[0]
  var id=enemy.id
  enemy.hit(7)
  if world.session.data.enemy_hp.get(id) != 48 and world.session.data.enemy_hp.get(id) != 78: errors.append("damage not stored")
  if not app.autosave_pending: errors.append("no autosave")
  manager.clear_active()
  manager._refresh_spawns()
  for i in 2: await physics_frame
  if not manager.active.has(id) or manager.active[id].node.hp != world.session.data.enemy_hp[id]: errors.append("health not restored")
  if manager.active.has(id):
   manager.active[id].node.hit(999)
   if not world.session.data.kills.has(id) or world.session.data.coin != 42: errors.append("kill not recorded")
   manager.clear_active()
   manager._refresh_spawns()
   if manager.active.has(id): errors.append("enemy respawned")
  player.position=Vector3(1200,0,100)
  world.terrain.update_chunks(player.position)
  manager._refresh_spawns()
  for i in 2: await physics_frame
  if manager.active.has(id): errors.append("old chunk enemy still resident")
  player.position=Vector3(0,0,0)
  world.terrain.update_chunks(player.position)
  manager._refresh_spawns()
  if manager.active.has(id): errors.append("kill lost on return")
 print("CAMPAIGN_ENEMIES ",JSON.stringify({"errors":errors}))
 world.queue_free()
 app.queue_free()
 await process_frame
 quit(0 if errors.is_empty() else 1)
