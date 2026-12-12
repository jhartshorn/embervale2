extends "res://tests/authored_campaign_suite.gd"


func _run() -> void:
	var directory := OS.get_cache_dir().path_join("embervale-authored-arrivals-" + str(OS.get_process_id()))
	var app := App.new()
	root.add_child(app)
	app.authored_store = Store.new(directory.path_join("authored"))
	app.store = LegacyStore.new(directory.path_join("legacy"))
	await process_frame
	var session := Session.new()
	app._launch_handcrafted(session, app.authored_store.new_slot())
	await _frames(18)
	var journey: Node = app.authored
	await _discover_bridge(journey)
	# Exercise the same outdoor mount as Continue, including night patrols
	# and checkpoints far enough to shift the terrain origin.
	session.valley_ticks = 21 * 60 * Session.Almanac.TICKS_PER_MINUTE
	for site in journey.geography.landmarks():
		session.enter_area("surface", site.id)
		journey._mount_world()
		await _arrival(journey, site)
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("AUTHORED_ARRIVALS_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func _discover_bridge(journey: Node) -> void:
	var world: Node3D = journey.world
	var notice := journey.get("notification") as Label
	var west: Vector3 = world.surface.road_position(Vector2(110, 48))
	_place_player(world.player, west + Vector3.UP * 0.3, 0.0)
	world.terrain.update_chunks(world.player.position)
	await _frames(18)
	_check(not journey.session.visited.has("river_bridge"), "seeing the bridge does not unlock it")
	_check(await _walk_to(world.player, Vector2(136, 48)) and journey.session.visited.has("river_bridge")
		and notice.text.contains("Alder Bridge") and journey.notice_seconds > 0,
		"walking onto the bridge announces the destination")
	journey.toast("Checkpoint could not be saved. Try again.")
	_place_player(world.player, world.anchor("ridge_pass"), 0.0)
	world.terrain.update_chunks(world.player.position)
	await _frames(18)
	_check(journey.session.visited.has("ridge_pass") and notice.text.contains("could not be saved"),
		"an unlock keeps an earlier notification visible")


func _arrival(journey: Node, site: Dictionary) -> void:
	var world: Node3D = journey.world
	var player: CharacterBody3D = world.player
	var start: Vector3 = player.position
	await _frames(20)
	var point: Vector2 = world.global_map_point()
	_check(journey.playing() and player.is_on_floor() and world.coastal_hazard(player.position).is_empty(),
		site.title + " starts on solid ground")
	_check(journey.session.visited.has(site.id) and journey.session.exploration.is_revealed(point),
		site.title + " is visited and revealed on arrival")
	_check(player.position.distance_to(start) < 0.4 and point.distance_to(site.point) < 6.0,
		site.title + " lands close to its marker without a fall or forced move")
	_check(not world.patrol_danger(), site.title + " starts clear of pursuit")
	var origin: Vector3 = player.global_position
	Dungeons.walk(player, origin + Vector3.RIGHT * 2.0)
	await _frames(24)
	Dungeons.stop()
	_check(player.global_position.x - origin.x > 1.0 and player.is_on_floor(),
		site.title + " has room to walk away")
