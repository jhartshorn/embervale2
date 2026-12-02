extends "res://tests/primary_campaign_suite.gd"

const Session = preload("res://src/game/campaign_session.gd")
const Terrain = preload("res://src/world/campaign_terrain.gd")
const Coast = preload("res://src/world/campaign_coast.gd")
const DistrictLandscape = preload("res://src/world/district_landscape.gd")
const DistrictWorld = preload("res://src/world/world.gd")
const Site = preload("res://src/world/split_crown_site.gd")
const Interior = preload("res://src/world/split_crown_interior.gd")
const Crown = preload("res://src/game/split_crown.gd")


func run() -> void:
	check_seeded_sites()
	await check_layout_catalogue()
	campaign = ReplayCampaign.new()
	root.add_child(campaign)
	var directory := OS.get_cache_dir().path_join("embervale-split-crown-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(directory)
	for seed in ["00000002", "00000004"]:
		print("SPLIT_CROWN_JOURNEY ", seed)
		await check_journey(seed)
	await check_legacy_checkpoint()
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
	var names := {}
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
			names[plan.name] = true
			check(plan.version == 2 and not String(plan.name).is_empty() and plan.name == Crown.generated_name(plan.layout_seed),
				seed + " generates a stable named site with the expanded room catalogue")
		terrain.free()
	check(sites >= 4 and sites <= 18, "Split Crown occurs infrequently (%d of 48 sampled seeds)" % sites)
	check(locations.size() >= 2, "different campaign seeds place the circle in different locations")
	check(names.size() >= 4, "different campaign seeds name their stone circles differently")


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
	var interior := Interior.build(fixture, seed, false, false)
	await frames(2)
	var space := fixture.get_world_3d().direct_space_state
	var kind := "%s / %s" % [plan.recipe_id, seed]
	var route: Array = plan.route
	var entry := Vector3(Interior.ENTRY_POSE.x, 0.0, Interior.ENTRY_POSE.z)
	var retreat: Vector3 = plan.targets.ascend.approach
	var practice: Vector3 = plan.targets.practice.approach
	var finale: Vector3 = plan.targets.complete.approach
	check(_gate_blocks(space, capsule, plan, "practice") and _gate_blocks(space, capsule, plan, "return"),
		kind + " starts with both gates physically closed")
	check(_capsule_path(space, capsule, [entry, route[0], route[1], practice, route[1], route[0], retreat]),
		kind + " permits practice and retreat with both gates closed")
	check(_reaches_target(space, plan.targets.practice, "practice") and _reaches_target(space, plan.targets.ascend, "ascend"),
		kind + " has clear interactions at the counterweight and stair")
	Interior.refresh(interior, false, true)
	await frames(2)
	var backwards := route.duplicate()
	backwards.reverse()
	backwards.push_front(finale)
	backwards.append(retreat)
	check(_capsule_path(space, capsule, route) and _capsule_path(space, capsule, backwards) \
			and _reaches_target(space, plan.targets.complete, "complete"), kind + " reaches the finale and allows retreat before completion")
	var branch := _ossuary_link(plan)
	check(_capsule_path(space, capsule, branch) and _reaches_target(space, plan.targets.ossuary, "ossuary"),
		kind + " keeps the optional ossuary accessible")
	Interior.refresh(interior, true, true)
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


func _use(id: String, yaw: float, name: String = "") -> bool:
	await face(Vector2(-sin(yaw), -cos(yaw)))
	var interaction: Dictionary = campaign.world.focused()
	var focused: String = interaction.get("id", "")
	check(focused == id, "interacting with %s from its approach (found %s)" % [id, focused])
	if focused != id: return false
	if not name.is_empty():
		check(String(interaction.get("title", "")).contains(name), "the stair interaction names " + name)
	tap(KEY_E)
	await settle_menu()
	return true


func _use_inside(id: String, layout: Dictionary) -> bool:
	var target: Dictionary = layout.targets[id]
	var point: Vector3 = target.approach
	if not await _walk_to(Vector2(point.x, point.z)): return false
	var name: String = Crown.site(campaign.session.data.split_crown).name if id == "ascend" else ""
	return await _use("split_crown/" + id, target.yaw, name)


func _enter(site: Dictionary) -> bool:
	var outward := Site.local_approach(site).normalized()
	var approach: Vector2 = site.position + Vector2(outward.x, outward.z) * 2.75
	if not await _walk_to(approach, true): return false
	if not await _use("split_crown/descend", site.yaw, site.name): return false
	return await _wait_for_world("split_crown")


func _check_surface_name(name: String) -> void:
	await frames(4)
	tap(KEY_M)
	await settle_menu()
	var atlas: Control = campaign.current_map
	check(is_instance_valid(atlas) and atlas.landmarks.any(func(marker: Dictionary): return marker.name == name),
		"the discovered surface map marks " + name)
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
	await _check_surface_name(site.name)
	if not await _enter(site): return
	await _check_inside_name(site.name)
	var layout := Interior.layout(site.layout_seed, site.version)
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
	check(saved.data.split_crown.version == 2 and saved.data.split_crown.name == site.name,
		"the checkpoint stores the generated site name and catalogue version")
	campaign.load_journey(campaign.slot)
	if not await _wait_for_world("split_crown"): return
	var restored_site := Crown.site(campaign.session.data.split_crown)
	var facing_agrees := is_equal_approx(float(restored_site.yaw), float(site.yaw))
	restored_site.yaw = site.yaw
	check(campaign.world.layout == layout and facing_agrees and restored_site == site,
		"loading an interior checkpoint restores its exact named site and layout")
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


func check_legacy_checkpoint() -> void:
	var journey := Session.new("00000002", "Fighter", Session.PRIMARY_GEOGRAPHY)
	var terrain := _samples(journey, true)
	var old_site := Site.plan("00000002", terrain)
	var offset := Site.local_approach(old_site)
	var landing: Vector2 = old_site.position + Vector2(offset.x, offset.z)
	var height := Site.ground_height(terrain, landing)
	terrain.free()
	var legacy := Crown.record(old_site, Vector3(landing.x, height + 0.15, landing.y))
	legacy.version = 1
	legacy.layout_seed = "BFF84595"
	legacy.erase("name")
	legacy.practice_open = true
	legacy.shortcut_open = true
	legacy.ossuary_read = true
	journey.data.split_crown = legacy
	journey.data.campaign_space = "split_crown"
	journey.data.space = "dungeon"
	journey.data.last_safe_space = "dungeon"
	journey.data.position = [-26.3, 0.15, -0.10]
	journey.data.last_safe_position = journey.data.position.duplicate()
	var slot: String = campaign.store.new_slot()
	var saved: bool = campaign.store.save_checkpoint(journey, slot, "manual")
	check(saved, "a v1 interior checkpoint can still be read by the campaign store")
	if not saved: return
	campaign.load_journey(slot)
	if not await _wait_for_world("split_crown"): return
	var layout := Interior.layout(legacy.layout_seed, 1)
	var old_route := [Vector3.ZERO, Vector3(0, 0, -12), Vector3(-24, 0, -12), Vector3(-24, 0, 0)]
	var old_return := [Vector3(-24, 0, 0), Vector3(-12, 0, 0), Vector3.ZERO]
	check(campaign.world.layout == layout and layout.route == old_route and layout.return_path == old_return,
		"the v1 checkpoint mounts the original rooms and return path")
	check(campaign.world.player.position.distance_to(Vector3(-26.3, 0, -0.1)) < 0.4,
		"the v1 checkpoint preserves the pre-expansion interior pose")
	var record: Dictionary = campaign.session.data.split_crown
	check(record.version == 1 and record.practice_open and record.shortcut_open and record.ossuary_read \
			and not _shortcut_blocked(layout), "the old checkpoint keeps the previously opened gates and read inscription")
	await _check_inside_name("Split Crown")
	if not await _follow(layout.return_path): return
	if not await _use_inside("ascend", layout) or not await _wait_for_world("overland"): return
	check(_return_agrees(), "the old return still lands at the saved stone circle")
	await _check_surface_name("Split Crown")
