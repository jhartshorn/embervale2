extends SceneTree

const CampaignCoast = preload("res://src/world/campaign_coast.gd")
const CampaignTerrain = preload("res://src/world/campaign_terrain.gd")
const CampaignForts = preload("res://src/world/campaign_forts.gd")
const CampaignScenery = preload("res://src/world/campaign_scenery.gd")
const RoadsideHills = preload("res://src/world/roadside_hills.gd")
const DistrictLandscape = preload("res://src/world/district_landscape.gd")
const DistrictWorld = preload("res://src/world/world.gd")
const Generator = preload("res://src/world/generator.gd")
var checks = 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	checks += 1
	if condition: return
	failures.append(description)
	printerr("FAIL · " + description)

func run() -> void:
	var remote = CampaignTerrain.new()
	remote.initial_position = Vector3(640, 0, -512)
	root.add_child(remote)
	check(remote.chunks.size() == 9 and remote.chunks.has(Vector2i(5, -4)) and not remote.chunks.has(Vector2i.ZERO), "initial window loads around the saved position")
	remote.queue_free()
	var terrain = CampaignTerrain.new()
	terrain.seed = "12345678"
	root.add_child(terrain)
	await physics_frame
	await physics_frame
	check(terrain.chunks.size() == 9, "initial chunk window is bounded and populated")
	check(terrain.get_node_or_null("WorldBoundaries") == null, "world has no former district boundary walls")
	var nonnegative = true
	for x in range(-512, 1537, 32):
		for z in range(-512, 513, 32):
			if terrain.height_at(x, z) < 0.0: nonnegative = false
	check(nonnegative, "terrain stays above the player fall-recovery threshold")
	check(terrain.region_at(0, 0) == "Western Hearths" and terrain.region_at(512, 0) == "River March" and terrain.region_at(1024, 0) == "Eastern Holds" and terrain.region_at(1408, 0) == "Pale Reach", "all four regions have stable positions")
	check(is_zero_approx(terrain.height_at(1000, 0)) and is_zero_approx(terrain.height_at(512, 25)), "road and settlement centres are level")
	var legacy_x = -500.0
	var legacy_z = 70.0
	var old_height = maxf(0.0, (terrain.samples.noise.get_noise_2d(legacy_x, legacy_z) + 1.0) * 6.0 + 2.0 * sin(legacy_x / 105.0) * cos(legacy_z / 95.0))
	var old_mask = smoothstep(12.0, 55.0, absf(legacy_z))
	for center in CampaignTerrain.TOWN_X:
		old_mask = minf(old_mask, smoothstep(55.0, 90.0, Vector2(legacy_x - center, legacy_z).length()))
	check(is_equal_approx(terrain.height_at(legacy_x, legacy_z), old_height * old_mask), "original boundary terrain is unchanged")
	check(terrain.region_at(-500, -450) == "Western Hearths" and terrain.region_at(2000, 0) in CampaignTerrain.WILDERNESS, "original named regions remain local to the former world")
	var same_seed = CampaignTerrain.new()
	same_seed.seed = terrain.seed
	root.add_child(same_seed)
	check(is_equal_approx(terrain.height_at(287, 179), same_seed.height_at(287, 179)), "same seed produces repeatable terrain")
	var other_seed = CampaignTerrain.new()
	other_seed.seed = "00000000"
	root.add_child(other_seed)
	check(not is_equal_approx(terrain.height_at(287, 179), other_seed.height_at(287, 179)), "different seeds produce different terrain")
	other_seed.queue_free()
	same_seed.queue_free()
	terrain.update_chunks(Vector3(640, 0, 0))
	await physics_frame
	await physics_frame
	check(terrain.chunks.size() == 9 and terrain.chunks.has(Vector2i(5, 0)) and not terrain.chunks.has(Vector2i(0, 0)), "moving replaces distant chunks and loads the destination")
	var query = PhysicsRayQueryParameters3D.create(Vector3(640, 30, 0), Vector3(640, -30, 0), 1)
	var hit = terrain.get_world_3d().direct_space_state.intersect_ray(query)
	check(not hit.is_empty() and absf(hit.position.y) < 0.05, "streamed road has physical ground")
	var seam_hits = true
	for x in [639.8, 640.0, 640.2, 767.8, 768.0, 768.2]:
		var seam_query = PhysicsRayQueryParameters3D.create(Vector3(x, 30, 0), Vector3(x, -30, 0), 1)
		if terrain.get_world_3d().direct_space_state.intersect_ray(seam_query).is_empty(): seam_hits = false
	check(seam_hits, "ground collision reaches across road chunk seams")
	terrain.update_chunks(Vector3(1535, 0, 0))
	await physics_frame
	check(terrain.is_playable(Vector3(1536, 0, 512)) and terrain.is_playable(Vector3(1537, 0, 0)), "travel continues past the old world bounds")
	check(terrain.chunks.size() == 9, "chunk window remains bounded past old edge")
	var before_height = terrain.height_at(1324.0, 531.0)
	var before_region = terrain.region_at(1324.0, 531.0)
	var offset: Vector3 = terrain.rebase(Vector3(1324.0, 0, 531.0))
	check(offset == Vector3(1280.0, 0, 512.0), "rebase returns the local offset for caller")
	check(terrain.chunks.is_empty() and terrain.origin_chunk_x == 10 and terrain.origin_chunk_z == 4, "rebase immediately detaches the prior chunk set")
	check(is_equal_approx(before_height, terrain.height_at(44.0, 19.0)) and before_region == terrain.region_at(44.0, 19.0), "terrain identity survives a change of local origin")
	terrain.follow_position(Vector3(44.0, 0, 19.0))
	check(terrain.chunks.size() == 9, "terrain without async streaming fills the rebased window synchronously")
	await physics_frame
	await physics_frame
	var far_a = CampaignTerrain.new()
	far_a.seed = terrain.seed
	far_a.origin_chunk_x = 1000000000
	far_a.origin_chunk_z = -1000000000
	root.add_child(far_a)
	var far_b = CampaignTerrain.new()
	far_b.seed = terrain.seed
	far_b.origin_chunk_x = 1000000001
	far_b.origin_chunk_z = -1000000000
	root.add_child(far_b)
	check(is_equal_approx(far_a.height_at(128.0, 0.0), far_b.height_at(0.0, 0.0)), "far chunk seam height is independent of floating origin")
	check(not is_equal_approx(far_a.height_at(1.0, 37.0), far_a.height_at(33.0, 37.0)), "far terrain retains variation at walking scale")
	check(far_a.chunks.size() == 9 and far_b.chunks.size() == 9, "far origins still load only nine chunks")
	var chunk = far_a.chunks[Vector2i(0, 0)]
	var batches = chunk.find_children("*", "MultiMeshInstance3D", true, false)
	var first_batch: MultiMeshInstance3D = batches[0]
	var instance_count: int = first_batch.multimesh.instance_count
	var first_transform = first_batch.multimesh.get_instance_transform(0) if instance_count > 0 else Transform3D.IDENTITY
	far_a.update_chunks(Vector3(512, 0, 0))
	far_a.update_chunks(Vector3.ZERO)
	chunk = far_a.chunks[Vector2i(0, 0)]
	batches = chunk.find_children("*", "MultiMeshInstance3D", true, false)
	var returned: MultiMeshInstance3D = batches[0]
	check(returned.multimesh.instance_count == instance_count and (instance_count == 0 or returned.multimesh.get_instance_transform(0).is_equal_approx(first_transform)), "unloaded distant scenery regenerates identically")
	far_a.queue_free()
	far_b.queue_free()
	terrain.queue_free()
	await process_frame
	await streamed_terrain()
	await staged_towns()
	await biomes()
	await countryside()
	district_landscape()
	await river_basin_mesh()
	print("CAMPAIGN_TERRAIN_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func streamed_terrain() -> void:
	var terrain = CampaignTerrain.new()
	terrain.seed = "00000001"
	terrain.campaign_coast = CampaignCoast.new(terrain.seed)
	terrain.origin_chunk_x = 4
	root.add_child(terrain)
	var west: Node3D = terrain.chunks[Vector2i(0, 0)]
	var east: Node3D = terrain.chunks[Vector2i(1, 0)]
	var near_east := Vector3(128.2, 0.0, 0.2)
	var near_west := Vector3(127.8, 0.0, 0.2)
	var across := Vector3(137.0, 0.0, 0.2)
	await physics_frame
	await physics_frame
	var original_window: Dictionary = terrain.chunks.duplicate()
	for point in [near_east, near_west, Vector3(128.2, 0.0, -0.2), near_west, near_east]:
		terrain.follow_position(point)
	check(terrain.chunks == original_window and terrain.previous_chunk == Vector2i.ZERO and terrain.stream_task == -1,
		"walking back and forth across a seam or corner retains all scenery without scheduling new work")
	terrain._stream_chunks(across)
	check(terrain.stream_task != -1 and terrain.chunks.size() == 6, "the primary path queues the east fringe with six previously built chunks resident")
	check(terrain.chunks[Vector2i(0, 0)] == west and terrain.chunks[Vector2i(1, 0)] == east, "both chunks at the crossed seam stay resident")
	for x in [127.8, 128.0, 128.2]:
		var ray = PhysicsRayQueryParameters3D.create(Vector3(x, 25, 0.2), Vector3(x, -25, 0.2), 1)
		check(not terrain.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "the player seam has ground while the fringe is pending at %s" % x)
	var abandoned: Vector2i = terrain.stream_job.key
	terrain._stream_chunks(Vector3.ZERO)
	await drain_jobs(terrain, Vector3.ZERO)
	check(terrain.chunks.size() == 9 and not terrain.chunks.has(abandoned), "changing direction discards a no-longer-relevant result and restores the west fringe")
	terrain._stream_chunks(across)
	await drain_jobs(terrain, across)
	check(terrain.chunks.size() == 9 and terrain.chunks.has(abandoned), "the east fringe streams on a later crossing")
	var streamed: MeshInstance3D = terrain.chunks[abandoned].get_node("Terrain")
	var worker_arrays = streamed.mesh.surface_get_arrays(0)
	var expected_faces := streamed.mesh.create_trimesh_shape().get_faces()
	var collision_shapes := streamed.get_parent().find_children("*", "CollisionShape3D", true, false)
	check(collision_shapes.any(func(node: CollisionShape3D) -> bool:
		return node.shape is ConcavePolygonShape3D and node.shape.get_faces() == expected_faces),
		"the streamed collider uses the same triangle faces and winding as the rendered ground")
	terrain.follow_position(near_west)
	check(terrain.previous_chunk == Vector2i.RIGHT and terrain.chunks[abandoned].get_node("Terrain") == streamed,
		"the new fringe stays resident when the player steps back across the seam")
	terrain.update_chunks(near_west)
	check(terrain.previous_chunk == Vector2i.ZERO and terrain.chunks.size() == 9 and not terrain.chunks.has(abandoned),
		"explicit positioning immediately recentres a complete window even inside the seam margin")
	terrain.follow_position(Vector3(1024, 0, 0))
	check(terrain.chunks.size() == 9 and terrain.chunks.has(Vector2i(8, 0)),
		"following a jump beyond the resident ground synchronously fills the destination")
	terrain.update_chunks(across)
	var immediate: MeshInstance3D = terrain.chunks[abandoned].get_node("Terrain")
	check(worker_arrays == immediate.mesh.surface_get_arrays(0), "streamed vertices, normals, colours and indices exactly match immediate generation")
	terrain.update_chunks(Vector3(128.2, 0.0, 128.2))
	terrain._stream_chunks(across)
	var stale_key := Vector2i(1, -1)
	check(terrain.stream_task != -1 and terrain.stream_job.key == stale_key,
		"a request is pending for a key also needed after changing origin")
	var resident: Node3D = terrain.chunks[Vector2i(1, 0)]
	var resident_mesh: MeshInstance3D = resident.get_node("Terrain")
	var shift: Vector3 = terrain.rebase(across)
	check(terrain.chunks.size() == 6 and terrain.chunks.get(Vector2i.ZERO) == resident
		and resident.position == -shift and shift.x == 128.0,
		"rebasing keeps and translates the six resident chunks while preparation finishes")
	var rebased := across - shift
	terrain.follow_position(rebased)
	var rebase_ray := PhysicsRayQueryParameters3D.create(rebased + Vector3.UP * 25.0, rebased - Vector3.UP * 25.0, 1)
	var hit: Dictionary = terrain.get_world_3d().direct_space_state.intersect_ray(rebase_ray)
	check(terrain.chunks.size() == 6 and terrain.stream_task != -1 and not hit.is_empty()
		and hit.collider.get_parent() == resident,
		"the rebase provides ground while its missing fringe is queued for streaming")
	await drain_jobs(terrain, rebased)
	check(terrain.chunks.size() == 9 and terrain.origin_chunk_x == 5 and terrain.chunks[Vector2i.ZERO] == resident
		and resident.get_node("Terrain") == resident_mesh,
		"the fringe streams back in without replacing the retained ground mesh")
	var fringe: MeshInstance3D = terrain.chunks[stale_key].get_node("Terrain")
	var current_arrays: Array = terrain.samples.mesh_arrays(Vector2(stale_key) * terrain.CHUNK_SIZE,
		terrain._global_x(0.0), terrain._global_z(0.0))
	check(fringe.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == current_arrays[Mesh.ARRAY_VERTEX],
		"the shared fringe key receives ground calculated in the new origin")
	terrain._stream_chunks(across)
	check(terrain.stream_task != -1, "a request is pending when leaving the world")
	root.remove_child(terrain)
	check(terrain.stream_task == -1 and terrain.stream_job == null, "unloading reaps the worker without another scene install")
	terrain.free()
	await process_frame


func staged_towns() -> void:
	var terrain := CampaignTerrain.new()
	terrain.campaign_coast = CampaignCoast.new(terrain.seed)
	terrain.initial_position = Vector3(892, 0, 0.2)
	root.add_child(terrain)
	var across := Vector3(905, 0, 0.2)
	terrain.follow_position(across)
	var deadline := Time.get_ticks_msec() + 5000
	while not terrain.pending_town.is_valid() and Time.get_ticks_msec() < deadline:
		await process_frame
		terrain.follow_position(across)
	var tile := terrain.chunks.get(Vector2i(8, 0)) as Node3D
	if tile == null:
		check(false, "terrain worker delivered the town tile within five seconds")
		terrain.queue_free()
		return

	var ray := PhysicsRayQueryParameters3D.create(Vector3(1025, 20, 0.2), Vector3(1025, -20, 0.2), 1)
	var floor_hit := terrain.get_world_3d().direct_space_state.intersect_ray(ray)
	check(terrain.pending_town.is_valid() and town_house_count(tile) == 0
		and not floor_hit.is_empty() and floor_hit.collider.get_parent() == tile,
		"the worker installs ground collision immediately and defers distant houses")
	terrain.follow_position(across)
	check(terrain.pending_town.is_valid() and town_house_count(tile) == 0,
		"another update in the same frame leaves the houses pending")
	await process_frame
	terrain.follow_position(across)
	check(not terrain.pending_town.is_valid() and town_house_count(tile) == 3,
		"the next process frame publishes all three houses")

	tile = stage_town_fixture(terrain)
	terrain.follow_position(Vector3(965, 0, 0.2))
	check(not terrain.pending_town.is_valid() and town_house_count(tile) == 3,
		"approaching a pending town finishes it in the same frame")

	tile = stage_town_fixture(terrain)
	terrain.update_chunks(Vector3(1025, 0, 0.2))
	check(not terrain.pending_town.is_valid() and town_house_count(tile) == 3,
		"explicit positioning finishes the pending town synchronously")

	tile = stage_town_fixture(terrain)
	terrain.follow_position(Vector3(887, 0, 0.2))
	check(not terrain.pending_town.is_valid() and not tile.is_inside_tree() and town_house_count(tile) == 0,
		"pruning cancels the pending town")

	tile = stage_town_fixture(terrain)
	var shift := terrain.rebase(Vector3(1025, 0, 0.2))
	check(shift.x == 1024.0 and not terrain.pending_town.is_valid() and terrain.chunks.get(Vector2i.ZERO) == tile
		and town_house_count(tile) == 3, "a retained tile finishes and translates with its town on rebase")

	tile = stage_town_fixture(terrain)
	terrain.rebase(Vector3(2049, 0, 0.2))
	check(not terrain.pending_town.is_valid() and not tile.is_inside_tree() and town_house_count(tile) == 0,
		"rebasing cancels an old-origin town outside the destination window")

	tile = stage_town_fixture(terrain)
	root.remove_child(terrain)
	check(not terrain.pending_town.is_valid() and town_house_count(tile) == 0,
		"leaving the world cancels a pending town")
	terrain.free()
	await process_frame


func stage_town_fixture(terrain: CampaignTerrain) -> Node3D:
	var key := Vector2i(8 - int(terrain.origin_chunk_x), -int(terrain.origin_chunk_z))
	terrain._update_window(key - Vector2i(2, 0))
	terrain._update_window(key - Vector2i(1, 0))
	var chunk := terrain._build_chunk(key, [], true)
	terrain.chunks[key] = chunk
	return chunk


func town_house_count(tile: Node3D) -> int:
	return tile.find_children("*", "Node3D", false, false).filter(
		func(child: Node) -> bool: return child.is_in_group("town_buildings")).size()


func drain_jobs(terrain: Node3D, position: Vector3) -> void:
	var deadline := Time.get_ticks_msec() + 5000
	while terrain.stream_task != -1 and Time.get_ticks_msec() < deadline:
		await process_frame
		terrain._stream_chunks(position)
	check(terrain.stream_task == -1, "stream preparation drains within five seconds")


func tree_count(chunk: Node3D) -> int:
	var count := 0
	for batch in chunk.find_children("Nature_Tree*", "MultiMeshInstance3D", false, false):
		count += batch.multimesh.instance_count
	return count

func biomes() -> void:
	var terrain = CampaignTerrain.new()
	terrain.campaign_coast = CampaignCoast.new(terrain.seed)
	root.add_child(terrain)
	var same_seed = CampaignTerrain.TerrainSamples.new(terrain.seed, null, null)
	var other_seed = CampaignTerrain.TerrainSamples.new("00000001", null, null)
	var repeatable := true
	var varies := false
	var smooth := true
	var lightest := INF
	var heaviest := -INF
	var meadow := Vector2i.ZERO
	var woodland := Vector2i.ZERO
	for chunk_z in range(-8, -2):
		for chunk_x in range(0, 13):
			var total := 0.0
			for row in 4:
				for column in 4:
					var x := chunk_x * CampaignTerrain.CHUNK_SIZE + 16 + column * 32
					var z := chunk_z * CampaignTerrain.CHUNK_SIZE + 16 + row * 32
					var weight: float = terrain.woodland_at(x, z)
					repeatable = repeatable and weight == same_seed.woodland_at(x, z)
					varies = varies or absf(weight - other_seed.woodland_at(x, z)) > 0.2
					smooth = smooth and absf(weight - terrain.woodland_at(x + 1.0, z)) < 0.25
					total += weight
			if total < lightest:
				lightest = total
				meadow = Vector2i(chunk_x, chunk_z)
			if total > heaviest:
				heaviest = total
				woodland = Vector2i(chunk_x, chunk_z)
	check(repeatable and varies and smooth, "the field repeats for a seed, changes across seeds, and blends from one metre to the next")
	check(lightest / 16.0 < 0.25 and heaviest / 16.0 > 0.75, "the sampled terrain includes clearings and woodland cores")
	var meadow_chunk: Node3D = terrain._build_chunk(meadow)
	var woodland_chunk: Node3D = terrain._build_chunk(woodland)
	check(tree_count(woodland_chunk) > tree_count(meadow_chunk) + 20 and tree_count(woodland_chunk) <= 65, "woods are visibly denser than meadows within the tree budget")
	meadow_chunk.free()
	woodland_chunk.free()

	terrain.update_chunks(Vector3(768, 0, 0))
	var west: MeshInstance3D = terrain.chunks[Vector2i(5, 0)].get_node("Terrain")
	var east: MeshInstance3D = terrain.chunks[Vector2i(6, 0)].get_node("Terrain")
	var west_colours: PackedColorArray = west.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var east_colours: PackedColorArray = east.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var width := CampaignTerrain.COASTAL_CELLS + 1
	var seam := true
	for row in width:
		seam = seam and west_colours[row * width + width - 1] == east_colours[row * width]
	check(seam, "biome colours meet exactly at the Eastern Holds chunk and region boundary")
	check(west_colours[0].is_equal_approx(east_colours[0]) and is_zero_approx(terrain.height_at(768, 0)), "biome variation leaves the protected main road tint and grade intact")
	var checked_trees := 0
	var routes_clear := true
	var bridge: Vector2 = terrain.campaign_coast.bridge_coordinates()
	for point in [Vector3(688, 0, -55), Vector3(bridge.x, 7, bridge.y)]:
		terrain.update_chunks(point)
		for key: Vector2i in terrain.chunks.keys():
			var origin := Vector2(key) * CampaignTerrain.CHUNK_SIZE
			var placements := CampaignScenery._placements(terrain, key, origin, terrain._scenery_reserved)
			for kind in 3:
				for placement: Transform3D in placements[kind]:
					var radius := CampaignScenery.canopy_radii[kind] * placement.basis.x.length()
					var p := placement.origin
					var coast: RefCounted = terrain.campaign_coast
					var clear_main_road := absf(p.z) - radius >= 14.0
					var clear_fort := not CampaignForts.is_reserved(p.x, p.z, radius)
					var clear_coast: bool = coast.coast_weight(p.x, p.z) <= 0.2 or absf(p.z - coast.road_south_at(p.x)) - radius > 6.0
					routes_clear = routes_clear and clear_main_road and clear_fort and clear_coast
					checked_trees += 1
	check(checked_trees > 100 and routes_clear, "sampled canopy extents clear the main road, fort spaces, and the coastal bridge route")
	var old_woodland: float = terrain.woodland_at(772.0, -280.0)
	var shift: Vector3 = terrain.rebase(Vector3(772.0, 0.0, -280.0))
	check(old_woodland == terrain.woodland_at(772.0 - shift.x, -280.0 - shift.z), "floating-origin changes preserve the biome field exactly")
	terrain.queue_free()
	await process_frame


func countryside() -> void:
	var terrain := countryside_terrain("00000001")
	var safe := true
	var bounded := true
	var grove_budgets := true
	var pieces_by_kind := [0, 0, 0, 0, 0, 0, 0, 0]
	var verge_sides := [0, 0]
	var planted_regions := {}
	var hillside_profiles := {}
	var hillside_key := Vector2i.ZERO
	var hillside_before: Array[Transform3D] = []
	var side_route_pockets := 0
	var blocks: Array[Vector2i] = [
		Vector2i(-2, -1), Vector2i(-2, 0), Vector2i(1, -1), Vector2i(1, 0), Vector2i(2, -1),
		Vector2i(6, 0), Vector2i(7, -1), Vector2i(10, 0),
		Vector2i(4, -2), Vector2i(3, -4), Vector2i(3, 2), Vector2i(6, 3), Vector2i(12, -5),
		Vector2i(-2, -2), Vector2i(1, 1), Vector2i(10, 1), Vector2i(11, 2),
	]
	for key in blocks:
		var origin := Vector2(key) * CampaignTerrain.CHUNK_SIZE
		var plan := CampaignScenery._placements(terrain, key, origin, terrain._scenery_reserved)
		if plan.size() != 8:
			check(false, "the primary placement plan includes its flower batch")
			terrain.queue_free()
			return
		bounded = bounded and plan[0].size() + plan[1].size() + plan[2].size() <= 65
		bounded = bounded and plan[3].size() + plan[4].size() <= 48
		bounded = bounded and plan[5].size() + plan[6].size() <= 184 and plan[7].size() <= 32
		var groves := RoadsideHills.groves(terrain, key, origin)
		bounded = bounded and groves.size() <= 4
		if not groves.is_empty():
			var grove_only := [[], [], [], [], [], [], [], []]
			var stems := CampaignScenery._plant_grove_trees(terrain, origin, terrain._scenery_reserved, groves, grove_only)
			CampaignScenery._plant_grove_edges(terrain, origin, terrain._scenery_reserved, groves, grove_only)
			grove_budgets = grove_budgets and stems.size() <= 22 and grove_only[3].size() <= 8 and grove_only[4].size() <= 16
		var canopy: Array = plan[0] + plan[1] + plan[2]
		var understory: Array = plan[3] + plan[4]
		for grove in groves:
			hillside_profiles[grove.profile] = true
			var trees := placements_near(canopy, grove.centre, 14.0)
			var lower_growth := placements_near(understory, grove.centre, 12.0)
			if trees >= 2 and lower_growth >= 2:
				planted_regions[terrain.region_index(grove.centre.x, grove.centre.y)] = true
				if key.y not in [-1, 0]: side_route_pockets += 1
		if not groves.is_empty() and hillside_before.is_empty():
			hillside_key = key
			hillside_before = hillside_layout(groves)
		for kind in plan.size():
			pieces_by_kind[kind] += plan[kind].size()
			for item: Transform3D in plan[kind]:
				var point := item.origin
				var from_road := absf(point.z)
				safe = safe and scenery_footprint_clear(terrain, kind, item)
				safe = safe and Rect2(origin, Vector2.ONE * CampaignTerrain.CHUNK_SIZE).has_point(Vector2(point.x, point.z))
				if kind >= 5 and from_road < 16.0:
					verge_sides[0 if point.z < 0.0 else 1] += 1
	check(safe, "countryside footprints clear the main road, side routes, settlements, forts and water")
	check(bounded, "hillside pockets, trees, grasses, flowers and rocks or shrubs stay within their per-chunk budgets")
	check(grove_budgets and not hillside_before.is_empty(), "groves contribute at most 22 trees, 8 physical rocks and 16 shrubs per chunk")
	check(pieces_by_kind[3] + pieces_by_kind[4] > 0 and pieces_by_kind[5] + pieces_by_kind[6] > 0 and pieces_by_kind[7] > 0
		and verge_sides[0] >= 12 and verge_sides[1] >= 12, "both verges are dressed and sampled groups include grasses, flowers and rocks or shrubs")
	check(planted_regions.size() >= 3 and side_route_pockets > 0 and hillside_profiles.size() >= 2,
		"hillside pockets vary by region and gather canopy and understory beside main and side routes")

	var key := Vector2i(2, -1)
	var origin := Vector2(key) * CampaignTerrain.CHUNK_SIZE
	var original := CampaignScenery._placements(terrain, key, origin, terrain._scenery_reserved)
	var different := countryside_terrain("00000000")
	var other_plan := CampaignScenery._placements(different, key, origin, different._scenery_reserved)
	check(not plans_match(original.slice(3), other_plan.slice(3), Vector3.ZERO), "different campaign seeds place different countryside groups with the same chunk coordinates")
	var hillside_origin := Vector2(hillside_key) * CampaignTerrain.CHUNK_SIZE
	var hillside_other := RoadsideHills.groves(different, hillside_key, hillside_origin)
	check(not hillside_before.is_empty()
		and not plans_match([hillside_before], [hillside_layout(hillside_other)], Vector3.ZERO),
		"different campaign seeds vary the hillside pocket centres or headings")
	var district_key := Vector2i(4, -3)
	var district_origin := Vector2(district_key) * CampaignTerrain.CHUNK_SIZE
	var local_dressing := CampaignScenery._placements(terrain, district_key, district_origin, terrain._scenery_reserved)
	var other_dressing := CampaignScenery._placements(different, district_key, district_origin, different._scenery_reserved)
	check(local_dressing.any(func(batch: Array) -> bool: return not batch.is_empty())
		and not plans_match(local_dressing, other_dressing, Vector3.ZERO),
		"the countryside generator dresses the opening district differently across seeds")
	different.queue_free()

	var saved_local := Vector3(origin.x + 1.0, 0.0, origin.y + 1.0)
	terrain.update_chunks(saved_local)
	var chunk: Node3D = terrain.chunks[key]
	var batched := true
	for kind in original.size():
		if kind == 3: continue
		var title: String = "ValleyWildflowers" if kind == 7 else "Nature_" + CampaignScenery.NATURE_FILES[kind].get_basename()
		var nodes := chunk.find_children(title + "*", "", false, false)
		if original[kind].is_empty():
			batched = batched and nodes.is_empty()
			continue
		if nodes.size() != 1 or not nodes[0] is MultiMeshInstance3D:
			batched = false
			continue
		var batch := nodes[0] as MultiMeshInstance3D
		batched = batched and batch.multimesh.instance_count == original[kind].size()
		batched = batched and batch.get_child_count() == 0 and batch.is_in_group("campaign_scenery")
		batched = batched and batch.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind >= 5:
			var corner_distance := Vector2.ONE.length() * CampaignTerrain.CHUNK_SIZE * 0.5
			batched = batched and batch.visibility_range_end >= corner_distance + 20.0
	check(batched, "plant batches remain visible at chunk corners and add neither shadows nor collisions")

	var rocks := chunk.get_node_or_null("RockObstacles") as StaticBody3D
	var before_rocks := rock_poses(rocks)
	var visible_rocks := 0
	for batch: MultiMeshInstance3D in chunk.find_children("CountrysideRocks*", "MultiMeshInstance3D", false, false):
		visible_rocks += batch.multimesh.instance_count
	check(not before_rocks.is_empty() and before_rocks.size() <= visible_rocks,
		"streamed rock hulls stay within the visible instance count")
	var low := Vector3.INF
	var rock_height := 0.0
	if rocks != null:
		for owner: int in rocks.get_shape_owners():
			var hull := rocks.shape_owner_get_shape(owner, 0) as ConvexPolygonShape3D
			if hull == null: continue
			var height := 0.0
			for point: Vector3 in hull.points: height = maxf(height, point.y)
			if height <= rock_height: continue
			low = rocks.to_global(rocks.shape_owner_get_transform(owner).origin)
			rock_height = height
	await physics_frame
	await physics_frame
	check(rock_height > 0.75 and rock_at(terrain, low, rock_height) == rocks,
		"a tall generated rock collides in the streamed world at its own position")

	var shift := terrain.rebase(saved_local)
	check(shift == Vector3(256.0, 0.0, -128.0) and rock_at(terrain, low - shift, rock_height) == rocks,
		"rebasing both axes moves the same rock body before the next physics tick")
	var hillside_rebased := hillside_key - Vector2i(Vector2(shift.x, shift.z) / CampaignTerrain.CHUNK_SIZE)
	var rebased_hillside_origin := Vector2(hillside_rebased) * CampaignTerrain.CHUNK_SIZE
	var rebased_groves := RoadsideHills.groves(terrain, hillside_rebased, rebased_hillside_origin)
	check(not hillside_before.is_empty()
		and plans_match([hillside_before], [hillside_layout(rebased_groves)], shift),
		"regenerating hillside pockets after a two-axis rebase preserves their centres and headings")
	terrain.update_chunks(saved_local - shift)
	var rebased := CampaignScenery._placements(terrain, Vector2i.ZERO, Vector2.ZERO, terrain._scenery_reserved)
	check(plans_match(original, rebased, shift), "freshly generated countryside transforms match across origins")
	var shifted_chunk: Node3D = terrain.chunks[Vector2i.ZERO]
	var shifted_rocks := shifted_chunk.get_node_or_null("RockObstacles") as StaticBody3D
	await physics_frame
	await physics_frame
	check(not before_rocks.is_empty() and plans_match([before_rocks], [rock_poses(shifted_rocks)], shift)
		and shifted_rocks == rocks and rock_at(terrain, low - shift, rock_height) == shifted_rocks,
		"rebasing keeps existing rock shapes at the same world-space poses")
	check(rock_at(terrain, low, rock_height) != rocks, "the moved rock collider leaves its old local coordinates")
	terrain.update_chunks(saved_local - shift + Vector3(512.0, 0.0, 0.0))
	await physics_frame
	await physics_frame
	check(not is_instance_valid(shifted_rocks) and rock_at(terrain, low - shift, rock_height) == null,
		"streaming away removes the rock colliders")
	terrain.queue_free()
	await process_frame


func rock_poses(rocks: StaticBody3D) -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	if rocks != null:
		for owner: int in rocks.get_shape_owners():
			poses.append(rocks.global_transform * rocks.shape_owner_get_transform(owner))
	return poses


func hillside_layout(groves: Array[RoadsideHills.Group]) -> Array[Transform3D]:
	var anchors: Array[Transform3D] = []
	for grove in groves:
		var centre := Vector3(grove.centre.x, 0.0, grove.centre.y)
		var layout := Basis(Vector3.UP, grove.heading).scaled_local(Vector3(grove.spread.x, 1.0, grove.spread.y))
		anchors.append(Transform3D(layout, centre))
	return anchors


func placements_near(placements: Array, point: Vector2, radius: float) -> int:
	var count := 0
	for item: Transform3D in placements:
		if Vector2(item.origin.x, item.origin.z).distance_squared_to(point) <= radius * radius:
			count += 1
	return count


func scenery_footprint_clear(terrain: CampaignTerrain, kind: int, pose: Transform3D) -> bool:
	var ground := pose.origin
	ground.y = terrain.height_at(ground.x, ground.z)
	var dimensions := pose.basis.get_scale()
	var half_width := 14.0
	var footprint := 0.0
	if kind < CampaignScenery.STONE:
		footprint = CampaignScenery.canopy_radii[kind] * dimensions.x
	else:
		if kind != CampaignScenery.STONE: dimensions *= CampaignScenery.plant_sizes[kind]
		footprint = Vector2(dimensions.x, dimensions.z).length() * 0.5
		half_width = 9.0 if kind <= CampaignScenery.SHRUB else 7.2
	return (absf(terrain._global_z(ground.z)) + 0.001 >= half_width + footprint
		and CampaignScenery._allowed(terrain, ground, footprint, terrain._scenery_reserved))


func rock_at(terrain: CampaignTerrain, base: Vector3, height: float) -> StaticBody3D:
	if not base.is_finite(): return null
	var ray := PhysicsRayQueryParameters3D.create(base + Vector3.UP * (height + 1.0), base, 1)
	var hit := terrain.get_world_3d().direct_space_state.intersect_ray(ray)
	var body := hit.get("collider") as StaticBody3D
	if body != null and body.name == "RockObstacles": return body
	return null


func countryside_terrain(seed: String) -> CampaignTerrain:
	var terrain := CampaignTerrain.new()
	terrain.seed = seed
	terrain.campaign_coast = CampaignCoast.new(seed)
	terrain.district_attachment = DistrictWorld.plan_district(Generator.make(seed, false, Generator.CAMPAIGN_GEOGRAPHY))
	terrain.initial_position = Vector3(129.0, 0.0, 1.0)
	root.add_child(terrain)
	return terrain


func plans_match(first: Array, second: Array, shift: Vector3) -> bool:
	if first.size() != second.size(): return false
	for kind in first.size():
		if first[kind].size() != second[kind].size(): return false
		for index in first[kind].size():
			var item: Transform3D = second[kind][index]
			item.origin += shift
			if not item.is_equal_approx(first[kind][index]): return false
	return true


func district_landscape() -> void:
	var chunk_size := CampaignTerrain.CHUNK_SIZE
	var cells := CampaignTerrain.COASTAL_CELLS
	var samples_by_seed: Array[Dictionary] = []
	for seed in ["00000000", "00000001", "A186FA43", "A186FA44"]:
		var manifest := Generator.make(seed, false, Generator.CAMPAIGN_GEOGRAPHY)
		var attachment := DistrictWorld.plan_district(manifest)
		var offset: Vector2 = attachment.offset
		var coast := CampaignCoast.new(seed)
		var samples := CampaignTerrain.TerrainSamples.new(seed, null, coast, attachment)
		var repeat := CampaignTerrain.TerrainSamples.new(seed, null, coast, attachment)
		var anchor := (offset / chunk_size).floor() * chunk_size
		var arrays := samples.mesh_arrays(anchor, 0.0, 0.0)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		check(indices.size() == 6 * cells * cells, seed + " has complete streamed terrain inside the old district rim")
		check(arrays == repeat.mesh_arrays(anchor, 0.0, 0.0), seed + " regenerates identical district ground and colours")
		samples_by_seed.append({"offset": offset, "colours": arrays[Mesh.ARRAY_COLOR]})

		var next_anchor := anchor + Vector2(chunk_size, 0.0)
		var next := repeat.mesh_arrays(Vector2.ZERO, next_anchor.x, next_anchor.y)
		var shared := true
		for row in range(cells + 1):
			var left := row * (cells + 1) + cells
			var right := row * (cells + 1)
			var shift := Vector3(next_anchor.x, 0.0, next_anchor.y)
			shared = shared and arrays[Mesh.ARRAY_VERTEX][left] == next[Mesh.ARRAY_VERTEX][right] + shift
			for channel in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2]:
				shared = shared and arrays[channel][left] == next[channel][right]
		check(shared, seed + " matches district heights, normals and colors across independently generated chunks")

		var continuous := true
		var relief := false
		for probe: Vector2 in [Vector2(-220, -60), Vector2(220, -60), Vector2(90, -180), Vector2(130, 180)]:
			var point := offset + probe
			var outward := Vector2(signf(probe.x), 0) if absf(probe.x) == DistrictLandscape.CORE.x else Vector2(0, signf(probe.y))
			var first := point + outward * 0.05
			var second := point - outward * 0.05
			continuous = continuous and absf(samples.height_at(first.x, first.y) - samples.height_at(second.x, second.y)) < 0.15
			relief = relief or samples.height_at(point.x, point.y) > 1.0
		check(continuous and relief, seed + " retains relief with continuous slopes across the four former rims")

		var connector_flat := true
		var connector := DistrictLandscape.connection_points(manifest)
		for segment in range(1, connector.size()):
			for index in 9:
				var point := connector[segment - 1].lerp(connector[segment], index / 8.0)
				connector_flat = connector_flat and absf(samples.height_at(point.x, point.y)) < 0.001
		check(connector_flat, seed + " keeps the seeded inn road level to the main road")

		var river: Dictionary = attachment.river_profile
		var original := DistrictLandscape.River.create(manifest)
		var wet := true
		for crossing: float in river.crossings:
			wet = wet and DistrictLandscape.River.edges(river, crossing) == DistrictLandscape.River.edges(original, crossing)
			var point := offset + Vector2(0.0, crossing)
			var water: float = attachment.valley.water_level(point.x, point.y)
			wet = wet and is_equal_approx(water, -0.52) and samples.height_at(point.x, point.y) < water - 0.55
		check(wet, seed + " carries a carved wet channel through the generated crossings")
	for index in range(1, samples_by_seed.size()):
		check(samples_by_seed[index].offset != samples_by_seed[0].offset
			and samples_by_seed[index].colours != samples_by_seed[0].colours,
			"different campaign seeds move the district and vary the streamed ground palette")


