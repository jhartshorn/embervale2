extends SceneTree

const Terrain = preload("res://src/world/campaign_terrain.gd")
const Plan = preload("res://src/world/coastal_plan.gd")
const Traffic = preload("res://src/world/coastal_traffic.gd")
const App = preload("res://src/app/campaign_app.gd")
const Store = preload("res://src/save/campaign_store.gd")
const Session = preload("res://src/game/campaign_session.gd")
const CameraRouteInput = preload("res://tests/camera_route_input.gd")
const SEEDS = ["00000000", "00000001", "12345678", "263B70D1", "BEEFFACE", "FFFFFFFF"]
const BLOCK = Terrain.CHUNK_SIZE
const EDGE_TOLERANCE = 0.00001

var checks = 0
var failures: Array[String] = []
var seed = ""
var wet_seams = 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	checks += 1
	if condition: return
	var failure = "%s · %s" % [seed, description]
	failures.append(failure)
	printerr("FAIL · " + failure)

func surface(chunk: Node3D, mesh_name: String) -> Array:
	var instance = chunk.get_node_or_null(mesh_name) as MeshInstance3D
	return instance.mesh.surface_get_arrays(0) if instance != null else []

# Compare the actual generated edge vertices. Millimetre quantization permits
# floating-point roundoff from computing the same clipped edge in reverse.
func edge(chunk: Node3D, mesh_name: String, axis: int, seam: float, offset: Vector3 = Vector3.ZERO) -> Dictionary:
	var result = {}
	var arrays = surface(chunk, mesh_name)
	if arrays.is_empty(): return result
	var instance = chunk.get_node(mesh_name) as MeshInstance3D
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for index in vertices.size():
		var point = instance.to_global(vertices[index]) + offset
		if absf(point[axis] - seam) >= EDGE_TOLERANCE: continue
		var grid = Vector3i((point * 1000.0).round())
		var normal = Vector3i((arrays[Mesh.ARRAY_NORMAL][index] * 1000.0).round())
		result[grid] = [normal, arrays[Mesh.ARRAY_COLOR][index]]
	return result

func compare_edges(left: Node3D, right: Node3D, axis: int, seam: float, offset: Vector3 = Vector3.ZERO) -> void:
	var land = edge(left, "Terrain", axis, seam, offset)
	var neighbor_land = edge(right, "Terrain", axis, seam, offset)
	check(land.size() > 2 and land == neighbor_land, "terrain height, normal and road colour agree at %s / %s" % [left.name, right.name])
	var water = edge(left, "Water", axis, seam, offset)
	var neighbor_water = edge(right, "Water", axis, seam, offset)
	check(water == neighbor_water, "clipped water height, normal and colour agree at %s / %s" % [left.name, right.name])
	if water.size() > 1: wet_seams += 1

func compare_window(terrain: Node3D) -> void:
	for key in terrain.chunks:
		for direction in [Vector2i.RIGHT, Vector2i.DOWN]:
			var adjacent: Vector2i = key + direction
			if not terrain.chunks.has(adjacent): continue
			var axis = 0 if direction == Vector2i.RIGHT else 2
			var seam: float = adjacent.x * BLOCK if axis == 0 else adjacent.y * BLOCK
			compare_edges(terrain.chunks[key], terrain.chunks[adjacent], axis, seam)

func rendered_water_at(terrain: Node3D, point: Vector2) -> bool:
	var key = Vector2i(floori(point.x / BLOCK), floori(point.y / BLOCK))
	if not terrain.chunks.has(key): return false
	var chunk: Node3D = terrain.chunks[key]
	var arrays = surface(chunk, "Water")
	if arrays.is_empty(): return false
	var instance = chunk.get_node("Water") as MeshInstance3D
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices = arrays[Mesh.ARRAY_INDEX]
	var indexed = indices != null and not indices.is_empty()
	var corners: int = indices.size() if indexed else vertices.size()
	for index in range(0, corners, 3):
		var a = instance.to_global(vertices[indices[index] if indexed else index])
		var b = instance.to_global(vertices[indices[index + 1] if indexed else index + 1])
		var c = instance.to_global(vertices[indices[index + 2] if indexed else index + 2])
		if Geometry2D.is_point_in_polygon(point, PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)])):
			return true
	return false

