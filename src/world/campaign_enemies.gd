extends Node

const Generator = preload("res://src/world/generator.gd")
const Forts = preload("res://src/world/campaign_forts.gd")
const DemoEnemy = preload("res://src/combat/enemy.gd")
const Pathfinder = preload("res://src/world/campaign_pathfinder.gd")
const Night = preload("res://src/game/night_encounters.gd")
const CampaignTerrain = preload("res://src/world/campaign_terrain.gd")
const TravelPatrols = preload("res://src/world/travel_patrols.gd")
const CampaignRoute = preload("res://src/world/campaign_route.gd")

# Enemy health and deaths are durable facts; positions reset to the seeded
# patrol point when a chunk is unloaded. The cap bounds animated actors even
# when all nine terrain chunks contain a spawn.
const MAX_ACTIVE = 6
const SPAWN_RADIUS = 165.0
const SAFE_SPAWN_RADIUS = 24.0
const RETRY_INTERVAL = 0.5
const DAY_ACTORS = 3
const DAY_SPAWN_RADIUS = 90.0
const DAY_PATROL_SPACING = 14.0
const NIGHT_ACTORS = 8
const NIGHT_SPAWN_RADIUS = 100.0
const NIGHT_APPEAR_DISTANCE = 27.0
const NIGHT_PACK_INTERVAL = 6.0
const NIGHT_PACK_SIZE = 3
const KEEP_DISTANCE = 30.0
const DAY_ROAD_BUFFER = 20.0
const REGIONAL_NIGHT_ELITES = ["wraith", "troll", "ogre", "wraith"]