func river_basin_mesh() -> void:
	var manifest := Generator.make("00000001", false, Generator.CAMPAIGN_GEOGRAPHY)
	var attachment := DistrictWorld.plan_district(manifest)
	var centre: Vector2 = attachment.valley.lake_center
	var terrain := CampaignTerrain.new()
	terrain.seed = manifest.seed
	terrain.campaign_coast = CampaignCoast.new(terrain.seed)
	terrain.district_attachment = attachment
	terrain.initial_position = Vector3(centre.x, 15.0, centre.y)
	root.add_child(terrain)
	await physics_frame
	await physics_frame
	var key := Vector2i(floori(centre.x / CampaignTerrain.CHUNK_SIZE), floori(centre.y / CampaignTerrain.CHUNK_SIZE))
	var water: MeshInstance3D = terrain.chunks[key].get_node_or_null("Water")
	var surface: float = terrain._campaign_water_level(centre.x, centre.y)
	var top := Vector3(centre.x, 15.0, centre.y)
	var ray := PhysicsRayQueryParameters3D.create(top, top - Vector3.UP * 30.0, 1)
	var bed := terrain.get_world_3d().direct_space_state.intersect_ray(ray)
	check(is_instance_valid(water) and water.material_override == terrain.river_material and surface < -0.52,
		"the lower basin installs the streamed water surface with the river shader")
	check(not bed.is_empty() and bed.position.y < surface - 2.0, "the lake collider follows the carved bed beneath the water")
	terrain.queue_free()
	await process_frame
