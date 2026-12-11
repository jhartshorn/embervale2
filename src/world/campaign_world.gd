extends Node3D

const ValleyDressing = preload("res://src/world/valley_dressing.gd")
const Player = preload("res://src/player/player.gd")
const PlayerCombat = preload("res://src/combat/player_combat.gd")
const InteractionCue = preload("res://src/world/interaction_cue.gd")
const CampaignTerrain = preload("res://src/world/campaign_terrain.gd")
const CampaignEnemies = preload("res://src/world/campaign_enemies.gd")
const GarrisonManager = preload("res://src/world/garrison_manager.gd")
const CoastalPlan = preload("res://src/world/coastal_plan.gd")
const CoastalTraffic = preload("res://src/world/coastal_traffic.gd")
const CampaignCoast = preload("res://src/world/campaign_coast.gd")
const DistrictWorld = preload("res://src/world/world.gd")
const CampaignRoute = preload("res://src/world/campaign_route.gd")
const CampaignSupplies = preload("res://src/world/campaign_supplies.gd")
const CourtSite = preload("res://src/world/court_breach_site.gd")
const CourtBreach = preload("res://src/game/court_breach.gd")
const FortReliefSite = preload("res://src/world/fort_relief_site.gd")
const Relief = preload("res://src/game/fort_relief.gd")
const ThornrestReliefSite = preload("res://src/world/thornrest_relief_site.gd")
const ListenerPresence = preload("res://src/world/listener_presence.gd")
const CampaignRelay = preload("res://src/world/campaign_relay.gd")
const Finale = preload("res://src/game/campaign_finale.gd")
const CampaignStory = preload("res://src/game/campaign_story.gd")
const CampaignSession = preload("res://src/game/campaign_session.gd")
const SplitCrown = preload("res://src/game/split_crown.gd")
const SplitCrownSite = preload("res://src/world/split_crown_site.gd")
const AbandonedMine = preload("res://src/game/abandoned_mine.gd")
const AbandonedMineSite = preload("res://src/world/abandoned_mine_site.gd")
const ValleyActivities = preload("res://src/game/valley_activities.gd")
const MapExploration = preload("res://src/game/map_exploration.gd")
const RespawnRefugeMarker = preload("res://src/world/respawn_refuge_marker.gd")
const Residents = preload("res://src/world/campaign_npcs.gd")
const NESSA_MODEL = preload("res://assets/kaykit/Knight.glb")
const REFUGE_REACH := 9.0
const REFUGE_SHELTER := 10.0
const REFUGE_VIEW_DISTANCE := 70.0
const EXPLORATION_CELLS_PER_CHUNK := int(CampaignTerrain.CHUNK_SIZE / MapExploration.CELL_SIZE)
const REGION_LIGHT = [
	[Color("ffe1ae"), Color("c5d3bb"), Color("aebfac")],
	[Color("ffe8bd"), Color("b3cfca"), Color("a0c0b8")],
	[Color("ffe1b9"), Color("c3c9bd"), Color("b4bbaa")],
	[Color("f3dfcf"), Color("c3c7dc"), Color("aab4c5")],
]
const MARITIME_LIGHT = [Color("ffe8c7"), Color("b9d6d5"), Color("9ebdc4")]
const OPENING_PREFETCH_DISTANCE := 480.0
const OPENING_RELEASE_DISTANCE := 1280.0
const OPENING_ACTIVE_DISTANCE := 320.0

var app: Node
var session: RefCounted
var router: RefCounted
var player: CharacterBody3D
var terrain: Node3D
var map_exploration := MapExploration.new()
var district_content: Node3D
var opening: Node
var opening_session: RefCounted
var coastal_traffic: Node3D
var spawn_checked = false
var spawn_failed := false
var hush_staging := false
var evidence_focus: Node3D
var environment: WorldEnvironment
var sunlight: DirectionalLight3D
var water_motion := -1.0
var rain: CPUParticles3D
var enemies: Array = []
var navigation_ready = false
var enemy_manager: Node
var guard_manager: Node
var projectiles: Array = []
var bolt_target_marker: MeshInstance3D
var interaction_cue: InteractionCue
var story_posts := {}
var story_stop_ids: Array = []
var supply_caches: Dictionary = {}
var finale_stations: Dictionary = {}
var listener_presence: Node3D
var court_breach_site: Node3D
var fort_relief_site: Node3D
var thornrest_relief_site: Node3D
var valley_discovery_timer := 0.0
var refuge_sites: Array[Dictionary] = []
var refuge_markers: Dictionary = {}

# Landing validation may temporarily remove this world from the tree.
func set_landing_source_retained(active: bool) -> void:
	if is_instance_valid(terrain): terrain.landing_source_retained = active
	if is_instance_valid(enemy_manager): enemy_manager.landing_source_retained = active
	if is_instance_valid(fort_relief_site): fort_relief_site.landing_source_retained = active


func is_campaign() -> bool:
	return true

func exploration_area() -> String:
	if session.in_split_crown():
		return SplitCrown.ID + "/" + str(session.data.get(SplitCrown.ACTIVE_FIELD, SplitCrown.ID))
	if session.in_abandoned_mine():
		return AbandonedMine.ID + "/" + str(session.data.get(AbandonedMine.ACTIVE_FIELD, AbandonedMine.ID))
	return "surface"