class CampaignEnemy extends DemoEnemy:
	# Awareness is based on sight, not just proximity. After sight is lost the
	# enemy searches the last seen position briefly before returning to patrol.
	const SIGHT_RANGE = 12.0
	const SEARCH_TICKS = ROAMING_SEARCH_TICKS
	const MAX_SEARCH_TICKS = 720
	const REPLAN_INTERVAL = 1.0
	const WAYPOINT_RADIUS = 0.35
	const SWEEP_SPEED = 2.5
	const SWEEP_SECONDS = 30.0
	var search_ticks = 0
	var last_seen = Vector3.ZERO
	var patrol_offset = 0
	var search_elapsed = 0
	var route: Array[Vector3] = []
	var route_target = Vector3.INF
	var replan_delay = 0.0
	var last_route_position = Vector3.INF
	var stuck_seconds = 0.0
	var segment_check_delay = 0.0
	var encounter_rules: Node
	var protected_hit_message := "Step outside shelter to fight the Hollowed."
	var night_patrol := false
	var travel_patrol := false
	var retreating := false
	var sweep_target := Vector3.INF
	var sweep_remaining := 0.0

	func engaged() -> bool:
		return search_ticks > 0 or phase in ["windup", "active", "recovery"]

	func shift_origin(shift: Vector3) -> void:
		position -= shift
		home -= shift
		last_seen -= shift
		if sweep_target != Vector3.INF: sweep_target -= shift
		if chase_origin != Vector3.INF: chase_origin -= shift
		last_route_position = Vector3.INF
		route.clear()
		replan_delay = 0.0
		if is_instance_valid(bolt): bolt.reset_physics_interpolation()
		reset_physics_interpolation()

	func _patrol_draw() -> int:
		return Generator.draw(world.session.manifest.seed, "campaign-enemies", id + "/patrol")

	func _ready() -> void:
		super._ready()
		var draw := _patrol_draw()
		patrol_offset = draw % 8
		# Spread initial physics queries across frames, even when chunks load together.
		replan_delay = float(draw % 60) / 60.0

	func _physics_process(delta: float) -> void:
		if not _combat_playing(): return
		if phase == "dead":
			super._physics_process(delta)
			return
		if not is_instance_valid(world.player): return
		replan_delay = maxf(0.0, replan_delay - delta)
		segment_check_delay = maxf(0.0, segment_check_delay - delta)
		if hit_reaction_ticks > 0: hit_reaction_ticks -= 1
		if retreating or (night_patrol and not encounter_rules.last_night and (not encounter_rules.dawn_grace or not engaged())):
			_retreat(delta)
			return
		var guard := _active_guard()
		var opponent: Node3D = guard if guard != null else world.player
		var target := opponent.global_position
		var distance = global_position.distance_to(target)
		var can_hunt: bool = guard != null or encounter_rules == null or encounter_rules.can_pursue(global_position, target)
		if not can_hunt and engaged():
			search_ticks = 0
			search_elapsed = 0
			route.clear()
			replan_delay = 0.0
			phase_tick = 0
			phase = "return"
			_cancel_attack()
		var sees_target := can_hunt and _aware_of_player(distance, target)
		if sees_target:
			_remember_target(target)
		elif search_ticks > 0:
			search_elapsed += 1
			search_ticks -= 1
			# Continue a bounded search only while an actual detour is progressing.
			if search_ticks <= 0 and search_elapsed < MAX_SEARCH_TICKS and not route.is_empty() and stuck_seconds < 0.6 and global_position.distance_to(last_seen) > 1.0:
				search_ticks = 1
		if can_hunt: _advance_bolt(opponent, delta)
		_advance_regeneration(can_hunt and (sees_target or engaged()))
		if stagger > 0:
			stagger -= 1
			velocity = Vector3.ZERO
			return
		phase_tick += 1
		if not _advance_attack(opponent, can_hunt, "chase" if search_ticks > 0 else "return") and not _try_start_attack(target, distance, sees_target):
			if search_ticks > 0 and global_position.distance_to(last_seen) > 1.0:
				phase = "chase"
				_move_towards(_pursuit_point(last_seen, sees_target), delta, _pursuit_speed())
			else:
				sweep_remaining = maxf(0.0, sweep_remaining - delta)
				if sweep_remaining <= 0.0 or Vector2(
					global_position.x - sweep_target.x, global_position.z - sweep_target.z).length_squared() <= 2.25:
					sweep_target = Vector3.INF
				var sweeping := sweep_target != Vector3.INF
				var patrol := sweep_target if sweeping else _roaming_patrol_destination(patrol_offset, night_patrol)
				if global_position.distance_to(patrol) > 0.5:
					phase = "return"
					var speed: float = combat_profile.patrol_speed if roaming else 1.2
					_move_towards(patrol, delta, SWEEP_SPEED if sweeping else speed)
				else:
					phase = "idle"
					velocity.x = 0
					velocity.z = 0
		_finish_motion(delta)

	func _can_damage_player() -> bool:
		return encounter_rules == null or encounter_rules.can_pursue(global_position, world.player.global_position)

	func _can_flank_to(target: Vector3) -> bool:
		if not super._can_flank_to(target): return false
		if encounter_rules == null: return true
		for point: Vector3 in [global_position.lerp(target, 0.5), target]:
			if not encounter_rules.can_step(global_position, point) and not _can_follow_guard_to(point): return false
		return true

	func _aware_of_player(distance: float, target: Vector3) -> bool:
		if roaming:
			return _can_notice_player(distance, target, night_patrol and encounter_rules.last_night)
		return distance < SIGHT_RANGE and world.visible_between(global_position + Vector3.UP, target + Vector3.UP)

	func _remember_target(target: Vector3) -> void:
		if roaming and search_ticks <= 0:
			# A fresh pursuit should leave the old patrol path immediately.
			route.clear()
			replan_delay = 0.0
		last_seen = target
		search_ticks = SEARCH_TICKS
		search_elapsed = 0
		sweep_target = Vector3.INF
		sweep_remaining = 0.0

	func _can_engage_guard() -> bool:
		return super._can_engage_guard() and not retreating and (
			not night_patrol or encounter_rules.last_night or (encounter_rules.dawn_grace and engaged()))

	func _change_guard_focus(guard: Node3D) -> void:
		super._change_guard_focus(guard)
		search_ticks = 0
		search_elapsed = 0
		route.clear()
		replan_delay = 0.0
		if guard != null: _remember_target(guard.global_position)

	func _retreat(delta: float) -> void:
		if guard_focus != null: _change_guard_focus(null)
		if not retreating or engaged():
			search_ticks = 0
			search_elapsed = 0
			route.clear()
			replan_delay = 0.0
		retreating = true
		phase = "return"
		_cancel_attack()
		_advance_regeneration(false)
		if stagger > 0:
			stagger -= 1
			velocity.x = 0.0
			velocity.z = 0.0
		else:
			var target := Night.retreat_destination(world.player.camera, global_position, home, world.player.global_position)
			_move_towards(target, delta, 2.4)
		if not is_on_floor(): velocity.y -= 14 * delta
		move_and_slide()
		_animate_motion()

	func _move_towards(target: Vector3, delta: float, speed: float) -> void:
		var terrain: Node3D = world.terrain if "terrain" in world and is_instance_valid(world.terrain) else null
		var difference = Vector2(target.x - global_position.x, target.z - global_position.z)
		if difference.length_squared() < 0.04:
			velocity.x = 0
			velocity.z = 0
			return
		if last_route_position != Vector3.INF:
			if Vector2(global_position.x - last_route_position.x, global_position.z - last_route_position.z).length() < 0.005:
				stuck_seconds += delta
			else:
				stuck_seconds = 0.0
		last_route_position = global_position
		if stuck_seconds > 0.6:
			route.clear()
			stuck_seconds = 0.0
		while not route.is_empty() and Vector2(route[0].x - global_position.x, route[0].z - global_position.z).length() < WAYPOINT_RADIUS:
			route.pop_front()
			segment_check_delay = 0.0
		var changed = route_target == Vector3.INF or Vector2(target.x - route_target.x, target.z - route_target.z).length() > 2.0
		if replan_delay <= 0.0 and (route.is_empty() or changed):
			route = Pathfinder.find_path(self, target, terrain)
			route_target = target
			segment_check_delay = 0.0
			replan_delay = REPLAN_INTERVAL
		if route.is_empty():
			velocity.x = 0
			velocity.z = 0
			return
		var waypoint: Vector3 = route[0]
		var direction = waypoint - global_position
		direction.y = 0
		if direction.length_squared() < 0.0001: return
		direction = direction.normalized()
		# The world can stream or change after the route was calculated. Never
		# push through a blocked edge while waiting for a bounded retry.
		var next: Vector3 = global_position + direction * 0.75
		if encounter_rules != null and not encounter_rules.can_step(global_position, next, retreating) and not _can_follow_guard_to(next):
			route.clear()
			velocity.x = 0
			velocity.z = 0
			return
		if segment_check_delay <= 0.0:
			var check_distance = minf(0.65, Vector2(waypoint.x - global_position.x, waypoint.z - global_position.z).length())
			if not Pathfinder.segment_clear(self, global_position, global_position + direction * check_distance, terrain):
				route.clear()
				velocity.x = 0
				velocity.z = 0
				return
			segment_check_delay = 0.15
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		rotation.y = atan2(direction.x, direction.z)

	func hit(amount: int, push_direction: Vector3 = Vector3.ZERO) -> void:
		if encounter_rules != null and is_instance_valid(world.player) and encounter_rules.in_shelter(world.player.global_position):
			world.app.toast(protected_hit_message)
			return
		var previous_hp = hp
		super.hit(amount, push_direction)
		if hp != previous_hp:
			if "autosave_pending" in world.app: world.app.autosave_pending = true
			if hp > 0 and not retreating and is_instance_valid(world.player) and _active_guard() == null:
				_remember_target(world.player.global_position)

