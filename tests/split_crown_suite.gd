extends "res://tests/primary_campaign_suite.gd"

const Session = preload("res://src/game/campaign_session.gd")
const Terrain = preload("res://src/world/campaign_terrain.gd")
const Coast = preload("res://src/world/campaign_coast.gd")
const DistrictLandscape = preload("res://src/world/district_landscape.gd")
const DistrictWorld = preload("res://src/world/world.gd")
const Site = preload("res://src/world/split_crown_site.gd")
const Interior = preload("res://src/world/split_crown_interior.gd")
const Crown = preload("res://src/game/split_crown.gd")
const Trial = preload("res://src/game/split_crown_trial.gd")
const Loot = preload("res://src/game/loot.gd")
const MapExploration = preload("res://src/game/map_exploration.gd")


func run() -> void:
	check_seeded_sites()
	await check_layout_catalogue()
	campaign = ReplayCampaign.new()
	root.add_child(campaign)
	var directory := OS.get_cache_dir().path_join("embervale-split-crown-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(directory)
	for fixture in [["00000002", "seals"], ["00000004", "guardian"]]:
		print("SPLIT_CROWN_JOURNEY ", fixture[0], " / formerly ", fixture[1])
		await check_journey(fixture[0], fixture[1])
	for version in [1, 2]: await check_legacy_checkpoint(version)
	await check_legacy_checkpoint(2, false)
	release_all()
	for id in campaign.store.slots():
		var folder := directory.path_join(id)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	if DirAccess.dir_exists_absolute(directory): DirAccess.remove_absolute(directory)
	paused = false
	campaign.queue_free()
	await settle_menu()
	OS.delay_msec(100)
	await settle_menu()
	print("SPLIT_CROWN_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func _samples(journey: RefCounted, live_district: bool = false) -> Node3D:
	var terrain := Terrain.new()
	terrain.seed = journey.manifest.seed
	terrain.campaign_coast = Coast.new(terrain.seed)
	var manifest: Dictionary = journey.data.district.manifest
	terrain.district_attachment = DistrictWorld.plan_district(manifest) if live_district else DistrictLandscape.new(manifest)
	terrain.samples = Terrain.TerrainSamples.new(terrain.seed, null, terrain.campaign_coast, terrain.district_attachment)
	return terrain


func check_seeded_sites() -> void:
	var chunks: Array[Vector2i] = []
	for z in range(-16, -2):
		for x in range(-10, 14): chunks.append(Vector2i(x, z))
	for seed: String in ["00000002", "00000004", "9E3779B1"]:
		var terrain := _samples(Session.new(seed, "Fighter", Session.PRIMARY_GEOGRAPHY))
		var by_chunk := {}
		var ids := {}
		var names := {}
		var interiors := {}
		var centers: Array[Vector2] = []
		var spacing := INF
		var valid_plans := true
		for chunk in chunks:
			var plan := Site.plan_chunk(seed, terrain, chunk.x, chunk.y)
			if plan.is_empty(): continue
			by_chunk[chunk] = plan
			ids[plan.id] = true
			names[plan.name] = true
			interiors[plan.layout_seed] = true
			var within_chunk := Rect2(Vector2.ZERO, Vector2.ONE * Terrain.CHUNK_SIZE)
			valid_plans = valid_plans and plan.id == Crown.key(chunk.x, chunk.y) and plan.chunk == [chunk.x, chunk.y] \
				and within_chunk.has_point(plan.position) and plan.version == Crown.VERSION \
				and plan.name == Crown.generated_name(plan.layout_seed)
			var center := _site_point(plan)
			for previous in centers: spacing = minf(spacing, center.distance_to(previous))
			centers.append(center)
		var rate := float(by_chunk.size()) / float(chunks.size())
		check(rate >= 0.05 and rate <= 0.15, "%s creates sparse circles in %d of %d sampled chunks" % [seed, by_chunk.size(), chunks.size()])
		check(valid_plans and ids.size() == by_chunk.size(), seed + " uses unique chunk IDs and stable seed-derived names")
		check(spacing >= 96.0 and names.size() >= 8 and interiors.size() == by_chunk.size(),
			seed + " gives the circles room apart and independent names and layout seeds")
		terrain.origin_chunk_x = 20
		terrain.origin_chunk_z = -17
		var stable := true
		for index in range(chunks.size() - 1, -1, -1):
			var chunk := chunks[index]
			if Site.plan_chunk(seed, terrain, chunk.x, chunk.y) != by_chunk.get(chunk, {}):
				stable = false
				break
		check(stable, seed + " generates the same sites in reverse order from a different world origin")
		terrain.free()


func _chunk_origin(value: Array) -> Vector2:
	return Vector2(value[0], value[1]) * Terrain.CHUNK_SIZE


func _site_point(site: Dictionary) -> Vector2:
	return _chunk_origin(site.chunk) + Vector2(site.position)


func _shape(plan: Dictionary, quarter_turn: int, mirrored: bool) -> String:
	var cells := PackedStringArray()
	var transformed := {}
	var entry: Vector3 = plan.rooms.entry.center
	for id: String in plan.rooms:
		var offset: Vector3 = plan.rooms[id].center - entry
		var point := Vector2(offset.x, offset.z).rotated(float(quarter_turn) * PI * 0.5).round()
		if mirrored: point.x = -point.x
		var coordinates := "%d,%d" % [int(point.x), int(point.y)]
		cells.append(coordinates)
		transformed[id] = coordinates
	cells.sort()
	var edges := PackedStringArray()
	for link: Array in plan.links:
		var ends := PackedStringArray([transformed[link[0]], transformed[link[1]]])
		ends.sort()
		edges.append("-".join(ends))
	edges.sort()
	return ";".join(cells) + "|" + ";".join(edges)


func _unoriented_shape(plan: Dictionary) -> String:
	var shapes := PackedStringArray()
	for quarter_turn in 4:
		for mirrored in [false, true]: shapes.append(_shape(plan, quarter_turn, mirrored))
	shapes.sort()
	return shapes[0]


func check_layout_catalogue() -> void:
	var shapes := {}
	var recipes := {}
	var arrangements := {}
	for index in 384:
		var seed := "%08X" % ((index * 2654435761) & 0xffffffff)
		var plan := Interior.layout(seed)
		recipes[plan.recipe_id] = true
		shapes[_unoriented_shape(plan)] = true
		var orientation := _shape(plan, 0, false)
		if not arrangements.has(orientation): arrangements[orientation] = {"seed": seed, "plan": plan}
	check(recipes.size() == Interior.LAYOUT_COUNT, "the seed sweep exercises every layout recipe")
	check(shapes.size() == Interior.LAYOUT_COUNT and shapes.size() >= 10,
		"the catalogue has %d distinct room and corridor shapes up to symmetry" % shapes.size())
	check(arrangements.size() == Interior.LAYOUT_COUNT * 2, "the seed sweep exercises both orientations of every layout")
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.33
	capsule.height = 1.75
	for sample: Dictionary in arrangements.values():
		check(sample.plan == Interior.layout(sample.seed), sample.seed + " regenerates the same dungeon")
		await _check_layout_geometry(sample.seed, sample.plan, capsule)


func _check_layout_geometry(seed: String, plan: Dictionary, capsule: CapsuleShape3D) -> void:
	var fixture := Node3D.new()
	root.add_child(fixture)
	var trial := Trial.new_record()
	var interior := Interior.build(fixture, seed, false, Crown.VERSION, "Trial circle", trial)
	await frames(2)
	var space := fixture.get_world_3d().direct_space_state
	var kind := "%s / %s" % [plan.recipe_id, seed]
	var route: Array = plan.route
	var entry := Vector3(Interior.ENTRY_POSE.x, 0.0, Interior.ENTRY_POSE.z)
	var retreat: Vector3 = plan.targets.ascend.approach
	var finale: Vector3 = plan.targets.complete.approach
	check(interior.find_children("*", "Label3D", true, false).is_empty(),
		kind + " leaves the stair, offering and cache free of floating captions")
	var lights: Node3D = interior.get_node("ShortcutLights")
	check(not lights.visible and lights.position.is_equal_approx(plan.shortcut_threshold),
		kind + " keeps the shortcut dark while barred")
	check(_gate_blocks(space, capsule, plan, "return"), kind + " starts with the shortcut physically closed")
	check(_capsule_path(space, capsule, [entry, route[0], route[1], route[0], retreat])
		and _reaches_target(space, plan.targets.ascend, "ascend"), kind + " permits a direct retreat to the stair")
	var targets := []
	for area: Area3D in interior.find_children("*", "Area3D", true, false):
		var action: Dictionary = area.get_meta("interaction", {})
		if not action.is_empty(): targets.append(action.id)
	targets.sort()
	check(targets == ["split_crown/ascend", "split_crown/cache", "split_crown/complete", "split_crown/ossuary"],
		kind + " only offers the stair, treasure and optional lore")
	var backwards := route.duplicate()
	backwards.reverse()
	backwards.push_front(finale)
	backwards.append(retreat)
	check(_capsule_path(space, capsule, route) and _capsule_path(space, capsule, backwards) \
			and _reaches_target(space, plan.targets.complete, "complete"), kind + " reaches the finale and allows retreat before completion")
	var branch := _ossuary_link(plan)
	check(_capsule_path(space, capsule, branch) and _reaches_target(space, plan.targets.ossuary, "ossuary"),
		kind + " keeps the optional ossuary accessible")
	var cache: Dictionary = plan.targets.cache
	check(_capsule_path(space, capsule, [plan.rooms.ossuary.center, cache.approach]) and _reaches_target(space, cache, "cache"),
		kind + " lets the player reach and use the cache")
	Interior.refresh(interior, true, trial)
	await frames(2)
	var shortcut: Array = plan.return_path.duplicate()
	shortcut.push_front(finale)
	shortcut.append(retreat)
	check(_length(plan.return_path) < _length(route) and not _gate_blocks(space, capsule, plan, "return") \
			and _capsule_path(space, capsule, shortcut), kind + " opens a physically shorter route to the same stair")
	fixture.queue_free()
	await frames(2)


func _ossuary_link(plan: Dictionary) -> Array:
	for link: Array in plan.links:
		if "ossuary" not in link: continue
		var neighbor: String = link[1] if link[0] == "ossuary" else link[0]
		return [plan.rooms[neighbor].center, plan.rooms.ossuary.center, plan.targets.ossuary.approach]
	return []


func _gate_blocks(space: PhysicsDirectSpaceState3D, capsule: CapsuleShape3D, plan: Dictionary, id: String) -> bool:
	var gate: Vector3 = plan.gates[id]
	gate.y = 0.0
	var normal: Vector3 = plan.gate_directions[id]
	return not _capsule_path(space, capsule, [gate - normal, gate + normal])


func _capsule_path(space: PhysicsDirectSpaceState3D, capsule: CapsuleShape3D, points: Array) -> bool:
	if points.size() < 2: return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	var clearance := Vector3.UP * (capsule.height * 0.5 + 0.03)
	for index in range(1, points.size()):
		var start: Vector3 = points[index - 1]
		var end: Vector3 = points[index]
		query.transform = Transform3D(Basis.IDENTITY, start + clearance)
		query.motion = Vector3.ZERO
		if not space.intersect_shape(query, 1).is_empty(): return false
		query.motion = end - start
		if space.cast_motion(query)[0] < 0.999: return false
		var steps := maxi(1, ceili(start.distance_to(end) / 0.5))
		for step in steps + 1:
			var point := start.lerp(end, float(step) / steps)
			var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.2, point - Vector3.UP * 0.12, 1)
			if space.intersect_ray(ray).is_empty(): return false
	return true


func _reaches_target(space: PhysicsDirectSpaceState3D, target: Dictionary, id: String) -> bool:
	var eye: Vector3 = target.approach + Vector3.UP * 1.15
	var position: Vector3 = target.position
	if eye.distance_to(position) > 3.8: return false
	var ray := PhysicsRayQueryParameters3D.create(eye, position, 1)
	if not space.intersect_ray(ray).is_empty(): return false
	ray.collision_mask = 8
	ray.collide_with_bodies = false
	ray.collide_with_areas = true
	var hit := space.intersect_ray(ray)
	return not hit.is_empty() and hit.collider.get_meta("interaction", {}).get("id") == "split_crown/" + id


func _length(points: Array) -> float:
	var distance := 0.0
	for index in range(1, points.size()):
		var previous: Vector3 = points[index - 1]
		distance += previous.distance_to(points[index])
	return distance


func _wait_for_world(space: String) -> bool:
	for frame in 120:
		if campaign.session.data.campaign_space == space and is_instance_valid(campaign.world) \
				and campaign.world.spawn_checked and campaign.world.player.is_on_floor():
			return true
		await physics_frame
	check(false, "the player reaches grounded " + space)
	return false


func _walk_to(point: Vector2, outdoors: bool = false) -> bool:
	var world: Node3D = campaign.world
	var here := Vector2.INF
	for frame in 720:
		if campaign.world != world: break
		var position: Vector3 = world.player.position
		here = Vector2(position.x, position.z)
		if outdoors: here = Vector2(world.terrain._global_x(position.x), world.terrain._global_z(position.z))
		var delta := point - here
		if delta.length() < 0.55:
			release_all()
			await frames(10)
			return true
		key(KEY_A, delta.x < -0.3)
		key(KEY_D, delta.x > 0.3)
		key(KEY_W, delta.y < -0.3)
		key(KEY_S, delta.y > 0.3)
		await physics_frame
	release_all()
	check(false, "walking reaches %s (last observed at %s)" % [point, here])
	return false


func _follow(points: Array) -> bool:
	for point: Vector3 in points:
		if not await _walk_to(Vector2(point.x, point.z)): return false
	return true


func _use(id: String, yaw: float, name: String = "", site_id: String = "") -> bool:
	await face(Vector2(-sin(yaw), -cos(yaw)))
	var interaction: Dictionary = campaign.world.focused()
	var focused: String = interaction.get("id", "")
	check(focused == id, "interacting with %s from its approach (found %s)" % [id, focused])
	if focused != id: return false
	if not site_id.is_empty():
		check(interaction.get("site_id") == site_id, "the streamed stair targets " + site_id)
		if interaction.get("site_id") != site_id: return false
	if not name.is_empty():
		check(String(interaction.get("title", "")).contains(name), "the stair interaction names " + name)
	tap(KEY_E)
	await settle_menu()
	return true


func _use_inside(id: String, layout: Dictionary) -> bool:
	var name: String = Crown.site_name(Crown.active_record(campaign.session.data)) if id == "ascend" else ""
	return await _use_socket(id, layout.targets[id], name)


func _use_socket(id: String, target: Dictionary, name: String = "") -> bool:
	var point: Vector3 = target.approach
	if not await _walk_to(Vector2(point.x, point.z)): return false
	return await _use("split_crown/" + id, target.yaw, name)


func _enter(site: Dictionary) -> bool:
	var outward := Site.local_approach(site).normalized()
	var approach := _site_point(site) + Vector2(outward.x, outward.z) * 2.75
	if not await _walk_to(approach, true): return false
	if not await _use("split_crown/descend", site.yaw, site.name, site.id): return false
	if not await _wait_for_world("split_crown"): return false
	var active: bool = campaign.session.data.get("active_stone_circle", "") == site.id
	check(active, "the active interior belongs to " + site.id)
	return active


func _check_interrupted_first_descent(site: Dictionary) -> bool:
	var outward := Site.local_approach(site).normalized()
	var approach := _site_point(site) + Vector2(outward.x, outward.z) * 2.75
	if not await _walk_to(approach, true): return false
	await face(Vector2(-sin(site.yaw), -cos(site.yaw)))
	if campaign.world.focused().get("site_id") != site.id:
		check(false, "the interruption fixture reaches the first circle's stair")
		return false
	var source: Node3D = campaign.world
	var live: RefCounted = campaign.session
	var before: Dictionary = _circle(site.id).duplicate(true)
	tap(KEY_E)
	check(campaign.checkpoint_loading, "first descent starts landing validation")
	campaign.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await settle_checkpoint_load()
	var preserved: bool = campaign.world == source and campaign.session == live and _circle(site.id) == before
	check(preserved and not _circle(site.id).has("trial") and not live.in_site_dungeon() and paused,
		"interrupting first descent preserves the live surface and leaves the seeded trial unstarted")
	campaign.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	return preserved


func _check_surface_site(site: Dictionary, known: bool = true) -> void:
	await frames(4)
	tap(KEY_M)
	await settle_menu()
	var atlas: Control = campaign.current_map
	var origin: Vector3 = campaign._map_origin()
	var absolute := _site_point(site)
	var marker_found := false
	if is_instance_valid(atlas):
		for marker: Dictionary in atlas.landmarks:
			var point: Vector3 = marker.position + origin
			if marker.name == site.name and Vector2(point.x, point.z).is_equal_approx(absolute):
				marker_found = true
				break
	check(is_instance_valid(atlas) and marker_found == known,
		"the surface map %s %s at its site" % ["marks" if known else "keeps undiscovered", site.name])
	tap(KEY_ESCAPE)
	await settle_menu()


func _check_inside_name(name: String) -> void:
	await settle_menu()
	check(campaign.hud.text.begins_with(name + " · Indoors"), "the interior HUD names " + name)
	tap(KEY_M)
	await settle_menu()
	var atlas: Control = campaign.current_map
	check(campaign.modal == name + " map" and is_instance_valid(atlas) \
			and atlas.landmarks.any(func(marker: Dictionary): return marker.name == "Surface stair"),
		"the interior map names " + name + " and marks its surface stair")
	if is_instance_valid(atlas):
		var bounds: Rect2 = campaign.world.map_bounds()
		var first: Vector2 = atlas.world_to_map(Vector3(bounds.position.x, 0.0, bounds.position.y))
		var last: Vector2 = atlas.world_to_map(Vector3(bounds.end.x, 0.0, bounds.end.y))
		var frame := Rect2(Vector2.ZERO, atlas.size)
		check(frame.has_point(first) and frame.has_point(last), "the map initially fits all rooms at " + name)
	tap(KEY_ESCAPE)
	await settle_menu()


func _shortcut_blocked(layout: Dictionary) -> bool:
	var gate: Vector3 = layout.gates["return"]
	var inward: Vector3 = layout.gate_directions["return"]
	var space: PhysicsDirectSpaceState3D = campaign.world.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(gate + inward * 0.85, gate - inward * 0.85, 1)
	return not space.intersect_ray(ray).is_empty()


func _circle(site_id: String) -> Dictionary:
	return campaign.session.data.get("stone_circles", {}).get(site_id, {})


func _return_agrees(site_id: String) -> bool:
	var state := _circle(site_id)
	if state.is_empty(): return false
	var expected: Array = state.return_position
	var origin := _chunk_origin(state.chunk)
	var world: Node3D = campaign.world
	var p: Vector3 = world.player.position
	var actual := Vector3(world.terrain._global_x(p.x), p.y, world.terrain._global_z(p.z))
	return not campaign.session.data.has("active_stone_circle") and world.player.is_on_floor() \
		and actual.distance_to(Vector3(origin.x + expected[0], expected[1], origin.y + expected[2])) < 0.6


func _live_pair(seed: String, terrain: Node3D, legacy_kind: String) -> Array[Dictionary]:
	var first := {}
	for z in range(-8, -3):
		for x in range(-14, 14):
			var site := Site.plan_chunk(seed, terrain, x, z)
			if site.is_empty(): continue
			if first.is_empty():
				if Trial.legacy_plan(site.layout_seed).kind == legacy_kind: first = site
				continue
			var gap := (_site_point(site) - _chunk_origin(first.chunk)).abs()
			if maxf(gap.x, gap.y) > 1100.0 and site.name != first.name \
					and Interior.layout(site.layout_seed).recipe_id != Interior.layout(first.layout_seed).recipe_id:
				return [first, site]
	return []


func _travel_to_second_site(site: Dictionary) -> void:
	# Stage only the long overland leg. Entry and both dungeon walks use the
	# normal controls. Keep the live world so its usual rebasing can run.
	var world: Node3D = campaign.world
	var terrain: Node3D = world.terrain
	var player: CharacterBody3D = world.player
	var origin := Vector2(terrain._global_x(0.0), terrain._global_z(0.0))
	var offset := Site.local_approach(site)
	var start := _site_point(site) + Vector2(offset.x, offset.z)
	var local := start - origin
	var height := Site.ground_height_for(terrain, site, Vector2(offset.x, offset.z))
	player.position = Vector3(local.x, height + 0.15, local.y)
	player.last_ground = player.position
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	terrain.update_chunks(player.position)
	await frames(24)
	var rebased := Vector2(terrain._global_x(0.0), terrain._global_z(0.0))
	check(campaign.world == world and origin != rebased and player.is_on_floor(),
		"the live campaign rebases and settles the traveller at the second circle")


func check_journey(seed: String, legacy_kind: String) -> void:
	var calling := "Mage" if legacy_kind == Trial.SEALS else "Fighter"
	var journey := Session.new(seed, calling, Session.PRIMARY_GEOGRAPHY)
	var terrain := _samples(journey, true)
	var pair := _live_pair(seed, terrain, legacy_kind)
	check(pair.size() == 2, "the live-route seed generates two named circles far enough apart to rebase")
	if pair.size() != 2:
		terrain.free()
		return
	var site := pair[0]
	var second := pair[1]
	var start_offset := Site.local_approach(site)
	var start: Vector2 = site.position + Vector2(start_offset.x, start_offset.z)
	var height := Site.ground_height_for(terrain, site, Vector2(start_offset.x, start_offset.z))
	terrain.free()
	journey.data.origin_chunk = site.chunk.duplicate()
	journey.data.position = [start.x, height + 0.15, start.y]
	journey.data.last_safe_position = journey.data.position.duplicate()
	journey.data.yaw = site.yaw
	campaign.session = journey
	campaign.slot = campaign.store.new_slot()
	campaign._resume_journey()
	if not await _wait_for_world("overland"): return
	check(campaign.world.terrain.stone_circle_sites.get(site.id, {}) == site, "the streamed ring matches its seed plan")
	await _check_surface_site(site)
	await _check_surface_site(second, false)
	check(not _circle(site.id).is_empty() and _circle(second.id).is_empty(), "each circle is discovered on its own approach")
	if legacy_kind == Trial.SEALS and not await _check_interrupted_first_descent(site): return
	if not await _enter(site): return
	await _check_inside_name(site.name)
	var layout := Interior.layout(site.layout_seed, site.version)
	check(MapExploration.is_revealed(campaign.world, campaign.world.player.global_position)
		and not MapExploration.is_revealed(campaign.world, layout.rooms.finale.center),
		"a new circle reveals its entry and keeps its distant burial chamber blacked out")
	var assigned: Dictionary = _circle(site.id).get("trial", {}).duplicate(true)
	check(assigned == Trial.new_record() and is_instance_valid(campaign.world.trial_guardian)
		and campaign._split_crown_objective() == "Defeat the burial guardian",
		"the first descent sets a combat goal even in a former seal dungeon")
	var marker: Dictionary = campaign.main_quest_marker()
	check(marker.get("id") == "split_crown/finale" and not marker.has("input")
		and marker.destination == campaign.world.trial_guardian.global_position and marker.position.z < 0.0,
		"the guide leads through the outward passage towards the guardian")
	_check_trial_validation(site.id)
	check(_shortcut_blocked(layout), "the return gate visibly blocks the shortcut on first arrival")
	if not await _follow(layout.route.slice(0, 2)): return
	if not await _follow([layout.route[0]]): return
	if not await _use_inside("ascend", layout) or not await _wait_for_world("overland"): return
	check(_return_agrees(site.id), "retreat returns to solid ground at the same circle")
	check(not _circle(site.id).shortcut_open, "early retreat keeps the finale unfinished")
	if not await _enter(site): return
	check(_circle(site.id).get("trial", {}) == assigned, "retreat and re-entry preserve the initial trial")
	check(MapExploration.is_revealed(campaign.world, layout.rooms.practice.center),
		"the walked route through the circle stays discovered on re-entry")
	if not await _follow(layout.route.slice(0, 2)): return
	if not await _follow(layout.route.slice(1, 3)): return
	var visit_cache := legacy_kind == Trial.SEALS
	if visit_cache and not await _exercise_cache(layout): return
	var saved_trial: Dictionary = _circle(site.id).trial.duplicate(true)
	var supplies := Vector2i(campaign.session.data.coin, campaign.session.data.potions)
	var saved_pose: Vector3 = campaign.world.player.position
	tap(KEY_ESCAPE)
	if not await choose_campaign_button("Save Game"): return
	var saved: RefCounted = campaign.store.load_session(campaign.slot)
	check(saved != null and saved.data.campaign_space == "split_crown" and saved.data.active_stone_circle == site.id \
			and Crown.active_record(saved.data).practice_open,
		"a normal manual checkpoint records the interior with the old gate open")
	if saved == null: return
	var saved_record := Crown.active_record(saved.data)
	check(saved_record.version == Crown.VERSION and saved_record.name == site.name,
		"the checkpoint stores the generated site name and catalogue version")
	campaign.load_journey(campaign.slot)
	if not await _wait_for_world("split_crown"): return
	var restored_site := Crown.site(_circle(site.id), site.id)
	var facing_agrees := is_equal_approx(float(restored_site.yaw), float(site.yaw))
	restored_site.yaw = site.yaw
	check(campaign.world.layout == layout and facing_agrees and restored_site == site,
		"loading an interior checkpoint restores its exact named site and layout")
	check(campaign.world.player.position.distance_to(saved_pose) < 0.4 and _shortcut_blocked(layout),
		"loading before completion restores the same room and barred return")
	check(_circle(site.id).trial == saved_trial, "reloading mid-run preserves the cache and trial state")
	if visit_cache:
		check(Vector2i(campaign.session.data.coin, campaign.session.data.potions) == supplies, "the claimed cache reward survives reloading")
	if not await _follow(layout.route.slice(3)): return
	if not await _defeat_guardian(layout, site.id): return
	marker = campaign.main_quest_marker()
	check(marker.get("id") == "split_crown/complete" and marker.get("action") == "Claim the masons’ offering"
		and marker.destination == layout.targets.complete.position and marker.get("input") == "interact",
		"the guide immediately points to the offering on victory")
	var coin_before_open: int = campaign.session.data.coin
	var dish: Node3D = campaign.world.interior.get_node("MasonsOffering/Coins")
	check(dish.visible, "the trial has a visible offering in the burial chamber")
	campaign.store.fail_write = true
	var attempted := await _use_inside("complete", layout)
	campaign.store.fail_write = false
	if not attempted: return
	check(not _circle(site.id).shortcut_open and _shortcut_blocked(layout),
		"a failed completion checkpoint leaves the return latch retryable")
	check(dish.visible and campaign.session.data.coin == coin_before_open,
		"a failed completion checkpoint rolls back the trial offering")
	if not await _use_inside("complete", layout): return
	await frames(8)
	check(_circle(site.id).shortcut_open and not _shortcut_blocked(layout),
		"claiming the offering opens the physical return passage")
	marker = campaign.main_quest_marker()
	check(marker.get("id") == "split_crown/ascend" and marker.destination == layout.targets.ascend.position,
		"the guide directs the player to the stair after collecting the offering")
	check(not dish.visible and campaign.session.data.coin == coin_before_open + 5,
		"the first return opening empties the dish and pays the trial offering")
	check(campaign.world.interior.get_node("ShortcutLights").is_visible_in_tree()
		and campaign.world.map_landmarks().any(func(mark: Dictionary):
			return mark.get("kind") == "dungeon_shortcut" and mark.position == layout.shortcut_threshold),
		"opening the return passage lights the doorway and marks it on the map")
	check(not _circle(site.id).ossuary_read, "the optional ossuary can be left for a later visit")
	saved = campaign.store.load_session(campaign.slot)
	check(saved != null and Crown.active_record(saved.data).shortcut_open, "the open passage is checkpointed on completion")
	if saved == null: return
	campaign.load_journey(campaign.slot)
	if not await _wait_for_world("split_crown"): return
	check(not _shortcut_blocked(layout), "the return gate stays open on an interior reload")
	check(not campaign.world.interior.get_node("MasonsOffering/Coins").visible,
		"the claimed offering dish stays empty after reload")
	campaign._interact_split_crown({"id": "split_crown/complete"})
	check(campaign.session.data.coin == coin_before_open + 5, "the offering stays saved and cannot be claimed twice")
	var interior_world: Node3D = campaign.world
	if not await _follow(layout.return_path): return
	check(campaign.world == interior_world, "the return passage leads on foot to the original vestibule")
	if not await _use_inside("ascend", layout) or not await _wait_for_world("overland"): return
	check(_return_agrees(site.id), "the shortcut and original stair return safely to the first circle")
	if not await _enter(site): return
	check(_circle(site.id).shortcut_open and not _shortcut_blocked(layout),
		"the return passage stays open after surfacing and descending again")
	check(not is_instance_valid(campaign.world.trial_guardian), "the defeated guardian does not return on another descent")
	check(_circle(site.id).trial.cache_taken == visit_cache, "the optional cache stays independent of the guardian")
	if not await _use_inside("ascend", layout) or not await _wait_for_world("overland"): return
	await _check_second_site(site, second)
	if legacy_kind == Trial.SEALS: await _check_old_seals(site, layout)


func _follow_section(route: Array, from: int, to: int) -> bool:
	var section := route.slice(mini(from, to), maxi(from, to) + 1)
	if from > to: section.reverse()
	return await _follow(section)


func _exercise_cache(layout: Dictionary) -> bool:
	var branch := _ossuary_link(layout)
	var junction: int = layout.route.find(branch[0])
	if not await _follow_section(layout.route, 2, junction): return false
	if not await _follow(branch.slice(0, 2)): return false
	var before: Dictionary = campaign.session.data.duplicate(true)
	var expected := before.duplicate(true)
	Loot.grant(expected, Loot.roll(campaign.session.manifest.seed, before[Crown.ACTIVE_FIELD] + "/cache", "dungeon"))
	campaign.store.fail_write = true
	var attempted := await _use_inside("cache", layout)
	campaign.store.fail_write = false
	if not attempted: return false
	check(not Crown.active_record(campaign.session.data).trial.cache_taken and _same_cache_supplies(before),
		"a failed cache checkpoint rolls back both the loot and the chest")
	if not await _use_inside("cache", layout): return false
	check(Crown.active_record(campaign.session.data).trial.cache_taken and _same_cache_supplies(expected),
		"the cached reward is seeded and granted exactly once")
	await frames(4)
	check(campaign.world.focused().get("id", "") != "split_crown/cache", "a claimed cache stops offering the reward")
	# Even an action already queued at the moment of the checkpoint cannot pay twice.
	campaign._interact_split_crown({"id": "split_crown/cache"})
	check(_same_cache_supplies(expected),
		"replaying the stale cache action cannot duplicate the reward")
	if not await _follow([branch[1], branch[0]]): return false
	return await _follow_section(layout.route, junction, 2)


func _same_cache_supplies(expected: Dictionary) -> bool:
	var state: Dictionary = campaign.session.data
	return state.coin == expected.coin and state.potions == expected.potions and state.loot == expected.loot


func _check_trial_validation(site_id: String) -> void:
	var snapshot: Dictionary = campaign.session.snapshot()
	snapshot.revision = "1"
	check(campaign.store.validate(snapshot).is_empty(), "the real trial produces a valid interior checkpoint")
	var bypass := snapshot.duplicate(true)
	bypass.state.stone_circles[site_id].shortcut_open = true
	check(not campaign.store.validate(bypass).is_empty(), "an undefeated guardian cannot have an open shortcut")
	bypass.state.stone_circles[site_id].trial.kind = Trial.SEALS
	check(not campaign.store.validate(bypass).is_empty(), "the current catalogue rejects a forged seal trial")
	var foreign_kill := snapshot.duplicate(true)
	foreign_kill.state.kills[Trial.guardian_id(Crown.key(900000, 900000))] = true
	check(not campaign.store.validate(foreign_kill).is_empty(), "the save validator rejects a guardian kill for an unknown circle")


func _check_old_seals(site: Dictionary, layout: Dictionary) -> void:
	# This fixture predates guardian-only trials. Restore a partially lit
	# sequence inside the chamber, with the optional chest already looted.
	var journey := Session.new("00000002", "Fighter", Session.PRIMARY_GEOGRAPHY)
	var circle := _circle(site.id).duplicate(true)
	var trial := Trial.legacy_plan(site.layout_seed)
	trial.merge({"version": 1, "clue_read": true, "seal_progress": 1, "cache_taken": true})
	circle.trial = trial
	circle.shortcut_open = false
	journey.data[Crown.CIRCLES_FIELD] = {site.id: circle}
	journey.data[Crown.ACTIVE_FIELD] = site.id
	journey.data.origin_chunk = site.chunk.duplicate()
	journey.data.campaign_space = Crown.ID
	journey.data.space = "dungeon"
	journey.data.last_safe_space = "dungeon"
	var point: Vector3 = layout.targets.complete.approach
	journey.data.position = [point.x, 0.15, point.z]
	journey.data.last_safe_position = journey.data.position.duplicate()
	var snapshot := journey.snapshot()
	snapshot.revision = "1"
	snapshot.state.stone_circles[site.id].trial.order.reverse()
	check(not campaign.store.validate(snapshot).is_empty(), "old checkpoints still reject altered seal orders")
	var slot: String = campaign.store.new_slot()
	var saved: bool = campaign.store.save_checkpoint(journey, slot, "manual")
	check(saved, "the old partial sequence remains loadable")
	if not saved: return
	campaign.load_journey(slot)
	if not await _wait_for_world(Crown.ID): return
	check(not is_instance_valid(campaign.world.trial_guardian) and _circle(site.id).trial == trial
		and campaign._split_crown_objective() == "Claim the masons’ offering",
		"old seal progress and loot survive without a new fight or puzzle")
	var before: int = campaign.session.data.coin
	if not await _use_inside("complete", layout): return
	var restored: RefCounted = campaign.store.load_session(slot)
	check(restored != null and Crown.active_record(restored.data).shortcut_open and restored.data.coin == before + 5,
		"taking the offering in a retired trial saves the unlocked passage")


func _guardian_strike_point(layout: Dictionary, guardian: Node3D) -> Vector3:
	var center: Vector3 = layout.rooms.finale.center
	var target := Vector3(guardian.position.x, 0.0, guardian.position.z)
	var space: PhysicsDirectSpaceState3D = campaign.world.get_world_3d().direct_space_state
	for direction: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.RIGHT, Vector3.LEFT]:
		var point := target + direction * 1.6
		if _capsule_path(space, campaign.world.player.capsule, [center, point]): return point
	return Vector3.INF


