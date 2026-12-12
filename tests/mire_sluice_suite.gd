extends "res://tests/keeper_homeward_suite.gd"


func _run() -> void:
	var folder := OS.get_cache_dir().path_join("ev-sluice-" + str(OS.get_process_id()))
	var app := App.new()
	root.add_child(app)
	app.authored_store = ReplayStore.new(folder.path_join("story"))
	app.store = LegacyStore.new(folder.path_join("old"))
	await process_frame
	var session := Session.new()
	session.quest.stage = Quest.MIRECROSS_PILOT
	session.enter_area("surface", "mirecross")
	app._launch_handcrafted(session, app.authored_store.new_slot())
	await _frames(24)
	var journey: Node = app.authored
	var world: Node3D = journey.world
	var gate: Vector2 = world.Sluice.GATE + Vector2.DOWN
	await _stand(world, gate)
	_check(world.focused().get("id") == Quest.MIRECROSS_PILOT, "the pilot gate is reachable")
	journey.interact()
	_press_overlay(journey, world.Sluice.DEFEND)
	await _frames(15)
	_check(world.patrol_danger() and world.sluice.wave == 1, "the Hollowed arrive")
	await _stand(world, gate + Vector2(20, 0))
	_check(world.sluice.wave == 0 and session.tales.is_empty(), "retreat resets the encounter")
	await _stand(world, gate)
	journey.interact()
	_press_overlay(journey, world.Sluice.DEFEND)
	for index in [1, 2]:
		await _frames(12)
		_check(world.sluice.wave == index, "a distinct wave guards the channel")
		if not world.sluice.attackers.is_empty(): world.sluice.attackers.back().hit(500)
	await _frames(16)
	_check(world.sluice.wave == 3, "wheel is safe")
	journey.store.fail_write = true
	journey.interact()
	_check(session.quest.stage == Quest.MIRECROSS_PILOT and not session.tales.has("flood"), "defence can be saved again")
	journey.store.fail_write = false
	journey.interact()
	journey.dismiss_dialogue()
	await _frames(12)
	var loaded: RefCounted = journey.store.load_session(journey.slot)
	_check(loaded != null and loaded.tales.get("flood") == "held" and not world.sluice.flooded(world.Sluice.CUT), "dry road on reload")
	session.tales.clear()
	session.quest.stage = Quest.MIRECROSS_PILOT
	journey._mount_world()
	await _frames(24)
	world = journey.world
	await _stand(world, gate)
	await _interact_focused(journey, Quest.MIRECROSS_PILOT, "Nole Reedcutter")
	loaded = journey.store.load_session(journey.slot)
	_check(loaded != null and loaded.tales.get("flood") == "wide", "flood saved")
	session.enter_area("surface", "saltfen_causeway")
	journey._mount_world()
	await _frames(24)
	world = journey.world
	var cut: Vector2 = world.Sluice.CUT
	await _stand(world, cut - world.Sluice.BANK)
	_check(world.sluice.flooded(cut) and not world.sluice.flooded(world.global_map_point()), "only the crossing is submerged")
	await _interact_focused(journey, "tale_punt_w")
	_check(world.sluice.crossing, "the boat carries the player")
	await _frames(160)
	_check(world.global_map_point().x > cut.x, "board to the east")
	journey.settings.bob = 0.0
	await _interact_focused(journey, "tale_punt_e")
	_check(not world.sluice.crossing, "motion off skips the ride")
	_check(world.global_map_point().x < cut.x, "board back west")
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("MIRE SLUICE · %d checks · %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