var world: Node3D
var active: Dictionary = {}
var landing_source_retained := false
var origin_x = 0
var origin_z = 0
var refresh = 0.0
var night_pack_delay := 0.0
var travel := TravelPatrols.new()
var use_day_night := false
var last_night := false
var last_epoch := -2
var last_day := -1
var dawn_grace := false
var spawn_layout: Dictionary = {}
var guarded_stops: Array[Vector2] = []

func _ready() -> void:
	process_physics_priority = -10
	use_day_night = world.session.is_primary()
	if use_day_night:
		for id in ["western_relay", "nessa_fort", "thornrest", "forest_relay", "last_relay"]:
			var point := CampaignRoute.position(world.session.manifest.route, id)
			guarded_stops.append(Vector2(point.x, point.z))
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
	night_pack_delay = maxf(0.0, night_pack_delay - delta)
	var tick: int = world.session.data.tick
	var night := Night.is_night(tick)
	var epoch := Night.epoch(tick)
	var day := Night.day_epoch(tick)
	var grace := Night.dawn_grace_active(tick)
	var changed := use_day_night and (night != last_night or epoch != last_epoch or day != last_day)
	var grace_ended := use_day_night and dawn_grace and not grace
	dawn_grace = grace
	if refresh > 0.0 and not changed and not grace_ended: return
	refresh = RETRY_INTERVAL
	if changed:
		spawn_layout.clear()
		night_pack_delay = 0.0
		travel = TravelPatrols.new()
		last_night = night
		last_epoch = epoch
		last_day = day
	_refresh_spawns()

