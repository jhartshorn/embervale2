extends "res://tests/split_crown_suite.gd"

const Mine = preload("res://src/game/abandoned_mine.gd")
const MineSite = preload("res://src/world/abandoned_mine_site.gd")
const MineInterior = preload("res://src/world/abandoned_mine_interior.gd")
const SteamVent = preload("res://src/world/mine_steam_vent.gd")
const Valley = preload("res://src/game/valley_activities.gd")
const ValleyRoutes = preload("res://src/world/valley_routes.gd")
const CampaignEnemy = preload("res://src/world/campaign_enemies.gd").CampaignEnemy
const PREFIX := "abandoned_mine/"


func run() -> void:
	check_mine_seeds()
	await check_mine_layouts()
	check_steam_vent()
	campaign = ReplayCampaign.new()
	root.add_child(campaign)
	var directory := OS.get_cache_dir().path_join("embervale-abandoned-mine-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(directory)
	await check_mine_journey()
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
	print("ABANDONED_MINE_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func check_mine_seeds() -> void:
	var chunks: Array[Vector2i] = []
	for z in range(-16, -2):
		for x in range(-10, 14): chunks.append(Vector2i(x, z))
	for seed: String in ["00000002", "00000004", "9E3779B1"]:
		var terrain := _samples(Session.new(seed, "Fighter", Session.PRIMARY_GEOGRAPHY))
		var mines := {}
		var circles: Array[Vector2] = []
		var identities := {}
		var names := {}
		var interiors := {}
		var eligible := true
		for chunk in chunks:
			var circle := Site.plan_chunk(seed, terrain, chunk.x, chunk.y)
			if not circle.is_empty(): circles.append(_site_point(circle))
			var mine := MineSite.plan_chunk(seed, terrain, chunk.x, chunk.y)
			if mine.is_empty(): continue
			mines[chunk] = mine
			identities[mine.id] = true
			names[mine.name] = true
			interiors[mine.layout_seed] = true
			var bounds := Rect2(Vector2.ZERO, Vector2.ONE * Terrain.CHUNK_SIZE)
			eligible = eligible and circle.is_empty() and mine.id == Mine.key(chunk.x, chunk.y) \
				and mine.chunk == [chunk.x, chunk.y] and bounds.has_point(mine.position) and bounds.has_point(mine.trail) \
				and mine.name == Mine.generated_name(mine.layout_seed)
		var rate := float(mines.size()) / chunks.size()
		check(rate >= 0.025 and rate <= 0.10, "%s places mines in %d of %d surveyed chunks" % [seed, mines.size(), chunks.size()])
		check(eligible and identities.size() == mines.size() and names.size() >= 5 and interiors.size() == mines.size(),
			seed + " uses unique mine keys, varied names and independent interior seeds")
		var separation := INF
		for mine: Dictionary in mines.values():
			for circle in circles: separation = minf(separation, _site_point(mine).distance_to(circle))
		check(separation >= 96.0, seed + " gives generated mine and stone-circle entrances separate ground")
		if not mines.is_empty():
			var mine: Dictionary = mines.values().front()
			var legacy := {"chunk": mine.chunk, "position": mine.position}
			check(MineSite.plan_chunk(seed, terrain, mine.chunk[0], mine.chunk[1], legacy).is_empty(),
				seed + " reserves room for a legacy circle too")
		terrain.origin_chunk_x = -19
		terrain.origin_chunk_z = 17
		var stable := true
		for index in range(chunks.size() - 1, -1, -1):
			var chunk := chunks[index]
			if MineSite.plan_chunk(seed, terrain, chunk.x, chunk.y) != mines.get(chunk, {}):
				stable = false
				break
		check(stable, seed + " generates the same mine plans in reverse order from a rebased origin")
		terrain.free()


func check_mine_layouts() -> void:
	var shapes := {}
	var oriented := {}
	for index in 192:
		var seed := "%08X" % ((index * 2654435761) & 0xffffffff)
		var plan := MineInterior.layout(seed)
		shapes[_unoriented_shape(plan)] = true
		var orientation := _shape(plan, 0, false)
		if not oriented.has(orientation): oriented[orientation] = {"seed": seed, "plan": plan}
	check(shapes.size() == MineInterior.LAYOUT_COUNT, "mine seeds cover every physically different room and corridor shape")
	check(oriented.size() == MineInterior.LAYOUT_COUNT * 2, "both orientations of every layout enter the collision sweep")
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.33
	capsule.height = 1.75
	for fixture: Dictionary in oriented.values():
		check(fixture.plan == MineInterior.layout(fixture.seed), fixture.seed + " recreates its complete mine plan")
		await _probe_mine_layout(fixture.seed, fixture.plan, capsule)


func _probe_mine_layout(seed: String, plan: Dictionary, capsule: CapsuleShape3D) -> void:
	var fixture := Node3D.new()
	root.add_child(fixture)
	var state := {"pump_a": false, "pump_b": false, "shortcut_open": false, "cache_taken": false}
	var interior := MineInterior.build(fixture, seed, state, "Test mine")
	await frames(2)
	var space := fixture.get_world_3d().direct_space_state
	var label_text := "%s / %s" % [plan.recipe_id, seed]
	var water: MeshInstance3D = interior.get_node("FloodWater")
	var full_water := water.position.y
	check(interior.find_children("*", "Label3D", true, false).is_empty(),
		label_text + " leaves the hoist, pumps and chest free of floating captions")
	var lights: Node3D = interior.get_node("ShortcutLights")
	check(not lights.visible and lights.position.is_equal_approx(plan.shortcut_threshold),
		label_text + " keeps the service gallery dark while barred")
	check(_gate_blocks(space, capsule, plan, "flood") and _gate_blocks(space, capsule, plan, "return"),
		label_text + " starts with a sealed flooded section and barred shortcut")
	var entry := Vector3(MineInterior.ENTRY_POSE.x, 0.0, MineInterior.ENTRY_POSE.z)
	var retreat: Vector3 = plan.targets.ascend.approach
	check(_capsule_path(space, capsule, [entry, plan.route[0], plan.route[1], plan.route[0], retreat]) \
		and _mine_socket_reachable(space, plan.targets.ascend, "ascend"), label_text + " keeps the entrance stair available before draining")
	check(_capsule_path(space, capsule, plan.guard_loop) and plan.guard_loop.front() == plan.guard_loop.back()
		and plan.rooms.pump_a.center in plan.guard_loop and plan.rooms.pump_b.center in plan.guard_loop,
		label_text + " connects the guard rooms in a walkable loop back to the junction")
	for id: String in Mine.GUARD_ROOMS:
		check(not interior.get_node(id.to_pascal_case()).has_node("PumpTarget"),
			label_text + " leaves " + id + " free of interaction prompts")
		state[id] = true
		MineInterior.refresh(interior, state)
		await frames(2)
		check(_gate_blocks(space, capsule, plan, "flood") and water.visible and water.position.y < full_water,
			label_text + " lowers the water and keeps the barrier with only " + id)
		state[id] = false
	state.pump_a = true
	state.pump_b = true
	MineInterior.refresh(interior, state)
	await frames(2)
	check(_capsule_path(space, capsule, plan.route) and not water.visible and _gate_blocks(space, capsule, plan, "return"),
		label_text + " drains the main route when both pumps work and keeps the return bar in place")
	for id in ["complete", "cache"]:
		check(_capsule_path(space, capsule, [plan.rooms.terminal.center, plan.targets[id].approach]) \
			and _mine_socket_reachable(space, plan.targets[id], id), label_text + " lets players reach the terminal " + id)
	state.shortcut_open = true
	MineInterior.refresh(interior, state)
	await frames(2)
	var shortcut: Array = plan.return_path.duplicate()
	shortcut.append(retreat)
	check(_length(plan.return_path) < _length(plan.route) and _capsule_path(space, capsule, shortcut),
		label_text + " releases a shorter walked route back to the original stair")
	fixture.queue_free()
	await frames(2)


func _mine_socket_reachable(space: PhysicsDirectSpaceState3D, socket: Dictionary, id: String) -> bool:
	var eye: Vector3 = socket.approach + Vector3.UP * 1.15
	var position: Vector3 = socket.position
	if eye.distance_to(position) > 3.8: return false
	var ray := PhysicsRayQueryParameters3D.create(eye, position, 1)
	if not space.intersect_ray(ray).is_empty(): return false
	ray.collision_mask = 8
	ray.collide_with_bodies = false
	ray.collide_with_areas = true
	var hit := space.intersect_ray(ray)
	return not hit.is_empty() and hit.collider.get_meta("interaction", {}).get("id") == PREFIX + id


func check_steam_vent() -> void:
	for rotation in [0.0, PI * 0.5]:
		var vent := SteamVent.new()
		vent.rotation.y = rotation
		root.add_child(vent)
		var centre := vent.global_position
		var side := vent.to_global(Vector3(SteamVent.HALF_ZONE.x + 0.8, 0, 0))
		check(not vent.advance(6.0, centre), "flooded vents stay inactive")
		vent.set_enabled(true)
		check(not vent.advance(0.8, centre) and vent.phase == SteamVent.Phase.CLEAR,
			"a new or loaded live vent begins with a safe window")
		check(not vent.advance(SteamVent.CLEAR_TIME - 0.7, centre) and vent.phase == SteamVent.Phase.WARNING,
			"the grate warns without dealing damage")
		check(not vent.advance(SteamVent.WARNING_TIME, side) and vent.phase == SteamVent.Phase.BURST,
			"the side lane stays safe during the burst in either orientation")
		check(vent.advance(0.05, centre) and not vent.advance(0.05, centre),
			"crossing a live grate can hit only once per burst")
		vent.set_enabled(false)
		check(not vent.advance(20.0, centre) and vent.phase == SteamVent.Phase.CLOSED,
			"shutting the vent down ends the hazard immediately")
		vent.free()


func _mine_pair(seed: String, terrain: Node3D) -> Array[Dictionary]:
	var first := {}
	for z in range(-8, -3):
		for x in range(-14, 14):
			var site := MineSite.plan_chunk(seed, terrain, x, z)
			if site.is_empty(): continue
			if first.is_empty():
				first = site
				continue
			var gap := (_site_point(site) - _chunk_origin(first.chunk)).abs()
			if maxf(gap.x, gap.y) > 1100.0 and site.name != first.name \
				and MineInterior.layout(site.layout_seed).recipe_id != MineInterior.layout(first.layout_seed).recipe_id:
				return [first, site]
	return []


func _mine_progress(id: String) -> Dictionary:
	return campaign.session.data.get("abandoned_mines", {}).get(id, {})


func _enter_mine(site: Dictionary) -> bool:
	var approach := MineSite.local_approach(site).normalized() * 2.7
	if not await _walk_to(_site_point(site) + Vector2(approach.x, approach.z), true): return false
	if not await _use(PREFIX + "descend", site.yaw, site.name, site.id): return false
	if not await _wait_for_world("abandoned_mine"): return false
	var active: bool = campaign.session.data.get("active_abandoned_mine") == site.id
	check(active, "the mine portal loads the matching interior for " + site.id)
	return active


func _check_blocked_mine_landing(site: Dictionary) -> bool:
	var approach := MineSite.local_approach(site).normalized() * 2.7
	if not await _walk_to(_site_point(site) + Vector2(approach.x, approach.z), true): return false
	await face(Vector2(-sin(site.yaw), -cos(site.yaw)))
	var focused: Dictionary = campaign.world.focused()
	if focused.get("id") != PREFIX + "descend" or focused.get("site_id") != site.id:
		check(false, "the blocked landing fixture reaches the real mine entrance")
		return false
	var source: Node3D = campaign.world
	var manager: Node = source.enemy_manager
	var actor := CampaignEnemy.new()
	actor.world = source
	actor.id = "enemy/0/0/0"
	actor.position = source.player.position + Vector3(24.0, 0.0, 0.0)
	source.add_child(actor)
	actor.set_physics_process(false)
	actor.hp -= 9
	actor.phase = "recovery"
	actor.phase_tick = 13
	var health: int = actor.hp
	source.enemies.append(actor)
	manager.active[actor.id] = {"node": actor, "key": source.terrain._chunk_key(actor.position)}
	manager.set_physics_process(false)
	var terrain: Node3D = source.terrain
	terrain.set_process(false)
	var previous_town: Callable = terrain.pending_town
	var town_installed := [false]
	terrain.pending_town = func(): town_installed[0] = true
	if terrain.stream_task == -1:
		terrain.stream_task = WorkerThreadPool.add_task(func(): pass)
	var restored := await _check_mine_portal_refusal("abandoned_mine")
	check(restored and is_instance_valid(actor) and actor in source.enemies
		and manager.active.get(actor.id, {}).get("node") == actor and actor.hp == health
		and actor.phase == "recovery" and actor.phase_tick == 13,
		"a refused mine landing retains an in-progress surface patrol and combat state")
	if not restored: return false
	check(terrain.pending_town.is_valid() and terrain.stream_task == -1 and terrain.stream_job == null,
		"a retained surface keeps pending town installation and reaps its streaming worker")
	terrain._install_pending_town()
	check(town_installed[0], "the restored terrain can finish its pending town installation")
	terrain.pending_town = previous_town
	terrain.set_process(true)
	manager.set_physics_process(true)
	return true


func _check_failed_mine_exit(layout: Dictionary) -> bool:
	var socket: Dictionary = layout.targets.ascend
	var point: Vector3 = socket.approach
	if not await _walk_to(Vector2(point.x, point.z)): return false
	await face(Vector2(-sin(socket.yaw), -cos(socket.yaw)))
	if campaign.world.focused().get("id") != PREFIX + "ascend":
		check(false, "the failed exit fixture reaches the real mine stair")
		return false
	if not await _check_mine_portal_refusal("overland"): return false
	return await _check_mine_portal_refusal("overland", true)


func _check_mine_portal_refusal(destination_space: String, suspend := false) -> bool:
	if not campaign._manual_save():
		check(false, "the failed portal fixture starts from a verified checkpoint")
		return false
	var stable: Dictionary = campaign.store.last_checkpoint.duplicate()
	var slot: String = campaign.slot
	var path: String = campaign.store.directory.path_join(slot).path_join(stable.id + ".json")
	var original := FileAccess.get_file_as_string(path)
	var count: int = campaign.store.list_checkpoints().size()
	var source: Node3D = campaign.world
	var player: CharacterBody3D = source.player
	var before := player.global_position
	var live: RefCounted = campaign.session
	live.data.coin += 7
	var coin: int = live.data.coin
	campaign.finale_waypoint = "pale_court"
	tap(KEY_E)
	var candidate: Node3D
	for _frame in 12:
		if campaign.checkpoint_loading and is_instance_valid(campaign.world) and campaign.world != source:
			candidate = campaign.world
			break
		await physics_frame
	if candidate == null or campaign.session.data.campaign_space != destination_space:
		check(false, "the real stair stages the expected " + destination_space + " destination")
		return false
	if suspend:
		campaign.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	elif destination_space == "abandoned_mine":
		var obstruction := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		var rock := BoxShape3D.new()
		rock.size = Vector3(3, 3, 3)
		collider.shape = rock
		obstruction.add_child(collider)
		obstruction.position = candidate.player.position + Vector3.UP
		candidate.add_child(obstruction)
	else:
		# Reject the whole surface landing after the staging path has mounted it.
		candidate.spawn_failed = true
	await settle_checkpoint_load()
	var notice := campaign.get("notification") as Label
	var restored: bool = campaign.world == source and campaign.world.player == player and campaign.session == live
	if suspend:
		var tick: int = live.data.tick
		var remaining: float = campaign.notice_time
		await frames(265)
		var saved: RefCounted = campaign.store.load_session(slot)
		check(restored and paused and player.safe_to_save() and live.data.tick == tick
			and campaign.notice_time == remaining and notice.text.contains("crossing was interrupted"),
			"suspending the landing restores the saveable source and keeps its notice while paused")
		check(saved != null and saved.in_abandoned_mine() and saved.data.coin == coin and saved.data.tick == tick
			and campaign.store.list_checkpoints().size() == count + 1 and FileAccess.get_file_as_string(path) == original,
			"suspension saves the live source mine once and preserves its prior checkpoint")
		campaign.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		await settle_menu()
		check(campaign.playing() and not paused and is_instance_valid(notice) and notice.is_visible_in_tree()
			and notice.text.contains("try the stair again"), "resuming shows the interruption notice and allows another exit")
		return restored
	check(restored and campaign.slot == slot and player.global_position.distance_to(before) < 0.1
		and campaign.session.data.coin == coin and campaign.finale_waypoint == "pale_court"
		and campaign.playing() and not paused and notice.text.contains("try the stair again"),
		"a failed portal to " + destination_space + " restores the live player, unsaved gold, waypoint and controls")
	check(not is_instance_valid(candidate) and campaign.store.list_checkpoints().size() == count
		and FileAccess.get_file_as_string(path) == original,
		"a failed portal discards its candidate without publishing a checkpoint")
	return restored


func _use_mine_socket(id: String, layout: Dictionary, name: String = "") -> bool:
	var socket: Dictionary = layout.targets[id]
	var point: Vector3 = socket.approach
	if not await _walk_to(Vector2(point.x, point.z)): return false
	return await _use(PREFIX + id, socket.yaw, name)


func _mine_gate(layout: Dictionary, id: String) -> bool:
	var point: Vector3 = layout.gates[id]
	var direction: Vector3 = layout.gate_directions[id]
	var space: PhysicsDirectSpaceState3D = campaign.world.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(point + direction, point - direction, 1)
	return not space.intersect_ray(ray).is_empty()


func _mine_return_agrees(site_id: String) -> bool:
	var state := _mine_progress(site_id)
	if state.is_empty(): return false
	var expected: Array = state.return_position
	var origin := _chunk_origin(state.chunk)
	var world: Node3D = campaign.world
	var p: Vector3 = world.player.position
	var actual := Vector3(world.terrain._global_x(p.x), p.y, world.terrain._global_z(p.z))
	return not campaign.session.data.has("active_abandoned_mine") and world.player.is_on_floor() \
		and actual.distance_to(Vector3(origin.x + expected[0], expected[1], origin.y + expected[2])) < 0.6


func _stage_guards() -> void:
	# Hold each guard at its post until the scripted approach reaches melee range.
	for guard: CharacterBody3D in campaign.world.guards.values():
		guard.set_physics_process(false)
		guard.position = guard.home


func _fight_guard(path: Array, room: String) -> bool:
	var guard: CharacterBody3D = campaign.world.guards.get(room)
	check(is_instance_valid(guard), "the active mine has a guard in " + room)
	if not is_instance_valid(guard): return false
	var approach: Vector3 = path[-1].move_toward(path[-2], 1.5)
	if not await _follow(path.slice(0, -1)) or not await _follow([approach]): return false
	var delta: Vector3 = guard.position - campaign.world.player.position
	await face(Vector2(delta.x, delta.z))
	var coin: int = campaign.session.data.coin
	guard.set_physics_process(true)
	key(KEY_TAB, true)
	tap(KEY_X)
	await frames(32)
	check(guard.hp > 0 and guard.hp < guard.max_hp and campaign.session.data.enemy_hp.get(guard.id) == guard.hp,
		"quick attack wounds a mine guard and records its health")
	for swing in 5:
		if guard.hp <= 0: break
		tap(KEY_X)
		await frames(32)
	key(KEY_TAB, false)
	guard.hit(1)
	var won: bool = campaign.session.data.kills.has(guard.id) and not campaign.world.guards.has(room)
	check(won and campaign.session.data.coin == coin + 4 and Mine.active_record(campaign.session.data)[room],
		"combat awards gold once and restores the pump without interacting")
	return won and await _follow([path[-1]])


func _mine_cache(site: Dictionary, layout: Dictionary) -> bool:
	var before: Dictionary = campaign.session.data.duplicate(true)
	var expected := before.duplicate(true)
	Loot.grant(expected, Loot.roll(campaign.session.manifest.seed, site.id + "/pay-chest", "dungeon"))
	campaign.store.fail_write = true
	var attempted := await _use_mine_socket("cache", layout)
	campaign.store.fail_write = false
	if not attempted: return false
	check(not _mine_progress(site.id).cache_taken and _mine_supplies_match(before),
		"a failed cache checkpoint preserves both the unopened cache and the original supplies")
	if not await _use_mine_socket("cache", layout): return false
	check(_mine_progress(site.id).cache_taken and _mine_supplies_match(expected),
		"the terminal cache grants the seeded supplies")
	await frames(4)
	check(campaign.world.focused().get("id", "") != PREFIX + "cache", "the opened cache no longer offers supplies")
	campaign._interact_abandoned_mine({"id": PREFIX + "cache"})
	check(_mine_supplies_match(expected),
		"a repeated cache action pays no additional supplies")
	return true


func _mine_supplies_match(expected: Dictionary) -> bool:
	var data: Dictionary = campaign.session.data
	return data.coin == expected.coin and data.potions == expected.potions and data.loot == expected.loot


func check_mine_journey() -> void:
	var journey := Session.new("00000002", "Fighter", Session.PRIMARY_GEOGRAPHY)
	var terrain := _samples(journey, true)
	var pair := _mine_pair(journey.manifest.seed, terrain)
	check(pair.size() == 2, "the campaign seed has two differently built mines far enough apart to rebase")
	if pair.size() != 2:
		terrain.free()
		return
	var first := pair[0]
	var second := pair[1]
	var offset := MineSite.local_approach(first)
	var start: Vector2 = first.position + Vector2(offset.x, offset.z)
	var height := MineSite.ground_height_for(terrain, first, Vector2(offset.x, offset.z))
	terrain.free()
	journey.data.origin_chunk = first.chunk.duplicate()
	journey.data.position = [start.x, height + 0.15, start.y]
	journey.data.last_safe_position = journey.data.position.duplicate()
	journey.data.yaw = first.yaw
	# A checkpoint from before mine records existed must still start a journey.
	journey.data.erase("abandoned_mines")
	journey.data.erase("active_abandoned_mine")
	var slot: String = campaign.store.new_slot()
	var written: bool = campaign.store.save_checkpoint(journey, slot, "manual")
	check(written, "a pre-mine campaign checkpoint remains writable and readable")
	if not written: return
	var loaded: RefCounted = campaign.store.load_session(slot)
	check(loaded != null and loaded.data.get("abandoned_mines", {}).is_empty(), "loading the earlier checkpoint creates no mine progress")
	if loaded == null: return
	campaign.load_journey(slot)
	if not await _wait_for_world("overland"): return
	check(campaign.world.terrain.abandoned_mine_sites.get(first.id, {}) == first, "the first adit streams at its planned location")
	await _check_surface_site(first)
	await _check_surface_site(second, false)
	if not await _check_blocked_mine_landing(first): return
	if not await _enter_mine(first): return
	await frames(14)
	var entered: RefCounted = campaign.store.load_session(campaign.slot)
	check(entered != null and entered.in_abandoned_mine() and entered.data.coin == campaign.session.data.coin
		and campaign.finale_waypoint == "pale_court", "retrying mine entry autosaves the unsaved gold and keeps the tracked relay")
	var layout := MineInterior.layout(first.layout_seed)
	check(campaign.world.layout == layout and _mine_gate(layout, "flood") and _mine_gate(layout, "return"),
		"the grounded mine starts with both physical gates closed")
	check(campaign.world.guards.size() == 2 and campaign._mine_objective().contains("guards"),
		"the first objective names the two guards")
	if not await _follow(layout.route.slice(0, 2)): return
	var toward_guard: Vector3 = layout.rooms.junction.center.move_toward(layout.rooms.pump_a.center, 3.0)
	if not await _follow([toward_guard, layout.rooms.junction.center, layout.rooms.entry.center]): return
	check(campaign.world.player.safe_to_save() and campaign.world.guards.values().all(
		func(guard: Node): return not guard.engaged() and not campaign.world.in_shelter(guard.position)),
		"live mine guards break pursuit at the entrance tunnel")
	if not await _check_failed_mine_exit(layout): return
	if not await _use_mine_socket("ascend", layout, first.name) or not await _wait_for_world("overland"): return
	await frames(14)
	var returned: RefCounted = campaign.store.load_session(campaign.slot)
	check(returned != null and not returned.in_site_dungeon() and returned.data.coin == campaign.session.data.coin
		and campaign.finale_waypoint == "pale_court", "retrying mine exit autosaves the unsaved gold and keeps the tracked relay")
	check(_mine_return_agrees(first.id) and not _mine_progress(first.id).pump_b, "early retreat returns to the unworked mine’s own landing")
	if not await _enter_mine(first): return
	_stage_guards()
	campaign._interact_abandoned_mine({"id": PREFIX + "pump_b"})
	check(not _mine_progress(first.id).pump_b, "an obsolete pump interaction cannot skip combat")
	var route: Array = layout.guard_loop.duplicate()
	route.reverse()
	var split := route.find(layout.rooms.pump_b.center)
	if not await _fight_guard(route.slice(0, split + 1), "pump_b"): return
	check(_mine_progress(first.id).pump_b and not _mine_progress(first.id).pump_a and _mine_gate(layout, "flood"),
		"defeating guard B first leaves the flood gate physically closed")
	var candidate: Dictionary = campaign.session.snapshot()
	candidate.revision = "1"
	check(campaign.store.validate(candidate).is_empty(), "the one-guard checkpoint is valid")
	var kill := Mine.guard_id(first.id, "pump_b")
	candidate.state.abandoned_mines[first.id].pump_b = false
	check(not campaign.store.validate(candidate).is_empty(), "validation rejects a kill with its pump still idle")
	candidate.state.abandoned_mines[first.id].pump_b = true
	candidate.state.kills.erase(kill)
	candidate.state.enemy_hp.erase(kill)
	check(campaign.store.validate(candidate).is_empty(), "legacy mine saves retain running pumps without kills")
	var foreign := Mine.guard_id(Mine.key(999, 999), "pump_b")
	candidate.state.kills[foreign] = true
	check(not campaign.store.validate(candidate).is_empty(), "a guard cannot belong to an undiscovered mine")
	candidate.state.kills.erase(foreign)
	candidate.state.abandoned_mines[first.id].shortcut_open = true
	check(not campaign.store.validate(candidate).is_empty(), "validation rejects a shortcut with just one pump running")
	var pump_pose: Vector3 = campaign.world.player.position
	tap(KEY_ESCAPE)
	if not await choose_campaign_button("Save Game"): return
	campaign.load_journey(slot)
	if not await _wait_for_world("abandoned_mine"): return
	check(campaign.session.data.active_abandoned_mine == first.id and _mine_progress(first.id).pump_b \
		and not _mine_progress(first.id).pump_a and _mine_gate(layout, "flood") and campaign.world.layout == layout \
		and campaign.world.player.position.distance_to(pump_pose) < 0.4,
		"the cleared room and barrier survive reloading")
	var landmarks: Array[Dictionary] = campaign.world.map_landmarks()
	check(campaign.world.guards.keys() == ["pump_a"] and landmarks.any(func(mark: Dictionary):
			return mark.name == "Mine guard" and mark.position == campaign.world.guards.pump_a.position),
		"only the surviving guard returns and the map marks its live location")
	_stage_guards()
	if not await _fight_guard(route.slice(split, -1), "pump_a"): return
	await frames(4)
	check(_mine_progress(first.id).pump_a and _mine_progress(first.id).pump_b \
		and not _mine_gate(layout, "flood") and _mine_gate(layout, "return") and campaign.world.steam_vent.enabled,
		"clearing the guard loop opens the lower tracks and starts the vent")
	if not await _follow(layout.route.slice(1)): return
	if not await _mine_cache(first, layout) or not await _follow([layout.rooms.terminal.center]): return
	if not await _use_mine_socket("complete", layout): return
	var supplies: Dictionary = campaign.session.data.duplicate(true)
	await frames(4)
	check(_mine_progress(first.id).shortcut_open and not _mine_gate(layout, "return") and not campaign.world.steam_vent.enabled,
		"the terminal latch opens the shortcut and shuts the vent down")
	check(campaign.world.interior.get_node("ShortcutLights").is_visible_in_tree()
		and campaign.world.map_landmarks().any(func(mark: Dictionary):
			return mark.name == "Service gallery" and mark.position == layout.shortcut_threshold),
		"opening the service gallery lights the doorway and marks it on the map")
	campaign.load_journey(slot)
	if not await _wait_for_world("abandoned_mine"): return
	check(_mine_progress(first.id).shortcut_open and _mine_progress(first.id).cache_taken and not _mine_gate(layout, "return") \
		and _mine_supplies_match(supplies),
		"the opened shortcut, drained mine and claimed cache restore together")
	if not await _follow(layout.return_path): return
	if not await _use_mine_socket("ascend", layout, first.name) or not await _wait_for_world("overland"): return
	check(_mine_return_agrees(first.id), "the shortcut and stair return the traveller to the first adit")
	if not await _enter_mine(first): return
	check(_mine_progress(first.id).shortcut_open and not _mine_gate(layout, "return") and campaign.world.guards.is_empty(),
		"the first mine stays clear on re-entry")
	if not await _use_mine_socket("ascend", layout, first.name) or not await _wait_for_world("overland"): return
	await _check_second_mine(first, second)


func _check_second_mine(first: Dictionary, second: Dictionary) -> void:
	var slot: String = campaign.slot
	await _stage_distant_mine(second)
	var resident: Dictionary = campaign.world.terrain.abandoned_mine_sites
	check(resident.get(second.id, {}) == second and not resident.has(first.id), "the second adit streams after the first unloads")
	await _check_surface_site(first)
	await _check_surface_site(second)
	if not await _enter_mine(second): return
	var layout := MineInterior.layout(second.layout_seed)
	var state := _mine_progress(second.id)
	check(campaign.slot == slot and _mine_progress(first.id).shortcut_open and _mine_progress(first.id).cache_taken \
		and not state.pump_a and not state.pump_b and not state.shortcut_open and not state.cache_taken \
		and _mine_gate(layout, "flood") and _mine_gate(layout, "return"),
		"the same saved campaign starts the second mine with its own closed gates and unclaimed cache")
	tap(KEY_ESCAPE)
	if not await choose_campaign_button("Save Game"): return
	campaign.load_journey(slot)
	if not await _wait_for_world("abandoned_mine"): return
	check(campaign.session.data.active_abandoned_mine == second.id and _mine_progress(first.id).shortcut_open \
		and not _mine_progress(second.id).shortcut_open and _mine_gate(layout, "flood"),
		"reloading the second mine keeps its gates and the first mine’s completion separate")
	if not await _use_mine_socket("ascend", layout, second.name) or not await _wait_for_world("overland"): return
	check(_mine_return_agrees(second.id), "the second stair returns to the second adit’s own landing")
	await _check_alderbrook_mine_lead(first, second)


func _check_alderbrook_mine_lead(first: Dictionary, second: Dictionary) -> void:
	check(Valley.mine_lead_offer(campaign.session.data).is_empty(), "the mine lead follows the Alderbrook beacon")
	# Stage the already-tested beacon result and the long journey to the hamlet.
	Valley.advance_bracken(campaign.session.data, "alderbrook", ValleyRoutes.BRACKEN_FALLBACK)
	Valley.advance_bracken(campaign.session.data, "bracken_stones", ValleyRoutes.BRACKEN_FALLBACK)
	check(Valley.mine_lead_offer(campaign.session.data) == second.id,
		"Alderbrook offers the known unfinished mine and skips old completed galleries")
	var hamlet: Vector2 = ValleyRoutes.SITES.alderbrook.position
	var terrain: Node3D = campaign.world.terrain
	var player: CharacterBody3D = campaign.world.player
	var origin := Vector2(terrain._global_x(0.0), terrain._global_z(0.0))
	var approach := hamlet + Vector2(0, 7.0) - origin
	player.position = Vector3(approach.x, terrain.height_at(approach.x, approach.y) + 0.15, approach.y)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	terrain.update_chunks(player.position)
	await frames(24)
	if not await _walk_to(hamlet + Vector2(0, 2.7), true) or not await _use("alderbrook", 0.0): return
	var offer: String = "Take the lead to " + second.name
	campaign.store.fail_write = true
	if not await choose_campaign_button(offer): return
	check(Valley.mine_lead_record(campaign.session.data).is_empty(), "a rejected lead leaves the same resident offer available")
	campaign.store.fail_write = false
	if not await choose_campaign_button(offer): return
	var lead := Valley.mine_lead_record(campaign.session.data)
	var saved: RefCounted = campaign.store.load_session(campaign.slot)
	check(saved != null and lead == {"site_id": second.id, "tracked": true}
		and Valley.mine_lead_record(saved.data) == lead and _alderbrook_mine_mark(second.id).get("kind") == "tracked_quest",
		"the accepted lead and its known mine marker persist together")
	var invalid: Dictionary = campaign.session.snapshot()
	invalid.revision = "1"
	invalid.state[Valley.MINE_LEAD_FIELD].site_id = first.id
	check(campaign.store.validate(invalid) == "Invalid Alderbrook mine lead.",
		"validation cannot reinterpret a pre-existing completed mine as the paid lead")
	invalid.state[Valley.MINE_LEAD_FIELD].site_id = "mine/0/0"
	check(campaign.store.validate(invalid) == "Invalid Alderbrook mine lead.", "the lead cannot point at an undiscovered mine")
	tap(KEY_ESCAPE)
	if not await choose_campaign_button("Valley field notes") or not await choose_campaign_button("Stop tracking the mine"): return
	check(not lead.tracked and _alderbrook_mine_mark(second.id).get("kind") == "mine",
		"untracking hides only the quest marker for the still-known mine")
	if not await choose_campaign_button("Track the mine"): return
	check(lead.tracked and _alderbrook_mine_mark(second.id).get("tracked", false), "the field notes can restore tracking")
	tap(KEY_ESCAPE)
	tap(KEY_ESCAPE)
	await _stage_distant_mine(second)
	if not await _enter_mine(second): return
	var layout := MineInterior.layout(second.layout_seed)
	_stage_guards()
	var route: Array = layout.guard_loop
	var split := route.find(layout.rooms.pump_b.center)
	if not await _fight_guard(route.slice(0, 2), "pump_a"): return
	if not await _fight_guard(route.slice(1, split + 1), "pump_b"): return
	if not await _follow(route.slice(split)): return
	var vent: Node3D = campaign.world.steam_vent
	var kit: Node3D = campaign.world.interior.get_node("AlderbrookShiftKit")
	check(vent.enabled and kit.visible and campaign._mine_route_note().contains("side lane"),
		"the selected live mine shows its reserved shift kit and safe route guidance")
	var flooded: Vector3 = layout.rooms.flooded.center
	var junction: Vector3 = layout.rooms.junction.center
	var terminal: Vector3 = layout.rooms.terminal.center
	var lane := SteamVent.HALF_ZONE.x + 1.0
	var edge := SteamVent.HALF_ZONE.y + 0.9
	var health: int = campaign.session.data.hp
	if not await _follow([junction, flooded + (junction - flooded).normalized() * 3.4,
			vent.to_global(Vector3(lane, 0, -edge)), vent.to_global(Vector3(lane, 0, edge)),
			flooded + (terminal - flooded).normalized() * 3.55, terminal]): return
	check(campaign.session.data.hp == health, "the indicated side lane can be walked with normal input without steam damage")
	var before: Dictionary = campaign.session.data.duplicate(true)
	var expected := before.duplicate(true)
	Loot.grant(expected, {"item_id": "stone_draught", "gold": 8})
	Loot.grant(expected, {"item_id": "might_draught", "gold": 0})
	var stocked := before.duplicate(true)
	for draught: String in ["stone_draught", "might_draught"]:
		stocked.loot.draughts[draught] = Loot.MAX_DRAUGHT_STACK
	check(not Valley.complete_mine_lead(stocked).is_empty() and stocked.coin == before.coin + 14,
		"both full draught stacks convert the named supplies to their existing gold values")
	campaign.store.fail_write = true
	var attempted := await _use_mine_socket("complete", layout)
	campaign.store.fail_write = false
	if not attempted: return
	saved = campaign.store.load_session(campaign.slot)
	check(not _mine_progress(second.id).shortcut_open and _mine_gate(layout, "return") and vent.enabled and kit.visible
		and _mine_supplies_match(before) and campaign.session.data.progression == before.progression
		and saved != null and not Valley.mine_lead_complete(saved.data),
		"a rejected gallery and kit publication preserves the live and saved state")
	var checkpoints: int = campaign.store.list_checkpoints().size()
	if not await _use_mine_socket("complete", layout): return
	await frames(4)
	var progression: Dictionary = campaign.session.data.progression
	check(Valley.mine_lead_complete(campaign.session.data) and _mine_supplies_match(expected)
		and progression.xp == before.progression.xp + 30 and progression.milestones.has(Valley.MINE_LEAD_MILESTONE)
		and not _mine_gate(layout, "return") and not vent.enabled and not kit.visible and not _mine_progress(second.id).cache_taken
		and campaign.store.list_checkpoints().size() == checkpoints + 1,
		"one write awards the kit and 30 XP, stops steam and opens the gallery without touching the seeded cache")
	campaign._interact_abandoned_mine({"id": PREFIX + "complete"})
	check(_mine_supplies_match(expected) and campaign.session.data.progression.xp == progression.xp,
		"repeating the gallery action cannot award the shift kit again")
	campaign.load_journey(campaign.slot)
	if not await _wait_for_world("abandoned_mine"): return
	check(campaign.world.layout == layout and _mine_progress(first.id).shortcut_open and _mine_progress(second.id).shortcut_open
		and not _mine_progress(second.id).cache_taken and _mine_supplies_match(expected)
		and campaign.session.data.progression == progression and not campaign.world.steam_vent.enabled
		and not campaign.world.interior.get_node("AlderbrookShiftKit").visible,
		"reload restores the paid lead and original geometry without changing the existing mine or cache")
	if not await _follow(layout.return_path) or not await _use_mine_socket("ascend", layout, second.name): return
	if not await _wait_for_world("overland"): return
	check(_mine_return_agrees(second.id) and _alderbrook_mine_mark(second.id).name.ends_with("Gallery open")
		and Valley.mine_lead_text(campaign.session.data).contains("steam has stopped"),
		"the new gallery returns to its own landing, and the atlas and field notes show the changed service")


func _alderbrook_mine_mark(site_id: String) -> Dictionary:
	for mark: Dictionary in campaign._map_landmarks([], ""):
		if mark.get("id") == site_id: return mark
	return {}


func _stage_distant_mine(site: Dictionary) -> void:
	# Stage only the long surface journey. The live streamer handles the rebase.
	var world: Node3D = campaign.world
	var terrain: Node3D = world.terrain
	var player: CharacterBody3D = world.player
	var previous_origin := Vector2(terrain._global_x(0.0), terrain._global_z(0.0))
	var offset := MineSite.local_approach(site)
	var start := _site_point(site) + Vector2(offset.x, offset.z) - previous_origin
	var height := MineSite.ground_height_for(terrain, site, Vector2(offset.x, offset.z))
	player.position = Vector3(start.x, height + 0.15, start.y)
	player.last_ground = player.position
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	terrain.update_chunks(player.position)
	await frames(24)
	var rebased := Vector2(terrain._global_x(0.0), terrain._global_z(0.0))
	check(campaign.world == world and previous_origin != rebased and player.is_on_floor(),
		"the existing surface world rebases and grounds the traveller near the second mine")
