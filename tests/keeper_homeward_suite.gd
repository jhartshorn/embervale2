extends "res://tests/authored_campaign_suite.gd"


func _run() -> void:
	var folder := OS.get_cache_dir().path_join("ev-homeward-" + str(OS.get_process_id()))
	var app := App.new()
	root.add_child(app)
	app.authored_store = ReplayStore.new(folder.path_join("story"))
	app.store = LegacyStore.new(folder.path_join("old"))
	await process_frame
	var session := Session.new()
	app._launch_handcrafted(session, app.authored_store.new_slot())
	await _frames(24)
	var journey: Node = app.authored
	await _use_anchor(journey, Quest.WAYFARERS_REST)
	var world: Node3D = journey.world
	await _stand(world, Vector2(5.1, 7.35))
	journey.store.fail_write = true
	journey.interact()
	_check(session.tales.is_empty() and world.homeward.rings.visible, "failed knock is retryable")
	journey.store.fail_write = false
	await _interact_focused(journey, "tale_well", "The well")
	var loaded: RefCounted = journey.store.load_session(journey.slot)
	_check(loaded.tales.get("well", false) and loaded.checkpoint == "wayfarers_rest", "well reply keeps the checkpoint")
	_check(not world.homeward.rings.visible, "ripples clear with the reply")
	world.toggle_lamp()
	_check(not world.lamp_raised, "no lamp before the survey")
	session.quest.stage = Quest.LARCHGLASS_JAM
	session.enter_area("surface", "briarstead")
	journey._mount_world()
	await _frames(18)
	world = journey.world
	_key(journey, KEY_V)
	_check(world.lamp_raised and world.homeward.light.visible, "V reveals the Hush")
	_key(journey, KEY_V)
	_check(not world.lamp_raised and not world.homeward.light.visible, "V lowers the lamp")
	world.enter_home("briarstead_2")
	await _frames(6)
	await _inside(world, Vector3(0, 0.2, -2.65))
	await _interact_focused(journey, "tale_post", "Forest Post")
	loaded = journey.store.load_session(journey.slot)
	_check(loaded.tales.has("post") and loaded.tales.has("well"), "Mara receives word on reload")
	world.exit_home()
	await _frames(6)
	session.tales.erase("post")
	session.quest.stage = Quest.HEADWORKS_THRESHOLD
	_check(not world.homeward._can_send() and "Forest Post" not in journey.Tales.mara(session),
		"Mara no longer sends players to a closed post after the sounding")
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("KEEPER HOMEWARD · %d checks · %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _key(journey: Node, code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	journey._input(event)
	event.pressed = false
	journey._input(event)


func _stand(world: Node3D, point: Vector2) -> void:
	_place_player(world.player, world.surface.to_global(world.surface.ground(point, 0.15)), 0.0)
	world.terrain.update_chunks(world.player.position)
	await _frames(20)


func _inside(world: Node3D, point: Vector3) -> void:
	_place_player(world.player, world.home.to_global(point), 0.0)
	await _frames(12)