func exploration_cell_origin() -> PackedInt64Array:
	if not is_instance_valid(terrain): return PackedInt64Array([0, 0])
	return PackedInt64Array([terrain.origin_chunk_x * EXPLORATION_CELLS_PER_CHUNK,
		terrain.origin_chunk_z * EXPLORATION_CELLS_PER_CHUNK])

func _ready() -> void:
	_create_environment()
	terrain = CampaignTerrain.new()
	terrain.seed = session.manifest.seed
	var saved: Array = session.data.position
	var spawn = Vector3(saved[0], saved[1], saved[2])
	terrain.initial_position = spawn
	if session.manifest.get("geography") == CampaignSession.COASTAL_GEOGRAPHY:
		terrain.coastal_plan = CoastalPlan.create(terrain.seed)
	elif session.manifest.get("geography") == CampaignSession.PRIMARY_GEOGRAPHY:
		terrain.campaign_coast = CampaignCoast.new(terrain.seed)
		terrain.district_attachment = DistrictWorld.plan_district(session.data.district.manifest)
		terrain.include_stone_circles = true
		terrain.stone_circle_records = session.data.get(SplitCrown.CIRCLES_FIELD, {})
		terrain.include_abandoned_mines = true
		terrain.abandoned_mine_records = session.data.get(AbandonedMine.MINES_FIELD, {})
	var origin: Array = session.data.get("origin_chunk", [0, 0])
	terrain.origin_chunk_x = int(origin[0])
	terrain.origin_chunk_z = int(origin[1])
	session.data.origin_chunk = [terrain.origin_chunk_x, terrain.origin_chunk_z]
	if is_instance_valid(opening): terrain.return_ground = opening.surface_return_ground
	add_child(terrain)
	_sync_coastal_traffic(spawn)
	terrain.update_chunks(spawn)
	_spawn_player()
	terrain.focus = player
	refuge_sites = session.surface_refuges()
	_update_respawn_refuges(spawn, false)
	_sync_district_content(spawn)
	_sync_supply_caches()
	update_story_post()
	enemy_manager = CampaignEnemies.new()
	enemy_manager.world = self
	add_child(enemy_manager)
	if session.is_primary():
		guard_manager = GarrisonManager.new()
		guard_manager.world = self
		add_child(guard_manager)
	call_deferred("_finish_spawn")

func _spawn_player() -> void:
	player = Player.new()
	player.app = app
	player.world = self
	player.session = session
	player.router = router
	add_child(player)

func _finish_spawn() -> void:
	if not is_inside_tree(): return
	await get_tree().physics_frame
	if not is_inside_tree(): return
	await get_tree().physics_frame
	if not is_inside_tree() or spawn_failed: return
	var position: Vector3 = player.global_position
	if not _spawn_pose_is_safe(position):
		if hush_staging:
			spawn_failed = true
			return
		var safe = _nearby_safe_position(position)
		if safe == Vector3.INF:
			spawn_failed = true
			app.toast("Could not find a safe place to resume this checkpoint.")
			return
		session.data.position = [safe.x, safe.y, safe.z]
		session.data.last_safe_position = session.data.position.duplicate()
		player.restore_pose()
		if terrain != null: terrain.update_chunks(safe)
		app.autosave_pending = true
		app.toast("Your journey resumes on nearby solid ground.")
	spawn_checked = true
	MapExploration.observe(self)
	if is_instance_valid(district_content): district_content.spawn_checked = true

