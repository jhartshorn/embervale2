extends "res://tests/authored_campaign_suite.gd"
## Mount playable towns so the routes are checked against the actual collision
## shapes, including rebased homes, workbenches and nearby quest furniture.
const Paths := preload("res://src/world/authored_yard_paths.gd")


func _run() -> void:
	var app := App.new()
	root.add_child(app)
	var dir := OS.get_cache_dir().path_join("embervale-yards-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	app.store = LegacyStore.new(dir.path_join("legacy"))
	app.authored_store = ReplayStore.new(dir.path_join("fighter"))
	await process_frame
	if _press_button(app, "Story Mode") and _press_button(app, "New journey · Fighter"):
		var journey: Node = app.authored
		await _frames(12)
		for id: String in Paths.WALKS:
			journey.session.enter_area("surface", id)
			journey._mount_world()
			await _frames(8)
			_check_walks(journey.world, id)
			if id == "highwater":
				await _check_lift(journey)
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("AUTHORED YARDS · %d checks · %d failures" % [checks, failures.size()])
	quit(int(not failures.is_empty()))


func _check_walks(world: Node3D, id: String) -> void:
	var town: Node3D = world.surface.get_node("WayfarersRestCourt") if id == "wayfarers_rest" else world.regional_sites._active[id].node
	_check(town.has_node("YardPaths"), id + " has paths")
	var centre: Vector2 = world.surface.places[id]
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = world.player.get_node("BodyShape").shape
	query.exclude = [world.player.get_rid()]
	var space := world.get_world_3d().direct_space_state
	for walk: Array in Paths.WALKS[id]:
		var steps := ceili(walk[0].distance_to(walk[1]) / 0.2)
		var blocked := Vector2.INF
		for step in steps + 1:
			var sample := Paths.centreline(walk, float(step) / steps)
			var foot: Vector3 = world.surface.to_global(world.regional_sites._ground(centre + sample))
			query.transform = Transform3D(Basis.IDENTITY, foot + Vector3.UP * 1.04)
			if not space.intersect_shape(query, 1).is_empty():
				blocked = sample
				break
		_check(blocked == Vector2.INF, "%s walk to %s blocked at %s" % [id, walk[1], blocked])


func _check_lift(journey: Node) -> void:
	var sites: Node3D = journey.world.regional_sites
	var sling: Node3D = sites._active.highwater.node.get_node("FreightSling")
	var start := sling.position
	await _frames(40)
	_check(sling.position.distance_to(start) > 0.01, "freight moves with the sheaves")
	var centre: Vector2 = journey.world.surface.places.highwater
	journey.world.routines.update_nearby(centre + Vector2(300, 300), 480, "clear")
	sites.update_nearby(centre + Vector2(300, 300), true)
	_check(not sling.is_inside_tree(), "the lift leaves with the town")
	sites.motion = 0.0
	sites.update_nearby(centre, true)
	sling = sites._active.highwater.node.get_node("FreightSling")
	start = sling.position
	await _frames(40)
	_check(sling.position == start, "still freight when motion is disabled")
