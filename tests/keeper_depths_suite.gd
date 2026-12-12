extends "res://tests/authored_campaign_suite.gd"
## Stage only the inter-region travel. Exercise the same contacts, movement,
## save calls, lamp toggles, hazards and actors as the playable journey.

const Depths := preload("res://src/world/keeper_depths.gd")
const Water := preload("res://src/world/keeper_depths_water.gd")

var game: Node


func _run() -> void:
	var directory := OS.get_cache_dir().path_join("embervale-depths-" + str(OS.get_process_id()))
	var app := App.new()
	root.add_child(app)
	app.authored_store = ReplayStore.new(directory.path_join("authored"))
	app.store = LegacyStore.new(directory.path_join("legacy"))
	await process_frame
	var save := Session.new()
	save.quest.stage = Quest.FANE_FLOODMARK
	save.enter_area("fane", Quest.SUNKEN_FANE)
	app._launch_handcrafted(save, app.authored_store.new_slot())
	game = app.authored
	if "--pictures" in OS.get_cmdline_user_args(): physics_frame.connect(_restore_render)
	await _frames(12)
	await _fane()
	await _hush()
	await _water()
	await _highwater()
	await _outpace_iven()
	if physics_frame.is_connected(_restore_render): physics_frame.disconnect(_restore_render)
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("KEEPER DEPTHS · %d checks · %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _mount(area: String, stage: String, checkpoint := "entry") -> Node3D:
	game.session.quest.stage = stage
	game.session.enter_area(area, checkpoint)
	game._restore_combat_resources()
	game._mount_world()
	await _frames(14)
	_check(game.playing() and game.world.active_area == area, "spawn at " + stage)
	return game.world


func _restore_render() -> void:
	# Other concurrent Mac test windows can take focus from this fixture.
	if game.suspended: game.lifecycle(Node.NOTIFICATION_APPLICATION_FOCUS_IN)


func _capture(label: String) -> void:
	if "--pictures" not in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/depths-" + label + ".png")
	await physics_frame


func _fane() -> void:
	var world: Node3D = game.world
	_check(not world.interior.map_floors().has("scriptorium"), "floor plan keeps the room secret")
	_check(not world.visible_between(Vector3(0.5, 1, -13), Vector3(0.5, 1, -9)), "closed wall is solid")
	world.toggle_lamp()
	_check(world.interior.map_floors().has("scriptorium"), "lamp reveals physical room and plan")
	_check(await _walk_to(world.player, Vector2(0.5, -13.6)), "walk past the table")
	_check(await _walk_to(world.player, Vector2(0.5, -9)), "walk through the revealed opening")
	game.minimap._next_update = 0
	game.minimap.track(world, {})
	_check(game.minimap._floors.size() == world.interior.map_floors().size(), "the revealed floor is visible on the minimap")
	world.toggle_lamp()
	await _capture("ledger")
	game.store.fail_write = true
	await _interact_focused(game, "depth_ledger")
	_check(not game.session.tales.has("scriptorium"), "failed ledger write rolls back")
	game.store.fail_write = false
	await _interact_focused(game, "depth_ledger", "The Warden’s first order")
	var loaded: RefCounted = game.store.load_session(game.slot)
	_check(loaded != null and loaded.tales.has("scriptorium"), "ledger survives Continue")
	_check(await _walk_to(world.player, Vector2(0.5, -16)), "walk out with the lamp lowered")


func _hush() -> void:
	var world := await _mount("hush", Quest.HUSH_LAMP_FOCUS)
	_check(world.depths.has_node("LastChild"), "Warden leads the child home")
	await _capture("child")
	world = await _mount("hush", Quest.HUSH_ECHO_TRIAL)
	_place_player(world.player, Depths.ECHO, 0.0)
	world.toggle_lamp()
	await _frames(6)
	await _capture("taps")
	_check(world.depths._signs.is_visible_in_tree(), "lamp reveals signal counts")
	await _interact_focused(game, "depth_echo")
	_check(not game.session.tales.has("candle"), "a false echo allows another response")
	_place_player(world.player, Depths.REAL, 0.0)
	await _frames(6)
	await _interact_focused(game, "depth_candle", "One knock back")
	_check(game.store.load_session(game.slot).tales.has("candle"), "saved the true reply")
	_place_player(world.player, Vector3(-21.5, 0.12, -19), 0.0)
	await _frames(6)
	_check(not world.depths.has_node("DrownedProcession"), "the lily pool preserves the bell reveal")
	_place_player(world.player, Vector3(-6, 0.12, -28), 0.0)
	await _frames(20)
	_check(world.depths.has_node("DrownedProcession"), "same six fins lead the drowned")
	await _capture("march")
	world = await _mount("hush", Quest.HUSH_SHADOW_GUARD)
	_check(world.hush_ward.held_open, "the rescued signal holds open the Watcher")


func _water() -> void:
	var world := await _mount("sea_gate", Quest.SEA_GATE_DISPATCH, Quest.SEA_GATE_SHUTTER)
	var flood: Water = world.depths.water
	flood.set_physics_process(false)
	_place_player(world.player, Vector3(23, 0.1, -20), 0.0)
	await _frames(6)
	flood.advance(0.15)
	_check(flood.lanes[0].warning.visible, "tide starts with a full warning")
	flood.advance(Water.WARN)
	_check(flood.lanes[0].wave.visible and game.session.data.stamina == 76, "high tide drains Focus")
	await _capture("tide")
	var energy: int = game.session.data.stamina
	flood.advance(0.1)
	_check(game.session.data.stamina == energy, "only one payment on each high tide")
	flood.advance(Water.HIGH)
	_check(not flood.lanes[0].wave.visible, "the deck reappears on the ebb")
	game.settings.bob = 0.0
	world = await _mount("pressure_gallery", Quest.PRESSURE_GALLERY_INTAKE)
	flood = world.depths.water
	flood.set_physics_process(false)
	_place_player(world.player, flood.lanes[0].root.position + Vector3.UP * 0.1, 0.0)
	await _frames(10)
	flood.advance(0.2)
	_check(flood.lanes[0].warning.visible and not flood.lanes[1].warning.visible, "jet only marks one rim")
	await _capture("jets")
	var hp: int = game.session.data.hp
	flood.advance(Water.WARN)
	_check(game.session.data.hp == hp - 1, "jet deals one HP on the marked rim")
	flood.advance(Water.EBB + Water.BURST)
	flood.advance(0.2)
	_check(flood.lanes[1].warning.visible and not flood.lanes[0].warning.visible, "warning swaps sides")
	_place_player(world.player, flood.lanes[1].root.position + Vector3.UP * 0.8, 0.0)
	flood.advance(Water.WARN)
	_check(game.session.data.hp == hp - 1, "jump clears the jet")
	world = await _mount("pressure_gallery", Quest.PRESSURE_GALLERY_DELIVERY, "balance_checkpoint")
	flood = world.depths.water
	world.dungeon_guard.position = flood.lanes[2].root.position
	world.dungeon_guard.phase = "chase"
	var health: int = world.dungeon_guard.hp
	flood.advance(Water.WARN + 0.01)
	_check(world.dungeon_guard.hp == health - 24 and world.dungeon_guard.stagger > 0, "waves interrupt the charger")
	game.settings.bob = 1.0


func _highwater() -> void:
	var world := await _mount("headworks_hush", Quest.HEADWORKS_HUSH_SIGNAL, Quest.HEADWORKS_HUSH_REFLECTOR)
	_place_player(world.player, Depths.GLASSES[0] + Vector3.BACK, 0.0)
	_check(not world.depths._mirrors.visible, "mirrors wait for lamplight")
	world.toggle_lamp()
	await _frames(8)
	await _capture("reflection")
	await _interact_focused(game, "depth_glass_0")
	_check(world.player.position.distance_to(Depths.GLASSES[1]) < 2.0 and world.player.is_on_floor(), "reflection lands on dry ground")
	world.toggle_lamp()
	_check(not world.depths._mirrors.visible, "lowering the lamp restores the original catwalk")
	game.session.quest.stage = Quest.HEADWORKS_HUSH_WARD
	world.update_quest()
	_check(world.hush_ward.reflection and not world.hush_ward.held_open and not world.hush_ward.warning_bell,
		"the player can gain one shield without favours")
	for id in ["missing_rung", "high_road_voices", "wind_holds"]:
		game.session.side_quests[id] = {"step": SideQuests.QUESTS[id].steps.size(), "result": "done"}
	game.session.coast_story = "complete"
	world = await _mount("headworks", Quest.HEADWORKS_THRESHOLD)
	_check(world.depths._craft.get_child_count() == 2, "punt and green sail answer at the headworks")
	_place_player(world.player, Vector3(0, 2.5, 7.5), 0.0)
	await _frames(10)
	await _capture("boats")
	world = await _mount("headworks_hush", Quest.HEADWORKS_HUSH_REFLECTOR)
	_place_player(world.player, Vector3(-15, 0.1, -1), 0.0)
	await _frames(6)
	_check(world.player.ward_ticks > 340, "the green sail shelters the court approach")
	world = await _mount("headworks_hush", Quest.HEADWORKS_HUSH_WARD, Quest.HEADWORKS_HUSH_SIGNAL)
	_check(world.hush_ward.held_open and world.hush_ward.warning_bell, "the watch and shelter signal aid the fight")
	_check(world.depths._watch.has_node("Tavi") and world.depths._watch.has_node("Orsa")
		and world.depths._watch.has_node("Renn"), "all three watchkeepers return")
	_place_player(world.player, Vector3(8.6, 0.1, -28.6), 0.0)
	await _frames(8)
	await _capture("three")
	await _interact_focused(game, "depth_names", "Tavi, Orsa and Renn")
	world = await _mount("headworks", Quest.HEADWORKS_SLUICE_TEST, Quest.HEADWORKS_RELIEF)
	_check(world.depths._braced and world.dungeon_guard.hp < world.dungeon_guard.max_hp, "Nole's line catches the guard")
	game.session.side_quests.erase("missing_rung")
	world = await _mount("headworks", Quest.HEADWORKS_SLUICE_TEST, Quest.HEADWORKS_RELIEF)
	_place_player(world.player, Depths.ROPE, 0.0)
	await _frames(8)
	await _interact_focused(game, "depth_brace")
	_check(world.depths._braced and world.dungeon_guard.stagger > 0, "an unaided player can signal Iven")
	await _capture("wheel")


func _outpace_iven() -> void:
	game.settings.bob = 1.0
	var world := await _mount("headworks_hush", Quest.HEADWORKS_IVEN, "headworks_iven")
	# Model an early arrival, as with a Mage who teleports along the link.
	game.session.quest.stage = Quest.HEADWORKS_HUSH_EXTRACT
	world.update_quest()
	game.session.quest.stage = Quest.HEADWORKS_RETURN
	world.update_quest()
	_place_player(world.player, world.anchor(Quest.HEADWORKS_RETURN), 0.0)
	await _frames(6)
	var guide: Dictionary = world.guide_target(Quest.objective(game.session.quest))
	_check(guide.action == "Wait for Iven at the arch" and world.focused().get("id") != Quest.HEADWORKS_RETURN,
		"a fast arrival waits for Iven")
	for frame in 510:
		if world.interior.keeper_at_arch(): break
		await physics_frame
	_check(world.focused().get("id") == Quest.HEADWORKS_RETURN, "cross together when the traveller arrives")