func _spawn_pose_is_safe(position: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var shape_query := PhysicsShapeQueryParameters3D.new()
	shape_query.shape = player.capsule
	shape_query.transform = Transform3D(Basis.IDENTITY, position + Vector3.UP * 0.9)
	shape_query.collision_mask = 1
	shape_query.exclude = [player.get_rid()]
	if not space.intersect_shape(shape_query).is_empty(): return false
	var query := PhysicsRayQueryParameters3D.create(position + Vector3.UP * 0.5, position - Vector3.UP * 2.0, 1)
	query.exclude = [player.get_rid()]
	var ground := space.intersect_ray(query)
	return not ground.is_empty() and coastal_hazard(ground.position).is_empty()

func _nearby_safe_position(position: Vector3) -> Vector3:
	var space = get_world_3d().direct_space_state
	for radius in [4.0, 8.0, 16.0, 32.0, 64.0, 96.0]:
		for index in 16:
			var angle = TAU * index / 16.0
			var x = position.x + cos(angle) * radius
			var z = position.z + sin(angle) * radius
			var height = terrain.height_at(x, z)
			var ray = PhysicsRayQueryParameters3D.create(Vector3(x, height + 20.0, z), Vector3(x, height - 20.0, z), 1)
			ray.exclude = [player.get_rid()]
			var hit = space.intersect_ray(ray)
			if hit.is_empty() or hit.normal.y < 0.71: continue
			if terrain.coastal_plan == null and absf(hit.position.y - height) > 2.0 and hit.collider.name != "BridgeDeck": continue
			if not coastal_hazard(hit.position).is_empty(): continue
			var safe: Vector3 = hit.position + Vector3.UP * 0.15
			var shape_query = PhysicsShapeQueryParameters3D.new()
			shape_query.shape = player.capsule
			shape_query.transform = Transform3D(Basis.IDENTITY, safe + Vector3.UP * 0.9)
			shape_query.collision_mask = 1
			shape_query.exclude = [player.get_rid()]
			if space.intersect_shape(shape_query).is_empty(): return safe
	return Vector3.INF

func coastal_hazard(position: Vector3) -> String:
	if terrain.in_district_current(position):
		return "The strong current sweeps you back to the bank. Use a bridge."
	if terrain.coastal_plan != null and not terrain.is_playable(position):
		return "You have reached the edge of the coastal region."
	if terrain.is_submerged(position, 0.18):
		return "The water sweeps you back to solid ground."
	return ""

func _terrain_origin() -> Vector2:
	return Vector2(terrain._global_x(0.0), terrain._global_z(0.0))

func refuge_shelters(point: Vector2, margin: float = 0.0) -> bool:
	var radius := REFUGE_SHELTER + margin
	for refuge in refuge_sites:
		if point.distance_squared_to(refuge.position) < radius * radius: return true
	return false

func refuge_landmarks() -> Array[Dictionary]:
	var marks: Array[Dictionary] = []
	var origin := _terrain_origin()
	var active: String = session.surface_refuge().id
	for refuge in refuge_sites:
		var local: Vector2 = refuge.position - origin
		marks.append({"position": Vector3(local.x, 0.0, local.y), "name": refuge.name,
			"kind": "active_respawn_refuge" if refuge.id == active else "respawn_refuge"})
	return marks

func _activate_nearest_refuge(point: Vector2, elevation: float, origin: Vector2, active: String) -> String:
	var nearest: Dictionary = {}
	var nearest_distance := INF
	for refuge in refuge_sites:
		var distance := point.distance_squared_to(refuge.position)
		if distance > REFUGE_REACH * REFUGE_REACH: continue
		# Keep the active refuge when both hearths are equally close.
		if is_equal_approx(distance, nearest_distance):
			if refuge.id != active: continue
		elif distance > nearest_distance:
			continue
		var local: Vector2 = refuge.position - origin
		if absf(elevation - terrain.height_at(local.x, local.y)) >= 2.0: continue
		nearest = refuge
		nearest_distance = distance
	if not nearest.is_empty() and session.activate_surface_refuge(nearest.id):
		app.autosave_pending = true
		app.toast("Respawn point set · " + nearest.name)
		return nearest.id
	return active

func _update_respawn_refuges(position: Vector3, can_activate: bool) -> void:
	var origin := _terrain_origin()
	var point := Vector2(position.x, position.z) + origin
	var active: String = session.surface_refuge().id
	if can_activate: active = _activate_nearest_refuge(point, position.y, origin, active)
	for refuge in refuge_sites:
		var id: String = refuge.id
		var distance := point.distance_squared_to(refuge.position)
		var marker: Node3D = refuge_markers.get(id)
		if distance >= REFUGE_VIEW_DISTANCE * REFUGE_VIEW_DISTANCE:
			if is_instance_valid(marker):
				marker.queue_free()
				refuge_markers.erase(id)
			continue
		var local: Vector2 = refuge.position - origin
		var created := not is_instance_valid(marker)
		if created:
			marker = RespawnRefugeMarker.new()
			add_child(marker)
			refuge_markers[id] = marker
		var hearth := local + Vector2(1.6, 0.0)
		if created or marker.position.x != hearth.x or marker.position.z != hearth.y:
			marker.position = Vector3(hearth.x, terrain.height_at(hearth.x, hearth.y), hearth.y)
		marker.configure(id == active)

func _sync_district_content(position: Vector3) -> void:
	var attachment: RefCounted = terrain.district_attachment
	if attachment == null or opening_session == null: return
	var offset: Vector2 = attachment.offset - _terrain_origin()
	var distance := Vector2(position.x, position.z).distance_to(offset)
	if not is_instance_valid(district_content):
		if distance > OPENING_PREFETCH_DISTANCE: return
		district_content = DistrictWorld.new()
		district_content.name = "OpeningSites"
		district_content.position = Vector3(offset.x, 0.0, offset.y)
		district_content.surface_host = self
		district_content.district_attachment = attachment
		district_content.session = opening_session
		district_content.app = opening
		district_content.router = router
		district_content.spawn_checked = spawn_checked
		add_child(district_content)
		if opening != null: opening.world = district_content
	elif distance > OPENING_RELEASE_DISTANCE:
		if opening != null: opening.world = null
		remove_child(district_content)
		district_content.queue_free()
		district_content = null
		return
	# Keep the generated sites on common travel routes so turning back does
	# not rebuild the settlement. The colliders and actors sleep offscreen.
	var mode := Node.PROCESS_MODE_INHERIT if distance <= OPENING_ACTIVE_DISTANCE else Node.PROCESS_MODE_DISABLED
	if district_content.process_mode != mode: district_content.process_mode = mode

func opening_sites_active() -> bool:
	return is_instance_valid(district_content) and district_content.process_mode != Node.PROCESS_MODE_DISABLED

func _sync_coastal_traffic(position: Vector3) -> void:
	if terrain.coastal_plan != null:
		if coastal_traffic == null:
			coastal_traffic = CoastalTraffic.new()
			add_child(coastal_traffic)
		coastal_traffic.configure(terrain.coastal_plan, _terrain_origin())
		return
	var coast: RefCounted = terrain.campaign_coast
	if coast == null: return
	var bridge: Vector2 = coast.bridge_coordinates() - _terrain_origin()
	var distance = bridge.distance_to(Vector2(position.x, position.z))
	# Keep the collider loaded before either approach enters the active block
	# window. Leave extra distance at unload to avoid churn near the boundary.
	if coastal_traffic == null and distance <= 2.0 * terrain.CHUNK_SIZE:
		coastal_traffic = CoastalTraffic.new()
		coastal_traffic.clock = _coastal_wagon_seconds
		add_child(coastal_traffic)
	elif coastal_traffic != null and distance > 3.0 * terrain.CHUNK_SIZE:
		remove_child(coastal_traffic)
		coastal_traffic.queue_free()
		coastal_traffic = null
	if coastal_traffic != null:
		var origin: Vector2 = _terrain_origin() - coast.CENTER
		if coastal_traffic.plan == null or coastal_traffic.origin != origin:
			coastal_traffic.configure(coast.plan, origin)

func _coastal_wagon_seconds() -> float:
	return float(int(session.data.tick) - CampaignSession.START_TICK) / 60.0

func _physics_process(delta: float) -> void:
	if not spawn_checked or not app.playing(): return
	MapExploration.observe(self)
	_update_projectiles(delta)
	if int(session.data.tick) % 120 == 0 and player.safe_to_save():
		var ground: Vector3 = player.global_position
		session.data.last_safe_position = [ground.x, ground.y, ground.z]
	var old_position: Vector3 = player.position
	_update_respawn_refuges(old_position, player.is_on_floor())
	_discover_valley_sites(old_position, delta)
	_sync_district_content(old_position)
	if terrain.campaign_coast != null: _sync_coastal_traffic(old_position)
	if absf(old_position.x) < 1024.0 and absf(old_position.z) < 1024.0:
		for id: String in story_stop_ids: _show_nearby_story_post(id)
		_sync_supply_caches()
		_sync_finale_stations()
		_sync_fort_relief_site()
		_sync_thornrest_relief()
		_sync_court_breach()
		return
	var shift: Vector3 = terrain.rebase(old_position)
	enemy_manager.shift_origin(shift)
	if is_instance_valid(guard_manager): guard_manager.shift_origin(shift)
	for bolt in projectiles:
		if is_instance_valid(bolt.node): bolt.node.position -= shift
	var local_position: Vector3 = old_position - shift
	if is_instance_valid(district_content): district_content.shift_surface_origin(shift)
	_sync_coastal_traffic(local_position)
	player.position = local_position
	_update_respawn_refuges(local_position, false)
	terrain.follow_position(local_position)
	_sync_supply_caches(true)
	update_story_post()
	player.last_ground -= shift
	player.camera.global_position -= shift
	player.reset_physics_interpolation()
	if rain != null:
		rain.position -= shift
		if rain.emitting: rain.restart()
	session.data.position = [local_position.x, local_position.y, local_position.z]
	var saved_safe: Array = session.data.last_safe_position
	var safe = Vector3(saved_safe[0], saved_safe[1], saved_safe[2]) - shift
	session.data.last_safe_position = [safe.x, safe.y, safe.z]
	session.data.origin_chunk = [terrain.origin_chunk_x, terrain.origin_chunk_z]

func _discover_valley_sites(position: Vector3, delta: float) -> void:
	if not session.is_primary(): return
	valley_discovery_timer -= delta
	if valley_discovery_timer > 0.0: return
	valley_discovery_timer = 0.25
	var local := Vector2(position.x, position.z)
	for site: Dictionary in terrain.stone_circle_sites.values():
		if local.distance_squared_to(terrain.circle_local_position(site)) < 22.0 * 22.0:
			discover_split_crown(site.id)
	for site: Dictionary in terrain.abandoned_mine_sites.values():
		if local.distance_squared_to(terrain.mine_local_position(site)) < 22.0 * 22.0:
			discover_abandoned_mine(site.id)
	var point := local + _terrain_origin()
	var discovered := ValleyActivities.discover_nearby(session.data, point)
	if discovered.is_empty(): return
	session.dirty = true
	for id in discovered:
		app.toast("Discovered · " + ValleyActivities.Routes.SITES[id].title)

func discover_split_crown(id: String) -> Dictionary:
	var records: Dictionary = session.data.get(SplitCrown.CIRCLES_FIELD, {})
	var record := _discover_dungeon_site(terrain.stone_circle_sites.get(id, {}),
		records, SplitCrownSite, SplitCrown)
	if not record.is_empty():
		session.data[SplitCrown.CIRCLES_FIELD] = records
		terrain.stone_circle_records = records
	return record


func discover_abandoned_mine(id: String) -> Dictionary:
	var records: Dictionary = session.data.get(AbandonedMine.MINES_FIELD, {})
	var record := _discover_dungeon_site(terrain.abandoned_mine_sites.get(id, {}),
		records, AbandonedMineSite, AbandonedMine)
	if not record.is_empty():
		session.data[AbandonedMine.MINES_FIELD] = records
		terrain.abandoned_mine_records = records
	return record


func _discover_dungeon_site(site: Dictionary, records: Dictionary, scenery: Script, catalogue: Script) -> Dictionary:
	if site.is_empty(): return {}
	if records.has(site.id): return records[site.id]
	var approach: Vector3 = scenery.local_approach(site)
	var offset := Vector2(approach.x, approach.z)
	var point: Vector2 = site.position + offset
	var height: float = scenery.ground_height_for(terrain, site, offset)
	var record: Dictionary = catalogue.record(site, Vector3(point.x, height + 0.15, point.y))
	records[site.id] = record
	session.dirty = true
	app.autosave_pending = true
	app.toast("Discovered · " + site.name)
	return record

func _sync_supply_caches(reposition: bool = false) -> void:
	if not session.is_primary(): return
	var origin := _terrain_origin()
	for id: String in CampaignSupplies.SITES:
		var anchor := CampaignSupplies.world_position(session.manifest.route, id)
		var local := anchor - Vector3(origin.x, 0.0, origin.y)
		var cache: Node3D = supply_caches.get(id)
		if player.position.distance_squared_to(local) > 80.0 * 80.0:
			if is_instance_valid(cache):
				remove_child(cache)
				cache.queue_free()
				supply_caches.erase(id)
			continue
		if is_instance_valid(cache) and not reposition: continue
		local.y = terrain.height_at(local.x, local.z)
		if is_instance_valid(cache):
			cache.position = local
			continue
		cache = CampaignSupplies.new()
		cache.configure(id, session.data.get("opened_caches", {}).has(id))
		cache.position = local
		add_child(cache)
		supply_caches[id] = cache


func story_objective() -> Dictionary:
	if not session.is_primary() or not CampaignStory.ready(session.data.district.state): return {}
	var id := CampaignStory.current_stop(session.data)
	return {} if id.is_empty() else CampaignStory.objective(session.data.get("road_story", {}), id)


func update_story_post() -> void:
	story_stop_ids = []
	if not story_objective().is_empty():
		for id: String in CampaignStory.available_stops(session.data):
			# The innkeeper, the Crown and the final relay have their own actors.
			if id in ["wayfarers_rest", "last_relay"]: continue
			if id == "pale_court" and not session.data.get("court_breach", {}).is_empty() \
					and CampaignStory.is_dawn_quest(session.data.district.state): continue
			story_stop_ids.append(id)
	for id: String in story_posts.keys():
		if id not in story_stop_ids: _remove_story_post(id)
	for id: String in story_stop_ids: _show_nearby_story_post(id, true)
	_sync_finale_stations(true)
	_sync_fort_relief_site()
	_sync_thornrest_relief()
	_sync_court_breach()


func court_recovery_position() -> Vector3:
	var origin := _terrain_origin()
	var floor := CourtSite.WORLD_POSITION - Vector3(origin.x, 0.0, origin.y) + Vector3(0, 0, 23.0)
	return Vector3(floor.x, terrain.height_at(floor.x, floor.z) + 0.15, floor.z)


func _sync_court_breach() -> void:
	if not session.is_primary(): return
	var record: Dictionary = session.data.get("court_breach", {})
	var road: Dictionary = session.data.get("road_story", {})
	var dawn := CampaignStory.is_dawn_quest(session.data.district.state)
	var approaching: bool = dawn and CampaignStory.ready(session.data.district.state) and "pale_court" in CampaignStory.available_stops(session.data)
	if record.is_empty() or not (road.has("pale_court") or approaching):
		if is_instance_valid(court_breach_site):
			court_breach_site.queue_free()
			court_breach_site = null
		return
	var origin := _terrain_origin()
	var position_local := CourtSite.WORLD_POSITION - Vector3(origin.x, 0, origin.y)
	if player.position.distance_squared_to(position_local) > 85.0 * 85.0:
		if is_instance_valid(court_breach_site):
			court_breach_site.queue_free()
			court_breach_site = null
		return
	if not is_instance_valid(court_breach_site):
		court_breach_site = CourtSite.new()
		add_child(court_breach_site)
	if court_breach_site.position != position_local: court_breach_site.position = position_local
	var motion: float = app.settings.get("bob", 1.0)
	if court_breach_site.motion != motion: court_breach_site.motion = motion
	var tick := int(session.data.tick)
	var escape_ticks := maxi(0, tick - int(record.opened_tick)) if CourtBreach.active(record) else 0
	court_breach_site.show_phase(CourtBreach.phase(record, tick), CourtBreach.varek(record), escape_ticks)
	court_breach_site.show_dawnfire(dawn and not CourtBreach.finished(record))
	court_breach_site.show_service_walk(approaching, record)


func _sync_fort_relief_site() -> void:
	if not session.is_primary() or not CampaignStory.ready(session.data.district.state): return
	var origin := _terrain_origin()
	var anchor := CampaignRoute.position(session.manifest.route, Relief.GATE)
	var local := anchor - Vector3(origin.x, 0, origin.y)
	var wanted: bool = player.position.distance_squared_to(local) <= 85.0 * 85.0
	if is_instance_valid(fort_relief_site):
		if wanted and fort_relief_site.position.is_equal_approx(local): return
		remove_child(fort_relief_site)
		fort_relief_site.queue_free()
		fort_relief_site = null
	if wanted:
		fort_relief_site = FortReliefSite.new()
		fort_relief_site.world = self
		fort_relief_site.position = local
		add_child(fort_relief_site)


func _sync_thornrest_relief() -> void:
	var record: Dictionary = session.data.get("thornrest_work", {})
	if record.is_empty(): return
	var origin := _terrain_origin()
	var local := CampaignRoute.position(session.manifest.route, "thornrest") - Vector3(origin.x, 0, origin.y)
	if player.position.distance_squared_to(local) > 60.0 * 60.0:
		if is_instance_valid(thornrest_relief_site):
			thornrest_relief_site.queue_free()
			thornrest_relief_site = null
		return
	local.y = terrain.height_at(local.x, local.z)
	if not is_instance_valid(thornrest_relief_site):
		thornrest_relief_site = ThornrestReliefSite.new()
		thornrest_relief_site.world = self
		thornrest_relief_site.position = local
		add_child(thornrest_relief_site)
	elif thornrest_relief_site.position != local:
		thornrest_relief_site.position = local
		thornrest_relief_site.refresh()


func _sync_finale_stations(reposition: bool = false) -> void:
	if not session.is_primary() or not CampaignStory.ready(session.data.district.state): return
	var road: Dictionary = session.data.get("road_story", {})
	var finale: Dictionary = session.data.get("finale", {})
	var facts: Dictionary = finale.get("preparation", {})
	var stations := Finale.RELAYS.duplicate()
	if road.has("pale_court"): stations.pale_court = "Crown housing"
	var offset := _terrain_origin()
	for id: String in stations:
		var station: Node3D = finale_stations.get(id)
		var anchor := CampaignRoute.position(session.manifest.route, id)
		var local := anchor - Vector3(offset.x, 0.0, offset.y)
		if player.position.distance_squared_to(local) > 80.0 * 80.0:
			if is_instance_valid(station):
				remove_child(station)
				station.queue_free()
				finale_stations.erase(id)
			continue
		if is_instance_valid(station) and not reposition: continue
		if not is_instance_valid(station):
			station = CampaignRelay.new()
			station.build(id, stations[id], terrain.region_index(local.x, local.z))
			add_child(station)
			finale_stations[id] = station
		station.position = Vector3(local.x, terrain.height_at(local.x, local.z), local.z)
		if id == "last_relay":
			var breach: Dictionary = session.data.get("court_breach", {})
			station.show_dawnfire(CampaignStory.is_dawn_quest(session.data.district.state)
				and CourtBreach.finished(breach) and not CampaignStory.finished(road))
			if session.data.has("relay_release"):
				var handle_point: Vector3 = station.position + CampaignRelay.RELEASE_HANDLE_OFFSET
				var handle_height: float = terrain.height_at(handle_point.x, handle_point.z) - station.position.y
				station.show_release_handle(session.data.relay_release, handle_height)
			var listener_visible: bool = (road.has("pale_court") and (breach.is_empty() or CourtBreach.finished(breach))
				and road.get("last_relay", "") in ["", "bargain"])
			if listener_visible and not is_instance_valid(listener_presence):
				listener_presence = ListenerPresence.new()
				listener_presence.motion = app.settings.get("bob", 1.0)
				listener_presence.position = ListenerPresence.RELAY_OFFSET
				station.add_child(listener_presence)
				var at: Vector3 = station.position + ListenerPresence.RELAY_OFFSET
				listener_presence.position.y = terrain.height_at(at.x, at.z) - station.position.y
			elif is_instance_valid(listener_presence) and not listener_visible:
				listener_presence.queue_free()
				listener_presence = null
		var state: String = facts.get(id, "")
		if id == "pale_court":
			state = "ready" if facts.has("housing") else "instructions"
		if id == "last_relay" and CampaignStory.finished(road):
			state = Finale.PASSAGES[road.last_relay]
		station.show_status(state if not state.is_empty() else "unprepared")


func _remove_story_post(id: String) -> void:
	var post: Node3D = story_posts.get(id)
	if is_instance_valid(post):
		remove_child(post)
		post.queue_free()
	story_posts.erase(id)


func _show_nearby_story_post(story_stop_id: String, reposition: bool = false) -> void:
	var story_post: Node3D = story_posts.get(story_stop_id)
	var route: Dictionary = session.manifest.route
	var anchor := CampaignRoute.position(route, story_stop_id)
	var offset := _terrain_origin()
	var local := anchor - Vector3(offset.x, 0.0, offset.y)
	if player.position.distance_squared_to(local) > 96.0 * 96.0:
		if story_post != null: _remove_story_post(story_stop_id)
		return
	if is_instance_valid(story_post) and not reposition: return
	local.y = terrain.height_at(local.x, local.z)
	if is_instance_valid(story_post):
		story_post.position = local
		return
	story_post = Node3D.new()
	story_posts[story_stop_id] = story_post
	story_post.name = "RoadStoryPost"
	story_post.position = local
	add_child(story_post)
	var site := CampaignRoute.site(route, story_stop_id)
	ValleyDressing.waypost(story_post, Vector3.ZERO)
	var target := Area3D.new()
	target.collision_layer = 8
	target.collision_mask = 0
	target.monitoring = false
	target.position = Vector3.UP
	var prompt: String = "Investigate " + site.title
	match story_stop_id:
		"nessa_fort":
			prompt = "Talk to Captain Nessa"
			_add_story_character(story_post, NESSA_MODEL)
		"thornrest":
			prompt = "Talk to the road crew"
			_add_story_character(story_post, Residents.MODEL_SCENES.Ranger)
	target.set_meta("interaction", {"kind": "road_story", "id": story_stop_id, "prompt": prompt})
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.6
	collision.shape = sphere
	target.add_child(collision)
	story_post.add_child(target)


func _add_story_character(story_post: Node3D, scene: PackedScene) -> void:
	var character := scene.instantiate() as Node3D
	character.position.x = 0.9
	character.scale = Vector3.ONE * 0.7
	story_post.add_child(character)
	var animator := AnimationPlayer.new()
	character.add_child(animator)
	animator.add_animation_library("", Residents._library())
	animator.play("Idle_A")


func _create_environment() -> void:
	environment = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	var atmosphere = ProceduralSkyMaterial.new()
	atmosphere.sky_top_color = Color("547f91")
	atmosphere.sky_horizon_color = Color("dfc694")
	atmosphere.ground_bottom_color = Color("333f34")
	atmosphere.ground_horizon_color = Color("b6aa80")
	sky.sky_material = atmosphere
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bac5b4")
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color("a6b4a3")
	env.fog_density = 0.003
	environment.environment = env
	add_child(environment)
	sunlight = DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-52, -42, 0)
	sunlight.light_color = Color("ffdda1")
	sunlight.light_energy = 0.7
	sunlight.shadow_enabled = true
	# Allocate one cascade to the near ground under the overhead camera.
	sunlight.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sunlight.directional_shadow_split_1 = 0.4
	sunlight.directional_shadow_max_distance = 48.0
	add_child(sunlight)
	rain = CPUParticles3D.new()
	rain.amount = 192
	rain.lifetime = 0.8
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(18, 0, 18)
	rain.direction = Vector3(0, -1, 0)
	rain.spread = 4.0
	rain.gravity = Vector3.ZERO
	rain.initial_velocity_min = 15.0
	rain.initial_velocity_max = 18.0
	rain.local_coords = false
	var streak = BoxMesh.new()
	streak.size = Vector3(0.035, 0.6, 0.03)
	var material = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.68, 0.81, 0.89, 0.58)
	streak.material = material
	rain.mesh = streak
	rain.particle_flag_align_y = true
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.emitting = false
	rain.hide()
	add_child(rain)

