extends "res://tests/valley_expansion_suite.gd"

# Follow roads with normal movement and no combat input. Count enemies that
# actually chase the traveller, even if their home chunk has streamed out.
const CONTACT_RANGE := 14.0
const TICKS_PER_SECOND := 60
const MAX_WALK_TICKS := 82 * TICKS_PER_SECOND
const HIGHWAY := "King’s Road"
const INN_ROAD := "Inn road"

class Walk:
	var contacts := {}
	var attacks := {}
	var peak := 0
	var ticks := 0
	var last_contact := 0
	var longest_gap := 0
	var hp_lost := 0

	func observe(world: Node3D, start_hp: int) -> void:
		ticks += 1
		hp_lost = maxi(hp_lost, start_hp - int(world.session.data.hp))
		# A single tailing enemy cannot mask an otherwise empty road. Measure
		# from departure to first contact, between new threats and to arrival.
		longest_gap = maxi(longest_gap, ticks - last_contact)
		var nearby := 0
		for enemy: Node3D in world.enemies:
			if not is_instance_valid(enemy) or not enemy.roaming or enemy.guard_focus != null: continue
			if enemy.phase not in ["chase", "windup", "active"]: continue
			if enemy.global_position.distance_squared_to(world.player.global_position) > CONTACT_RANGE * CONTACT_RANGE:
				continue
			nearby += 1
			if not contacts.has(enemy.id):
				contacts[enemy.id] = true
				last_contact = ticks
			if enemy.phase == "windup": attacks[enemy.id] = true
		peak = maxi(peak, nearby)

	func report() -> Dictionary:
		return {"contacts": contacts.size(), "attackers": attacks.size(), "peak": peak,
			"seconds": snappedf(float(ticks) / TICKS_PER_SECOND, 0.1),
			"longest_gap_seconds": snappedf(float(longest_gap) / TICKS_PER_SECOND, 0.1),
			"hp_lost": hp_lost}


var walks := {}


func run() -> void:
	campaign = ReplayCampaign.new()
	root.add_child(campaign)
	var directory := OS.get_cache_dir().path_join("embervale-travel-encounters-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(directory)
	await _compare_walks(HIGHWAY, "00000000", "Fighter", false)
	await _compare_walks(HIGHWAY, "00000001", "Mage", true)
	await _compare_walks(INN_ROAD, "00000001", "Mage", false)
	await _compare_walks(INN_ROAD, "00000000", "Fighter", true)
	campaign._finish_exit(false)
	for id in campaign.store.slots():
		var folder := directory.path_join(id)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(directory)
	campaign.queue_free()
	await settle_menu()
	print("TRAVEL_ENCOUNTERS_RESULT ", JSON.stringify({"checks": checks, "failures": failures, "walks": walks}))
	quit(0 if failures.is_empty() else 1)


# Keep seed, calling, camera and direction identical within each comparison.
func _compare_walks(road: String, seed: String, calling: String, reverse: bool) -> void:
	var day := await _travel(road, seed, calling, reverse, false)
	var night := await _travel(road, seed, calling, reverse, true)
	check(night.contacts.size() > day.contacts.size() and night.peak > day.peak,
		label + " draws more pursuers and greater peak pressure than the same walk in daylight")


func _travel(road: String, seed: String, calling: String, reverse: bool, night: bool) -> Walk:
	var journey := Session.new(seed, calling, Session.PRIMARY_GEOGRAPHY)
	var manifest: Dictionary = journey.data.district.manifest
	samples = CampaignTerrain.TerrainSamples.new(seed, null, CampaignCoast.new(seed), DistrictLandscape.new(manifest))
	var path := PackedVector2Array([Vector2(590, 0), Vector2(925, 0)])
	var direction := "west" if reverse else "east"
	if road == INN_ROAD:
		direction = "north" if reverse else "south"
		# Skip the inn yard and the highway junction, following the generated
		# bends across the boundary of the opening district.
		path = DistrictLandscape.connection_points(manifest).slice(1)
		path[0].y += 45.0
		path[-1].y -= 50.0
	if reverse: path.reverse()
	label = "%s %s / %s / %s / %s" % [road, direction, seed, calling, "night" if night else "day"]
	campaign.session = journey
	campaign.slot = campaign.store.new_slot()
	journey.data.tick = Night.DUSK_TICK + 120 if night else Night.DAWN_TICK + 10000
	_set_starting_pose(path[0])
	campaign._resume_journey()
	await frames(18)
	var stats := Walk.new()
	var arrived := await _walk(path, stats)
	release_all()
	walks[label] = stats.report()
	check(arrived and journey.data.hp > 0, label + " reaches the destination alive on foot")
	check(stats.contacts.size() >= (4 if night else 2), label + " encounters regular close pursuit")
	check(stats.longest_gap <= (25 if night else 33) * TICKS_PER_SECOND, label + " avoids long gaps in pursuit")
	if night:
		check(stats.peak >= 2, label + " faces at least two enemies together")
		check(not stats.attacks.is_empty(), label + " faces at least one attack windup")
	return stats


func _walk(path: PackedVector2Array, stats: Walk) -> bool:
	var player: CharacterBody3D = campaign.world.player
	var start_hp := int(campaign.session.data.hp)
	for index in range(1, path.size()):
		var start := path[index - 1]
		var steps := ceili(start.distance_to(path[index]) / 5.0)
		for step in range(1, steps + 1):
			var target := start.lerp(path[index], float(step) / steps)
			while true:
				if campaign.respawn_pending or not is_instance_valid(player) or not is_instance_valid(campaign.world):
					return false
				if campaign.world.player != player or campaign.session.data.hp <= 0: return false
				var here: Vector3 = player.position + campaign._map_origin()
				var offset := target - Vector2(here.x, here.z)
				if offset.length() < 0.5: break
				if stats.ticks >= MAX_WALK_TICKS: return false
				key(KEY_A, offset.x < -0.29)
				key(KEY_D, offset.x > 0.29)
				key(KEY_W, offset.y < -0.29)
				key(KEY_S, offset.y > 0.29)
				stats.observe(campaign.world, start_hp)
				await physics_frame
	return true
