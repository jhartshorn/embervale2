extends "res://tests/primary_campaign_suite.gd"

const Session = preload("res://src/game/campaign_session.gd")
const Terrain = preload("res://src/world/campaign_terrain.gd")
const Coast = preload("res://src/world/campaign_coast.gd")
const DistrictLandscape = preload("res://src/world/district_landscape.gd")
const DistrictWorld = preload("res://src/world/world.gd")
const Site = preload("res://src/world/split_crown_site.gd")
const Interior = preload("res://src/world/split_crown_interior.gd")


func run() -> void:
	check_seeded_sites()
	campaign = ReplayCampaign.new()
	root.add_child(campaign)
	var directory := OS.get_cache_dir().path_join("embervale-split-crown-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(directory)
	for seed in ["00000002", "00000004"]:
		print("SPLIT_CROWN_JOURNEY ", seed)
		await check_journey(seed)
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
	var sites := 0
	var locations := {}
	var routes := {}
	for index in 48:
		var seed := "%08X" % ((index * 2654435761) & 0xffffffff)
		var terrain := _samples(Session.new(seed, "Fighter", Session.PRIMARY_GEOGRAPHY))
		var plan := Site.plan(seed, terrain)
		terrain.origin_chunk_x = 10
		terrain.origin_chunk_z = -7
		check(Site.plan(seed, terrain) == plan, seed + " yields the same site after rebasing the terrain")
		if not plan.is_empty():
			sites += 1
			locations[plan.position] = true
			var layout := Interior.layout(plan.layout_seed)
			check(layout == Interior.layout(plan.layout_seed), seed + " regenerates the same dungeon")
			check(_length(layout.return_path) < _length(layout.route), seed + " has a shorter route back to the stair")
			routes[str(layout.route)] = true
		terrain.free()
	check(sites >= 4 and sites <= 18, "Split Crown occurs infrequently (%d of 48 sampled seeds)" % sites)
	check(locations.size() >= 2, "different campaign seeds place the circle in different locations")
	check(routes.size() >= 2, "different layout seeds change the physical route")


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


func _use(id: String, yaw: float) -> bool:
	await face(Vector2(-sin(yaw), -cos(yaw)))
	var focused: String = campaign.world.focused().get("id", "")
	check(focused == id, "interacting with %s from its approach (found %s)" % [id, focused])
	if focused != id: return false
	tap(KEY_E)
	await settle_menu()
	return true


func _use_inside(id: String, layout: Dictionary) -> bool:
	var target: Dictionary = layout.targets[id]
	var point: Vector3 = target.approach
	if not await _walk_to(Vector2(point.x, point.z)): return false
	return await _use("split_crown/" + id, target.yaw)


func _enter(site: Dictionary) -> bool:
	var outward := Site.local_approach(site).normalized()
	var approach: Vector2 = site.position + Vector2(outward.x, outward.z) * 2.75
	if not await _walk_to(approach, true): return false
	if not await _use("split_crown/descend", site.yaw): return false
	return await _wait_for_world("split_crown")


func _shortcut_blocked(layout: Dictionary) -> bool:
	var gate: Vector3 = layout.gates["return"]
	var inward: Vector3 = layout.gate_directions["return"]
	var space: PhysicsDirectSpaceState3D = campaign.world.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(gate + inward * 0.85, gate - inward * 0.85, 1)
	return not space.intersect_ray(ray).is_empty()


func _return_agrees() -> bool:
	var state: Dictionary = campaign.session.data.split_crown
	var expected: Array = state.return_position
	var world: Node3D = campaign.world
	var p: Vector3 = world.player.position
	var actual := Vector3(world.terrain._global_x(p.x), p.y, world.terrain._global_z(p.z))
	return actual.distance_to(Vector3(expected[0], expected[1], expected[2])) < 0.6 and world.player.is_on_floor()


func check_journey(seed: String) -> void:
	var journey := Session.new(seed, "Fighter", Session.PRIMARY_GEOGRAPHY)
	var terrain := _samples(journey, true)
	var site := Site.plan(seed, terrain)
	check(not site.is_empty(), "the live-route seed contains Split Crown")
	if site.is_empty():
		terrain.free()
		return
	var start_offset := Site.local_approach(site)
	var start: Vector2 = site.position + Vector2(start_offset.x, start_offset.z)
	var height := Site.ground_height(terrain, start)
	terrain.free()
	var chunk := Vector2i(floori(start.x / Terrain.CHUNK_SIZE), floori(start.y / Terrain.CHUNK_SIZE))
	var relative := start - Vector2(chunk) * Terrain.CHUNK_SIZE
	journey.data.origin_chunk = [chunk.x, chunk.y]
	journey.data.position = [relative.x, height + 0.15, relative.y]
	journey.data.last_safe_position = journey.data.position.duplicate()
	journey.data.yaw = site.yaw
	campaign.session = journey
	campaign.slot = campaign.store.new_slot()
	campaign._resume_journey()
	if not await _wait_for_world("overland"): return
	check(campaign.world.terrain.split_crown_site == site, "the streamed ring matches its seed plan")
	if not await _enter(site): return
	var layout := Interior.layout(site.layout_seed)
	check(_shortcut_blocked(layout), "the return gate visibly blocks the shortcut on first arrival")
	if not await _follow(layout.route.slice(0, 2)): return
	if not await _follow([layout.route[0]]): return
	if not await _use_inside("ascend", layout) or not await _wait_for_world("overland"): return
	check(_return_agrees(), "retreat returns to solid ground at the same circle")
	check(not campaign.session.data.split_crown.shortcut_open, "early retreat keeps the finale unfinished")
	if not await _enter(site): return
	if not await _follow(layout.route.slice(0, 2)): return
	if not await _use_inside("practice", layout): return
	check(campaign.session.data.split_crown.practice_open, "the first counterweight unlocks the outward route")
	if not await _follow(layout.route.slice(1, 3)): return
	var saved_pose: Vector3 = campaign.world.player.position
	tap(KEY_ESCAPE)
	if not await choose_campaign_button("Save Game"): return
	var saved: RefCounted = campaign.store.load_session(campaign.slot)
	check(saved != null and saved.data.campaign_space == "split_crown" and saved.data.split_crown.practice_open,
		"a normal manual checkpoint records the interior and practice gate")
	if saved == null: return
	campaign.load_journey(campaign.slot)
	if not await _wait_for_world("split_crown"): return
	check(campaign.world.player.position.distance_to(saved_pose) < 0.4 and _shortcut_blocked(layout),
		"loading before completion restores the same room and barred return")
	if not await _follow(layout.route.slice(3)): return
	campaign.store.fail_write = true
	var attempted := await _use_inside("complete", layout)
	campaign.store.fail_write = false
	if not attempted: return
	check(not campaign.session.data.split_crown.shortcut_open and _shortcut_blocked(layout),
		"a failed completion checkpoint leaves the return latch retryable")
	if not await _use_inside("complete", layout): return
	await frames(8)
	check(campaign.session.data.split_crown.shortcut_open and not _shortcut_blocked(layout),
		"the final counterweight opens the physical return passage")
	check(not campaign.session.data.split_crown.ossuary_read, "the optional ossuary can be left for a later visit")
	saved = campaign.store.load_session(campaign.slot)
	check(saved != null and saved.data.split_crown.shortcut_open, "the open passage is checkpointed on completion")
	if saved == null: return
	campaign.load_journey(campaign.slot)
	if not await _wait_for_world("split_crown"): return
	check(not _shortcut_blocked(layout), "the return gate stays open on an interior reload")
	var interior_world: Node3D = campaign.world
	if not await _follow(layout.return_path): return
	check(campaign.world == interior_world, "the return passage leads on foot to the original vestibule")
	if not await _use_inside("ascend", layout) or not await _wait_for_world("overland"): return
	check(_return_agrees(), "the shortcut and original stair return safely to Split Crown")
	if not await _enter(site): return
	check(campaign.session.data.split_crown.shortcut_open and not _shortcut_blocked(layout),
		"the return passage stays open after surfacing and descending again")
