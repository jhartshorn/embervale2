extends SceneTree

const Session = preload("res://src/game/campaign_session.gd")
const Night = preload("res://src/game/night_encounters.gd")
const Manager = preload("res://src/world/campaign_enemies.gd")
const Terrain = preload("res://src/world/campaign_terrain.gd")
const Coast = preload("res://src/world/campaign_coast.gd")
const Route = preload("res://src/world/campaign_route.gd")
const Store = preload("res://src/save/campaign_store.gd")

class Driver extends Node:
	var audio: Node
	var autosave_pending := false
	var feedback := ""
	func playing() -> bool: return true
	func toast(message: String) -> void: feedback = message

class Traveller extends CharacterBody3D:
	var hits := 0
	var camera: Camera3D
	func receive_damage(_amount: int, _where: Vector3) -> void: hits += 1

class Valley extends Node3D:
	var app: Node
	var session: RefCounted
	var terrain: Node3D
	var player: CharacterBody3D
	var spawn_checked := true
	var enemies: Array = []
	var navigation_ready := false
	func visible_between(a: Vector3, b: Vector3) -> bool:
		return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()

var checks := 0
var failures: Array[String] = []
var world: Valley
var manager: Node
var save_dir := OS.get_cache_dir().path_join("embervale-overland-encounters-%d" % OS.get_process_id())

func _initialize() -> void: call_deferred("run")

func check(condition: bool, description: String) -> void:
	checks += 1
	if condition: return
	failures.append(description)
	printerr("FAIL · " + description)

