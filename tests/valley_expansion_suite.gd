extends "res://tests/primary_campaign_suite.gd"

const ValleyRoutes = preload("res://src/world/valley_routes.gd")
const CampaignTerrain = preload("res://src/world/campaign_terrain.gd")
const CampaignCoast = preload("res://src/world/campaign_coast.gd")
const CampaignSupplies = preload("res://src/world/campaign_supplies.gd")
const DistrictLandscape = preload("res://src/world/district_landscape.gd")
const Night = preload("res://src/game/night_encounters.gd")
const Session = preload("res://src/game/campaign_session.gd")
const Loot = preload("res://src/game/loot.gd")
const ValleyActivities = preload("res://src/game/valley_activities.gd")
const MapExploration = preload("res://src/game/map_exploration.gd")
const Mine = preload("res://src/game/abandoned_mine.gd")

var samples: RefCounted
var bracken_seeds: Dictionary = {}


func run() -> void:
	check_road_network()
	check_terrain_samples()
	campaign = ReplayCampaign.new()
	root.add_child(campaign)
	var directory := OS.get_cache_dir().path_join("embervale-valley-expansion-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(directory)
	await check_journey()
	await check_millfield()
	await check_shelter_and_roads()
	if bracken_seeds.size() == ValleyRoutes.BRACKEN_CLUES.size():
		await check_bracken_journey(bracken_seeds.iron_tally, "iron_tally")
		await check_bracken_journey(bracken_seeds.pine_tag, "pine_tag")
		await check_bracken_journey(bracken_seeds.pine_tag, ValleyRoutes.BRACKEN_FALLBACK)
	for id in campaign.store.slots():
		var folder := directory.path_join(id)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(directory)
	campaign.queue_free()
	await settle_menu()
	print("VALLEY_EXPANSION_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func check_road_network() -> void:
	var routes := ValleyRoutes.new()
	var bend := routes.road_heading(Vector2(1185, 124), Vector2.LEFT, 36.0)
	check(bend.x < 0.0 and bend.y < -0.4, "a patrol looks around the bend on the way out of Dunridge")
	check(routes.road_heading(Vector2(1200, 124), Vector2.DOWN, 36.0) == Vector2.DOWN,
		"leaving the road keeps the traveller’s actual heading")
	check(routes.near_ruin(-225.7, -239.3) and not routes.is_sheltered(-225.7, -239.3),
		"Bracken Stones stays exposed without staging a travel patrol on the beacon")
	var roads: Array = ValleyRoutes.ROADS
	var remaining := range(roads.size())
	var reached_sites := {}
	var loop_count := 0
	while not remaining.is_empty():
		var pending: Array = [remaining.pop_back()]
		var junctions := {}
		while not pending.is_empty():
			var road: Dictionary = roads[pending.pop_back()]
			for point: Vector2 in road.points:
				if is_zero_approx(point.y): junctions[point.x] = true
				for id: String in ValleyRoutes.SITES:
					if ValleyRoutes.SITES[id].position == point: reached_sites[id] = true
			for index: int in remaining.duplicate():
				if not _roads_connect(road.points, roads[index].points): continue
				pending.append(index)
				remaining.erase(index)
		check(not junctions.is_empty(), "each branch network is connected to the King’s Road")
		if junctions.size() >= 2: loop_count += 1
	check(loop_count >= 3, "three groups of secondary roads offer return loops")
	check(reached_sites.size() == ValleyRoutes.SITES.size(), "each named site is on the connected road or trail network")
	var kinds := {"hamlet": 0, "fort": 0, "ruin": 0}
	for site: Dictionary in ValleyRoutes.SITES.values(): kinds[site.kind] += 1
	check(kinds.hamlet >= 4 and kinds.fort >= 3 and kinds.ruin >= 3, "the route serves several hamlets, forts and ruin sites")


func _roads_connect(a: Array, b: Array) -> bool:
	for point: Vector2 in a:
		for index in range(1, b.size()):
			if Geometry2D.get_closest_point_to_segment(point, b[index - 1], b[index]).distance_squared_to(point) < 0.01:
				return true
	for point: Vector2 in b:
		for index in range(1, a.size()):
			if Geometry2D.get_closest_point_to_segment(point, a[index - 1], a[index]).distance_squared_to(point) < 0.01:
				return true
	return false


func check_terrain_samples() -> void:
	var seeds: Array[String] = ["00000000", "00000001"]
	for index in range(1, 15): seeds.append("%08X" % (index * 2654435761 & 0xffffffff))
	for seed in seeds:
		var journey := Session.new(seed, "Fighter", Session.PRIMARY_GEOGRAPHY)
		var coast := CampaignCoast.new(seed)
		var attachment := DistrictLandscape.new(journey.data.district.manifest)
		var sampler := CampaignTerrain.TerrainSamples.new(seed, null, coast, attachment)
		var safe := true
		var graded := true
		for road: Dictionary in ValleyRoutes.ROADS:
			var points: Array = road.points
			for index in range(1, points.size()):
				var start: Vector2 = points[index - 1]
				var finish: Vector2 = points[index]
				var steps := maxi(1, ceili(start.distance_to(finish) / 5.0))
				var distance := start.distance_to(finish) / steps
				var shoulder := (finish - start).normalized().orthogonal() * 2.0
				var previous := sampler.height_at(start.x, start.y)
				for step in steps + 1:
					var centre := start.lerp(finish, float(step) / steps)
					var height := sampler.height_at(centre.x, centre.y)
					graded = graded and absf(height - previous) < distance * 0.5
					previous = height
					for offset in [-shoulder, Vector2.ZERO, shoulder]:
						var point: Vector2 = centre + offset
						var water := maxf(coast.water_level(point.x, point.y), attachment.valley.water_level(point.x, point.y))
						safe = safe and sampler.height_at(point.x, point.y) > water + 0.3
						safe = safe and sampler.valley_routes.is_reserved(point.x, point.y)
		check(safe, seed + " roadways and trails remain dry and clear of scenery")
		check(graded, seed + " road and trail grades remain walkable along their full length")
		var dry := ValleyRoutes.dry_approach.bind(sampler.height_at, coast.water_level)
		for id: String in ValleyRoutes.BRACKEN_CLUES:
			var candidate: Dictionary = ValleyRoutes.BRACKEN_CLUES[id]
			check(dry.call(candidate.path), "%s keeps %s dry and walkable" % [seed, id])
		var approach := ValleyRoutes.bracken_approach(seed, dry)
		bracken_seeds[approach] = seed
		var quiet := true
		for point in [Vector2(-100, -470), Vector2(1100, -310), Vector2(1550, 380)]:
			quiet = quiet and not sampler.valley_routes.is_reserved(point.x, point.y)
			quiet = quiet and is_zero_approx(sampler.valley_routes.road_weight(point.x, point.y))
		check(quiet, seed + " the map retains stretches of wilderness off the network")
	check(bracken_seeds.size() == 2 and not bracken_seeds.has(ValleyRoutes.BRACKEN_FALLBACK),
		"the seed sample exercises both preferred Bracken clues")
	check(ValleyRoutes.bracken_approach("00000000", func(_path: Array) -> bool: return false)
		== ValleyRoutes.BRACKEN_FALLBACK, "an unavailable preferred trail selects the original signed route")


func check_journey() -> void:
	var journey := Session.new("00000001", "Mage", Session.PRIMARY_GEOGRAPHY)
	var seed: String = journey.manifest.seed
	samples = CampaignTerrain.TerrainSamples.new(seed, null, CampaignCoast.new(seed), DistrictLandscape.new(journey.data.district.manifest))
	var route: Dictionary = journey.manifest.route.duplicate(true)
	var source: Vector2 = ValleyRoutes.SITES.pinewatch.position
	campaign.session = journey
	campaign.slot = campaign.store.new_slot()
	journey.data.erase("valley")
	_set_starting_pose(source + Vector2(0.0, 18.0))
	check(campaign.store.save_session(journey, campaign.slot), "an existing journey with no valley record stays valid")
	campaign.load_journey(campaign.slot)
	await frames(18)
	check(campaign.world.spawn_checked and campaign.world.player.is_on_floor(), "existing checkpoint resumes on the fort approach")
	check(_site_resident("pinewatch"), "Pinewatch is assembled in the loaded terrain with its authored world position")
	var player: CharacterBody3D = campaign.world.player
	var terrain: Node3D = campaign.world.terrain
	var local_source: Vector2 = source - Vector2(terrain._global_x(0.0), terrain._global_z(0.0))
	key(KEY_W, true)
	for step in 220:
		if player.position.z <= local_source.y + 3.0: break
		await physics_frame
	key(KEY_W, false)
	await frames(10)
	if not _facing_site("pinewatch"): return
	check(_valley_landmark("pinewatch"), "visiting the fort reveals it on the map")
	var original_coin: int = campaign.session.data.coin
	campaign.store.fail_write = true
	if not await _activity_choice("Take the dispatch"): return
	check(_work("pinewatch").is_empty() and campaign.session.data.coin == original_coin,
		"a failed dispatch checkpoint leaves the task available for retry")
	campaign.store.fail_write = false
	if not await _activity_choice("Take the dispatch"): return
	check(_work("pinewatch") == "active" and _valley_landmark("alderbrook", true),
		"accepting the dispatch marks its delivery point on the map")
	campaign.load_journey(campaign.slot)
	await frames(18)
	check(_work("pinewatch") == "active" and _valley_landmark("alderbrook", true),
		"the dispatch and its map destination survive loading a checkpoint")
	await _move_to(source + Vector2(0.0, -320.0))
	check(not _site_resident("pinewatch") and campaign.world.terrain.chunks.size() <= 9,
		"travelling into wilderness unloads the fort from the fixed terrain window")
	await _move_to(source + Vector2(0.0, 2.7))
	check(_site_resident("pinewatch") and _work("pinewatch") == "active", "returning streams the fort back without resetting the dispatch")
	if not await _visit("alderbrook"): return
	if not await _activity_choice("Deliver the dispatch"): return
	check(_work("pinewatch") == "complete" and campaign.session.data.coin > original_coin
		and _valley_landmark("alderbrook") and not _valley_landmark("alderbrook", true),
		"delivering the dispatch awards payment and leaves the hamlet discovered")
	if not await _visit("flint_kiln"): return
	var cache: Node3D = _valley_cache("flint_kiln")
	check(is_instance_valid(cache) and not cache.opened and is_equal_approx(cache.lid.rotation.x, CampaignSupplies.CLOSED_ANGLE),
		"the Flint Kiln chest starts with its lid closed")
	var expected: Dictionary = campaign.session.data.duplicate(true)
	Loot.grant(expected, Loot.roll(campaign.session.manifest.seed, "flint_kiln", "wilderness"))
	tap(KEY_E)
	await frames(1)
	check(_work("flint_kiln") == "complete" and campaign.session.data.potions == expected.potions
		and campaign.session.data.coin == expected.coin and campaign.session.data.loot == expected.loot
		and is_instance_valid(cache) and cache.opened and is_equal_approx(cache.lid.rotation.x, CampaignSupplies.OPEN_ANGLE),
		"opening the kiln chest grants the seeded supplies in one interaction")
	campaign.load_journey(campaign.slot)
	await frames(18)
	cache = _valley_cache("flint_kiln")
	check(is_instance_valid(cache) and cache.opened and is_equal_approx(cache.lid.rotation.x, CampaignSupplies.OPEN_ANGLE),
		"the open chest is visibly restored when the checkpoint reloads")
	if not _facing_site("flint_kiln"): return
	tap(KEY_E)
	await settle_menu()
	check(campaign.modal.is_empty() and (campaign.get("notification") as Label).text.contains("empty")
		and campaign.session.data.coin == expected.coin and campaign.session.data.potions == expected.potions
		and campaign.session.data.loot == expected.loot,
		"revisiting the empty cache offers no second reward")
	if not await _visit("dunridge"): return
	var box: Node3D = _valley_cache("dunridge")
	check(is_instance_valid(box) and box.supply_box and not box.opened,
		"Dunridge has a closed wooden supply box")
	expected = campaign.session.data.duplicate(true)
	Loot.grant(expected, Loot.roll(campaign.session.manifest.seed, "dunridge", "settlement"))
	tap(KEY_E)
	check(campaign.modal.is_empty() and box.opened and _work("dunridge") == "complete"
		and campaign.session.data.coin == expected.coin and campaign.session.data.potions == expected.potions
		and campaign.session.data.loot == expected.loot, "the settlement box uses its own loot profile")
	if not await _visit("bell_cairn"): return
	if not await _activity_choice("Record the site"): return
	check(_work("bell_cairn") == "complete" and _valley_landmark("bell_cairn"),
		"surveying the wilderness cairn records a distinct point of interest")
	campaign.load_journey(campaign.slot)
	await frames(18)
	check(_work("pinewatch") == "complete" and _work("flint_kiln") == "complete" and _work("dunridge") == "complete"
		and _work("bell_cairn") == "complete"
		and campaign.session.manifest.route == route and _valley_landmark("pinewatch") and _valley_landmark("bell_cairn"),
		"activity outcomes and discoveries reload alongside the original story route")
	tap(KEY_ESCAPE)
	if not await choose_campaign_button("Valley field notes"): return
	check(campaign.modal == "Valley field notes", "field notes are accessible through the pause menu")


func check_shelter_and_roads() -> void:
	if not is_instance_valid(campaign.world): return
	var road := Vector2(90.0, -153.0)
	var wilderness := Vector2(90.0, -177.0)
	await _move_to(road)
	var origin: Vector3 = campaign._map_origin()
	var road_local := Vector3(road.x, 0.0, road.y) - origin
	var wild_local := Vector3(wilderness.x, 0.0, wilderness.y) - origin
	var manager: Node = campaign.world.enemy_manager
	check(not manager.last_night and manager.can_pursue(wild_local, wild_local)
		and not manager.in_shelter(road_local) and manager.can_pursue(wild_local, road_local),
		"daytime patrols can cross from wilderness onto an unguarded side road")
	campaign.session.data.tick = Night.DUSK_TICK
	await frames(8)
	check(manager.last_night and manager.can_pursue(wild_local, road_local), "unguarded side roads remain exposed to night packs")
	var night_patrols: Array = campaign.world.enemies.filter(func(enemy: Node3D) -> bool: return enemy.night_patrol)
	check(not night_patrols.is_empty() and night_patrols.all(func(enemy: Node3D) -> bool: return not manager.in_shelter(enemy.home)),
		"live night patrols spawn in the new route area outside shelter")
	if night_patrols.is_empty(): return
	for id in ["pinewatch", "alderbrook", "bracken_stones"]:
		var point: Vector2 = ValleyRoutes.SITES[id].position
		var local := Vector3(point.x, 0.0, point.y) - origin
		var sheltered: bool = ValleyRoutes.SITES[id].kind != "ruin"
		check(manager.protects_from(night_patrols[0], local) == sheltered and manager.can_step(wild_local, local) != sheltered,
			id + " has the expected shelter boundary after dusk")


func check_millfield() -> void:
	const REST := "Rest at the mill hearth"
	if not await _visit("millfield"): return
	tap(KEY_E)
	await settle_menu()
	check(not _millfield_lit() and not campaign.buttons.any(func(button: Button): return button.text == REST),
		"arriving at Millfield first explains the cold hearth without offering rest")
	if not await _visit("kilnward") or not await _activity_choice("Take the dispatch"): return
	if not await _visit("millfield"): return
	var coin: int = campaign.session.data.coin
	var xp: int = campaign.session.data.progression.xp
	campaign.store.fail_write = true
	var attempted := await _activity_choice("Deliver the dispatch")
	campaign.store.fail_write = false
	if not attempted: return
	check(_work("kilnward") == "active" and not _millfield_lit() and campaign.session.data.coin == coin
		and campaign.session.data.progression.xp == xp, "failed delivery keeps the reward and hearth unpublished")
	if not await _activity_choice("Deliver the dispatch"): return
	var payment := coin + int(ValleyActivities.DISPATCHES.kilnward.coin)
	var earned := xp + int(Session.DistrictSession.Progression.MILESTONES.valley_kilnward)
	check(_work("kilnward") == "complete" and _millfield_lit() and campaign.session.data.coin == payment
		and campaign.session.data.progression.xp == earned, "verified delivery lights the hearth and pays once")
	tap(KEY_E)
	await settle_menu()
	check(not campaign.buttons.any(func(button: Button): return button.text == "Deliver the dispatch"),
		"returning to the miller offers the service without another delivery payment")
	campaign.session.data.hp = 5
	campaign.session.data.stamina = 37
	campaign.session.data.magicka = 42
	campaign.store.fail_write = true
	attempted = await _activity_choice(REST)
	campaign.store.fail_write = false
	if not attempted: return
	check(campaign.session.data.hp == 5 and campaign.session.data.stamina == 37 and campaign.session.data.magicka == 42,
		"a rejected rest checkpoint leaves health and resources unchanged")
	if not await _activity_choice(REST): return
	check(campaign.session.data.hp == campaign.session.max_hp() and campaign.session.data.stamina == 100
		and campaign.session.data.magicka == 100, "restoring at the lit hearth recovers both calling resources and health")
	if not await _activity_choice(REST): return
	check(campaign.modal == "Millfield" and campaign.session.data.coin == payment and campaign.session.data.progression.xp == earned,
		"repeat rest while recovered stays available and grants no currency or XP")
	var point: Vector2 = ValleyRoutes.SITES.millfield.position
	await _move_to(point + Vector2(0, 320))
	check(not _site_resident("millfield"), "Millfield streams out when the traveller leaves")
	await _move_to(point + Vector2(0, 2.7))
	check(_millfield_lit(), "returning rebuilds the lit hearth from the completed order")
	campaign.load_journey(campaign.slot)
	await frames(18)
	if not _facing_site("millfield"): return
	check(_work("kilnward") == "complete" and _millfield_lit() and campaign.session.data.hp == campaign.session.max_hp()
		and campaign.session.data.coin == payment and campaign.session.data.progression.xp == earned,
		"the old dispatch shape records sufficient facts for the repair, payment and restored health after reload")


func _millfield_lit() -> bool:
	return get_nodes_in_group(ValleyActivities.MILLFIELD_EMBERS).any(func(node: Node3D):
		return campaign.world.terrain.is_ancestor_of(node) and node.is_visible_in_tree())


func _set_starting_pose(point: Vector2) -> void:
	var chunk := Vector2i(floori(point.x / CampaignTerrain.CHUNK_SIZE), floori(point.y / CampaignTerrain.CHUNK_SIZE))
	var local := point - Vector2(chunk) * CampaignTerrain.CHUNK_SIZE
	var data: Dictionary = campaign.session.data
	data.origin_chunk = [chunk.x, chunk.y]
	data.position = [local.x, samples.height_at(point.x, point.y) + 0.15, local.y]
	data.last_safe_position = data.position.duplicate()
	data.yaw = 0.0


func _visit(id: String) -> bool:
	var point: Vector2 = ValleyRoutes.SITES[id].position
	_set_starting_pose(point + Vector2(0.0, 2.7))
	campaign._resume_journey()
	await frames(18)
	check(_site_resident(id), id + " streams with its authored site geometry")
	return _facing_site(id)


func _move_to(point: Vector2) -> void:
	campaign._close()
	var terrain: Node3D = campaign.world.terrain
	var player: CharacterBody3D = campaign.world.player
	var local := point - Vector2(terrain._global_x(0.0), terrain._global_z(0.0))
	player.position = Vector3(local.x, terrain.height_at(local.x, local.y) + 0.15, local.y)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	terrain.update_chunks(player.position)
	await frames(18)


func _site_resident(id: String) -> bool:
	var point: Vector2 = ValleyRoutes.SITES[id].position
	for site: Node3D in get_nodes_in_group("valley_site"):
		if site.get_meta("id", "") != id: continue
		var absolute: Vector3 = site.global_position + campaign._map_origin()
		return Vector2(absolute.x, absolute.z).is_equal_approx(point)
	return false


func _valley_cache(id: String) -> Node3D:
	for chest: Node3D in get_nodes_in_group("valley_cache"):
		if chest.cache_id == id: return chest
	return null


func _facing_site(id: String) -> bool:
	var target: Dictionary = campaign.world.focused()
	var found: bool = campaign.world.player.is_on_floor() and target.get("id") == id and target.get("kind") == "valley_activity"
	check(found, "the player reaches and faces %s on foot (focus %s, position %s)" % [id, target, campaign.world.player.position])
	return found


func _activity_choice(copy: String) -> bool:
	if campaign.modal.is_empty(): tap(KEY_E)
	return await choose_campaign_button(copy)


func _work(id: String) -> String:
	return campaign.session.data.get("valley", {}).get("work", {}).get(id, "")


func _valley_landmark(id: String, dispatch: bool = false) -> bool:
	var site: Dictionary = ValleyRoutes.SITES[id]
	for marker: Dictionary in campaign._map_landmarks([], ""):
		if marker.get("name") != site.title or marker.get("dispatch", false) != dispatch: continue
		var position: Vector3 = marker.position + campaign._map_origin()
		return Vector2(position.x, position.z).is_equal_approx(site.position)
	return false


func check_bracken_journey(seed: String, expected_approach: String) -> void:
	print("BRACKEN_JOURNEY ", seed, " / ", expected_approach)
	var journey := Session.new(seed, "Mage" if expected_approach == "iron_tally" else "Fighter", Session.PRIMARY_GEOGRAPHY)
	samples = CampaignTerrain.TerrainSamples.new(seed, null, CampaignCoast.new(seed), DistrictLandscape.new(journey.data.district.manifest))
	campaign.session = journey
	campaign.slot = campaign.store.new_slot()
	var fallback := expected_approach == ValleyRoutes.BRACKEN_FALLBACK
	var ridge := expected_approach == "pine_tag"
	if fallback:
		var mine_id := Mine.key(-2, -2)
		var point := Vector2(85, 76)
		var archived := {"chunk": [-2, -2], "position": point, "trail": point, "yaw": 0.0,
			"layout_seed": seed, "name": Mine.generated_name(seed)}
		journey.data[Mine.MINES_FIELD] = {mine_id: Mine.record(archived, Vector3(point.x, 4.95, point.y))}
		journey.data.valley = {"known": {"pinewatch": true, "alderbrook": true, "bracken_stones": true},
			"work": {"pinewatch": "complete", "bracken_stones": "complete"}}
		var duplicate := {"item_id": "emberbound", "gold": 0}
		Loot.grant(journey.data, duplicate)

	var alderbrook: Vector2 = ValleyRoutes.SITES.alderbrook.position
	var bracken: Vector2 = ValleyRoutes.SITES.bracken_stones.position
	var path: Array = ValleyRoutes.BRACKEN_RIDGE_PATH if ridge else ValleyRoutes.BRACKEN_IRON_PATH
	_set_starting_pose(Vector2(-170, -106))
	var saved: bool = campaign.store.save_checkpoint(journey, campaign.slot, "manual")
	check(saved, "%s starts with a valid pre-quest checkpoint" % expected_approach)
	if not saved: return
	campaign.load_journey(campaign.slot)
	await frames(18)
	var right_approach: bool = campaign.world.terrain.bracken_approach() == expected_approach
	check(right_approach, "%s uses its seed and preserves the obstructing older site" % expected_approach)
	if not right_approach: return
	if not await _bracken_walk(Vector2(-170, -132)): return

	if not ridge and not fallback:
		if not await _bracken_interact("alderbrook", alderbrook, Vector2.LEFT, "Ask about the unlit beacon"): return
		var clue: Vector2 = ValleyRoutes.BRACKEN_CLUES[expected_approach].position
		var before: Dictionary = campaign.main_quest_marker()
		var marker := _bracken_landmark()
		check(_bracken_state().stage == "search" and marker.get("name") == "Iron tally"
			and not MapExploration.is_revealed(campaign.world, marker.get("position", Vector3.INF))
			and not before.is_empty() and not before.get("id").is_empty(),
			"the lead marks the known clue while unseen terrain stays dark and the main guide remains active")
		tap(KEY_ESCAPE)
		if not await choose_campaign_button("Valley field notes"): return
		if not await choose_campaign_button("Stop tracking this lead"): return
		check(_bracken_landmark().is_empty() and not campaign.main_quest_marker().is_empty(),
			"untracking the side story keeps the main guide and removes only its side marker")
		if not await choose_campaign_button("Track this lead"): return
		_check_bracken_pin(clue)
		tap(KEY_ESCAPE)
		await settle_menu()
		if not campaign.modal.is_empty():
			tap(KEY_ESCAPE)
			await settle_menu()
		var old_origin: Vector3 = campaign._map_origin()
		await _move_to(Vector2(-1440, -250))
		check(campaign._map_origin() != old_origin and not _site_resident("bracken_stones"),
			"an active Bracken lead survives unloading its sites and rebasing the world")
		_check_bracken_pin(clue)
		var before_fall := _bracken_position()
		campaign.defeat(campaign.world.player.position)
		for frame in 36:
			await physics_frame
			if not campaign.respawn_pending and campaign.world.spawn_checked: break
		check(not campaign.respawn_pending and campaign.world.spawn_checked
			and _bracken_position().distance_to(before_fall) > 100.0 and _bracken_state().stage == "search",
			"campaign defeat and refuge recovery keep the active Bracken lead")
		_check_bracken_pin(clue)
		await _move_to(alderbrook + Vector2(-2.7, 0))

	for index in range(path.size() - 1):
		var point: Vector2 = path[index]
		if not fallback and point == ValleyRoutes.BRACKEN_CLUES[expected_approach].position:
			var toward_start := point.direction_to(path[index - 1])
			if not await _bracken_interact(expected_approach, point, toward_start, "Read the patrol mark"): return
			check(_bracken_state().stage == "light" and _bracken_state().approach == expected_approach,
				"%s clue can progress before or after taking the rumour" % expected_approach)
			campaign.load_journey(campaign.slot)
			await frames(18)
			_check_bracken_pin(bracken)
		if not await _bracken_walk(point): return

	var entry := bracken.direction_to(path[path.size() - 2])
	if fallback:
		if not await _bracken_interact("bracken_stones", bracken, entry, "Read the lantern keeper’s note"): return
		check(_bracken_state().stage == "spare" and _work("bracken_stones") == "complete",
			"visiting the ruin first offers the spare-striker route without resetting the original survey")
		_check_bracken_pin(ValleyRoutes.BRACKEN_SPARE)
		if not await _bracken_walk(bracken): return
		if not await _bracken_interact(ValleyActivities.BRACKEN_SPARE_ID, ValleyRoutes.BRACKEN_SPARE,
				Vector2.DOWN, "Take the spare striker"): return
		entry = Vector2.UP

	var prior_xp: int = campaign.session.data.progression.xp
	var prior_gold: int = campaign.session.data.coin
	var prior_loot: Dictionary = campaign.session.data.loot.duplicate(true)
	if not await _bracken_interact("bracken_stones", bracken, entry, "", false): return
	campaign.store.fail_write = true
	var requested := await choose_campaign_button("Light the search beacon")
	campaign.store.fail_write = false
	if not requested: return
	check(_bracken_state().stage == "light" and campaign.session.data.progression.xp == prior_xp
		and campaign.session.data.coin == prior_gold and campaign.session.data.loot == prior_loot
		and _bracken_lamps(false),
		"%s rolls back the beacon, item and XP when the write fails" % expected_approach)
	if not await choose_campaign_button("Light the search beacon"): return
	await frames(4)
	check(_bracken_state().stage == "complete" and _bracken_lamps(true) and _bracken_landmark().is_empty()
		and campaign.session.data.progression.xp == prior_xp + Session.DistrictSession.Progression.MILESTONES.valley_bracken_lantern
		and campaign.session.data.loot.owned.count("emberbound") == 1
		and campaign.session.data.coin == prior_gold + (10 if fallback else 0),
		"%s resolves one reward, two visible lamps and no stale objective" % expected_approach)
	var invalid: Dictionary = campaign.session.snapshot()
	invalid.state.erase(ValleyActivities.BRACKEN_FIELD)
	check(not campaign.store.validate(invalid).is_empty(), "a saved reward without its one-time completion is invalid")

	campaign.load_journey(campaign.slot)
	await frames(18)
	check(_bracken_state().stage == "complete" and _bracken_lamps(true),
		"%s reloads the completed outcome and lit lamps" % expected_approach)
	if not await _bracken_interact("bracken_stones", bracken, entry, "", false): return
	check(not campaign.buttons.any(func(button: Button) -> bool: return button.text == "Light the search beacon"),
		"the beacon cannot grant another reward on revisit")
	tap(KEY_ESCAPE)
	await settle_menu()
	for index in range(path.size() - 2, -1, -1):
		if not await _bracken_walk(path[index]): return
	if not await _bracken_walk(alderbrook + Vector2(-2.7, 0)): return
	check(_bracken_lamps(true), "%s returns to the visible Alderbrook lamp along its physical trail" % expected_approach)


func _bracken_state() -> Dictionary:
	return ValleyActivities.bracken_record(campaign.session.data)


func _bracken_landmark() -> Dictionary:
	for marker: Dictionary in campaign._map_landmarks([], ""):
		if marker.get("id") == ValleyActivities.BRACKEN_FIELD:
			return marker
	return {}


func _check_bracken_pin(point: Vector2) -> void:
	var mark := _bracken_landmark()
	var actual: Vector3 = mark.get("position", Vector3.INF) + campaign._map_origin()
	check(Vector2(actual.x, actual.z).is_equal_approx(point), "the atlas retains the current side objective’s global position")


func _bracken_lamps(lit: bool) -> bool:
	var lamps: Array = get_nodes_in_group(ValleyActivities.BRACKEN_BEACONS)
	var present: Array = lamps.filter(func(lamp: Node3D) -> bool: return campaign.world.terrain.is_ancestor_of(lamp))
	return present.size() == 2 and present.all(func(lamp: Node3D) -> bool: return lamp.visible == lit)


func _bracken_interact(id: String, target: Vector2, entry: Vector2, caption: String, leave: bool = true) -> bool:
	if not await _bracken_walk(target + entry * 2.6): return false
	await face(target - _bracken_position())
	var hit: Dictionary = campaign.world.focused()
	var focused: bool = hit.get("id") == id
	check(focused, "walking reaches %s (%s)" % [id, hit.get("id", "")])
	if not focused: return false
	tap(KEY_E)
	await settle_menu()
	if caption.is_empty(): return true
	if not await choose_campaign_button(caption): return false
	if leave and not campaign.modal.is_empty():
		tap(KEY_ESCAPE)
		await settle_menu()
	return true


func _bracken_position() -> Vector2:
	var point: Vector3 = campaign.world.player.position + campaign._map_origin()
	return Vector2(point.x, point.z)


func _bracken_walk(target: Vector2) -> bool:
	var from := _bracken_position()
	var distance := from.distance_to(target)
	var steps := maxi(1, ceili(distance / 4.0))
	if distance > 7.0: tap(KEY_SHIFT)
	for index in range(1, steps + 1):
		var next := from.lerp(target, float(index) / steps)
		for frame in 120:
			var delta := next - _bracken_position()
			if delta.length() < 0.48: break
			key(KEY_A, delta.x < -0.29)
			key(KEY_D, delta.x > 0.29)
			key(KEY_W, delta.y < -0.29)
			key(KEY_S, delta.y > 0.29)
			await physics_frame
		if _bracken_position().distance_to(next) > 0.6:
			release_all()
			check(false, "Bracken foot route reaches %s (stopped at %s on way to %s)" % [next, _bracken_position(), target])
			return false
	release_all()
	await frames(5)
	return true