func _process(delta: float) -> void:
	if player == null: return
	if is_instance_valid(listener_presence):
		var motion: float = app.settings.get("bob", 1.0)
		if listener_presence.motion != motion: listener_presence.motion = motion
	_update_bolt_marker()
	var minute = float(posmod(int(session.data.tick), 1440 * 90)) / 90.0
	var daylight = smoothstep(300.0, 390.0, minute) * (1.0 - smoothstep(1080.0, 1260.0, minute))
	var fog = 1.0 - smoothstep(330.0, 390.0, minute) * (1.0 - smoothstep(1170.0, 1230.0, minute))
	var raining: bool = session.weather() == "Rain"
	sunlight.light_energy = 0.10 + daylight * (0.36 if raining else 0.7)
	sunlight.rotation_degrees.x = -10 - daylight * 48
	environment.environment.ambient_light_energy = 0.32 + daylight * (0.18 if raining else 0.25)
	environment.environment.fog_density = lerpf(0.006 if raining else 0.003, 0.012, fog)
	_update_regional_light(delta, daylight, raining)
	var motion := clampf(float(app.settings.get("bob", 1.0)), 0.0, 1.0)
	if motion != water_motion:
		water_motion = motion
		for material: ShaderMaterial in [terrain.water_material, terrain.river_material]:
			if material != null: material.set_shader_parameter("motion", motion)
	var exposed = raining and not is_indoors()
	if exposed:
		rain.position = player.position + Vector3.UP * 8.0
		if not rain.emitting:
			rain.restart()
			rain.emitting = true
	elif rain.emitting:
		rain.emitting = false
	rain.visible = exposed