func ground_hit(terrain: Node3D, point: Vector3) -> Dictionary:
	var query = PhysicsRayQueryParameters3D.create(point + Vector3.UP * 24.0, point - Vector3.UP * 24.0, 1)
	return terrain.get_world_3d().direct_space_state.intersect_ray(query)

func road_space(plan: RefCounted, point: Vector3) -> Vector2:
	return Vector2(point.x, point.z - plan.road_z(point.x))

func test_crossing(terrain: Node3D, traffic: Node3D, plan: RefCounted) -> void:
	var deck = traffic.find_child("BridgeDeck", true, false)
	var deck_start: float = plan.bridge_center.x - plan.bridge_half_span
	var deck_end: float = plan.bridge_center.x + plan.bridge_half_span
	var joins = true
	for x in [deck_start - 0.25, deck_start + 0.25, plan.bridge_center.x, deck_end - 0.25, deck_end + 0.25, -0.25, 0.25, 127.75, 128.25]:
		var hit = ground_hit(terrain, Vector3(x, Plan.ROAD_HEIGHT, plan.road_z(x)))
		if hit.is_empty() or absf(hit.position.y - Plan.ROAD_HEIGHT) > 0.18:
			joins = false
			continue
		if x > deck_start and x < deck_end and hit.collider != deck:
			joins = false
	check(deck != null and joins, "road and bridge share a traversable physical surface across both approaches and road block edges")

	var on_surface = true
	var smooth = true
	var previous = road_space(plan, traffic.wagon_position_at(0.0))
	var used_bridge = false
	var visited_banks = [false, false]
	for step in 321:
		var point: Vector3 = traffic.wagon_position_at(step * 0.2)
		var relative = road_space(plan, point)
		if previous.distance_to(relative) > Traffic.WAGON_SPEED * 0.2 + 0.001: smooth = false
		previous = relative
		var hit = ground_hit(terrain, point)
		if hit.is_empty() or absf(hit.position.y - point.y) > 0.18:
			on_surface = false
			continue
		if hit.collider == deck: used_bridge = true
		if point.x < deck_start: visited_banks[0] = true
		if point.x > deck_end: visited_banks[1] = true
	check(traffic.find_child("Wagon", true, false) != null and on_surface and smooth and used_bridge and visited_banks.all(func(bank): return bank), "wagon follows continuous collidable road across bridge and both banks")

func test_waters(terrain: Node3D, plan: RefCounted) -> void:
	for z in [-256.25, -255.75, -128.25, -127.75, plan.confluence_z - 1.0, plan.confluence_z + 1.0]:
		var middle = lerpf(plan.river_x(z), plan.tributary_x(z), 0.5)
		terrain.update_chunks(Vector3(middle, 0, z))
		check(rendered_water_at(terrain, Vector2(plan.river_x(z) + 0.15, z)), "main river rendered near z=%s" % z)
		if z < plan.confluence_z:
			check(rendered_water_at(terrain, Vector2(plan.tributary_x(z) + 0.15, z)), "tributary rendered near z=%s" % z)
		if z == -255.75: compare_window(terrain)
	compare_window(terrain)

	terrain.update_chunks(Vector3(0, 0, 250))
	compare_window(terrain)
	var mouth_is_wet = true
	for z in range(136, 272, 3):
		if not rendered_water_at(terrain, Vector2(plan.river_x(z + 0.15) + 0.15, z + 0.15)):
			mouth_is_wet = false
	check(mouth_is_wet, "rendered river water continues into the open sea")
	check(is_zero_approx(plan.water_height(250.0)), "river mouth and open sea share one level")
	for x in [-110.3, -64.3, 179.7, 231.7]:
		var shore: float = plan.shore_z(x)
		check(not rendered_water_at(terrain, Vector2(x, shore - 16.0)) and rendered_water_at(terrain, Vector2(x, shore + 16.0)), "coast separates dry land and open water near x=%s" % x)