func _defeat_guardian(layout: Dictionary, site_id: String) -> bool:
	var guardian: CharacterBody3D = campaign.world.trial_guardian
	var enemy_id := Trial.guardian_id(site_id)
	check(is_instance_valid(guardian) and guardian.id == enemy_id, "the finale spawns its own trial guardian")
	if not is_instance_valid(guardian): return false
	# Keep one strike reproducible. The bounds and safe retreat are checked
	# with the active guardian before and after checkpointing the wound.
	guardian.set_physics_process(false)
	if not await _use_inside("complete", layout): return false
	check(not _circle(site_id).shortcut_open and _shortcut_blocked(layout), "the offering remains protected while the guardian lives")
	var strike := _guardian_strike_point(layout, guardian)
	check(strike.is_finite(), "the guardian can be reached from the burial chamber")
	if not strike.is_finite() or not await _follow([layout.rooms.finale.center, strike]): return false
	var delta: Vector3 = guardian.position - campaign.world.player.position
	await face(Vector2(delta.x, delta.z))
	var full_health: int = guardian.hp
	tap(KEY_Q)
	await frames(58)
	var wounded: int = guardian.hp
	check(wounded > 0 and wounded < full_health and campaign.session.data.enemy_hp.get(enemy_id) == wounded,
		"a normal heavy attack wounds the guardian and updates the campaign ledger")
	if wounded >= full_health or wounded <= 0: return false
	var outside: Vector3 = layout.route[-2]
	if not await _follow([layout.rooms.finale.center, outside]): return false
	guardian.set_physics_process(true)
	await frames(8)
	check(not campaign.world.in_shelter(guardian.position) and not campaign.world.can_pursue(guardian.position, outside) \
		and campaign.world.player.safe_to_save(),
		"the live guardian cannot pursue the retreat outside the burial chamber")
	tap(KEY_ESCAPE)
	if not await choose_campaign_button("Save Game"): return false
	campaign.load_journey(campaign.slot)
	if not await _wait_for_world("split_crown"): return false
	guardian = campaign.world.trial_guardian
	check(is_instance_valid(guardian) and guardian.hp == wounded and not campaign.session.data.kills.has(enemy_id),
		"the wounded guardian retains its health across an ordinary checkpoint reload")
	if not is_instance_valid(guardian): return false
	var gold: int = campaign.session.data.coin
	# Approach through the open centre, clear of the tomb and offering.
	if not await _follow([layout.rooms.finale.center]): return false
	var reach := 3.8 if campaign.session.data.calling == "Mage" else 1.7
	for frame in 240:
		if not is_instance_valid(guardian) or guardian.hp <= 0: break
		delta = guardian.position - campaign.world.player.position
		var offset := Vector2(delta.x, delta.z)
		var closing := offset.length() > reach
		key(KEY_W, closing and offset.y < -0.45)
		key(KEY_S, closing and offset.y > 0.45)
		key(KEY_A, closing and offset.x < -0.45)
		key(KEY_D, closing and offset.x > 0.45)
		if not closing and frame % 12 == 0:
			await face(offset)
			tap(KEY_Q)
		await physics_frame
	release_all()
	if is_instance_valid(guardian) and guardian.hp <= 0: guardian.hit(1)
	await frames(30)
	check(campaign.session.data.kills.get(enemy_id, false) and campaign.session.data.coin == gold + 4,
		"the %s defeats a live guardian and gets one combat reward" % campaign.session.data.calling)
	return campaign.session.data.kills.get(enemy_id, false)


