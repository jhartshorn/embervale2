extends "res://tests/split_crown_suite.gd"

const Mine = preload("res://src/game/abandoned_mine.gd")
const MineSite = preload("res://src/world/abandoned_mine_site.gd")
const MineInterior = preload("res://src/world/abandoned_mine_interior.gd")
const SteamVent = preload("res://src/world/mine_steam_vent.gd")
const Valley = preload("res://src/game/valley_activities.gd")
const ValleyRoutes = preload("res://src/world/valley_routes.gd")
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
	check(_gate_blocks(space, capsule, plan, "flood") and _gate_blocks(space, capsule, plan, "return"),
		label_text + " starts with a sealed flooded section and barred shortcut")
	var entry := Vector3(MineInterior.ENTRY_POSE.x, 0.0, MineInterior.ENTRY_POSE.z)
	var retreat: Vector3 = plan.targets.ascend.approach
	check(_capsule_path(space, capsule, [entry, plan.route[0], plan.route[1], plan.route[0], retreat]) \
		and _mine_socket_reachable(space, plan.targets.ascend, "ascend"), label_text + " keeps the entrance stair available before draining")
	for pump: String in ["a", "b"]:
		var id := "pump_" + pump
		var path: Array = plan.pump_paths[pump].duplicate()
		path.append(plan.targets[id].approach)
		check(_capsule_path(space, capsule, path) and _mine_socket_reachable(space, plan.targets[id], id),
			label_text + " lets players reach and operate " + id)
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


func _follow_pump(layout: Dictionary, pump: String, back: bool = false) -> bool:
	var path: Array = layout.pump_paths[pump].duplicate()
	if back: path.reverse()
	return await _follow(path)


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
	if not await _enter_mine(first): return
	var layout := MineInterior.layout(first.layout_seed)
	check(campaign.world.layout == layout and _mine_gate(layout, "flood") and _mine_gate(layout, "return"),
		"the grounded mine starts with both physical gates closed")
	if not await _follow(layout.route.slice(0, 2)) or not await _follow_pump(layout, "b"): return
	if not await _follow_pump(layout, "b", true) or not await _follow([layout.route[0]]): return
	if not await _use_mine_socket("ascend", layout, first.name) or not await _wait_for_world("overland"): return
	check(_mine_return_agrees(first.id) and not _mine_progress(first.id).pump_b, "early retreat returns to the unworked mine’s own landing")
	if not await _enter_mine(first): return
	if not await _follow(layout.route.slice(0, 2)) or not await _follow_pump(layout, "b"): return
	if not await _use_mine_socket("pump_b", layout): return
	check(_mine_progress(first.id).pump_b and not _mine_progress(first.id).pump_a and _mine_gate(layout, "flood"),
		"starting with pump B leaves the flood gate physically closed")
	var candidate: Dictionary = campaign.session.snapshot()
	candidate.revision = "1"
	check(campaign.store.validate(candidate).is_empty(), "the one-pump checkpoint is valid")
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
		"the partial pump sequence, room and barrier survive reloading")
	var landmarks: Array[Dictionary] = campaign.world.map_landmarks()
	check(landmarks.any(func(mark: Dictionary): return mark.name == "Pump A · Idle")
		and landmarks.any(func(mark: Dictionary): return mark.name == "Pump B · Running"),
		"the map preserves each pump's name and operating state")
	if not await _follow_pump(layout, "b", true) or not await _follow_pump(layout, "a"): return
	if not await _use_mine_socket("pump_a", layout): return
	await frames(4)
	check(_mine_progress(first.id).pump_a and _mine_progress(first.id).pump_b \
		and not _mine_gate(layout, "flood") and _mine_gate(layout, "return") and campaign.world.steam_vent.enabled,
		"both pumps let the traveller through to the terminal and activate the steam vent")
	if not await _follow_pump(layout, "a", true) or not await _follow(layout.route.slice(1)): return
	if not await _mine_cache(first, layout) or not await _follow([layout.rooms.terminal.center]): return
	if not await _use_mine_socket("complete", layout): return
	var supplies: Dictionary = campaign.session.data.duplicate(true)
	await frames(4)
	check(_mine_progress(first.id).shortcut_open and not _mine_gate(layout, "return") and not campaign.world.steam_vent.enabled,
		"the terminal latch opens the shortcut and shuts the vent down")
	check(campaign.world.interior.get_node("ShortcutSign").visible
		and campaign.world.map_landmarks().any(func(mark: Dictionary): return mark.name == "Service gallery"),
		"the service gallery has matching signs at the doorway and on the map")
	campaign.load_journey(slot)
	if not await _wait_for_world("abandoned_mine"): return
	check(_mine_progress(first.id).shortcut_open and _mine_progress(first.id).cache_taken and not _mine_gate(layout, "return") \
		and _mine_supplies_match(supplies),
		"the opened shortcut, drained mine and claimed cache restore together")
	if not await _follow(layout.return_path): return
	if not await _use_mine_socket("ascend", layout, first.name) or not await _wait_for_world("overland"): return
	check(_mine_return_agrees(first.id), "the shortcut and stair return the traveller to the first adit")
	if not await _enter_mine(first): return
	check(_mine_progress(first.id).shortcut_open and not _mine_gate(layout, "return"), "the first mine stays open on re-entry")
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
	for pump: String in ["a", "b"]:
		if not await _follow(layout.route.slice(0, 2)) or not await _follow_pump(layout, pump): return
		if not await _use_mine_socket("pump_" + pump, layout) or not await _follow_pump(layout, pump, true): return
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
