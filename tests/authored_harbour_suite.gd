extends "res://tests/authored_campaign_suite.gd"
## Walk from the square to all three pier heads using the normal movement
## actions. The tests share the campaign replay's isolated checkpoint store.

const Harbour := preload("res://src/world/authored_harbour.gd")


func _run() -> void:
	var app := App.new()
	root.add_child(app)
	var directory := OS.get_cache_dir().path_join("embervale-harbour-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	app.store = LegacyStore.new(directory.path_join("legacy"))
	app.authored_store = ReplayStore.new(directory.path_join("fighter"))
	await process_frame
	if _press_button(app, "Story Mode") and _press_button(app, "New journey · Fighter"):
		var journey: Node = app.authored
		await _frames(18)
		var distant: Node3D = journey.world.surface.harbour
		_check(not distant.visible and not distant._built and not distant.fleet.is_processing(),
			"The harbour stays dormant at the inn")
		journey.session.enter_area("surface", "tidewatch")
		journey.session.quest.stage = Quest.TIDEWATCH
		journey._mount_world()
		await _frames(30)
		await _explore(journey)
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("TIDEWATCH · %d checks · %d failures" % [checks, failures.size()])
	quit(int(not failures.is_empty()))


func _walk_pier(world: Node3D, points: Array[Vector2]) -> bool:
	for point in points:
		var reached := await _walk_to(world.player, point)
		var foot: Vector3 = world.player.global_position
		if not _check(reached and world.player.is_on_floor() and world.coastal_hazard(foot).is_empty(),
				"Walk to %s, reached %s" % [point, foot]): return false
		_check(world.patrols.in_shelter(foot), "Patrol shelter at %s" % point)
	return true


func _explore(journey: Node) -> void:
	var world: Node3D = journey.world
	var harbour: Node3D = world.surface.harbour
	_check(world.player.camera.current and harbour.visible and harbour.fleet.is_processing(), "Daytime arrival")
	_check(not harbour.light.is_processing(), "No daytime beam")
	if not await _walk_pier(world, [Vector2(673, 131), Vector2(667, 134), Vector2(667, 140),
			Vector2(667, 152), Vector2(667, 162.5)]): return
	_check(world.focused().get("id") == Harbour.SPYGLASS, "Spyglass on the centre pier")
	journey.interact()
	await _frames(6)
	_check(harbour.lookout.current and journey.playing(), "Live view")
	journey.interact()
	await _frames(3)
	_check(world.player.camera.current, "Interact again to leave the view")
	journey.interact()
	if not await _walk_pier(world, [Vector2(667, 152), Vector2(655, 152), Vector2(655, 172),
			Vector2(655, 189), Vector2(658.9, 189)]): return
	_check(world.player.camera.current, "Movement restores the ordinary camera")
	_check(world.focused().get("id") == Harbour.BELL, "Bell at the lighthouse")
	journey.interact()
	await _frames(3)
	_check(world.daylight._startled and not harbour.ring(journey.session.data.tick), "One flight per bell pull")
	_check(journey.session.quest.stage == Quest.TIDEWATCH and journey.session.coast_story == CoastStory.UNSTARTED,
		"The little bell cannot sound Rusk’s warning or light the Brine signal")
	if not await _walk_pier(world, [Vector2(655, 189), Vector2(655, 152), Vector2(667, 152),
			Vector2(667, 137), Vector2(680, 138), Vector2(684, 147), Vector2(684, 159),
			Vector2(684, 179), Vector2(697, 179), Vector2(684, 179), Vector2(684, 146)]): return
	for start: Vector2 in [Vector2(667, 162), Vector2(658.6, 189), Vector2(697, 179), Vector2(666.3, 189),
			Vector2(666.1, 163.8), Vector2(656.5, 180.8), Vector2(699, 177.25),
			Vector2(669.18, 157), Vector2(657.18, 178.7), Vector2(652.75, 189)]:
		await _walk_inland(journey, start)
	await _walk_inland(journey, Vector2(666.45, 189), true)
	journey.session.coast_story = CoastStory.LIT
	world.update_quest()
	_check(harbour.fleet._sails.visible_instance_count == 6, "The green sail follows the existing Brine signal")
	harbour.update_nearby(Harbour.CENTRE, 1320, 1.0)
	_check(harbour.light.is_processing(), "Night beam")
	harbour.update_nearby(Harbour.CENTRE, 1320, 0.0)
	_check(not harbour.light.is_processing() and not harbour.fleet.is_processing(), "Reduced motion")
	harbour.update_nearby(Vector2.ZERO, 1320, 1.0)
	_check(not harbour.visible and not harbour.light.is_processing() and not harbour.fleet.is_processing(),
		"No distant processing after departure")


func _walk_inland(journey: Node, start: Vector2, sprint := false) -> void:
	var world: Node3D = journey.world
	_place_player(world.player, Vector3(start.x, Harbour.DECK + 0.2, start.y), 0)
	await _frames(15)
	var aim := Quest.objective(journey.session.quest)
	_check_guide(journey, Quest.TIDEWATCH)
	var safe := true
	for frame in 1100:
		if world.global_map_point().y < 137.5: break
		var marker: Dictionary = world.guide_target(aim)
		Dungeons.walk(world.player, route.waypoint(world, marker))
		if sprint and frame == 1: world.player.action("sprint")
		await physics_frame
		if world.player.position.y < 1.0:
			safe = false
			break
	Dungeons.stop()
	await _frames(8)
	_check(safe and world.global_map_point().y < 137.5 and world.player.is_on_floor(),
		"Walk inland from %s without leaving the pier, reached %s" % [start, world.global_map_point()])