# Match the terrain triangulation. A river is connected on the grid only if
# wet terrain vertices connect by triangle edges, which water clipping keeps.
func test_watershed_connected(plan: RefCounted) -> void:
	const DIRECTIONS = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(-1, 1), Vector2i(1, -1)]
	var spacing = BLOCK / Terrain.COASTAL_CELLS
	var size = roundi((Plan.MAX_COORD - Plan.MIN_COORD) / spacing) + 1
	var wet = PackedByteArray()
	wet.resize(size * size)
	var queue = PackedInt32Array()
	for iz in size:
		var z = Plan.MIN_COORD + iz * spacing
		var level: float = plan.water_height(z)
		for ix in size:
			var x = Plan.MIN_COORD + ix * spacing
			if plan.height_at(x, z) >= level: continue
			var index = iz * size + ix
			wet[index] = 1
			if iz == size - 1:
				wet[index] = 2
				queue.append(index)
	var next = 0
	while next < queue.size():
		var current = queue[next]
		next += 1
		@warning_ignore("integer_division")
		var coord = Vector2i(current % size, current / size)
		for direction in DIRECTIONS:
			var neighbor: Vector2i = coord + direction
			if neighbor.x < 0 or neighbor.x >= size or neighbor.y < 0 or neighbor.y >= size: continue
			var index = neighbor.y * size + neighbor.x
			if wet[index] != 1: continue
			wet[index] = 2
			queue.append(index)
	var river_connected = true
	var tributary_connected = true
	for iz in size:
		var z = Plan.MIN_COORD + iz * spacing
		var river_ix = roundi((plan.river_x(z) - Plan.MIN_COORD) / spacing)
		river_connected = river_connected and wet[iz * size + river_ix] == 2
		if z >= plan.confluence_z: continue
		var tributary_ix = roundi((plan.tributary_x(z) - Plan.MIN_COORD) / spacing)
		tributary_connected = tributary_connected and wet[iz * size + tributary_ix] == 2
	check(river_connected and tributary_connected, "both waterways connect to open ocean on the rendered terrain grid")

func test_reload_and_rebase(terrain: Node3D) -> void:
	var x: float = terrain.coastal_plan.river_x(BLOCK)
	var south = Vector2i(floori(x / BLOCK), 0)
	var north = south + Vector2i.DOWN
	terrain.update_chunks(Vector3(x, 0, 0))
	var before_land = edge(terrain.chunks[south], "Terrain", 2, BLOCK)
	var before_water = edge(terrain.chunks[south], "Water", 2, BLOCK)
	check(before_water.size() > 1, "reload test samples an actual river seam")

	terrain.update_chunks(Vector3(0, 0, -275))
	check(not terrain.chunks.has(north) and not terrain.chunks.has(south), "river seam blocks unload")
	terrain.chunks[north] = terrain._build_chunk(north)
	check(edge(terrain.chunks[north], "Water", 2, BLOCK) == before_water, "river edge is built with the other block unloaded")
	terrain.chunks[south] = terrain._build_chunk(south)
	compare_edges(terrain.chunks[south], terrain.chunks[north], 2, BLOCK)
	check(edge(terrain.chunks[south], "Terrain", 2, BLOCK) == before_land, "terrain edge survives reverse-order reload")

	var shift = Vector2i(south.x + 1, 1)
	var offset: Vector3 = terrain.rebase(Vector3(shift.x * BLOCK + 17.0, 0.0, shift.y * BLOCK + 17.0))
	terrain.update_chunks(Vector3.ZERO)
	south -= shift
	north -= shift
	compare_edges(terrain.chunks[south], terrain.chunks[north], 2, BLOCK, offset)
	check(edge(terrain.chunks[south], "Terrain", 2, BLOCK, offset) == before_land, "terrain edge retains world coordinates after rebase")
	check(edge(terrain.chunks[south], "Water", 2, BLOCK, offset) == before_water, "clipped water edge retains world coordinates after rebase")

