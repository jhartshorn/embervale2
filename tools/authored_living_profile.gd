extends "res://tests/authored_campaign_suite.gd"
## Native, foreground-only check. Travel between samples is via private
## checkpoints. Sample rendered frames, never simulated physics deltas.

const FRAMES := 180


func _run() -> void:
	Engine.max_fps = 60
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	DisplayServer.window_move_to_foreground()
	for frame in 120:
		if DisplayServer.window_is_focused(): break
		await RenderingServer.frame_post_draw
	if not DisplayServer.window_is_focused():
		printerr("The game window needs focus for a real-time sample.")
		quit(1)
		return
	var app := App.new()
	root.add_child(app)
	var directory := OS.get_cache_dir().path_join("embervale-light-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	app.store = LegacyStore.new(directory.path_join("legacy"))
	app.authored_store = ReplayStore.new(directory.path_join("fighter"))
	await process_frame
	print("LIVING PROFILE ", RenderingServer.get_video_adapter_name(), " ", root.size, " 60 FPS cap")
	if _press_button(app, "Story Mode") and _press_button(app, "New journey · Fighter"):
		var journey: Node = app.authored
		await _frames(60)
		await _tour(journey)
	app.queue_free()
	await _frames(5)
	for failure in failures: printerr("FAIL · " + failure)
	quit(int(not failures.is_empty()))


func _tour(journey: Node) -> void:
	for period in [[480, "clear"], [736, "storm"], [1320, "mist"]]:
		journey.session.valley_ticks = period[0] * 60
		await _frames(30)
		_check(journey.session.sky == period[1], "expected " + period[1])
		await _sample("market_" + period[1])
	await _visit(journey, "wayfarers_rest_1")
	for town in [["highwater", 700, "snow", "highwater_tower"], ["glasswell", 730, "dust", "glasswell_0"]]:
		journey.session.enter_area("surface", town[0])
		journey.session.valley_ticks = town[1] * 60
		journey._mount_world()
		await _frames(60)
		_check(journey.session.sky == town[2], "expected " + town[2])
		await _sample(town[0] + "_" + town[2])
		await _visit(journey, town[3])


func _visit(journey: Node, id: String) -> void:
	var world: Node3D = journey.world
	var door: Dictionary = world.doorways.doors[id]
	var outside: Vector2 = door.at + door.normal * 0.75
	_place_player(world.player, world.surface.to_global(world.surface.ground(outside, 0.22)), 0)
	await _frames(30)
	if not _check(world.focused().get("id") == "door_" + id, id + " door"): return
	var stamp := Time.get_ticks_usec()
	journey.interact()
	await RenderingServer.frame_post_draw
	var entry_ms := (Time.get_ticks_usec() - stamp) / 1000.0
	await _frames(18)
	if not _check(world.home != null and world.player.is_on_floor(), id + " floor"): return
	await _sample(id, entry_ms)
	journey.interact()
	await _frames(18)
	_check(world.home == null and world.player.is_on_floor(), id + " return")


func _sample(label: String, entry_ms := 0.0) -> void:
	var elapsed := PackedFloat64Array()
	var slow := 0
	var foreground := true
	await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var last := start
	for i in FRAMES:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var interval := (now - last) / 1000.0
		elapsed.append(interval)
		if interval > 1000.0 / 30.0: slow += 1
		foreground = foreground and DisplayServer.window_is_focused()
		last = now
	elapsed.sort()
	_check(foreground, label + " stayed foreground")
	print("LIVING SAMPLE ", JSON.stringify({"scenario": label, "frames": FRAMES,
		"mean_fps": snappedf(1000000.0 * FRAMES / (last - start), 0.1),
		"p95_ms": elapsed[ceili(0.95 * FRAMES) - 1], "max_ms": elapsed[-1],
		"over_33_33_ms": slow, "entry_to_draw_ms": entry_ms, "foreground": foreground}))
