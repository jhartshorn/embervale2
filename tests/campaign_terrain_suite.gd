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
	var terrain = CampaignTerrain.new()
	terrain.seed = "12345678"
	root.add_child(terrain)
	await physics_frame
	await physics_frame
	check(terrain.chunks.size() == 9, "initial chunk window is bounded and populated")
	check(terrain.get_node_or_null("WorldBoundaries") != null, "world edges are guarded by physical boundary walls")
	var nonnegative = true
	for x in range(-512, 1537, 32):
		for z in range(-512, 513, 32):
			if terrain.height_at(x, z) < 0.0: nonnegative = false
	check(nonnegative, "terrain stays above the player fall-recovery threshold")
	check(terrain.region_at(0, 0) == "Western Hearths" and terrain.region_at(512, 0) == "River March" and terrain.region_at(1024, 0) == "Eastern Holds" and terrain.region_at(1408, 0) == "Pale Reach", "all four regions have stable positions")
	check(is_zero_approx(terrain.height_at(1000, 0)) and is_zero_approx(terrain.height_at(512, 25)), "road and settlement centres are level")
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
	check(terrain.is_playable(Vector3(1536, 0, 512)) and not terrain.is_playable(Vector3(1537, 0, 0)), "world bounds are explicit")
	check(terrain.chunks.size() <= 9, "edge windows remain bounded")
	terrain.queue_free()
	await process_frame
	print("CAMPAIGN_TERRAIN_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