func clear_active() -> void:
	for id: String in active.keys(): _remove_active(id)
	spawn_layout.clear()
	refresh = 0.0
	night_pack_delay = 0.0
	travel = TravelPatrols.new()

func shift_origin(shift: Vector3) -> void:
	if not use_day_night:
		clear_active()
		return
	var terrain = world.terrain
	travel.shift_origin(shift)
	var offset := Vector2i(roundi(shift.x / terrain.CHUNK_SIZE), roundi(shift.z / terrain.CHUNK_SIZE))
	for record: Dictionary in active.values():
		var actor = record.node
		if not is_instance_valid(actor): continue
		actor.shift_origin(shift)
		record.key -= offset
	origin_x = terrain.origin_chunk_x
	origin_z = terrain.origin_chunk_z
	spawn_layout.clear()
	refresh = 0.0

func _exit_tree() -> void:
	if not landing_source_retained: clear_active()

func _spawn_point(key: Vector2i, slot: int = 0, daylight: bool = false) -> Dictionary:
	var terrain = world.terrain
	var chunk_x: int = int(terrain.origin_chunk_x) + key.x
	var chunk_z: int = int(terrain.origin_chunk_z) + key.y
	var id = "enemy/%d/%d/%d" % [chunk_x, chunk_z, slot]
	var stream = "enemy/%d/%d" % [chunk_x, chunk_z]
	if slot > 0: stream = id
	var points: Array[Vector3] = []
	var road_buffer := DAY_ROAD_BUFFER if daylight else 28.0
	for attempt in (10 if daylight else 6):
		var draw = Generator.draw(terrain.seed, "campaign-enemies", stream, attempt)
		var x = float(key.x) * terrain.CHUNK_SIZE + 16.0 + float(draw % 9600) / 100.0
		var z = float(key.y) * terrain.CHUNK_SIZE + 16.0 + float((draw >> 14) % 9600) / 100.0
		var gx: float = terrain._global_x(x)
		var gz: float = terrain._global_z(z)
		if absf(gz) < road_buffer or Forts.is_reserved(gx, gz, 18.0): continue
		if "coastal_plan" in terrain and terrain.coastal_plan != null and terrain.coastal_plan.height_at(gx, gz) < terrain.coastal_plan.water_height(gz) + 0.4: continue
		var near_settlement = false
		for center in terrain._town_centres(gx):
			var dx: float = gx - center
			if dx * dx + gz * gz < 80.0 * 80.0:
				near_settlement = true
				break
		if near_settlement: continue
		var point := Vector3(x, 0, z)
		if daylight and (in_shelter(point, 10.0) or _on_road(point)): continue
		points.append(point)
		if not daylight: break
	if points.is_empty(): return {}
	var role_draw := Generator.draw(terrain.seed, "campaign-enemies", stream + "/kind")
	var kind := "charger" if role_draw % 3 == 0 else "skirmisher"
	if daylight and slot == 1 and kind == "skirmisher" and role_draw % 2 == 0:
		kind = "goblin"
	return {"id": id, "key": key, "position": points[0], "points": points, "kind": kind}

func _refresh_spawns() -> void:
	if use_day_night:
		_refresh_day_night()
		return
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
		_remove_active(id)
	for id in desired:
		if active.has(id): continue
		_spawn(desired[id])