func press_button(app: Node, label: String, prefix = false) -> bool:
	for button in app.buttons:
		if button.text == label or (prefix and button.text.begins_with(label)):
			button.pressed.emit()
			return true
	return false

func frames(count: int) -> void:
	for index in count: await physics_frame

func move_east(pressed: bool) -> void:
	var key = InputEventKey.new()
	key.physical_keycode = KEY_D
	key.pressed = pressed
	Input.parse_input_event(key)
	Input.flush_buffered_events()

func test_menu_crossing_and_checkpoint() -> void:
	seed = "12345678"
	var app = App.new()
	app.settings.volume = 0.0
	root.add_child(app)
	var path = OS.get_cache_dir().path_join("embervale-coast-test-" + str(OS.get_process_id()))
	app.store = Store.new(path)
	app.chosen_seed = seed
	app._title()
	var started = press_button(app, "Advanced") and press_button(app, "Prototypes & demo") and press_button(app, "Standalone coast")
	check(started, "coast prototype is reachable through Advanced")
	if started:
		await frames(16)
		var player: CharacterBody3D = app.world.player
		var plan: RefCounted = app.world.terrain.coastal_plan
		check(app.world.spawn_checked and player.is_on_floor() and plan != null, "coastal world starts on solid ground")
		if plan != null:
			var span: float = plan.bridge_half_span
			var center: Vector2 = plan.bridge_center
			CameraRouteInput.use_for(player)
			player.position = Vector3(center.x - span - 2.0, Plan.ROAD_HEIGHT + 0.15, center.y)
			await frames(12)
			move_east(true)
			await frames(620)
			move_east(false)
			await frames(12)
			check(player.position.x > center.x + span and player.is_on_floor(), "regular movement crosses the whole bridge onto the far bank")
			var safe = player.last_ground
			player.position = Vector3(plan.river_x(64.0), -1.0, 64.0)
			await frames(12)
			check(player.is_on_floor() and player.position.distance_to(safe) < 1.0, "falling into river restores the last dry footing")
			player.position = Vector3(Plan.MAX_COORD + 0.1, Plan.ROAD_HEIGHT, 0.0)
			await frames(12)
			check(player.is_on_floor() and player.position.distance_to(safe) < 1.0, "leaving the finite region restores the last dry footing")
			var before = player.position
			app._pause_menu()
			check(press_button(app, "Save Game") and app.store.slots().has(app.slot), "coastal checkpoint saves through the pause menu")
			app._load_menu()
			var opened = press_button(app, "Coast prototype · " + seed, true)
			check(opened, "saved coastal world is labelled and selectable")
			if opened:
				await frames(16)
				check(app.session.manifest.geography == Session.COASTAL_GEOGRAPHY and app.world.player.is_on_floor() and app.world.player.position.distance_to(before) < 0.3, "loading restores the coast geography and player pose")
	remove_test_save(path, app.slot)
	paused = false
	app.queue_free()
	await process_frame

func remove_test_save(path: String, slot: String) -> void:
	var save_dir = path.path_join(slot)
	if not slot.is_empty() and DirAccess.dir_exists_absolute(save_dir):
		for file in DirAccess.get_files_at(save_dir): DirAccess.remove_absolute(save_dir.path_join(file))
		DirAccess.remove_absolute(save_dir)
	DirAccess.remove_absolute(path)