func _update_regional_light(delta: float, daylight: float, raining: bool) -> void:
	var point: Vector3 = player.position
	var regional: Array = REGION_LIGHT[terrain.region_index(point.x, point.z)]
	var marine := 1.0 if terrain.coastal_plan != null else 0.0
	if terrain.campaign_coast != null:
		marine = terrain.campaign_coast.coast_weight(terrain._global_x(point.x), terrain._global_z(point.z))
	var response := 1.0 - exp(-2.1 * delta)
	var sun: Color = regional[0].lerp(MARITIME_LIGHT[0], marine)
	var ambient: Color = regional[1].lerp(MARITIME_LIGHT[1], marine)
	var haze: Color = regional[2].lerp(MARITIME_LIGHT[2], marine)
	var dusk := 1.0 - daylight
	sunlight.light_color = sunlight.light_color.lerp(sun.lerp(Color("bac4e4"), dusk), response)
	var env: Environment = environment.environment
	env.ambient_light_color = env.ambient_light_color.lerp(ambient.lerp(Color("a5b4d3"), dusk * 0.72), response)
	env.fog_light_color = env.fog_light_color.lerp(haze.lerp(Color("8d9fb5"), 0.28 if raining else dusk * 0.42), response)

func is_indoors() -> bool:
	if not is_instance_valid(player): return false
	if opening_sites_active() and district_content.is_indoors(): return true
	if _inside_inn(player.global_position): return true
	for group in ["campaign_fort_building", "campaign_watchtower"]:
		for building in get_tree().get_nodes_in_group(group):
			var offset: Vector3 = building.to_local(player.global_position)
			var radius = 1.4 if group == "campaign_watchtower" else 4.2
			if absf(offset.x) < radius and absf(offset.z) < radius and offset.y < 3.0: return true
	return false