func in_shelter(position: Vector3, margin: float = 0.0) -> bool:
	var terrain = world.terrain
	if terrain.dungeon_shelters(position, margin): return true
	var gx: float = terrain._global_x(position.x)
	var gz: float = terrain._global_z(position.z)
	var point := Vector2(gx, gz)
	if world.has_method("refuge_shelters") and world.refuge_shelters(point, margin): return true
	var town_radius := (68.0 + margin) ** 2
	for center: float in CampaignTerrain.TOWN_X:
		if point.distance_squared_to(Vector2(center, 0.0)) < town_radius: return true
	var remote_town := roundf(gx / 512.0) * 512.0
	var from_remote := gx - remote_town
	if (remote_town <= -1024.0 or remote_town >= 2048.0) and from_remote * from_remote + gz * gz < town_radius:
		return true
	for fort: Vector2 in Forts.CENTRES:
		if absf(gx - fort.x) < 27.0 + margin and absf(gz - fort.y) < 27.0 + margin: return true
	var valley: RefCounted = terrain.samples.valley_routes
	if valley != null and valley.is_sheltered(gx, gz, margin): return true
	for stop: Vector2 in guarded_stops:
		if point.distance_squared_to(stop) < (18.0 + margin) ** 2: return true
	if point.distance_squared_to(CampaignTerrain.DISTRICT_WAYPOST) < (23.0 + margin) ** 2: return true
	var opening := _opening_encounters()
	if opening != null and opening.sheltered(position): return true
	var coast = terrain.campaign_coast
	return coast != null and point.distance_squared_to(coast.bridge_coordinates()) < (28.0 + margin) ** 2

# Keep ordinary daylight posts in the wilderness. A road alone no longer
# cancels a pursuit or makes an exposed traveller safe to save.
func _on_road(position: Vector3) -> bool:
	var terrain = world.terrain
	var gx: float = terrain._global_x(position.x)
	var gz: float = terrain._global_z(position.z)
	if absf(gz) < 11.0 or Forts.is_reserved(gx, gz, 2.0): return true
	var valley: RefCounted = terrain.samples.valley_routes
	if valley != null and valley.is_road(gx, gz, 2.0): return true
	if terrain.district_attachment != null and terrain.district_attachment.branch_distance(gx, gz) < 11.0: return true
	var opening := _opening_encounters()
	if opening != null and opening.protected(position): return true
	var coast = terrain.campaign_coast
	return coast != null and (coast.access_road_weight(gx, gz) > 0.2
		or (coast.coast_weight(gx, gz) > 0.2 and absf(gz - coast.road_south_at(gx)) < 10.0))

func can_pursue(origin: Vector3, target: Vector3) -> bool:
	return not in_shelter(origin) and not in_shelter(target)

func can_step(origin: Vector3, target: Vector3, _retreating: bool = false) -> bool:
	return not in_shelter(target) or in_shelter(origin)

func protects_from(actor: Node3D, target: Vector3) -> bool:
	if actor is CampaignEnemy: return actor.encounter_rules == self and in_shelter(target)
	var opening := _opening_encounters()
	return opening != null and actor in opening.world.enemies and opening.protected(target)

func _day_night_layout(key: Vector2i) -> Array[Dictionary]:
	var terrain = world.terrain
	var chunk_x: int = terrain.origin_chunk_x + key.x
	var chunk_z: int = terrain.origin_chunk_z + key.y
	var layout: Array[Dictionary] = []
	if not last_night:
		for slot in Night.DAY_PATROLS_PER_CHUNK:
			var patrol := _spawn_point(key, slot, true)
			if patrol.is_empty(): continue
			patrol.id = Night.day_enemy_id(last_day, chunk_x, chunk_z, slot)
			layout.append(patrol)
		return layout
	var stream := "%d/%d/%d" % [last_epoch, chunk_x, chunk_z]
	var pattern := Generator.draw(terrain.seed, "night-packs", stream)
	# A pack shares a rough centre. Each member has six deterministic places
	# to try if its preferred ground is steep, occupied or too close.
	var base := Vector2(31.0 + float(pattern % 6600) / 100.0,
		31.0 + float((pattern >> 13) % 6600) / 100.0)
	var centre: Vector2 = Vector2(key) * terrain.CHUNK_SIZE + base
	# After dark, patrols gather on both sides of the highway too. Travellers
	# can meet a pack on the road itself, even if they never enter the woods.
	if chunk_z == 0 or chunk_z == -1:
		var verge := 28.0 + float((pattern >> 13) % 1700) / 100.0
		centre.y = verge if chunk_z == 0 else -verge
		centre.y -= float(terrain.origin_chunk_z) * terrain.CHUNK_SIZE
	var original_count := 3 if pattern % 4 == 0 or chunk_z in [-1, 0] else 2
	var region: int = terrain.region_index(centre.x, centre.y)
	for slot in original_count * 2:
		var id := Night.enemy_id_at(last_epoch, chunk_x, chunk_z, slot)
		var member := slot % original_count
		var kind := "charger" if member == 1 and pattern % 3 == 0 else "skirmisher"
		if slot == original_count:
			kind = "goblin"
		elif slot == original_count + 1:
			kind = REGIONAL_NIGHT_ELITES[region]
		# Keep established patrol positions by placing new IDs between them.
		var phase_offset := float(member) + (0.5 if slot >= original_count else 0.0)
		var points: Array[Vector3] = []
		for attempt in 6:
			var angle := TAU * (phase_offset / float(original_count) + float(attempt) * 0.043)
			var point := centre + Vector2.from_angle(angle) * (7.0 + 3.1 * attempt)
			var height: float = terrain.height_at(point.x, point.y)
			var location := Vector3(point.x, height, point.y)
			if in_shelter(location, 9.0): continue
			if terrain.campaign_coast != null and height < terrain._campaign_water_level(point.x, point.y) + 0.55: continue
			points.append(location)
		if not points.is_empty():
			layout.append({"id": id, "key": key, "position": points[0], "points": points, "kind": kind, "night": true})
	return layout

