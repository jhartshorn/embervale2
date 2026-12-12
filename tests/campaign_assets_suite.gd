extends SceneTree

const App = preload("res://src/app/campaign_app.gd")
const Forts = preload("res://src/world/campaign_forts.gd")
const Generator = preload("res://src/world/generator.gd")
const CameraRouteInput = preload("res://tests/camera_route_input.gd")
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
	CameraRouteInput.use_for(app.world.player)
	app.world.player.position = location
	app.world.player.velocity = Vector3.ZERO
	app.world.terrain.update_chunks(location)
	await frames(12)

func check_town_facades(house: Node3D, description: String) -> void:
	var kit := house.get_node("KenneyTownKit")
	var to_house := house.global_transform.affine_inverse()
	var roof := AABB()
	var facades := {-1: AABB(), 1: AABB()}
	for mesh: MeshInstance3D in kit.find_children("*", "MeshInstance3D", true, false):
		var bounds: AABB = (to_house * mesh.global_transform) * mesh.get_aabb()
		if bounds.position.y > 2.5:
			roof = roof.merge(bounds) if roof.has_volume() else bounds
		elif is_zero_approx(bounds.position.y) and bounds.size.x > bounds.size.z:
			var side := -1 if bounds.get_center().z < 0.0 else 1
			var facade: AABB = facades[side]
			facades[side] = facade.merge(bounds) if facade.has_volume() else bounds
	for side in [-1, 1]:
		var facade: AABB = facades[side]
		var wall_edge := -facade.position.z if side < 0 else facade.end.z
		var roof_edge := -roof.position.z if side < 0 else roof.end.z
		var direction := "north" if side < 0 else "south"
		check(is_equal_approx(wall_edge, 4.5) and is_equal_approx(facade.position.x, -4.5)
			and is_equal_approx(facade.end.x, 4.5) and roof_edge >= wall_edge,
			"%s %s facade spans the 9 m footprint under the roof" % [description, direction])

func check_texture_imports() -> void:
	# Check imported pixels, including the mip chain, on the headless renderer.
	# The source palettes are intentionally much larger than their GPU copies.
	for folder in ["kaykit", "kaykit/skeletons", "bosses/campaign", "bosses/story",
			"scenery/nature", "scenery/props"]:
		var directory := "res://assets/" + str(folder)
		for file in DirAccess.get_files_at(directory):
			if not file.ends_with(".png"): continue
			var path := directory.path_join(file)
			var texture := load(path) as Texture2D
			check(texture != null and texture.get_width() <= 256 and texture.get_height() <= 256,
				file + " fits the character palette and prop budget")
			if folder == "scenery/props" and texture != null:
				check(texture.get_image().has_mipmaps(), file + " filters distant wagon, barrel and crate detail")

func run() -> void:
	check_texture_imports()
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
	var houses := get_nodes_in_group("town_buildings")
	check(houses.size() >= 6, "settlements use town-kit buildings")
	if is_instance_valid(inn): check_town_facades(inn, "south-facing inn")
	var north_facing_house: Node3D
	for candidate: Node3D in houses:
		if candidate.global_position.is_equal_approx(Vector3(0, 0, 32)): north_facing_house = candidate
	check(is_instance_valid(north_facing_house), "starting settlement contains a north-facing closed house")
	if is_instance_valid(north_facing_house): check_town_facades(north_facing_house, "north-facing house")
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
	app._resume_journey()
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
