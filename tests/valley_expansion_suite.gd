extends "res://tests/primary_campaign_suite.gd"

const ValleyRoutes = preload("res://src/world/valley_routes.gd")
const CampaignTerrain = preload("res://src/world/campaign_terrain.gd")
const CampaignCoast = preload("res://src/world/campaign_coast.gd")
const CampaignSupplies = preload("res://src/world/campaign_supplies.gd")
const DistrictLandscape = preload("res://src/world/district_landscape.gd")
const Night = preload("res://src/game/night_encounters.gd")
const Session = preload("res://src/game/campaign_session.gd")
const Loot = preload("res://src/game/loot.gd")

var samples: RefCounted


func run() -> void:
	check_road_network()
	check_terrain_samples()
	campaign = ReplayCampaign.new()
	root.add_child(campaign)
	var directory := OS.get_cache_dir().path_join("embervale-valley-expansion-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(directory)
	await check_journey()
	await check_shelter_and_roads()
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
		var quiet := true
		for point in [Vector2(-100, -470), Vector2(1100, -310), Vector2(1550, 380)]:
			quiet = quiet and not sampler.valley_routes.is_reserved(point.x, point.y)
			quiet = quiet and is_zero_approx(sampler.valley_routes.road_weight(point.x, point.y))
		check(quiet, seed + " the map retains stretches of wilderness off the network")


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
		and not manager.in_shelter(road_local) and not manager.can_pursue(wild_local, road_local),
		"daytime patrols can roam the wilderness but stop at the new side road")
	campaign.session.data.tick = Night.DUSK_TICK
	await frames(8)
	check(manager.last_night and manager.can_pursue(wild_local, road_local), "dusk opens the unguarded side road to pursuit")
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