func _refresh_day_night() -> void:
	var state: Dictionary = world.session.data
	var player: Vector3 = world.player.global_position
	var camera: Camera3D = world.player.get("camera")
	var chunks: Dictionary = world.terrain.chunks
	var limit := NIGHT_SPAWN_RADIUS if last_night else DAY_SPAWN_RADIUS
	var inner := NIGHT_APPEAR_DISTANCE if last_night else SAFE_SPAWN_RADIUS
	var limit_squared := limit * limit
	var inner_squared := inner * inner
	var candidates: Array[Dictionary] = []
	var retained: Dictionary = {}
	var corpses: Array[String] = []
	# Keep nearby encounters before filling the remaining budget. This also
	# prevents a new pack from replacing a visible fight at dusk or on a seam.
	for id: String in active:
		var entry: Dictionary = active[id]
		var actor = entry.node
		if not is_instance_valid(actor): continue
		if actor.hp <= 0:
			if chunks.has(entry.key): corpses.append(id)
			continue
		var valid_occurrence := Night.health(state, id, actor.hp) > 0
		if actor.night_patrol and (not last_night or actor.retreating or not valid_occurrence):
			if Night.in_retirement_view(camera, actor.global_position):
				retained[id] = true
				if not valid_occurrence: actor.retreating = true
			continue
		if not valid_occurrence: continue
		var distance: float = _distance_squared(actor.global_position, player)
		if actor.travel_patrol and actor.engaged(): travel.awaiting_contact = false
		if not actor.travel_patrol and actor.sweep_target != Vector3.INF and _distance_squared(actor.sweep_target, player) > KEEP_DISTANCE ** 2:
			actor.sweep_target = Vector3.INF
		var keep_squared := limit_squared if actor.travel_patrol else KEEP_DISTANCE * KEEP_DISTANCE
		if distance <= keep_squared or (actor.engaged() and distance <= 50.0 * 50.0):
			retained[id] = true
		elif distance <= limit_squared and is_instance_valid(camera) and camera.is_position_in_frustum(actor.global_position + Vector3.UP):
			retained[id] = true
	for key: Vector2i in spawn_layout.keys():
		if not chunks.has(key): spawn_layout.erase(key)
	for key: Vector2i in chunks:
		if not spawn_layout.has(key): spawn_layout[key] = _day_night_layout(key)
		for site: Dictionary in spawn_layout[key]:
			var id := Night.spawn_id(state, site.id)
			if id.is_empty() or retained.has(id): continue
			var live = active.get(id, {}).get("node")
			var distance := INF
			if is_instance_valid(live):
				distance = _distance_squared(live.global_position, player)
			else:
				for point: Vector3 in site.points:
					var point_distance := _distance_squared(point, player)
					if point_distance >= inner_squared: distance = minf(distance, point_distance)
			if distance > limit_squared: continue
			var candidate := site.duplicate()
			candidate.id = id
			candidates.append({"spawn": candidate, "distance": distance})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.distance == b.distance: return a.spawn.id < b.spawn.id
		return a.distance < b.distance)
	# Reserve space for a traveller's next encounter, without evicting a
	# visible fight or an approaching scout.
	var budget := NIGHT_ACTORS if last_night else DAY_ACTORS
	var ambient_limit := budget - (2 if last_night else 1)
	for entry: Dictionary in candidates:
		if not active.has(entry.spawn.id): continue
		if retained.size() >= ambient_limit: break
		if is_instance_valid(active[entry.spawn.id].node): retained[entry.spawn.id] = true
	# Visible night patrols can exceed the day budget until they leave the view.
	# Keep corpses only when space remains under the fixed total ceiling.
	for id: String in corpses:
		if retained.size() >= NIGHT_ACTORS: break
		retained[id] = true
	for id: String in active.keys():
		if not retained.has(id): _remove_active(id)
	var due := travel.advance(player, last_night)
	var sheltered := in_shelter(player)
	if due and not sheltered and active.size() < budget:
		_try_travel_patrol(budget)
	if last_night and (night_pack_delay > 0.0 or sheltered): return
	var pack_key: Vector2i
	var spawned := 0
	var sweeps := TravelPatrols.sweep_capacity(world.enemies) if last_night and travel.heading == Vector2.ZERO else 0
	for entry: Dictionary in candidates:
		if active.size() >= ambient_limit or (last_night and spawned >= NIGHT_PACK_SIZE): break
		var candidate: Dictionary = entry.spawn
		if active.has(candidate.id): continue
		if last_night and spawned > 0 and candidate.key != pack_key: continue
		var points: Array[Vector3] = candidate.points.duplicate()
		points.sort_custom(func(a: Vector3, b: Vector3) -> bool:
			return _distance_squared(a, player) < _distance_squared(b, player))
		for point: Vector3 in points:
			var distance := _distance_squared(point, player)
			if distance < inner_squared or distance > limit_squared: continue
			if not last_night and _near_day_patrol(point): continue
			candidate.sweep = sweeps > 0
			if _spawn(candidate, point):
				spawned += 1
				sweeps -= 1
				pack_key = candidate.key
				break
	if last_night and spawned > 0: night_pack_delay = NIGHT_PACK_INTERVAL


