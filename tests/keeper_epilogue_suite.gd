extends "res://tests/keeper_homeward_suite.gd"

const Coda := preload("res://src/world/keeper_epilogue.gd")
const Tales := preload("res://src/game/keeper_tales.gd")


func _run() -> void:
	var folder := OS.get_cache_dir().path_join("ev-coda-" + str(OS.get_process_id()))
	var app := App.new()
	root.add_child(app)
	app.authored_store = ReplayStore.new(folder.path_join("story"))
	app.store = LegacyStore.new(folder.path_join("old"))
	await process_frame
	var session := Session.new()
	_check(not Tales.valid({"coda": "supper"}, session.quest), "no supper before the charter")
	session.quest.stage = Quest.COMPLETE
	session.quest.charter = "watch"
	session.enter_area("headworks_hush", "entry")
	app._launch_handcrafted(session, app.authored_store.new_slot())
	await _frames(24)
	var journey: Node = app.authored
	_check(not Tales.valid({"coda": "lost"}, session.quest), "unknown ending rejected")
	await _walk_back(journey, true)
	session.quest.charter = "seal"
	session.tales.clear()
	session.enter_area("headworks", "headworks_charter")
	journey._mount_world()
	await _frames(20)
	await _walk_back(journey, false)
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("KEEPER EPILOGUE · %d checks · %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _walk_back(journey: Node, watch: bool) -> void:
	var world: Node3D = journey.world
	var session: RefCounted = journey.session
	var coda: Node = world.homeward.epilogue
	_check_guide(journey, "tale_coda_walk")
	_place_player(world.player, (Coda.WATCH if watch else Coda.RETIRE) + Vector3(0, 0.15, 1), 0.0)
	await _frames(12)
	if watch:
		journey.interact()
		_check(not coda.following, "Fen waits for a light")
		_key(journey, KEY_V)
	await _interact_focused(journey, "tale_coda_walk", "Fen" if watch else "Iven")
	if not _check(coda.following, "walk starts"): return
	_check_guide(journey, "tale_coda_arrive")
	var route_back := [Vector3(15.5, 0, -5), Vector3(15.5, 0, 16), Coda.EAST] if watch else [
		Vector3(24, 2.4, -16), Vector3(24, 2.4, -3), Vector3(0, 2.4, -3),
		Vector3(0, 2.4, 19.2), Coda.BRIDGE]
	for point: Vector3 in route_back:
		var waited := false
		if watch and point.z < 0:
			_key(journey, KEY_V)
			waited = true
		var start: Vector3 = coda.companion.position
		for frame in 440:
			if world.player.position.distance_to(point) < 0.50: break
			Dungeons.walk(world.player, point)
			await physics_frame
		Dungeons.stop()
		if not _check(world.player.position.distance_to(point) < 0.70,
				"walkable route to %s from %s" % [point, world.player.position]): return
		if waited:
			_check(coda.companion.position == start, "lowering the lamp lets Fen wait")
			_key(journey, KEY_V)
	await _frames(85)
	_check(coda.companion.position.distance_to(route_back.back()) < 4.2, "companion arrives on foot")
	journey.store.fail_write = true
	journey.interact()
	_check(coda.following and not session.tales.has("coda"), "a failed write keeps the companion")
	journey.store.fail_write = false
	await _interact_focused(journey, "tale_coda_arrive", "Fen" if watch else "Iven")
	var saved: RefCounted = journey.store.load_session(journey.slot)
	if not _check(saved and saved.tales.get("coda") == "home", "walk saved"): return
	_check_guide(journey, world.active_area + "_exit")
	session.enter_area("surface", "wayfarers_rest")
	journey._mount_world()
	await _frames(20)
	world = journey.world
	await _stand(world, Vector2(-4, -4.3))
	_check(world.guide_target({}).get("id") == "tale_coda_knock", "return guide marks the inn door")
	journey._journal()
	_press_overlay(journey, "Hide outdoor guide")
	_check(journey.hide_overland_guide, "the coda guide can be hidden")
	journey._journal()
	_press_overlay(journey, "Show outdoor guide")
	_check(not journey.hide_overland_guide, "a hidden guide can be restored after the charter")
	await _interact_focused(journey, "tale_coda_knock")
	_check(session.tales.coda == "home", "Mara waits for a second knock")
	await _interact_focused(journey, "tale_coda_knock", "Mara")
	_check(session.tales.coda == "loft", "two knocks open supper")
	_check(world.guide_target({}).get("id") == "door_wayfarers_rest_0", "the guide points to the stairs")
	await _stand(world, Vector2(-1.12, -10))
	if not await _interact_focused(journey, "door_wayfarers_rest_0"): return
	await _inside(world, Coda.TABLE + Vector3.RIGHT * 0.3)
	_check(world.guide_target({}).get("id") == "tale_coda_bowl", "find the table in the loft")
	await _interact_focused(journey, "tale_coda_bowl", "Supper at Wayfarer’s Rest")
	saved = journey.store.load_session(journey.slot)
	_check(saved and saved.tales.get("coda") == "supper" and saved.checkpoint == "wayfarers_rest", "loft keeps a safe checkpoint")
	_check(world.homeward.epilogue._bowl.visible, "third bowl appears")
	world.exit_home()
	await _frames(10)
	journey._read_ending()
	_check(journey.modal == "dialogue", "dinner is readable again")
	journey.dismiss_dialogue()
