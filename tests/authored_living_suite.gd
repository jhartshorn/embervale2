extends "res://tests/authored_campaign_suite.gd"
## Cross real thresholds in a single streamed world. Only the outdoor approach
## is fast-travelled. Inside, use the ordinary movement and interaction paths.

const Home := preload("res://src/world/authored_home.gd")


func _run() -> void:
	var app := App.new()
	root.add_child(app)
	var directory := OS.get_cache_dir().path_join("embervale-living-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	app.store = LegacyStore.new(directory.path_join("legacy"))
	app.authored_store = ReplayStore.new(directory.path_join("fighter"))
	await process_frame
	if _press_button(app, "Story Mode") and _press_button(app, "New journey · Fighter"):
		await _frames(20)
		var journey: Node = app.authored
		await _clock(journey)
		await _large_text(journey)
		_check(journey.world.doorways.doors.size() == Home.ROOMS.size(), "the door and room catalogues agree")
		for id: String in Home.ROOMS:
			await _visit(journey, id)
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("AUTHORED LIVING · %d checks · %d failures" % [checks, failures.size()])
	quit(int(not failures.is_empty()))


func _clock(journey: Node) -> void:
	journey._journal()
	var start: int = journey.session.valley_ticks
	await _frames(6)
	_check(start == journey.session.valley_ticks, "stopped during journal")
	_press_overlay(journey, "Wait for a while")
	_press_overlay(journey, "Today  ·  22:00")
	await _frames(15)
	_check(journey.session.valley_ticks >= 79200, "wait through sunset")
	var saved: RefCounted = journey.store.load_session(journey.slot)
	_check(saved.valley_ticks == 79200, "restore 22h")
	journey.store.fail_write = true
	journey._journal()
	_press_overlay(journey, "Wait for a while")
	start = journey.session.valley_ticks
	_press_overlay(journey, "Tomorrow  ·  08:00")
	_check(start == journey.session.valley_ticks, "wait rollback")
	journey.store.fail_write = false


func _large_text(journey: Node) -> void:
	var original := root.content_scale_size
	var scale: float = journey.settings.text_scale
	root.content_scale_size = Vector2i(800, 450)
	journey.settings.text_scale = 1.4
	var entry: Array = Home.ROOMS.wayfarers_rest_0
	journey._dialogue(entry[0], entry[5][2])
	await _frames(6)
	var body: ScrollContainer = journey.reading_scroll
	var button := root.gui_get_focus_owner() as Button
	_check(body.scroll_vertical == 0 and body.size.y > 0, "guest book starts at the top")
	_check(button and button.text == "Continue" and root.get_visible_rect().encloses(button.get_global_rect()),
		"focused Continue fits at 140 percent")
	for i in 8: journey._move_focus("ui_down")
	await _frames(2)
	var bar := body.get_v_scroll_bar()
	_check(bar.value + bar.page >= bar.max_value - 1 and button and button.has_focus(), "last line reachable with Continue in focus")
	journey.dismiss_dialogue()
	root.content_scale_size = Vector2i(720, 405)
	journey._pause()
	await _frames(6)
	for title in ["Atlas", "Journal", "Audio settings", "Return to title"]:
		journey._move_focus("ui_down")
		await _frames(4)
		button = root.gui_get_focus_owner() as Button
		_check(button and button.text == title and root.get_visible_rect().encloses(button.get_global_rect()),
			"compact pause scrolls to " + title)
	_press_overlay(journey, "Return to title")
	await _frames(6)
	button = root.gui_get_focus_owner() as Button
	_check(button and button.text == "Keep playing" and root.get_visible_rect().encloses(button.get_global_rect()),
		"compact save confirmation starts on a visible safe option")
	journey.dismiss_dialogue()
	root.content_scale_size = original
	journey.settings.text_scale = scale
	await _frames(4)


func _visit(journey: Node, id: String) -> void:
	var world: Node3D = journey.world
	if not _check(world.doorways.doors.has(id), id + " has a door"): return
	var door: Dictionary = world.doorways.doors[id]
	var approach: Vector2 = door.at + door.normal * 0.74
	var at: Vector3 = world.surface.to_global(world.surface.ground(approach, 0.32))
	_place_player(world.player, at, 0.52)
	world.player.last_ground = at
	world.terrain.update_chunks(world.player.position)
	await _frames(25)
	var focus: String = world.focused().get("id", "")
	if not _check(focus == "door_" + id, id + " has a usable door, saw " + focus): return
	var outside: Vector2 = world.global_map_point()
	journey.interact()
	await _frames(15)
	if not _check(world.home != null and world.home.building_id == id, "inside " + id): return
	_check(world.player.is_on_floor() and world.is_indoors() and not world.surface.visible, id + " landed indoors")
	_check(world.global_map_point().is_equal_approx(outside) and not journey.guide.visible, id + " retains outdoor map position")
	if id == "wayfarers_rest_0":
		journey._journal()
		_press_overlay(journey, "Wait for a while")
		_press_overlay(journey, "Tomorrow  ·  08:00")
		await _frames(6)
		_check(world.home.minutes >= 1920.0 and journey.store.load_session(journey.slot).checkpoint == "wayfarers_rest",
			"wake to morning windows with safe outdoor checkpoint")
	_check(world.home.targets().size() == 2, id + " has two readings")
	for note: Dictionary in world.home.targets():
		var pos: Vector3 = note.position
		await _walk_to(world.player, Vector2(0, pos.z * 0.72))
		_check(await _walk_to(world.player, Vector2(pos.x * 0.69, pos.z * 0.72)), id + " approach " + note.prompt)
		if world.focused().get("id") != note.id: print(id, " reached ", world.player.position, " focused ", world.focused())
		await _interact_focused(journey, note.id, Home.title(id))
		await _walk_to(world.player, Vector2.ZERO)
	_check(await _walk_to(world.player, Vector2(0, Home.SPAWN.z)), id + " reach the exit")
	if _check(world.focused().get("id") == "home_exit", id + " exit prompt"): journey.interact()
	else: world.exit_home()
	await _frames(15)
	_check(world.home == null and world.player.camera.current and world.player.is_on_floor(), id + " playing outside again")
	_check(world.global_map_point().distance_to(outside) < 0.1 and is_equal_approx(world.player.rotation.y, 0.52),
		id + " returns to original doorstep and facing")
	_check(journey.session.quest.stage == Quest.WAYFARERS_REST, id + " leaves main objective alone")
