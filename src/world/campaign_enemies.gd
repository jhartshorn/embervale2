extends Node

const Generator = preload("res://src/world/generator.gd")
const Forts = preload("res://src/world/campaign_forts.gd")
const DemoEnemy = preload("res://src/combat/enemy.gd")

# Enemy health and deaths are durable facts; positions reset to the seeded
# patrol point when a chunk is unloaded. The cap bounds animated actors even
# when all nine terrain chunks contain a spawn.
const MAX_ACTIVE = 6
const SPAWN_RADIUS = 165.0
const SAFE_SPAWN_RADIUS = 24.0
const RETRY_INTERVAL = 0.5

class CampaignEnemy extends DemoEnemy:
	func hit(amount: int, push_direction: Vector3 = Vector3.ZERO) -> void:
		if world.session.data.kills.has(id): return
		var previous_hp = hp
		super.hit(amount, push_direction)
		if hp != previous_hp:
			world.app.autosave_pending = true

var world: Node3D
var active: Dictionary = {}
var origin_x = 0
var origin_z = 0
var refresh = 0.0

func _ready() -> void:
	process_physics_priority = -10
	origin_x = int(world.terrain.origin_chunk_x)
	origin_z = int(world.terrain.origin_chunk_z)

func _physics_process(delta: float) -> void:
	if not world.spawn_checked or not world.app.playing(): return
	var terrain = world.terrain
	if origin_x != terrain.origin_chunk_x or origin_z != terrain.origin_chunk_z:
		clear_active()
		origin_x = terrain.origin_chunk_x
		origin_z = terrain.origin_chunk_z
		refresh = 0.0
	refresh -= delta
	if refresh > 0.0: return
	refresh = RETRY_INTERVAL
	_refresh_spawns()

func clear_active() -> void:
	for record in active.values():
		var enemy = record.node
		if is_instance_valid(enemy):
			world.enemies.erase(enemy)
			if enemy.is_inside_tree(): enemy.get_parent().remove_child(enemy)
			enemy.queue_free()
	active.clear()
	refresh = 0.0

func _exit_tree() -> void:
	clear_active()

func _spawn_point(key: Vector2i) -> Dictionary:
	var terrain = world.terrain
	var chunk_x: int = int(terrain.origin_chunk_x) + key.x
	var chunk_z: int = int(terrain.origin_chunk_z) + key.y
	var id = "enemy/%d/%d/0" % [chunk_x, chunk_z]
	var stream = "enemy/%d/%d" % [chunk_x, chunk_z]
	for attempt in 6:
		var draw = Generator.draw(terrain.seed, "campaign-enemies", stream, attempt)
		var x = float(key.x) * terrain.CHUNK_SIZE + 16.0 + float(draw % 9600) / 100.0
		var z = float(key.y) * terrain.CHUNK_SIZE + 16.0 + float((draw >> 14) % 9600) / 100.0
		var gx: float = terrain._global_x(x)
		var gz: float = terrain._global_z(z)
		if absf(gz) < 28.0 or Forts.is_reserved(gx, gz, 18.0): continue
		if "coastal_plan" in terrain and terrain.coastal_plan != null and terrain.coastal_plan.height_at(gx, gz) < terrain.coastal_plan.water_height(gz) + 0.4: continue
		var near_settlement = false
		for center in terrain._town_centres(gx):
			var dx: float = gx - center
			if dx * dx + gz * gz < 80.0 * 80.0:
				near_settlement = true
				break
		if near_settlement: continue
		var kind = "charger" if Generator.draw(terrain.seed, "campaign-enemies", stream + "/kind") % 3 == 0 else "skirmisher"
		return {"id": id, "key": key, "position": Vector3(x, 0, z), "kind": kind}
	return {}

func _refresh_spawns() -> void:
	var terrain = world.terrain
	var player_position: Vector3 = world.player.global_position
	var candidates: Array[Dictionary] = []
	for key in terrain.chunks:
		var candidate = _spawn_point(key)
		if candidate.is_empty() or world.session.data.kills.has(candidate.id): continue
		var horizontal = Vector2(candidate.position.x - player_position.x, candidate.position.z - player_position.z)
		candidate["distance"] = horizontal.length_squared()
		if candidate.distance > SPAWN_RADIUS * SPAWN_RADIUS: continue
		if candidate.distance < SAFE_SPAWN_RADIUS * SAFE_SPAWN_RADIUS and not active.has(candidate.id): continue
		candidates.append(candidate)
	candidates.sort_custom(func(a, b):
		if a.distance == b.distance: return a.id < b.id
		return a.distance < b.distance)
	var desired: Dictionary = {}
	for index in mini(MAX_ACTIVE, candidates.size()):
		desired[candidates[index].id] = candidates[index]
	for id in active.keys():
		var record: Dictionary = active[id]
		var enemy = record.node
		if not is_instance_valid(enemy):
			active.erase(id)
			continue
		# Let death animations finish while their terrain remains loaded.
		if enemy.phase == "dead" and terrain.chunks.has(record.key): continue
		if desired.has(id): continue
		world.enemies.erase(enemy)
		if enemy.is_inside_tree(): enemy.get_parent().remove_child(enemy)
		enemy.queue_free()
		active.erase(id)
	for id in desired:
		if active.has(id): continue
		_spawn(desired[id])

func _spawn(candidate: Dictionary) -> void:
	var terrain = world.terrain
	var location: Vector3 = candidate.position
	var height: float = terrain.height_at(location.x, location.z)
	var ray = PhysicsRayQueryParameters3D.create(
		Vector3(location.x, height + 20.0, location.z),
		Vector3(location.x, height - 20.0, location.z), 1)
	var hit = world.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < 0.72 or absf(hit.position.y - height) > 2.0: return
	var enemy = CampaignEnemy.new()
	enemy.world = world
	enemy.id = candidate.id
	enemy.kind = candidate.kind
	enemy.position = hit.position + Vector3.UP * 0.06
	world.add_child(enemy)
	world.enemies.append(enemy)
	active[candidate.id] = {"node": enemy, "key": candidate.key}