func set_movement_key(code: Key, pressed: bool) -> void:
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func walk_to(world: Node3D, destination: Vector2) -> bool:
	CameraRouteInput.use_for(world.player)
	var held: Array[Key] = []
	var reached = false
	# Re-evaluate every six ticks. This leaves room for acceleration and
	# braking while keeping diagonals inside the surveyed road.
	for step in 550:
		var position: Vector3 = world.player.position
		var delta := destination - Vector2(world.terrain._global_x(position.x), world.terrain._global_z(position.z))
		var wanted: Array[Key] = []
		if absf(delta.x) > 0.8: wanted.append(KEY_D if delta.x > 0.0 else KEY_A)
		if absf(delta.y) > 0.8: wanted.append(KEY_S if delta.y > 0.0 else KEY_W)
		for code in held:
			if not wanted.has(code): set_movement_key(code, false)
		for code in wanted:
			if not held.has(code): set_movement_key(code, true)
		held = wanted
		Input.flush_buffered_events()
		if wanted.is_empty():
			reached = true
			break
		await frames(6)
	for code in held: set_movement_key(code, false)
	Input.flush_buffered_events()
	return reached

func test_primary_coast(current_seed: String) -> void:
	seed = current_seed
	var app = App.new()
	root.add_child(app)
	app.settings.volume = 0.0
	var path = OS.get_cache_dir().path_join("embervale-primary-coast-test-" + str(OS.get_process_id()) + "-" + seed)
	app.store = Store.new(path)
	app.slot = app.store.new_slot()
	app.session = Session.new(seed, "Fighter", Session.PRIMARY_GEOGRAPHY)
	var opening = app.store.restore_district(app.session)
	opening.data.delivered = true
	opening.data.cargo = "recipient"
	opening.data.case_outcome = "publish"
	opening.command("finish")
	app.session.capture_district(opening)
	app.session.data.campaign_space = "overland"
	app.session.data.origin_chunk = [0, 0]
	app.session.data.position = [Terrain.DISTRICT_WAYPOST.x, 0.15, 0.0]
	app.session.data.last_safe_position = app.session.data.position.duplicate()
	app._resume_journey()
	await frames(16)
	var world: Node3D = app.world
	var coast: RefCounted = world.terrain.campaign_coast
	check(world.spawn_checked and coast != null and world.terrain.coastal_plan == null, "primary geographic plan streams from the campaign district road")
	if world.spawn_checked and coast != null:
		check(world.coastal_traffic == null and world.terrain.is_playable(Vector3(0.0, 0.0, -1000.0)), "primary route keeps endless land and streams the coastal actors only near the bridge")
		var start: Vector3 = world.player.position
		world.player.position = start + Vector3(0.0, 0.0, -1.0)
		world.player.rotation.y = 0.0
		await frames(8)
		var pointers: Array[Node] = world.terrain.find_children("Pointer", "MeshInstance3D", true, false)
		check(pointers.any(func(pointer: MeshInstance3D):
			var post: Vector3 = pointer.get_parent().get_parent().global_position
			return Vector2(post.x, post.z).is_equal_approx(Terrain.DISTRICT_WAYPOST) \
				and pointer.global_basis.y.is_equal_approx(Vector3.FORWARD))
			and world.focused().get("kind") != "district", "the physical waypost directs north along the same surface")
		check(world.terrain.find_children("*", "Label3D", true, false).is_empty(),
			"the streamed road, fort and wayposts have no floating names")
		var bridge: Vector2 = coast.bridge_coordinates()
		var fork: Vector2 = coast.ROAD_FORK
		var destination = bridge + Vector2(coast.plan.bridge_half_span + 8.0, 0.0)
		var route: Array[Vector2] = [fork]
		for z in range(96, int(coast.fork_road_south), 96):
			route.append(Vector2(fork.x, z))
		route.append(Vector2(fork.x, coast.fork_road_south))
		for x in range(int(fork.x) + 32, int(destination.x), 32):
			route.append(Vector2(x, coast.road_south_at(x)))
		route.append(destination)
		var complete = true
		for waypoint in route:
			if not await walk_to(world, waypoint):
				check(false, "walk reaches %s without teleporting, stalled at %s" % [waypoint, world.player.position])
				complete = false
				break
		await frames(10)
		check(complete and world.player.is_on_floor() and world.coastal_traffic != null, "keyboard movement follows the main road, south fork and coastal road across the bridge")
		check(absf(world.coastal_traffic.elapsed - (float(app.session.data.tick) - Session.START_TICK) / 60.0) < 0.05 if world.coastal_traffic != null else false, "the bridge wagon follows the persistent campaign clock")
		compare_window(world.terrain)
		var safe: Vector3 = world.player.position
		var channel_z: float = coast.plan.bridge_center.y + 48.0
		var channel := Vector2(coast.plan.river_x(channel_z), channel_z) + Vector2(coast.CENTER) - Vector2(world._terrain_origin())
		var water_y: float = coast.plan.water_height(channel_z)
		world.player.position = Vector3(channel.x, water_y - 1.2, channel.y)
		world.player.velocity = Vector3.ZERO
		await frames(16)
		check(world.player.is_on_floor() and world.player.position.distance_to(safe) < 1.0, "primary coast hazard returns to the last dry footing (%s → %s)" % [safe, world.player.position])
		app._pause_menu()
		check(press_button(app, "Save Game"), "primary coast saves with the completed district in the same journey")
		app._load_menu()
		var checkpoint_prefix := "Campaign · %s · Fighter\nManual save #" % seed
		var opened := press_button(app, checkpoint_prefix, true) and press_button(app, checkpoint_prefix, true)
		check(opened, "the grouped library offers the primary coastal manual checkpoint")
		if opened:
			check(press_button(app, "Load checkpoint"), "pause asks before loading the coastal checkpoint")
			for frame in 60:
				if not app.checkpoint_loading: break
				await physics_frame
			await frames(16)
			check(app.world.player.is_on_floor() and app.world.player.position.distance_to(safe) < 1.0 and app.world.coastal_traffic != null, "reloaded journey restores both player and bridge traffic")
	remove_test_save(path, app.slot)
	paused = false
	app.queue_free()
	await process_frame

