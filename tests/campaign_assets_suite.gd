extends SceneTree

const App = preload("res://src/app/campaign_app.gd")
const Forts = preload("res://src/world/campaign_forts.gd")
const Generator = preload("res://src/world/generator.gd")
var app: Node
var checks = 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		printerr("FAIL · " + description)

func frames(count: int) -> void:
	for index in count: await physics_frame
	await process_frame

func key(code: Key, down: bool) -> void:
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func move_to(location: Vector3) -> void:
	app.world.player.position = location
	app.world.player.velocity = Vector3.ZERO
	app.world.terrain.update_chunks(location)
	await frames(12)

func run() -> void:
	app = App.new()
	root.add_child(app)
	app.settings.volume = 0.0
	app._begin()
	await frames(15)
	var terrain = app.world.terrain
	var inn: Node3D
	for candidate in get_nodes_in_group("campaign_inn"):
		if absf(candidate.global_position.x) < 1.0 and absf(candidate.global_position.z + 32.0) < 1.0: inn = candidate
	check(is_instance_valid(inn), "starting settlement contains an enterable Kenney inn")
	check(get_nodes_in_group("town_buildings").size() >= 6, "settlements use town-kit buildings")
	check(not get_nodes_in_group("campaign_scenery").is_empty(), "chunk contains batched demo vegetation and roadside scenery")
	await move_to(Vector3(0, 0.15, -24))
	key(KEY_W, true)
	await frames(100)
	key(KEY_W, false)
	await frames(3)
	check(app.world.player.position.z < -28.0 and app.world.is_indoors(), "keyboard movement enters the inn and reports shelter")
	check(inn.faded, "inn roof fades while the player is inside")
	for day in 30:
		if Generator.draw(app.session.manifest.seed, "events", "weather", day) % 3 == 0:
			app.session.data.tick = day * 129600 + 720 * 90
			break
	await frames(3)
	check(app.world.is_indoors() and not app.world.rain.visible and app.hud.text.contains("Indoors"), "rain is hidden and indoor status is shown inside the inn")
	key(KEY_S, true)
	await frames(100)
	key(KEY_S, false)
	await frames(3)
	check(app.world.player.position.z > -27.0 and not app.world.is_indoors() and not inn.faded, "player exits inn and roof visibility is restored")

	await move_to(Vector3(176, 0.15, -52))
	var fort: Node3D
	for candidate in get_nodes_in_group("campaign_fort"):
		if candidate.global_position.distance_to(Vector3(176, 0, -80)) < 1.0: fort = candidate
	check(is_instance_valid(fort) and fort.courtyard_buildings.size() == 2, "western region has a fort with two courtyard buildings")
	key(KEY_W, true)
	await frames(110)
	key(KEY_W, false)
	await frames(3)
	check(app.world.player.position.z < -61.0, "normal movement enters fort through open gate")
	check(bool(fort.south_meshes[0].get_meta("castle_faded", false)), "fort south wall fades inside")
	key(KEY_S, true)
	await frames(110)
	key(KEY_S, false)
	await frames(3)
	check(app.world.player.position.z > -59.0 and not bool(fort.south_meshes[0].get_meta("castle_faded", true)), "normal movement exits fort and restores wall")

	# A save made before forts existed may now overlap a fort wall.
	app.session.data.position = [197.0, 0.15, -80.0]
	app.session.data.origin_chunk = [0, 0]
	app.session.data.coin = 71
	app.session.data.hp = 7
	app._start_world()
	await frames(18)
	check(app.world.spawn_checked and app.world.player.is_on_floor() and app.session.data.coin == 71 and app.session.data.hp == 7 and app.world.player.position.distance_to(Vector3(197, 0.15, -80)) > 1.0, "checkpoint inside a new fort wall recovers without losing player state")
	terrain = app.world.terrain
	terrain.focus = null
	for center in Forts.CENTRES:
		var p = Vector3(center.x, 0.1, center.y)
		terrain.update_chunks(p)
		await frames(2)
		var found = false
		for candidate in get_nodes_in_group("campaign_fort"):
			if candidate.global_position.distance_to(p) < 1.0: found = true
		check(found and is_zero_approx(terrain.height_at(p.x, p.z)) and Forts.road_weight(p.x, -30) > 0.9, "region fort loads on flat ground with a road approach")
	check(terrain.chunks.size() == 9, "chunk residency remains bounded with assets")
	var offset = terrain.rebase(Vector3(1152, 0, 0))
	terrain.update_chunks(Vector3(48, 0, -80))
	await frames(3)
	var rebased_fort = false
	for candidate in get_nodes_in_group("campaign_fort"):
		if candidate.global_position.distance_to(Vector3(48, 0, -80)) < 1.0: rebased_fort = true
	check(offset.x == 1152 and rebased_fort and terrain.chunks.size() == 9, "fort assets reload at the correct position after origin rebasing")
	paused = false
	app.queue_free()
	await process_frame
	print("CAMPAIGN_ASSETS_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
