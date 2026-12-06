extends SceneTree

const App = preload("res://src/app/campaign_app.gd")
const Main = preload("res://src/app/main.gd")
const Store = preload("res://src/save/campaign_store.gd")
const EnemyManager = preload("res://src/world/campaign_enemies.gd")
const MapExploration = preload("res://src/game/map_exploration.gd")
var failures: Array[String] = []
var checks = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("FAIL · " + label)

func _initialize() -> void: call_deferred("run")

func frames(count: int) -> void:
	for i in count: await physics_frame

func world_xz(app: Node) -> Vector2:
	var pose: Vector3 = app.world.player.position
	return Vector2(app.world.terrain._global_x(pose.x), app.world.terrain._global_z(pose.z))

func run() -> void:
	var app = App.new()
	root.add_child(app)
	var path = OS.get_cache_dir().path_join("embervale-world-test-" + str(OS.get_process_id()))
	app.store = Store.new(path)
	app.chosen_seed = "01234567"
	app.chosen_calling = "Mage"
	app._begin()
	await frames(16)
	check(app.world.spawn_checked and app.world.player.is_on_floor(), "new exploration spawns on solid ground")
	check(app.session.manifest.seed == "01234567" and app.session.data.calling == "Mage", "new world keeps selected seed and calling")
	check(app.world.terrain.chunks.size() <= 9 and app.world.terrain.chunks.size() > 0, "bounded terrain chunks load")
	check(not app.session.data.has("evidence") and not app.session.data.has("cart"), "exploration starts without demo quests")
	var residents = get_nodes_in_group("campaign_npc")
	check(residents.size() == 3, "settlement loads animated residents")
	if not residents.is_empty():
		var resident = residents[0]
		var previous: Vector3 = resident.position
		await frames(60)
		check(resident.position.distance_to(previous) > 0.01, "resident moves over time")
		app.world.player.position = resident.position + Vector3(0, 0.15, 2.0)
		app.world.player.rotation.y = 0
		app.world.player.velocity = Vector3.ZERO
		await frames(2)
		var focus: Dictionary = app.world.focused()
		check(focus.get("kind") == "npc" and focus.get("focus_area") == resident.interaction,
			"resident focus identifies the resolved interaction area")
		var metadata: Dictionary = resident.interaction.get_meta("interaction")
		check(not metadata.has("focus_area"), "focus leaves the area's interaction metadata unchanged")
		var cue: MeshInstance3D = app.world.interaction_cue
		check(is_instance_valid(cue) and cue.visible
			and is_equal_approx(cue.global_position.x, resident.interaction.global_position.x)
			and is_equal_approx(cue.global_position.z, resident.interaction.global_position.z),
			"the focused resident shows the cue above its interaction area")
		app.world.player.rotation.y = PI
		await frames(2)
		check(app.world.focused().is_empty() and is_instance_valid(cue) and not cue.visible, "turning away hides the cue")
		app.world.player.rotation.y = 0
		await frames(2)
		app._pause_menu()
		await process_frame
		await process_frame
		check(is_instance_valid(cue) and not cue.visible, "pausing hides the cue while the resident is still nearby")
		app._close()
		app._interact()
		check(app.notification.text.contains(":"), "resident offers a greeting")
	app.session.data.hp = 4
	app._inventory_menu()
	app.buttons[0].pressed.emit()
	check(app.session.data.hp == 10 and app.session.data.potions == 2, "supplies heal and consume a potion")
	var starting_refuge: Dictionary = app.session.surface_refuge()
	app.session.data.hp = 0
	app.defeat()
	await frames(16)
	check(app.session.data.hp == app.session.max_hp() and app.world.player.is_on_floor()
		and starting_refuge.id == "journey_start" and world_xz(app).distance_to(starting_refuge.position) < 1.0,
		"defeat restores health at the prototype’s starting refuge")
	app.world.player.rotation.y = 0
	var enemy = EnemyManager.CampaignEnemy.new()
	enemy.world = app.world
	enemy.id = "enemy/0/0/0"
	enemy.position = app.world.player.position + Vector3.FORWARD * 1.8
	app.world.add_child(enemy)
	app.world.enemies.append(enemy)
	enemy.stagger = 100
	await frames(2)
	app.world.melee(app.world.player, false, {})
	check(enemy.hp == 37, "campaign melee damages an enemy")
	app.world.fire_bolt(app.world.player.action_origin(), app.world.player.facing_direction())
	await frames(12)
	check(enemy.hp == 17, "campaign magic bolt damages an enemy")
	app.world.enemies.erase(enemy)
	enemy.queue_free()
	app.world.player.position = Vector3(124, 0.2, 0)
	app.world.player.velocity = Vector3.ZERO
	app.world.terrain.update_chunks(app.world.player.position)
	await frames(8)
	var move = InputEventKey.new()
	move.physical_keycode = KEY_D
	move.pressed = true
	Input.parse_input_event(move)
	Input.flush_buffered_events()
	await frames(110)
	move = InputEventKey.new()
	move.physical_keycode = KEY_D
	move.pressed = false
	Input.parse_input_event(move)
	Input.flush_buffered_events()
	check(app.world.player.position.x > 128.0 and app.world.player.is_on_floor(), "normal keyboard movement crosses a loaded chunk seam")
	app.world.player.position = Vector3(540, 0.2, 0)
	app.world.player.velocity = Vector3.ZERO
	app.world.terrain.update_chunks(app.world.player.position)
	await frames(12)
	check(app.world.player.is_on_floor() and app.world.terrain.region_at(540, 0) == "River March", "player travels beyond demo bounds into second region")
	check(app.world.terrain.chunks.size() <= 9, "old chunks unload during travel")
	app._pause_menu()
	check(app.store.save_session(app.session, app.slot), "checkpoint saves")
	var restored = app.store.load_session(app.slot)
	check(restored != null and absf(float(restored.data.position[0]) + int(restored.data.origin_chunk[0]) * 128.0 - 540.0) < 1.0, "checkpoint restores current world pose")
	if restored != null:
		app.session = restored
		app._resume_journey()
		await frames(12)
		check(app.world.player.is_on_floor() and absf(float(app._world_coordinates(app.world.player.position)[0]) - 540.0) < 1.0, "world loads at saved region")
	# Cross a floating-origin threshold with ordinary movement and checkpoint
	# after the shift. The player's local position remains near the origin.
	app.world.player.position = Vector3(1020, 0.2, 0)
	app.world.player.velocity = Vector3.ZERO
	app.world.terrain.update_chunks(app.world.player.position)
	await frames(8)
	var before_origin: int = app.world.terrain.origin_chunk_x
	move = InputEventKey.new()
	move.physical_keycode = KEY_D
	move.pressed = true
	Input.parse_input_event(move)
	Input.flush_buffered_events()
	await frames(120)
	move = InputEventKey.new()
	move.physical_keycode = KEY_D
	move.pressed = false
	Input.parse_input_event(move)
	Input.flush_buffered_events()
	check(app.world.terrain.origin_chunk_x != before_origin and absf(app.world.player.position.x) < 128.0 and app.world.player.is_on_floor(), "normal movement rebases origin while crossing a distant chunk")
	var far_position: Array = app._world_coordinates(app.world.player.position)
	app._pause_menu()
	check(app.store.save_session(app.session, app.slot), "rebased world checkpoint saves")
	restored = app.store.load_session(app.slot)
	if restored != null:
		app.session = restored
		app._resume_journey()
		await frames(12)
		check(app.world.player.is_on_floor() and app._world_coordinates(app.world.player.position) == far_position, "rebased checkpoint reloads the same world location")
	else:
		check(false, "rebased checkpoint reloads the same world location")
	# Move south across the other axis and negative origin threshold.
	app.session.data.origin_chunk = [-1000000, -1000000]
	app.session.data.position = [10.0, 0.15, -1020.0]
	app.session.data.last_safe_position = [10.0, 0.15, -1020.0]
	app._resume_journey()
	await frames(20)
	var negative_before: int = app.world.terrain.origin_chunk_z
	app.world.player.position = Vector3(10, app.world.terrain.height_at(10, -1020) + 0.15, -1020)
	app.world.player.velocity = Vector3.ZERO
	app.world.terrain.update_chunks(app.world.player.position)
	await frames(10)
	var explored_nearby := Vector3(28, 0, -1004)
	check(MapExploration.is_revealed(app.world, explored_nearby)
		and not MapExploration.is_revealed(app.world, explored_nearby + Vector3.RIGHT * 8.0),
		"discovery distinguishes adjacent explored and unexplored cells at a distant origin")
	move = InputEventKey.new()
	move.physical_keycode = KEY_W
	move.pressed = true
	Input.parse_input_event(move)
	Input.flush_buffered_events()
	await frames(120)
	move = InputEventKey.new()
	move.physical_keycode = KEY_W
	move.pressed = false
	Input.parse_input_event(move)
	Input.flush_buffered_events()
	check(app.world.terrain.origin_chunk_z < negative_before and absf(app.world.player.position.z) < 128.0 and app.world.player.is_on_floor(), "negative distant movement rebases the north-south axis")
	var origin_shift: float = (app.world.terrain.origin_chunk_z - negative_before) * app.world.terrain.CHUNK_SIZE
	explored_nearby.z -= origin_shift
	check(MapExploration.is_revealed(app.world, explored_nearby), "distant discovery also survives a negative origin shift")
	# A checkpoint inside a regenerated building should recover locally.
	app.session.data.origin_chunk = [1000, 0]
	app.session.data.position = [0.0, 0.1, 32.0]
	app.session.data.last_safe_position = [0.0, 0.1, 32.0]
	app._resume_journey()
	await frames(20)
	check(app.world.spawn_checked and app.world.player.is_on_floor() and app.world.terrain.origin_chunk_x == 1000 and app.world.player.position.distance_to(Vector3(0, 0.1, 32)) > 3.0, "blocked distant checkpoint recovers on nearby ground")
	var recovered := world_xz(app)
	var marked_refuge: Vector2 = app.session.surface_refuge().position
	app.session.data.hp = 0
	app.defeat()
	await frames(16)
	check(recovered.distance_to(marked_refuge) > 100.0 and app.world.player.is_on_floor()
		and world_xz(app).distance_to(marked_refuge) < 1.0, "repairing a blocked save pose does not replace the marked refuge")
	var save_dir = path.path_join(app.slot)
	if DirAccess.dir_exists_absolute(save_dir):
		for f in DirAccess.get_files_at(save_dir): DirAccess.remove_absolute(save_dir.path_join(f))
		DirAccess.remove_absolute(save_dir)
	DirAccess.remove_absolute(path)
	paused = false
	app.queue_free()
	await process_frame
	var main = Main.new()
	root.add_child(main)
	current_scene = main
	await process_frame
	check(main.modal == "title", "demo starts at its ordinary title")
	main._open_campaign()
	await process_frame
	await process_frame
	check(current_scene != null and current_scene.get_script() == App and current_scene.modal == "Embervale 2", "demo fixture can return to the campaign title")
	if current_scene != null:
		current_scene._return_to_demo()
		await process_frame
		await process_frame
		check(current_scene != null and current_scene.get_script() == Main and current_scene.modal == "title", "exploration returns to the demo title")
	paused = false
	print("CAMPAIGN_INTEGRATION_RESULT ", JSON.stringify({"checks":checks, "failures":failures}))
	quit(0 if failures.is_empty() else 1)