func _try_travel_patrol(budget: int) -> void:
	var terrain: Node3D = world.terrain
	var slots := TravelPatrols.sweep_capacity(world.enemies)
	if slots <= 0: return
	travel.align_to_road(terrain)
	var ahead := travel.approach_distance(terrain, world.player.camera)
	var centre := travel.previous + travel.heading * ahead
	for actor in world.enemies:
		if not is_instance_valid(actor) or not actor.can_process() or actor.hp <= 0: continue
		if actor is CampaignEnemy and actor.travel_patrol and actor.sweep_target != Vector3.INF: return
		var here := Vector2(actor.global_position.x, actor.global_position.z)
		if here.distance_squared_to(travel.previous) < 8.0 ** 2 or here.distance_squared_to(centre) < 14.0 ** 2: return
	for member in travel.plan(terrain, world.session.data, last_night, REGIONAL_NIGHT_ELITES, ahead):
		if active.size() >= budget or slots <= 0: break
		if active.has(member.id): continue
		var cross_at: Vector2 = member.crossing
		var crossing := Vector3(cross_at.x, terrain.height_at(cross_at.x, cross_at.y), cross_at.y)
		if _travel_reserved(crossing, 4.0) or terrain.is_submerged(crossing, 0.0): continue
		member.crossing = crossing
		for point: Vector2 in member.points:
			var location := Vector3(point.x, 0.0, point.y)
			member.key = terrain._chunk_key(location)
			if not terrain.chunks.has(member.key) or _travel_reserved(location, 6.0): continue
			if _spawn(member, location):
				slots -= 1
				travel.placed(last_night, member.draw)
				break


func _travel_reserved(point: Vector3, margin: float) -> bool:
	if in_shelter(point, margin): return true
	var terrain: Node3D = world.terrain
	var routes: RefCounted = terrain.samples.valley_routes
	return routes != null and routes.near_ruin(terrain._global_x(point.x), terrain._global_z(point.z))


