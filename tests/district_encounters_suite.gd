extends SceneTree

const Campaign = preload("res://src/app/campaign_app.gd")
const CampaignSession = preload("res://src/game/campaign_session.gd")
const CampaignStore = preload("res://src/save/campaign_store.gd")
const Generator = preload("res://src/world/generator.gd")
const Night = preload("res://src/game/night_encounters.gd")

class QuietCampaign extends Campaign:
	func _load_settings() -> void: settings.volume = 0.0
	func _save_settings() -> void: pass

var failures: Array[String] = []
var checks := 0
var game: Node
var district: Node
var cache := OS.get_cache_dir().path_join("embervale-district-night-%d" % OS.get_process_id())


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		printerr("FAIL · " + label)


func frames(count: int) -> void:
	for i in count:
		if is_instance_valid(game) and game.system_paused:
			game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		if is_instance_valid(district) and district.system_paused:
			district.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		await physics_frame


func settle_on_ground() -> void:
	for attempt in 45:
		await frames(1)
		if district.world.spawn_checked and district.world.player.is_on_floor(): return


func stand(x: float, z: float) -> void:
	var y: float = district.world.terrain_height(x, z) + 0.1
	district.world.player.global_position = district.world.to_global(Vector3(x, y, z))
	district.world.player.velocity = Vector3.ZERO
	await frames(4)
	await settle_on_ground()


func set_tick(tick: int) -> void:
	game.session.data.tick = tick
	district.session.data.tick = tick


func clear_residents(manager: Node) -> void:
	for enemy in manager.active.values():
		if is_instance_valid(enemy):
			district.world.enemies.erase(enemy)
			enemy.queue_free()
	manager.active.clear()
	# Simulate a newly loaded district, keeping only the encounter ledger.
	manager.pack_delay = 0.0
	await frames(3)


func check_reinforcement(manager: Node, seed: String, id: String, defeated_at: int, full_hp: int) -> void:
	var eligible_at := defeated_at + Night.NIGHT_RESPAWN_TICKS
	set_tick(eligible_at - 10)
	await clear_residents(manager)
	manager._refresh()
	check(not manager.active.keys().any(func(other: String): return other == id or other.begins_with(id + "/")),
		seed + " leaves a defeated slot empty during the reinforcement delay")

	set_tick(eligible_at)
	await clear_residents(manager)
	manager._refresh()
	var replacement := Night.spawn_id(district.session.data, id)
	check(replacement.begins_with(id + "/") and manager.active.has(replacement)
		and manager.active[replacement].hp == full_hp and not manager.active.has(id),
		seed + " brings a fresh patrol into the cleared slot when the delay expires")