func _check_second_site(first: Dictionary, second: Dictionary) -> void:
	var original_slot: String = campaign.slot
	await _travel_to_second_site(second)
	var resident: Dictionary = campaign.world.terrain.stone_circle_sites
	check(resident.get(second.id, {}) == second and not resident.has(first.id),
		"the second circle streams consistently after the first leaves the loaded chunks")
	await _check_surface_site(first)
	await _check_surface_site(second)
	if not await _enter(second): return
	await _check_inside_name(second.name)
	var layout := Interior.layout(second.layout_seed, second.version)
	check(not MapExploration.is_revealed(campaign.world, layout.rooms.finale.center),
		"visiting the first circle does not reveal the second circle's burial chamber")
	check(campaign.slot == original_slot and campaign.world.layout == layout and _circle(first.id).shortcut_open,
		"the same journey retains the first site’s completion while entering a different layout")
	check(_circle(second.id).practice_open and not _circle(second.id).shortcut_open and _shortcut_blocked(layout),
		"opening the first shortcut does not open the second")
	check(_circle(second.id).get("trial", {}) == Trial.new_record() \
		and not campaign.session.data.kills.has(Trial.guardian_id(second.id)),
		"neither the solved trial nor its rewards carry over to the second circle")
	tap(KEY_ESCAPE)
	if not await choose_campaign_button("Save Game"): return
	campaign.load_journey(original_slot)
	if not await _wait_for_world("split_crown"): return
	check(campaign.session.data.active_stone_circle == second.id and _circle(first.id).shortcut_open \
			and not _circle(second.id).shortcut_open and _shortcut_blocked(layout),
		"a reload restores the second interior and keeps the two sites’ gate states separate")
	if not await _use_inside("ascend", layout) or not await _wait_for_world("overland"): return
	check(_return_agrees(second.id), "the second stair returns to its own position in the same campaign")


