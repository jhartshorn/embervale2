extends SceneTree

const CampaignTerrain = preload("res://src/world/campaign_terrain.gd")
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
	var old_height = maxf(0.0, (terrain.noise.get_noise_2d(legacy_x, legacy_z) + 1.0) * 6.0 + 2.0 * sin(legacy_x / 105.0) * cos(legacy_z / 95.0))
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
	print("CAMPAIGN_TERRAIN_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