func check_dawn_retirement(manager: Node, seed: String) -> void:
	await stand(-155.0, 77.0)
	await clear_residents(manager)
	manager._refresh()
	var hunters: Array = manager.active.values().filter(func(actor): return is_instance_valid(actor) and actor.hp > 0)
	check(hunters.size() >= 3, seed + " has a live roster to carry into dawn")
	if hunters.size() < 3: return
	var nearby: Node3D = hunters[0]
	var edge: Node3D = hunters[1]
	var departing: Node3D = hunters[2]
	var nearby_id: String = nearby.id
	var edge_id: String = edge.id
	var departing_id: String = departing.id
	var player: Node3D = district.world.player
	var camera: Camera3D = player.camera
	var screen := camera.get_viewport().get_visible_rect()
	var depth := -camera.to_local(player.global_position + Vector3.UP).z
	var edge_pixel := Vector2(screen.end.x + 0.02 * screen.size.x, screen.get_center().y)
	var outside_pixel := edge_pixel + Vector2.RIGHT * 0.35 * screen.size.x
	var offscreen_position := camera.project_position(outside_pixel, depth) - Vector3.UP
	nearby.global_position = player.global_position + Vector3.RIGHT * 1.2
	nearby.home = nearby.global_position
	nearby.phase = "recovery"
	nearby.phase_tick = 0
	edge.global_position = camera.project_position(edge_pixel, depth) - Vector3.UP
	edge.phase = "idle"
	departing.global_position = offscreen_position
	departing.phase = "recovery"
	departing.phase_tick = 0
	for other: Node3D in hunters.slice(3):
		other.global_position = offscreen_position
	check(Night.in_retirement_view(camera, nearby.global_position)
		and not camera.is_position_in_frustum(edge.global_position + Vector3.UP)
		and Night.in_retirement_view(camera, edge.global_position)
		and not Night.in_retirement_view(camera, departing.global_position),
		seed + " stages onscreen, screen-edge and fully offscreen actors")
	var dawn := Night.DAY_TICKS + Night.DAWN_TICK
	manager.refresh = manager.RETRY
	set_tick(dawn)
	await frames(3)
	check(not manager.active.has(departing_id) and manager.active.get(nearby_id) == nearby
		and manager.active.get(edge_id) == edge and nearby.phase == "recovery" and edge.phase == "return",
		seed + " dawn retires an offscreen fight while visible combat and a retreating edge patrol continue")
	if not is_instance_valid(nearby) or not is_instance_valid(edge): return

	var player_hp: int = district.session.data.hp
	nearby.phase = "active"
	nearby.phase_tick = 0
	manager.refresh = manager.RETRY
	set_tick(dawn + Night.DAWN_GRACE_TICKS)
	await frames(3)
	check(manager.active.get(nearby_id) == nearby and manager.active.get(edge_id) == edge
		and nearby.phase == "return" and not nearby.telegraph.visible and district.session.data.hp == player_hp,
		seed + " visible patrols remain after combat grace and retreat without attacking")
	if not is_instance_valid(nearby) or not is_instance_valid(edge): return
	edge.hit(999)
	check(edge.phase == "dead" and Night.health(district.session.data, edge_id, 85) == 0,
		seed + " defeating a retreating patrol still counts toward the preceding night")
	var coin: int = district.session.data.coin
	var xp: int = district.session.data.progression.xp
	var nearby_hp: int = nearby.hp
	nearby.global_position = offscreen_position
	manager._refresh()
	check(not manager.active.has(nearby_id) and district.session.data.coin == coin
		and district.session.data.progression.xp == xp and Night.health(district.session.data, nearby_id, nearby_hp) == nearby_hp,
		seed + " retirement beyond the camera buffer grants no defeat reward")
	check(is_instance_valid(edge) and manager.active.get(edge_id) == edge,
		seed + " a defeated patrol keeps its death animation during retirement")
	await frames(300)
	manager._refresh()
	check(manager.active.is_empty(), seed + " dawn retires the whole night roster and makes no daytime replacements")