func run() -> void:
	var signatures = {}
	for current_seed in SEEDS:
		seed = current_seed
		wet_seams = 0
		var plan = Plan.create(seed)
		var repeat = Plan.create(seed)
		var signature = [plan.bridge_center, plan.river_x(-190.0), plan.tributary_x(-190.0), plan.shore_z(10.0), plan.height_at(85.0, 150.0)]
		check(signature == [repeat.bridge_center, repeat.river_x(-190.0), repeat.tributary_x(-190.0), repeat.shore_z(10.0), repeat.height_at(85.0, 150.0)], "same seed repeats coast, road, river and terrain")
		signatures[signature] = true
		var terrain = Terrain.new()
		terrain.seed = seed
		terrain.coastal_plan = plan
		root.add_child(terrain)
		var traffic = Traffic.new()
		root.add_child(traffic)
		traffic.configure(plan, Vector2.ZERO)
		await physics_frame
		await physics_frame
		compare_window(terrain)
		test_crossing(terrain, traffic, plan)
		test_waters(terrain, plan)
		test_watershed_connected(plan)
		test_reload_and_rebase(terrain)
		check(wet_seams >= 5, "seam checks exercise multiple wet block edges")
		traffic.queue_free()
		terrain.queue_free()
		await process_frame
	seed = "all seeds"
	check(signatures.size() == SEEDS.size(), "different seeds produce distinct geography")
	await test_menu_crossing_and_checkpoint()
	for reference_seed in SEEDS.slice(0, 2):
		await test_primary_coast(reference_seed)
	print("COASTAL_CAMPAIGN_RESULT ", JSON.stringify({"checks": checks, "seeds": SEEDS.size(), "failures": failures}))
	quit(0 if failures.is_empty() else 1)