func _inside_inn(position: Vector3) -> bool:
	if is_instance_valid(district_content) and district_content._inside_inn(district_content.to_local(position)): return true
	for inn in get_tree().get_nodes_in_group("campaign_inn"):
		var offset: Vector3 = inn.to_local(position)
		if absf(offset.x) < 4.2 and absf(offset.z) < 4.2 and offset.y < 3.0: return true
	return false

func focused() -> Dictionary:
	if player == null: return {}
	var gold: Dictionary = player.death_gold_focus("death_gold")
	if not gold.is_empty(): return gold
	var origin: Vector3 = player.action_origin()
	var forward: Vector3 = player.facing_direction()
	var shape = SphereShape3D.new()
	shape.radius = 3.8
	var query = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, origin)
	query.collision_mask = 8
	query.collide_with_bodies = false
	query.collide_with_areas = true
	var best_area: Area3D
	var best_distance = 3.8
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 64):
		var target: Area3D = hit.collider
		if not target.has_meta("interaction"): continue
		var interaction: Dictionary = target.get_meta("interaction")
		if interaction.get("id") == "lantern" and session.data.lantern: continue
		var delta: Vector3 = target.global_position - origin
		var horizontal = Vector3(delta.x, 0, delta.z)
		var distance = horizontal.length()
		if distance > best_distance or distance < 0.01: continue
		if forward.dot(horizontal / distance) < 0.35: continue
		if not visible_between(origin, target.global_position): continue
		best_area = target
		best_distance = distance
	if best_area == null: return {}
	var result: Dictionary = best_area.get_meta("interaction").duplicate()
	result.focus_area = best_area
	return result