func run_seed(seed: String, calling: String) -> void:
	game = QuietCampaign.new()
	root.add_child(game)
	game.store = CampaignStore.new(cache.path_join(seed))
	game.chosen_seed = seed
	game.chosen_calling = calling
	game._begin(CampaignSession.PRIMARY_GEOGRAPHY)
	district = game.district
	await frames(15)
	await settle_on_ground()
	var manager: Node = district.world.district_encounters
	check(is_instance_valid(manager) and district.world.spawn_checked, seed + " district surface starts normally")
	if not is_instance_valid(manager): return
	game.session.data.hp = 4
	await frames(1)
	district._dialogue("innkeeper")
	var rest: Button = district.modal_root.find_child("rest_until_dusk", true, false)
	check(is_instance_valid(rest) and rest.text == "Rest until dusk", seed + " the innkeeper offers a scheduled hunt")
	if is_instance_valid(rest): rest.pressed.emit()
	await frames(4)
	check(Night.is_night(int(district.session.data.tick)) and district.session.data.hp == district.session.max_hp()
		and game.hud.text.contains("Night"), seed + " inn rest reaches dusk, refills hearts and shows the night cue")
	await frames(40)
	check(manager.sheltered(district.world.player.global_position) and manager.active.is_empty(),
		seed + " resting at the inn leaves the district night roster empty until departure")

	var inn := Generator.position(district.session.manifest, "inn")
	var fane := Generator.position(district.session.manifest, "fane")
	var recipient := Generator.position(district.session.manifest, "recipient")
	var bridge := Generator.position(district.session.manifest, "footbridge")
	set_tick(Night.DAWN_TICK + 90)
	await clear_residents(manager)
	await stand(-155.0, 77.0)
	manager._refresh()
	check(manager.active.is_empty() and district.world.enemies.size() == 1
		and district.world.enemies[0].id == "surface/watch" and district.world.enemies[0].hp == 28,
		seed + " daylight leaves one authored skirmisher with 28 HP")
	var road: Vector3 = district.world.road_paths[0].points[0]
	check(manager.protected(district.world.to_global(road)), seed + " an actual daytime road verge breaks pursuit")
	check([inn, fane, recipient, bridge].all(func(point): return manager.sheltered(district.world.to_global(point))),
		seed + " inn, village, Fane and crossing are all shelters")
	check(not manager.protected(district.world.to_global(Vector3(-155.0, 0.0, 77.0))), seed + " nearby wilderness still allows an off-road encounter")

	set_tick(Night.DUSK_TICK + 90)
	manager._refresh()
	var first_pack: int = manager.active.size()
	check(first_pack >= 2 and first_pack <= manager.PACK_SIZE,
		seed + " dusk opens with a single pack on exposed ground (got %d)" % first_pack)
	check(manager.active.values().all(func(enemy): return enemy.hp == enemy.max_hp),
		seed + " night pack enemies start with their full health")
	var kinds: Array = manager.active.values().map(func(enemy): return enemy.kind)
	check("skirmisher" in kinds and "goblin" in kinds and "wraith" in kinds,
		seed + " opening-district night packs mix skeletons, goblins and wraiths")
	check(manager.active.values().all(func(enemy):
		return (not manager.sheltered(enemy.global_position)
			and enemy.global_position.distance_to(district.world.player.global_position) >= manager.SPAWN_NEAR
			and not district.world.player.camera.is_position_in_frustum(enemy.global_position + Vector3.UP))),
		seed + " all new actors appear away from shelter and outside the player's view")
	var sweepers: Array = manager.active.values().filter(func(actor): return actor.sweep_target != Vector3.INF)
	check(sweepers.size() == 2 and sweepers[0].sweep_target != sweepers[1].sweep_target and sweepers.all(func(actor):
		var target: Vector3 = district.world.to_global(actor.sweep_target)
		return not manager.sheltered(target) and target.distance_to(district.world.player.global_position) < 12.0),
		seed + " just two hunters fan out toward distinct exposed ground near the traveller")
	var sweep_distances := {}
	for actor in sweepers:
		sweep_distances[actor.id] = actor.global_position.distance_to(district.world.to_global(actor.sweep_target))
	await frames(15)
	check(sweepers.any(func(actor):
		if not is_instance_valid(actor) or actor.sweep_target == Vector3.INF: return false
		var target: Vector3 = district.world.to_global(actor.sweep_target)
		return actor.global_position.distance_to(target) < float(sweep_distances[actor.id]) - 0.25),
		seed + " an offscreen hunter closes on its sweep target before sight contact")
	# Advance the spawner alone to keep the first pair en route throughout the check.
	manager._physics_process(manager.PACK_INTERVAL - 0.5)
	check(manager.active.size() == first_pack, seed + " another pack waits for the full interval")
	manager._physics_process(manager.RETRY + 0.1)
	check(manager.active.size() > first_pack and manager.active.size() <= manager.LIVE_LIMIT
		and manager.active.values().filter(func(actor): return actor.sweep_target != Vector3.INF).size() == 2,
		seed + " the second pack patrols without sending more hunters after the traveller")
	manager._physics_process(manager.PACK_INTERVAL)
	check(manager.active.size() == 8, seed + " additional refreshes respect the eight-actor night budget")
	var extra_hunters: Array = manager.active.values().filter(func(actor): return int(actor.id.get_slice("/", 4)) >= 2)
	check(not extra_hunters.is_empty(), seed + " spawns the additional pack members")
	if extra_hunters.is_empty():
		game.queue_free()
		await process_frame
		return
	var enemy: Node3D = extra_hunters[0]
	var id: String = enemy.id
	var kind: String = enemy.kind
	var original_position: Vector3 = enemy.home
	var hp: int = enemy.hp
	enemy.hit(7)
	check(enemy.hp == hp - 7 and Night.health(district.session.data, id, hp) == hp - 7,
		seed + " a surviving night enemy remembers damage")
	await clear_residents(manager)
	manager._refresh()
	check(manager.active.has(id) and manager.active[id].kind == kind and manager.active[id].hp == hp - 7
		and manager.active[id].home.is_equal_approx(original_position),
		seed + " reloading the same night roster preserves wound and position")
	enemy = manager.active.get(id)
	if is_instance_valid(enemy):
		var xp: int = district.session.data.progression.xp
		var coin: int = district.session.data.coin
		var potions: int = district.session.data.potions
		var defeated_at := int(district.session.data.tick)
		enemy.hit(999)
		enemy.hit(999)
		await frames(2)
		check(district.session.data.progression.xp > xp and district.session.data.coin == coin + 4
			and game.session.data.coin == coin + 4
			and district.session.data.potions == potions and not district.session.data.kills.has(id),
			seed + " one defeat retains XP and gold across both sessions without giving healing or a permanent kill")
		check(district._save(false), seed + " the encounter outcome saves safely after combat")
		var saved: RefCounted = game.store.load_session(game.slot)
		check(saved != null and Night.health(saved.data.district.state, id, hp) == 0
			and saved.data.coin == coin + 4
			and saved.data.progression.xp == district.session.data.progression.xp,
			seed + " the saved district defeat and shared XP round-trip together")
		await check_reinforcement(manager, seed, id, defeated_at, hp)
	set_tick(Night.DAY_TICKS + 1)
	await clear_residents(manager)
	manager._refresh()
	check(not manager.active.has(id), seed + " crossing midnight never restores a defeated actor")

	await stand(fane.x, fane.z + 40.0)
	await clear_residents(manager)
	manager._refresh()
	var approach_count: int = manager.active.size()
	await stand(fane.x, fane.z + 29.5)
	manager._physics_process(manager.PACK_INTERVAL)
	check(manager.active.size() == approach_count, seed + " a refuge blocks a new pack even after the interval")
	var hunters: Array = manager.active.values().filter(func(actor): return is_instance_valid(actor) and actor.hp > 0)
	check(not hunters.is_empty(), seed + " stages a live pack member at the refuge")
	if not hunters.is_empty():
		var hunter: Node3D = hunters[0]
		hunter.global_position = district.world.player.global_position + Vector3(0.0, 0.0, 1.2)
		hunter.phase = "active"
		hunter.phase_tick = 0
		var player_hp: int = district.session.data.hp
		var enemy_hp: int = hunter.hp
		await frames(3)
		hunter.hit(7)
		check(district.session.data.hp == player_hp and hunter.hp == enemy_hp and hunter.phase == "return",
			seed + " a committed swing and shelter sniping both stop at the refuge boundary")
		check(game.world.enemy_manager.protects_from(hunter, district.world.player.position),
			seed + " a sheltered district traveller is safe to checkpoint beside a blocked patrol")
	var wraiths := hunters.filter(func(actor): return actor.kind == "wraith")
	check(not wraiths.is_empty(), seed + " stages a wraith at the refuge")
	if not wraiths.is_empty():
		var wraith: Node3D = wraiths[0]
		var refuge: Vector3 = district.world.player.global_position
		wraith.global_position = refuge + Vector3(0.0, 0.0, 3.0)
		wraith._try_start_attack(refuge, 3.0, true)
		wraith._launch_bolt()
		var player_hp: int = district.session.data.hp
		check(is_instance_valid(wraith.bolt), seed + " stages a bolt in flight toward the refuge")
		await frames(3)
		check(not is_instance_valid(wraith.bolt) and district.session.data.hp == player_hp,
			seed + " a flying bolt is removed as soon as the traveller reaches shelter")

	await check_dawn_retirement(manager, seed)
	set_tick(Night.DAY_TICKS + Night.DUSK_TICK + 90)
	manager._refresh()
	check(not manager.active.is_empty() and manager.active.keys().all(func(key): return key.begins_with("night/1/")),
		seed + " the same wilderness can be hunted again on the following night")

	district.session.data.dawn_quest = true
	district.session.data.kills[district.session.DAWN_RAIDER] = true
	district.session.hush_action("dawn_rift")
	district.session.data.space = "dungeon"
	district.session.data.lantern = true
	district.session.hush_action("read_mark")
	district.session.hush_action("drain_sluice")
	district.session.data.position = [0.0, 0.12, -2.0]
	district._new_world(seed, calling, false)
	await frames(12)
	check(district.world.district_encounters == null
		and district.world.enemies.any(func(actor): return actor.id == "fane/skirmisher" and actor.hp == 55),
		seed + " Fane dungeon keeps its authored skirmisher at full health")
	game.queue_free()
	await process_frame


func run() -> void:
	await run_seed("00000000", "Fighter")
	await run_seed("00000001", "Mage")
	paused = false
	remove_cache(cache)
	print("DISTRICT_ENCOUNTERS_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func remove_cache(directory: String) -> void:
	if not DirAccess.dir_exists_absolute(directory): return
	for child in DirAccess.get_directories_at(directory): remove_cache(directory.path_join(child))
	for file in DirAccess.get_files_at(directory): DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)
