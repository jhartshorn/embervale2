extends "res://tests/authored_campaign_suite.gd"
## Run the surface clock, prompts, rebased town scenery and actual collision
## shapes together. No wall-clock wait for a full day or extra save fixtures.
const Routines := preload("res://src/world/authored_routines.gd")


func _run() -> void:
	var app = App.new()
	root.add_child(app)
	var directory := OS.get_cache_dir().path_join("embervale-routines-" + str(OS.get_process_id()))
	app.store = LegacyStore.new(directory.path_join("legacy"))
	app.authored_store = ReplayStore.new(directory.path_join("fighter"))
	await process_frame
	if _press_button(app, "Story Mode") and _press_button(app, "New journey · Fighter"):
		await _frames(18)
		await _check_opening(app.authored)
		for town: String in Routines.NEIGHBOURS:
			app.authored.session.enter_area("surface", town)
			app.authored._mount_world()
			await _frames(20)
			_check_town(app.authored.world, town)
			if town == "tidewatch":
				await _frames(16)
				await _use_anchor(app.authored, "local_sprat", "Sprat")
				for id: String in Routines.DOCKHANDS:
					await _use_anchor(app.authored, id, app.authored.world.routines.act(id).speaker)
				_check_warning(app.authored.world)
		app.authored.session.quest = {"version": Quest.VERSION, "stage": Quest.COMPLETE, "charter": "seal"}
		app.authored.session.enter_area("surface", "wayfarers_rest")
		app.authored._mount_world()
		await _frames(20)
		_check(app.authored.world.anchor("local_iven").is_finite(), "retired Iven joins the inn yard routines")
		app.authored.session.valley_ticks = 720 * Session.Almanac.TICKS_PER_MINUTE
		await _frames(16)
		await _use_anchor(app.authored, "local_iven", "Iven")
		await _use_anchor(app.authored, "local_wayfarers_rest", "Mara")
		_check_town(app.authored.world, "wayfarers_rest")
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("AUTHORED ROUTINES · %d checks · %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _check_opening(journey: Node) -> void:
	var world: Node3D = journey.world
	var start: Vector3 = world.anchor(Quest.WAYFARERS_REST)
	var netty: Vector3 = world.anchor("local_netty")
	await _frames(40)
	var walk := netty.distance_to(world.anchor("local_netty"))
	_check(walk > 0.4 and walk < 1.6, "Netty walks across the yard in real time")
	_check(start == world.anchor(Quest.WAYFARERS_REST), "Mara waits at the opening")
	journey.session.valley_ticks = 720 * Session.Almanac.TICKS_PER_MINUTE
	await _frames(16)
	_check(start.distance_to(world.anchor(Quest.WAYFARERS_REST)) > 5.0, "Mara breaks for lunch by the well")
	await _use_anchor(journey, "local_ren", "Ren the Baker")
	_check(journey.session.quest.stage == Quest.WAYFARERS_REST, "chat leaves the main objective alone")
	await _use_anchor(journey, Quest.WAYFARERS_REST)
	_check(journey.session.quest.stage == Quest.RELAY_TALLY, "Mara at lunch still gives the main quest")


func _check_town(world: Node3D, town: String) -> void:
	var centre: Vector2 = world.surface.places[town]
	var routines: Node3D = world.routines
	_check(routines._town == town, town + " streams its own residents")
	routines.update_nearby(centre, 480.0, "clear")
	var neighbour: String = Routines.NEIGHBOURS[town][0][0]
	var morning: Dictionary = routines.act(neighbour)
	routines.update_nearby(centre, 480.0, "rain")
	_check(routines.act(neighbour).message != morning.message, town + " neighbour notices bad weather")
	routines.update_nearby(centre, 1350.0, "clear")
	_check(routines.act(neighbour).message != morning.message, town + " neighbour has an evening conversation")
	var targets := {}
	for target: Dictionary in world.active_targets(): targets[target.id] = target.position
	for person in routines._locals:
		var id: String = person.id
		if Routines.TITLES.has(id) and id != world.session.quest.stage: id = "local_" + id
		_check(targets.has(id) and targets[id].distance_to(person.actor.global_position) < 0.2,
			id + " carries the conversation target to the night post")
		_check(person.lamp != null and person.lamp.visible, id + " lights a lamp at night")
		_check_paths(world, person, centre)
	routines.update_nearby(centre + Vector2(300, 300), 1350.0, "clear")
	_check(routines._locals.is_empty() and not routines.is_physics_processing(), town + " releases its actors")


func _check_warning(world: Node3D) -> void:
	var saved_stage: String = world.session.quest.stage
	for stage in [Quest.SEA_GATE_PRIME, Quest.SEA_GATE_SHUTTER, Quest.SEA_GATE_TEST]:
		world.session.quest.stage = stage
		world.update_quest()
		world.refresh_life(world.surface.places.tidewatch)
		for id: String in Routines.DOCKHANDS:
			var foot: Vector3 = world.surface.to_local(world.anchor(id))
			_check((foot.z < 120.0) if stage != Quest.SEA_GATE_TEST else (foot.z > 144.0),
				id + " follows Rusk’s warning during " + stage)
	world.session.quest.stage = saved_stage
	world.update_quest()


func _check_paths(world: Node3D, person: RefCounted, centre: Vector2) -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.35
	shape.height = 1.2
	query.shape = shape
	query.exclude = [world.player.get_rid()]
	var space := world.get_world_3d().direct_space_state
	for stop in 3:
		var end: Vector2 = centre + Routines.STOPS[person.id][stop]
		# A conversation at a long stop must not take the interaction
		# prompt away from someone standing squarely in a doorway.
		for door: Dictionary in world.doorways.doors.values():
			if end.distance_squared_to(door.at) > 16.0: continue
			var porch: Vector2 = door.at + door.normal * 1.55
			_check(end.distance_to(porch) > 1.55, "%s stop %d clears %s" % [person.id, stop, door.id])
		var clear := true
		for step in 45:
			var point: Vector2 = person.start.lerp(end, step / 44.0)
			var foot: Vector3 = world.surface.to_global(world.routines._foot(person.id, point))
			if person.id in Routines.DOCKHANDS:
				var ray := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.10, foot - Vector3.UP * 0.10, 1)
				ray.exclude = query.exclude
				if space.intersect_ray(ray).is_empty():
					clear = false
					break
			query.transform = Transform3D(Basis.IDENTITY, foot + Vector3.UP * 0.95)
			if not space.intersect_shape(query, 1).is_empty():
				clear = false
				break
		_check(clear, "%s can walk to stop %d without crossing scenery" % [person.id, stop])