func check_legacy_checkpoint(version: int, completed: bool = true) -> void:
	var journey := Session.new("00000002", "Fighter", Session.PRIMARY_GEOGRAPHY)
	var terrain := _samples(journey, true)
	# This is the old single-site record for seed 00000002, before positions
	# became chunk-local. In v1 there was no name in the checkpoint.
	var center := Vector2(1485.0, 131.0)
	var old_site := {"chunk": [11, 1], "position": Vector2(77.0, 3.0), "yaw": 0.45251889124625277}
	var offset := Site.local_approach(old_site)
	var landing := center + Vector2(offset.x, offset.z)
	var height := Site.ground_height_for(terrain, old_site, Vector2(offset.x, offset.z))
	terrain.free()
	var legacy := {"version": version, "layout_seed": "BFF84595", "yaw": old_site.yaw,
		"position": [center.x, center.y], "trail": [1501.251953125, 164.32746887207],
		"return_position": [landing.x, height + 0.15, landing.y],
		"practice_open": true, "shortcut_open": completed, "ossuary_read": true}
	var name := "Split Crown" if version == 1 else "Riven Stones"
	if version == 2: legacy.name = name
	journey.data.erase("stone_circles")
	journey.data.erase("active_stone_circle")
	journey.data.split_crown = legacy
	journey.data.campaign_space = "split_crown"
	journey.data.space = "dungeon"
	journey.data.last_safe_space = "dungeon"
	var layout := Interior.layout(legacy.layout_seed, version)
	var expected: Vector3 = layout.targets.complete.approach
	journey.data.position = [expected.x, 0.15, expected.z]
	journey.data.last_safe_position = journey.data.position.duplicate()
	var slot: String = campaign.store.new_slot()
	var saved: bool = campaign.store.save_checkpoint(journey, slot, "manual")
	check(saved, "a v%d interior checkpoint can still be read by the campaign store" % version)
	if not saved: return
	campaign.load_journey(slot)
	if not await _wait_for_world("split_crown"): return
	if version == 1:
		var old_route := [Vector3.ZERO, Vector3(0, 0, -12), Vector3(-24, 0, -12), Vector3(-24, 0, 0)]
		var old_return := [Vector3(-24, 0, 0), Vector3(-12, 0, 0), Vector3.ZERO]
		check(layout.route == old_route and layout.return_path == old_return, "the v1 layout keeps its original rooms and return path")
	check(campaign.world.layout == layout and campaign.world.player.position.distance_to(expected) < 0.4,
		"the v%d checkpoint keeps its interior layout and pose" % version)
	var record := Crown.active_record(campaign.session.data)
	check(campaign.session.data.get("active_stone_circle") == Crown.ID and not campaign.session.data.has("split_crown") \
			and record.version == version and record.practice_open and record.shortcut_open == completed and record.ossuary_read \
			and _shortcut_blocked(layout) != completed, "the migrated circle keeps its prior gate and inscription state")
	check(not record.has("trial") and not is_instance_valid(campaign.world.trial_guardian),
		"loading an existing interior does not add a trial under the traveller")
	await _check_inside_name(name)
	var route: Array = layout.return_path if completed else layout.route.duplicate()
	if not completed: route.reverse()
	if not await _follow(route): return
	if not await _use_inside("ascend", layout) or not await _wait_for_world("overland"): return
	check(_return_agrees(Crown.ID), "the old return still lands at the saved stone circle")
	var site := Crown.site(_circle(Crown.ID), Crown.ID)
	await _check_surface_site(site)
	if not await _enter(site): return
	var expected_trial := {} if completed else Trial.new_record()
	check(_circle(Crown.ID).get("trial", {}) == expected_trial and _circle(Crown.ID).shortcut_open == completed,
		"a fresh descent assigns the trial only if the old circle was unfinished")