func run() -> void:
	await pass_profile("00000000", "Fighter")
	await pass_profile("00000001", "Mage")
	remove_cache(save_dir)
	print("OVERLAND_ENCOUNTERS_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

func pass_profile(seed: String, calling: String) -> void:
	world = Valley.new()
	world.session = Session.new(seed, calling, Session.PRIMARY_GEOGRAPHY)
	var district = Store.new().restore_district(world.session)
	district.command("take_cargo")
	district.command("deliver")
	district.data.case_outcome = "publish"
	district.command("finish")
	world.session.capture_district(district)
	world.session.data.campaign_space = "overland"
	world.session.data.origin_chunk = [6, 0]
	world.session.data.position = [57.0, 2.0, 0.0]
	world.session.data.tick = Night.DUSK_TICK - Night.DAY_RESPAWN_TICKS - 60
	world.app = Driver.new()
	world.add_child(world.app)
	var terrain := Terrain.new()
	terrain.seed = seed
	terrain.campaign_coast = Coast.new(seed)
	terrain.origin_chunk_x = 6
	terrain.initial_position = Vector3(57, 2, 0)
	world.terrain = terrain
	world.add_child(terrain)
	world.player = Traveller.new()
	world.add_child(world.player)
	world.player.position = terrain.initial_position
	root.add_child(world)
	world.player.camera = Camera3D.new()
	world.player.camera.fov = 55.0
	world.add_child(world.player.camera)
	aim_camera()
	manager = Manager.new()
	manager.world = world
	world.add_child(manager)
	await frames(5)
	check_travel_plan(seed)
	var day_count: int = world.enemies.size()
	check(day_count == 2, seed + " finds two nearby daytime patrols (%d)" % day_count)
	check(world.enemies.all(func(e): return e.hp == e.max_hp and e.hp <= 43),
		seed + " starts daytime patrols at their reduced health caps")
	check(world.enemies.any(func(e): return e.home.distance_to(world.player.position) <= 50.0),
		seed + " puts at least one patrol within a short walk of the highway")
	check(world.enemies.all(func(e): return not e.night_patrol and absf(e.home.z) >= Manager.DAY_ROAD_BUFFER),
		seed + " keeps daylight spawns away from the highway")
	check(manager.can_pursue(Vector3(57, 0, 30), Vector3(57, 0, 0)), seed + " allows pursuit on an exposed daytime highway")
	check(manager.in_shelter(Vector3(256, 0, 0))
		and manager.in_shelter(Vector3(-80, 0, -80))
		and not manager.in_shelter(Vector3(57, 0, 0)), seed + " recognises actual town and fort boundaries")
	var day_id := await check_day_patrol(seed)

	world.session.data.tick = Night.DUSK_TICK
	await frames(5)
	var night_enemies: Array = world.enemies.filter(func(e): return e.night_patrol)
	check(night_enemies.size() in range(2, Manager.NIGHT_PACK_SIZE + 1) and world.enemies.size() <= Manager.NIGHT_ACTORS,
		seed + " starts the night with a single pack (%d)" % night_enemies.size())
	check(night_enemies.all(func(e): return e.hp == e.max_hp),
		seed + " starts every night archetype at its own full health")
	check(manager.can_pursue(Vector3(57, 0, 30), Vector3(57, 0, 0)), seed + " exposes empty highway after dark")
	var orders := Route.position(world.session.manifest.route, "nessa_fort")
	var approach := orders + Vector3(-world.terrain._global_x(0.0), 0.0, 2.0 - world.terrain._global_z(0.0))
	var junction := Vector3(approach.x, 0.0, -world.terrain._global_z(0.0))
	check(manager.in_shelter(approach) and not manager.can_pursue(junction, approach) and not manager.in_shelter(junction),
		seed + " guards the orders board interaction at night while leaving the highway exposed")
	var safe_spawns := night_enemies.all(func(e):
		return e.home.distance_to(world.player.position) >= Manager.NIGHT_APPEAR_DISTANCE and not manager.in_shelter(e.home))
	check(safe_spawns, seed + " keeps new patrols distant and outside shelter")

	if not night_enemies.is_empty():
		await check_night_pressure(night_enemies.size(), seed)
		manager.clear_active()
		await frames(5)
		night_enemies = world.enemies.filter(func(e): return e.night_patrol)
		if not night_enemies.is_empty():
			var skeletons := night_enemies.filter(func(e): return e.kind in ["skirmisher", "charger"])
			check(not skeletons.is_empty(), seed + " the night pack still includes a skeleton")
			if not skeletons.is_empty(): await check_road_encounter(skeletons[0], seed)
			await check_persistence(night_enemies[0], day_id, seed)
			await check_shelter(seed)
	world.queue_free()
	await process_frame

func check_travel_plan(seed: String) -> void:
	var travel := Manager.TravelPatrols.new()
	var start := world.player.position
	var due := travel.advance(start, false)
	for step in 30:
		due = travel.advance(start + Vector3.RIGHT * (step % 3), false) or due
	check(not due, seed + " waiting and pacing in place never request a travel patrol")
	var here := start
	for step in 20:
		here += Vector3.RIGHT * 2.5
		due = travel.advance(here, false)
	var state: Dictionary = world.session.data
	var terrain: Node3D = world.terrain
	var day := travel.plan(terrain, state, false, Manager.REGIONAL_NIGHT_ELITES)
	check(due and day.size() == 1 and day[0].crossing.x > here.x
		and day[0].points.all(func(point: Vector2): return point.x > here.x + Manager.SAFE_SPAWN_RADIUS),
		seed + " sends one scout to cross ahead of a sustained walk")
	var night := travel.plan(terrain, {"tick": Night.DUSK_TICK}, true, Manager.REGIONAL_NIGHT_ELITES)
	check(night.size() == 2 and night[0].id != night[1].id and night[0].crossing.x < night[1].crossing.x
		and night[0].points.all(func(point: Vector2): return point.x > here.x + Manager.NIGHT_APPEAR_DISTANCE),
		seed + " gives the night pair separate approaches outside the spawn standoff")
	var offset := Vector3(terrain.CHUNK_SIZE, 0, 0)
	travel.shift_origin(offset)
	terrain.origin_chunk_x += 1
	var shifted := travel.plan(terrain, {"tick": Night.DUSK_TICK}, true, Manager.REGIONAL_NIGHT_ELITES)
	terrain.origin_chunk_x -= 1
	check(shifted.size() == 2 and shifted[1].id == night[1].id and shifted[1].kind == night[1].kind
		and is_equal_approx(shifted[1].crossing.x, night[1].crossing.x - offset.x),
		seed + " rebasing preserves the intended travel encounter and its regional identity")
	check(not travel.advance(start + Vector3.BACK * 300.0, true), seed + " relocating cannot trigger an instant ambush")
	travel.advance(start, false)
	travel.placed(false, 0)
	for step in range(1, 21):
		due = travel.advance(start + Vector3.FORWARD * (step * 2.5), false)
	travel.awaiting_contact = false
	check(due and not travel.advance(start + Vector3.FORWARD * 52.5, false),
		seed + " retries sooner after a missed scout than after a fight")
	var camera: Camera3D = world.player.camera
	var focus := start + Vector3.FORWARD * 52.5
	focus.y = terrain.height_at(focus.x, focus.z) + 1.0
	camera.position = focus + Vector3(-9.8, 15.0, 18.2)
	camera.fov = 45.0
	camera.look_at(focus + Vector3(9.8, 0, -18.2).normalized() * 2.8)
	var ahead := travel.approach_distance(terrain, camera)
	var approach := travel.plan(terrain, state, false, Manager.REGIONAL_NIGHT_ELITES, ahead)
	check(approach[0].points.any(func(point: Vector2):
		return not camera.is_position_in_frustum(Vector3(point.x, terrain.height_at(point.x, point.y) + 1.0, point.y))),
		seed + " finds offscreen ground on a northbound approach in the outdoor view")
	camera.fov = 55.0
	aim_camera()

func check_day_patrol(seed: String) -> String:
	check(not world.enemies.is_empty(), seed + " generates a patrol in the daytime wilderness")
	if world.enemies.is_empty(): return ""
	var actor: Node3D = world.enemies[0]
	var id: String = actor.id
	var hp: int = actor.hp
	var old_hp := 84 if actor.kind == "charger" else 54
	var recorded := Night.record_health(world.session.data, id, old_hp)
	manager.clear_active()
	await frames(4)
	check(recorded and manager.active.has(id) and manager.active[id].node.hp == hp,
		seed + " caps older saved daytime health when the patrol streams in")
	if not manager.active.has(id): return ""
	actor = manager.active[id].node
	actor.hit(7)
	manager.clear_active()
	await frames(4)
	check(id.begins_with("day/0/") and manager.active.has(id) and manager.active[id].node.hp == hp - 7,
		seed + " preserves daytime wounds through streaming")
	if not manager.active.has(id): return ""
	actor = manager.active[id].node
	var gold: int = world.session.data.coin
	actor.hit(200)
	check(world.session.data.coin == gold + 4 and not world.session.data.kills.has(id),
		seed + " rewards the patrol defeat without a permanent kill")
	manager.clear_active()
	await frames(4)
	check(not manager.active.has(id) and Night.spawn_id(world.session.data, id).is_empty(),
		seed + " leaves a break immediately after the daylight fight")
	world.session.data.tick += Night.DAY_RESPAWN_TICKS
	manager.clear_active()
	await frames(4)
	var replacement := Night.spawn_id(world.session.data, id)
	check(replacement != id and manager.active.has(replacement) and manager.active[replacement].node.hp == hp,
		seed + " sends a fresh patrol to the same area during daylight")
	return id

func check_night_pressure(first_pack: int, seed: String) -> void:
	var prior: int = world.player.hits
	var ground: float = world.terrain.height_at(world.player.position.x, world.player.position.z)
	world.player.position.y = ground + 0.15
	aim_camera()
	await frames(150)
	check(world.enemies.filter(func(e): return e.night_patrol).size() == first_pack,
		seed + " waits between packs instead of filling every slot at dusk")
	await frames(230)
	var hunters := world.enemies.filter(func(e): return e.night_patrol)
	check(hunters.size() > first_pack and world.enemies.size() <= Manager.NIGHT_ACTORS,
		seed + " brings in further bounded packs after the first")
	check(hunters.filter(func(e): return e.sweep_target != Vector3.INF or e.engaged()).size() <= 2,
		seed + " later packs hold back while the first two hunters close in")
	for step in 22:
		if world.player.hits > prior: break
		await frames(60)
	check(world.player.hits > prior, seed + " a night sweep reaches and attacks an exposed traveller without moving the hunter")

func aim_camera() -> void:
	var camera: Camera3D = world.player.camera
	var focus: Vector3 = world.player.position + Vector3.UP
	camera.position = focus + Vector3(0.0, 10.5, 8.5)
	camera.look_at(focus)

func check_road_encounter(enemy: Node3D, seed: String) -> void:
	var original: Vector3 = enemy.position
	world.player.position = Vector3(57, 0.15, 0)
	enemy.position = Vector3(57, 0.15, 1.3)
	enemy.phase = "active"
	enemy.phase_tick = 0
	var prior: int = world.player.hits
	await frames(2)
	check(world.player.hits == prior + 1, seed + " a pack member can attack on an unguarded highway at night")
	enemy.position = original
	enemy.phase = "idle"
	enemy.search_ticks = 0

func check_persistence(enemy: Node3D, day_id: String, seed: String) -> void:
	var id: String = enemy.id
	var amount: int = enemy.hp
	var position: Vector3 = enemy.position
	enemy.hit(7)
	check(Night.health(world.session.data, id, 85) == amount - 7 and world.app.autosave_pending,
		seed + " records real partial night combat")
	manager.clear_active()
	world.session.data.tick = Night.DAY_TICKS + 15
	await frames(4)
	check(manager.active.has(id) and manager.active[id].node.hp == amount - 7, seed + " preserves night health across midnight and streaming")
	if not manager.active.has(id): return
	enemy = manager.active[id].node
	var xp: int = world.session.data.progression.xp
	var coin: int = world.session.data.coin
	enemy.hit(200)
	check(Night.health(world.session.data, id, amount) == 0 and world.session.data.progression.xp > xp
		and world.session.data.coin == coin + 4 and not world.session.data.kills.has(id),
		seed + " awards renewable XP without writing a permanent kill")
	var store := Store.new(save_dir)
	var written := store.save_session(world.session, seed)
	check(written, seed + " saves the defeated pack member " + store.error)
	if not written: return
	var loaded = store.load_session(seed)
	check(loaded != null and Night.health(loaded.data, id, amount) == 0, seed + " reloads the same-night defeat")
	if loaded == null: return
	check(not day_id.is_empty() and not Night.can_spawn(loaded.data, day_id),
		seed + " keeps the old daytime defeat spent after midnight")
	world.session = loaded
	manager.clear_active()
	await frames(4)
	check(not manager.active.has(id) and Night.spawn_id(loaded.data, id).is_empty(),
		seed + " reload preserves the remaining night cooldown")
	world.session.data.tick += Night.NIGHT_RESPAWN_TICKS
	manager.clear_active()
	await frames(4)
	var replacement := Night.spawn_id(loaded.data, id)
	check(replacement != id and manager.active.has(replacement) and manager.active[replacement].node.hp == amount,
		seed + " night hunting resumes at the same site after the shorter break")
	await frames(380)

	var patrols: Array = world.enemies.filter(func(e): return e.night_patrol)
	if not patrols.is_empty():
		var survivor: Node3D = patrols[0]
		survivor.position = Vector3(57, position.y, 19)
		survivor.search_ticks = 100
		var before: Vector3 = survivor.position
		var saved_player: Vector3 = world.player.position
		var shift: Vector3 = world.terrain.rebase(saved_player + Vector3(world.terrain.CHUNK_SIZE, 0, 0))
		manager.shift_origin(shift)
		world.player.position -= shift
		aim_camera()
		world.terrain.update_chunks(world.player.position)
		await frames(4)
		check(manager.active.has(survivor.id) and manager.active[survivor.id].node == survivor
			and survivor.position.distance_to(before - shift) < 1.0, seed + " keeps engaged patrol identity across a floating-origin rebase")
	await check_dawn_retirement(seed)
	world.session.data.tick = Night.DAY_TICKS + Night.DAWN_TICK + Night.DAWN_GRACE_TICKS
	# Corpses and the retiring night patrols can delay filling the daylight budget.
	manager.clear_active()
	await frames(4)
	if not day_id.is_empty():
		var expected := "day/1/" + day_id.split("/", true, 2)[2]
		var patrol = manager.active.get(expected, {}).get("node")
		check(patrol != null and patrol.hp == patrol.max_hp,
			seed + " repopulates the same wilderness patrol at full health the next day")
	world.session.data.tick = Night.DAY_TICKS + Night.DUSK_TICK
	await frames(5)
	var next: Array = world.enemies.filter(func(e): return e.night_patrol and e.id.begins_with("night/1/"))
	check(next.size() >= 3 and not manager.active.has(id), seed + " only the new night's hunting roster can appear at next dusk")
	if not next.is_empty():
		next[0].hit(200)
		check(int(world.session.data.night_encounters.epoch) == 1 and world.session.data.night_encounters.hp.size() == 1,
			seed + " retires yesterday's ledger when fresh XP is earned")

func check_dawn_retirement(seed: String) -> void:
	var patrols: Array = world.enemies.filter(func(e): return e.night_patrol)
	check(patrols.size() >= 3, seed + " has a roster to test dawn retirement")
	if patrols.size() < 3: return
	var visible: Node3D = patrols[0]
	var buffered: Node3D = patrols[1]
	var offscreen: Node3D = patrols[2]
	var visible_id: String = visible.id
	var buffered_id: String = buffered.id
	var offscreen_id: String = offscreen.id
	var camera: Camera3D = world.player.camera
	var rect := camera.get_viewport().get_visible_rect()
	var focus: Vector3 = world.player.position + Vector3.UP
	var depth := camera.position.distance_to(focus)
	var edge := camera.project_position(Vector2(rect.end.x + rect.size.x * 0.05, rect.get_center().y), depth)
	var outside := camera.project_position(Vector2(rect.end.x + rect.size.x * 0.7, rect.get_center().y), depth)
	visible.position = world.player.position + Vector3(0.0, 0.0, 1.5)
	visible.search_ticks = 60
	buffered.position = edge - Vector3.UP * 0.9
	buffered.stagger = 90
	offscreen.position = outside - Vector3.UP * 0.9
	offscreen.search_ticks = 60
	check(not camera.is_position_in_frustum(edge) and Night.in_retirement_view(camera, buffered.position)
		and not Night.in_retirement_view(camera, offscreen.position), seed + " uses a buffer around the real camera frame")
	world.session.data.tick = Night.DAY_TICKS + Night.DAWN_TICK
	await frames(4)
	check(manager.active.get(visible_id, {}).get("node") == visible and not manager.active.has(offscreen_id),
		seed + " keeps the visible patrol and immediately retires an offscreen pursuer at dawn")
	if not is_instance_valid(visible) or not is_instance_valid(buffered): return
	visible.hit(200)
	check(Night.health(world.session.data, visible_id, 85) == 0, seed + " still credits a visible dawn defeat")
	var coin_at_dawn: int = world.session.data.coin
	world.session.data.tick += Night.DAWN_GRACE_TICKS
	await frames(4)
	check(manager.active.get(buffered_id, {}).get("node") == buffered and buffered.retreating,
		seed + " retains a patrol beyond the grace period while it is still in the buffer")
	if not is_instance_valid(buffered): return
	buffered.position = world.player.position + Vector3(0.0, 0.0, 1.5)
	buffered.phase = "active"
	buffered.phase_tick = 0
	buffered.telegraph.show()
	buffered.stagger = 0
	var prior: int = world.player.hits
	await frames(4)
	check(world.player.hits == prior and buffered.phase == "return" and not buffered.telegraph.visible,
		seed + " does not attack when a visible patrol is retreating")
	buffered.position = outside - Vector3.UP * 0.9
	manager.refresh = 0.0
	await frames(4)
	check(not manager.active.has(buffered_id) and world.session.data.coin == coin_at_dawn,
		seed + " retires a patrol only after it has left the buffer, without a defeat reward")

func check_shelter(seed: String) -> void:
	var patrols: Array = world.enemies.filter(func(e): return e.night_patrol and e.hp > 0)
	if patrols.is_empty():
		check(false, seed + " has a patrol to test the shelter boundary")
		return
	var enemy: Node3D = patrols[0]
	var x: float = 1024.0 - world.terrain._global_x(0.0)
	world.player.position = Vector3(x - 67.5, 0.1, 0.0)
	enemy.position = Vector3(x - 68.8, 0.1, 0.0)
	enemy.phase = "active"
	enemy.phase_tick = 0
	enemy.search_ticks = 30
	var prior: int = world.player.hits
	var hp: int = enemy.hp
	await frames(3)
	check(world.player.hits == prior and enemy.phase != "active" and not enemy.telegraph.visible,
		seed + " cancels a live attack as the player enters a town")
	enemy.hit(200)
	check(enemy.hp == hp and world.app.feedback.contains("outside shelter"), seed + " prevents safe-side farming")

func frames(count: int) -> void:
	for frame in count: await physics_frame

func remove_cache(directory: String) -> void:
	if not DirAccess.dir_exists_absolute(directory): return
	for file in DirAccess.get_files_at(directory): DirAccess.remove_absolute(directory.path_join(file))
	for child in DirAccess.get_directories_at(directory): remove_cache(directory.path_join(child))
	DirAccess.remove_absolute(directory)