func _near_day_patrol(point: Vector3) -> bool:
	for entry: Dictionary in active.values():
		var actor: CampaignEnemy = entry.node
		if is_instance_valid(actor) and actor.hp > 0 and not actor.night_patrol:
			if _distance_squared(actor.home, point) < DAY_PATROL_SPACING * DAY_PATROL_SPACING: return true
	return false

func _remove_active(id: String) -> void:
	var enemy = active[id].node
	if is_instance_valid(enemy):
		world.enemies.erase(enemy)
		if enemy.is_inside_tree(): enemy.get_parent().remove_child(enemy)
		enemy.queue_free()
	active.erase(id)

func _distance_squared(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length_squared()


func _opening_encounters() -> Node:
	if "district_content" in world and is_instance_valid(world.district_content):
		return world.district_content.district_encounters
	return null


func _spawn(candidate: Dictionary, location: Vector3 = Vector3.INF) -> bool:
	var terrain = world.terrain
	if location == Vector3.INF: location = candidate.position
	var height: float = terrain.height_at(location.x, location.z)
	var ray = PhysicsRayQueryParameters3D.create(
		Vector3(location.x, height + 20.0, location.z),
		Vector3(location.x, height - 20.0, location.z), 1)
	var hit = world.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < 0.72 or absf(hit.position.y - height) > 2.0: return false
	if use_day_night:
		if terrain.district_attachment != null:
			var gx: float = terrain._global_x(location.x)
			var gz: float = terrain._global_z(location.z)
			# Travel patrols may cross the inn road, but never a reserved quest site.
			if candidate.has("crossing"):
				if terrain.district_attachment.site_reserved(gx, gz, 3.0): return false
			else:
				if terrain.district_attachment.scenery_reserved(gx, gz, 3.0): return false
				if not last_night and terrain.district_attachment.branch_distance(gx, gz) < DAY_ROAD_BUFFER: return false
			var opening := _opening_encounters()
			if opening != null:
				for actor: Node3D in opening.world.enemies:
					if is_instance_valid(actor) and actor.phase != "dead" and _distance_squared(actor.global_position, hit.position) < 24.0 * 24.0:
						return false
		if terrain.campaign_coast != null and hit.position.y < terrain._campaign_water_level(location.x, location.z) + 0.45: return false
		var camera: Camera3D = world.player.get("camera")
		var eye: Vector3 = hit.position + Vector3.UP
		if is_instance_valid(camera) and camera.is_position_in_frustum(eye) and world.visible_between(camera.global_position, eye):
			return false
		var shape := CapsuleShape3D.new()
		shape.radius = 0.37
		shape.height = 1.55
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.transform = Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * 0.91)
		query.collision_mask = 1 | 2
		if not world.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty(): return false
	var enemy = CampaignEnemy.new()
	enemy.world = world
	enemy.id = candidate.id
	enemy.kind = candidate.kind
	enemy.roaming = true
	if use_day_night:
		enemy.encounter_rules = self
		enemy.night_patrol = candidate.get("night", false)
		enemy.daytime_patrol = not enemy.night_patrol
		enemy.travel_patrol = candidate.has("crossing")
		if enemy.travel_patrol:
			enemy.sweep_target = candidate.crossing
			enemy.sweep_remaining = 14.0 if location.distance_to(world.player.global_position) > 70.0 else 10.0
		elif candidate.get("sweep", false):
			var player: Vector3 = world.player.global_position
			var approach := Vector3(player.x - location.x, 0.0, player.z - location.z).normalized()
			var slot := int(enemy.id.get_slice("/", 4))
			var flank := approach.cross(Vector3.UP) * (float(slot) * 2.5 - 6.25)
			var target := player - approach * 5.0 + flank
			if in_shelter(target): target = player
			if not in_shelter(target):
				target.y = terrain.height_at(target.x, target.z)
				enemy.sweep_target = target
				enemy.sweep_remaining = CampaignEnemy.SWEEP_SECONDS
	enemy.position = hit.position + Vector3.UP * 0.06
	world.add_child(enemy)
	world.enemies.append(enemy)
	active[candidate.id] = {"node": enemy, "key": candidate.key}
	return true
