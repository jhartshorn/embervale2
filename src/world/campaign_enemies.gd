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
	# Awareness is based on sight, not just proximity. After sight is lost the
	# enemy searches the last seen position briefly before returning to patrol.
	const SIGHT_RANGE = 12.0
	const SEARCH_TICKS = 180
	const PATROL_RADIUS = 3.0
	var search_ticks = 0
	var last_seen = Vector3.ZERO
	var patrol_offset = 0

	func _ready() -> void:
		super._ready()
		patrol_offset = Generator.draw(world.session.manifest.seed, "campaign-enemies", id + "/patrol") % 8

	func _physics_process(delta: float) -> void:
		if not world.app.playing() or not world.spawn_checked: return
		if phase == "dead":
			super._physics_process(delta)
			return
		if not is_instance_valid(world.player): return
		if hit_reaction_ticks > 0: hit_reaction_ticks -= 1
		if stagger > 0:
			stagger -= 1
			velocity = Vector3.ZERO
			return
		var target: Vector3 = world.player.global_position
		var distance = global_position.distance_to(target)
		var sees_player = distance < SIGHT_RANGE and world.visible_between(global_position + Vector3.UP, target + Vector3.UP)
		if sees_player:
			last_seen = target
			search_ticks = SEARCH_TICKS
		elif search_ticks > 0:
			search_ticks -= 1
		phase_tick += 1
		if phase == "windup":
			if phase_tick >= (32 if kind == "charger" else 22):
				phase = "active"
				phase_tick = 0
		elif phase == "active":
			if phase_tick == 1 and distance < 2.25 and world.visible_between(global_position + Vector3.UP, target + Vector3.UP):
				world.player.receive_damage(3 if kind == "charger" else 2, global_position)
			phase = "recovery"
			phase_tick = 0
		elif phase == "recovery":
			if phase_tick > 40:
				phase = "chase" if search_ticks > 0 else "return"
				phase_tick = 0
		else:
			if sees_player and distance < 1.85:
				phase = "windup"
				phase_tick = 0
				_start_attack_animation()
				if world.app.audio != null: world.app.audio.combat("enemy_warning", global_position)
			elif search_ticks > 0 and global_position.distance_to(last_seen) > 1.0:
				phase = "chase"
				_move_towards(last_seen, delta, 2.0 if kind == "charger" else 2.8)
			else:
				# Seeded waypoints use the simulation clock, so patrols continue
				# naturally after streaming a chunk back into view.
				var step = int(world.session.data.tick / 360) + patrol_offset
				var angle = float(posmod(step, 8)) * TAU / 8.0
				var patrol = home + Vector3(cos(angle), 0, sin(angle)) * PATROL_RADIUS
				if global_position.distance_to(patrol) > 0.5:
					phase = "return"
					_move_towards(patrol, delta, 1.2)
				else:
					phase = "idle"
					velocity.x = 0
					velocity.z = 0
		if phase in ["windup", "active", "recovery"]:
			velocity.x = 0
			velocity.z = 0
		if not is_on_floor(): velocity.y -= 14 * delta
		move_and_slide()
		telegraph.visible = phase == "windup"
		if telegraph.visible:
			var duration = 32.0 if kind == "charger" else 22.0
			var progress = clampf(float(phase_tick) / duration, 0.0, 1.0)
			telegraph.scale = Vector3.ONE * lerpf(0.95, 1.25, progress)
		_animate_motion()

	func _can_step(direction: Vector3) -> bool:
		var space = get_world_3d().direct_space_state
		var origin = global_position + Vector3.UP * 0.8
		var ahead = PhysicsRayQueryParameters3D.create(origin, origin + direction * 1.3, 1)
		if not space.intersect_ray(ahead).is_empty(): return false
		if not "terrain" in world or not is_instance_valid(world.terrain): return true
		var terrain = world.terrain
		if not "coastal_plan" in terrain or terrain.coastal_plan == null: return true
		# The ground ray also detects the bridge deck, so enemies can use it
		# while refusing to walk into water or over a steep bank.
		for distance in [0.7, 1.4]:
			var point = global_position + direction * distance
			var ground_ray = PhysicsRayQueryParameters3D.create(point + Vector3.UP * 2.0, point - Vector3.UP * 3.0, 1)
			var hit = space.intersect_ray(ground_ray)
			if hit.is_empty(): return false
			var global_z: float = terrain._global_z(point.z)
			if hit.position.y < terrain.coastal_plan.water_height(global_z) - 0.12: return false
		return true

	func _move_towards(target: Vector3, _delta: float, speed: float) -> void:
		var direction = target - global_position
		direction.y = 0
		if direction.length_squared() < 0.001:
			velocity.x = 0
			velocity.z = 0
			return
		direction = direction.normalized()
		# Turn around scenery or dangerous ground with a stable side preference.
		if not _can_step(direction):
			var side = Vector3(-direction.z, 0, direction.x)
			if patrol_offset % 2 != 0: side = -side
			if not _can_step(side): side = -side
			if not _can_step(side): side = Vector3.ZERO
			direction = side
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		if direction.length_squared() > 0.01: rotation.y = atan2(direction.x, direction.z)

	func hit(amount: int, push_direction: Vector3 = Vector3.ZERO) -> void:
		if world.session.data.kills.has(id): return
		var previous_hp = hp
		super.hit(amount, push_direction)
		if hp != previous_hp:
			world.app.autosave_pending = true
			if hp > 0 and is_instance_valid(world.player):
				last_seen = world.player.global_position
				search_ticks = SEARCH_TICKS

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
	# A battle can cross a terrain seam. Keep a nearby engaged enemy even
	# after its home chunk unloads, until it loses the player or is defeated.
	for id in active:
		var record: Dictionary = active[id]
		if terrain.chunks.has(record.key): continue
		var actor = record.node
		if not is_instance_valid(actor) or actor.hp <= 0: continue
		if actor.search_ticks <= 0 and actor.phase not in ["windup", "active", "recovery"]: continue
		var offset = Vector2(actor.global_position.x - player_position.x, actor.global_position.z - player_position.z)
		if offset.length_squared() <= SPAWN_RADIUS * SPAWN_RADIUS:
			candidates.append({"id": id, "key": record.key, "distance": offset.length_squared()})
	for key in terrain.chunks:
		var candidate = _spawn_point(key)
		if candidate.is_empty() or world.session.data.kills.has(candidate.id): continue
		var horizontal = Vector2(candidate.position.x - player_position.x, candidate.position.z - player_position.z)
		candidate["distance"] = horizontal.length_squared()
		# A pursuing enemy remains loaded while it is near the player even if
		# its patrol point has fallen outside the normal spawn radius.
		if active.has(candidate.id):
			var actor = active[candidate.id].node
			if is_instance_valid(actor) and actor.hp > 0:
				var actor_offset = Vector2(actor.global_position.x - player_position.x, actor.global_position.z - player_position.z)
				candidate.distance = minf(candidate.distance, actor_offset.length_squared())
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