func visible_between(a: Vector3, b: Vector3) -> bool:
	var hit = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
	return hit.is_empty()

func hostiles_near(pos: Vector3, distance: float) -> bool:
	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.hp <= 0 or enemy.global_position.distance_to(pos) >= distance: continue
		if is_instance_valid(enemy_manager) and enemy_manager.protects_from(enemy, pos): continue
		return true
	return false

func melee(attacker: Node3D, heavy: bool, hit_ids: Dictionary) -> void:
	PlayerCombat.melee(self, attacker, heavy, hit_ids)

func shove(origin: Vector3, forward: Vector3) -> void:
	PlayerCombat.shove(self, origin, forward)

func bolt_target(origin: Vector3, forward: Vector3) -> Node3D:
	return PlayerCombat.bolt_target(self, origin, forward)

func _update_bolt_marker() -> void:
	PlayerCombat.update_bolt_marker(self)

func fire_bolt(origin: Vector3, forward: Vector3, charged: bool = false) -> void:
	PlayerCombat.fire_bolt(self, origin, forward, charged)

func _update_projectiles(delta: float) -> void:
	if app.playing(): PlayerCombat.update_projectiles(self, delta)

func show_interaction_focus(target: Dictionary) -> void:
	var area: Area3D = target.get("focus_area")
	var use_evidence_ring: bool = is_instance_valid(district_content) \
		and district_content.evidence_positions.has(target.get("id", ""))
	if not is_instance_valid(area) or use_evidence_ring:
		if interaction_cue != null: interaction_cue.hide()
		return
	if interaction_cue == null:
		interaction_cue = InteractionCue.new()
		add_child(interaction_cue)
	var actor: bool = target.get("kind") == "npc" or str(target.get("id", "")).begins_with("hush_person/")
	interaction_cue.point_at(area, actor)


func show_evidence_focus(id: String) -> void:
	if is_instance_valid(district_content): district_content.show_evidence_focus(id)
