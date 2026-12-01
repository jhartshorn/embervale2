extends SceneTree

const CampaignCoast = preload("res://src/world/campaign_coast.gd")
const CampaignTerrain = preload("res://src/world/campaign_terrain.gd")
const CampaignForts = preload("res://src/world/campaign_forts.gd")
const CampaignScenery = preload("res://src/world/campaign_scenery.gd")
const DistrictLandscape = preload("res://src/world/district_landscape.gd")
const DistrictWorld = preload("res://src/world/world.gd")
const DistrictTerrain = preload("res://src/world/terrain.gd")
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
	terrain.update_chunks(Vector3(44.0, 0, 19.0))
	await physics_frame
	await physics_frame
	check(terrain.chunks.size() == 9, "rebased terrain reloads the local window")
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
	await biomes()
	await countryside()
	district_seams()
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
	var across := Vector3(128.2, 0.0, 0.2)
	await physics_frame
	await physics_frame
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
	terrain.update_chunks(Vector3(1024, 0, 0))
	terrain.update_chunks(across)
	var immediate: MeshInstance3D = terrain.chunks[abandoned].get_node("Terrain")
	check(worker_arrays == immediate.mesh.surface_get_arrays(0), "streamed vertices, normals, colours and indices exactly match immediate generation")
	terrain._stream_chunks(Vector3(256.2, 0, 0.2))
	check(terrain.stream_task != -1, "a request is pending before changing floating origin")
	var shift: Vector3 = terrain.rebase(Vector3(256.2, 0, 0.2))
	check(terrain.chunks.is_empty() and shift.x == 256.0, "rebasing detaches the old window immediately while preparation finishes")
	var rebased := Vector3(0.2, 0, 0.2)
	terrain.update_chunks(rebased)
	await drain_jobs(terrain, rebased)
	check(terrain.chunks.size() == 9 and terrain.origin_chunk_x == 6 and terrain.chunks.has(Vector2i.ZERO), "an old-origin result cannot enter the rebased window")
	terrain._stream_chunks(across)
	check(terrain.stream_task != -1, "a request is pending when leaving the world")
	root.remove_child(terrain)
	check(terrain.stream_task == -1 and terrain.stream_job == null, "unloading reaps the worker without another scene install")
	terrain.free()
	await process_frame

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
	var pieces_by_kind := [0, 0, 0, 0, 0, 0, 0, 0]
	var verge_sides := [0, 0]
	var blocks: Array[Vector2i] = [
		Vector2i(-2, -1), Vector2i(-2, 0), Vector2i(1, -1), Vector2i(1, 0), Vector2i(2, -1),
		Vector2i(6, 0), Vector2i(7, -1), Vector2i(10, 0),
		Vector2i(4, -2), Vector2i(3, -4), Vector2i(3, 2), Vector2i(6, 3), Vector2i(12, -5),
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
		for kind in range(3, plan.size()):
			pieces_by_kind[kind] += plan[kind].size()
			for item: Transform3D in plan[kind]:
				var point := item.origin
				var from_road := absf(point.z)
				var half_width := 9.0 if kind < 5 else 7.2
				safe = safe and not terrain._scenery_reserved(point, 0.0) and from_road >= half_width
				safe = safe and Rect2(origin, Vector2.ONE * CampaignTerrain.CHUNK_SIZE).has_point(Vector2(point.x, point.z))
				if kind >= 5 and from_road < 16.0:
					verge_sides[0 if point.z < 0.0 else 1] += 1
	check(safe, "countryside details stay inside their chunks and clear the road, district, forts and water")
	check(bounded, "trees, grasses, flowers and rocks or shrubs stay within their per-chunk budgets")
	check(pieces_by_kind[3] + pieces_by_kind[4] > 0 and pieces_by_kind[5] + pieces_by_kind[6] > 0 and pieces_by_kind[7] > 0
		and verge_sides[0] >= 12 and verge_sides[1] >= 12, "both verges are dressed and sampled groups include grasses, flowers and rocks or shrubs")

	var key := Vector2i(2, -1)
	var origin := Vector2(key) * CampaignTerrain.CHUNK_SIZE
	var original := CampaignScenery._placements(terrain, key, origin, terrain._scenery_reserved)
	var different := countryside_terrain("00000000")
	var other_plan := CampaignScenery._placements(different, key, origin, different._scenery_reserved)
	check(not plans_match(original.slice(3), other_plan.slice(3), Vector3.ZERO), "different campaign seeds place different countryside groups with the same chunk coordinates")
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
	terrain.update_chunks(saved_local - shift)
	var rebased := CampaignScenery._placements(terrain, Vector2i.ZERO, Vector2.ZERO, terrain._scenery_reserved)
	check(plans_match(original, rebased, shift), "all countryside transforms match after unloading and rebasing the same global chunk")
	var shifted_chunk: Node3D = terrain.chunks[Vector2i.ZERO]
	var shifted_rocks := shifted_chunk.get_node_or_null("RockObstacles") as StaticBody3D
	await physics_frame
	await physics_frame
	check(not before_rocks.is_empty() and plans_match([before_rocks], [rock_poses(shifted_rocks)], shift)
		and shifted_rocks != null and rock_at(terrain, low - shift, rock_height) == shifted_rocks,
		"rebasing rebuilds rock shapes and keeps their world-space poses")
	check(not is_instance_valid(rocks) and rock_at(terrain, low, rock_height) == null,
		"the retired chunk leaves no rock collider at the old local coordinates")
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
	terrain.district_attachment = DistrictWorld.archive_landscape(Generator.make(seed))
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


func district_seams() -> void:
	var manifest := Generator.make("00000001")
	var attachment := DistrictWorld.archive_landscape(manifest)
	var samples := CampaignTerrain.TerrainSamples.new(manifest.seed, null, CampaignCoast.new(manifest.seed), attachment)
	check(attachment == DistrictWorld.archive_landscape(manifest), "resident and streamed owners can reuse the same archived field")
	var river: Dictionary = attachment.river_profile
	var original := DistrictLandscape.River.create(manifest)
	var wet_join := true
	for end in [-1.0, 1.0]:
		var edges: Vector2 = river.rows[0] if end < 0.0 else river.rows[-1]
		var boundary := DistrictLandscape.OFFSET + Vector2((edges.x + edges.y) * 0.5, end * DistrictLandscape.CORE.y)
		var water: float = attachment.valley.water_level(boundary.x, boundary.y)
		wet_join = wet_join and edges.y - edges.x > 10.0 and is_equal_approx(water, -0.52)
		wet_join = wet_join and samples.height_at(boundary.x, boundary.y) < water - 0.55
		wet_join = wet_join and samples.height_at(boundary.x, boundary.y + end * 4.0) < water - 0.55
	check(wet_join, "the live channel keeps water and a submerged bed at both streamed joins")
	var crossings_unchanged := true
	for z: float in original.crossings:
		crossings_unchanged = crossings_unchanged and DistrictLandscape.River.edges(river, z) == DistrictLandscape.River.edges(original, z)
	check(crossings_unchanged, "streamed river preserves every archived crossing bank span")

	var physical_seams := true
	for probe: Vector2 in [Vector2(-220, -60), Vector2(220, -60), Vector2(90, -180), Vector2(-106, 180)]:
		var point := probe + DistrictLandscape.OFFSET
		var outside := Vector2(signf(probe.x), 0) if absf(probe.x) == DistrictLandscape.CORE.x else Vector2(0, signf(probe.y))
		var outside_height := samples.height_at(point.x + outside.x * 0.2, point.y + outside.y * 0.2)
		var inside_height := DistrictTerrain.height(attachment.field, probe.x - outside.x * 0.2, probe.y - outside.y * 0.2)
		physical_seams = physical_seams and samples.height_at(point.x, point.y) == 0.0 and absf(outside_height - inside_height) < 0.04
	check(physical_seams, "all four shared landscape rims match within a walking step")
	var connector_flat := true
	for z in range(-408, -3, 4):
		connector_flat = connector_flat and absf(samples.height_at(DistrictLandscape.ROAD_X, z)) < 0.001
	check(connector_flat, "the inn branch stays level through the seam and to the main road")

	var trimmed_seams := true
	var step := CampaignTerrain.CHUNK_SIZE / CampaignTerrain.COASTAL_CELLS
	for anchor: Vector2 in [Vector2(384, -512), Vector2(768, -512), Vector2(640, -640), Vector2(512, -256)]:
		var mesh_arrays := samples.mesh_arrays(anchor, 0.0, 0.0)
		var vertices: PackedVector3Array = mesh_arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = mesh_arrays[Mesh.ARRAY_INDEX]
		var open_cells := 0
		for row in CampaignTerrain.COASTAL_CELLS:
			for column in CampaignTerrain.COASTAL_CELLS:
				var center := anchor + Vector2(column + 0.5, row + 0.5) * step
				if DistrictLandscape.outside_distance(center.x, center.y) > 0.0: open_cells += 1
		trimmed_seams = trimmed_seams and indices.size() == 6 * open_cells and open_cells > 0
		for i in range(0, indices.size(), 3):
			var center := (vertices[indices[i]] + vertices[indices[i + 1]] + vertices[indices[i + 2]]) / 3.0
			trimmed_seams = trimmed_seams and DistrictLandscape.outside_distance(center.x, center.z) > 0.0
	check(trimmed_seams, "streamed triangles only own exterior cells on every clipped edge")

	var pieces := Node3D.new()
	var rendered := Node3D.new()
	DistrictWorld.add_archived_landscape(pieces, attachment)
	DistrictWorld.add_archived_landscape(rendered, attachment)
	var west: MeshInstance3D = pieces.get_node("WestTerrain")
	var same_west: MeshInstance3D = rendered.get_node("WestTerrain")
	var shape: CollisionShape3D = west.get_child(0).get_child(0)
	var same_shape: CollisionShape3D = same_west.get_child(0).get_child(0)
	check(west.mesh == same_west.mesh and shape.shape == same_shape.shape, "scene owners share the cooked district render and collision resources")
	pieces.free()
	rendered.free()


func river_basin_mesh() -> void:
	var manifest := Generator.make("00000001")
	var attachment := DistrictWorld.archive_landscape(manifest)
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
