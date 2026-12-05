extends "res://tests/primary_campaign_suite.gd"

const Generator = preload("res://src/world/generator.gd")
const Landscape = preload("res://src/world/district_landscape.gd")
const River = preload("res://src/world/river.gd")
const Session = preload("res://src/game/session.gd")
const Store = preload("res://src/save/store.gd")
const Surface = preload("res://src/world/world.gd")
const REFERENCE_HASHES = {
	"00000000": "64f23d4651008546ab964b69832b1ae458a66b92e0bfb0763a93834eecc38f12",
	"00000001": "4fa2dd5a74f367c255ce2420d1d76fec336a0c2b4639001577be782f990ca482",
}
const SEED_COUNT = 256
const SEED_STRIDE = 2654435761

func run() -> void:
	_check_legacy_references()
	_check_swept_geometry()
	_check_cramped_frontage()
	_check_checkpoint()
	await _check_live_routes()
	for failure in failures.slice(0, 20): push_error(failure)
	print("SEEDED_DISTRICT_CHECK %s · %d variant seeds · %d checks · %d failures"
		% ["PASSED" if failures.is_empty() else "FAILED", SEED_COUNT, checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _check_legacy_references() -> void:
	for seed: String in REFERENCE_HASHES:
		var old := Generator.make(seed)
		var current := Generator.make(seed, false, Generator.DISTRICT_GEOGRAPHY)
		_check(Generator.digest(old) == REFERENCE_HASHES[seed], seed + " canonical manifest hash")
		_check(current.positions == old.positions and current.routes == old.routes, seed + " preserves exact reference geography")
		_check(River.create(current) == River.create(old), seed + " preserves exact river sampling")
		_check(Generator.validate(current).is_empty(), seed + " reference is a valid tagged recipe")
	for seed in ["00000000", "00000001", "FFFFFFFF"]:
		var normal := Generator.make(seed, true)
		var tagged := Generator.make(seed, true, Generator.DISTRICT_GEOGRAPHY)
		_check(tagged.positions == normal.positions and River.create(tagged) == River.create(normal),
			seed + " tagged safe fallback retains legacy geography")
	_check(Generator.make("00C0FFEE", false, "unknown").is_empty(), "unsupported generator recipe cannot create a world")


func _check_swept_geometry() -> void:
	var locations := {}
	for id in ["bridge", "causeway", "footbridge", "inn", "recipient", "fane"]:
		locations[id] = {}
	var profiles := {}
	var placements := {}
	for index in range(1, SEED_COUNT + 1):
		var seed := "%08X" % ((index * SEED_STRIDE) & 0xFFFFFFFF)
		var manifest := Generator.make(seed, false, Generator.CAMPAIGN_GEOGRAPHY)
		var same := Generator.make(seed, false, Generator.CAMPAIGN_GEOGRAPHY)
		_check(Generator.validate(manifest).is_empty() and Generator.digest(manifest) == Generator.digest(same),
			seed + " stable versioned recipe")
		profiles[manifest.profile] = true
		placements[Landscape.offset_for(manifest)] = true
		for id in locations:
			locations[id][manifest.positions[id]] = true
		_check_walkable_recipe(manifest)
	_check(profiles.size() == 2, "sample contains both authority profiles")
	_check(placements.size() >= 100, "opening sites move across the campaign map with their seeds")
	for id in locations:
		_check(locations[id].size() >= 20, id + " geometry differs across the sampled seeds")


func _check_walkable_recipe(manifest: Dictionary) -> void:
	var seed: String = manifest.seed
	var profile := River.create(manifest)
	var bridge := Generator.position(manifest, "bridge")
	var causeway := Generator.position(manifest, "causeway")
	var foot := Generator.position(manifest, "footbridge")
	var inn := Generator.position(manifest, "inn")
	var staging := Generator.position(manifest, "cart_staging")
	var recipient := Generator.position(manifest, "recipient")
	var delivery := recipient + Vector3(-6, 0, 3)
	var fane := Generator.position(manifest, "fane")
	_check(causeway.z + 20.0 < bridge.z and bridge.z + 35.0 < foot.z, seed + " north, main and foot crossings remain distinct")
	for crossing in [bridge, causeway, foot]:
		_check(crossing.x == 0.0 and River.edges(profile, crossing.z - 4.0) == Vector2(-14, 14)
			and River.edges(profile, crossing.z + 4.0) == Vector2(-14, 14),
			seed + " river approach matches the 34 m deck at z " + str(crossing.z))
	for id in ["innkeeper", "carter", "reeve", "miller", "ferryman", "officer"]:
		var point := Generator.position(manifest, id)
		_check(point.x <= River.edges(profile, point.z).x - 4.0, seed + " west-side resident " + id)
	for id in ["keeper", "recipient", "fane"]:
		var point := Generator.position(manifest, id)
		_check(point.x >= River.edges(profile, point.z).y + 4.0, seed + " east-side resident or site " + id)
	_check(_dry_path(Settlements.approach_path(manifest), profile, 2.4), seed + " dry freight approach")
	for authority in ["repair", "hold"]:
		if authority == "repair" and manifest.profile == 1: continue
		var lane := causeway if authority == "hold" and manifest.profile == 0 else bridge
		_check(_dry_path(Settlements.cart_path(manifest, authority), profile, 2.4, lane.z),
			seed + " dry full wagon clearance " + authority)
	_check(_dry_path(Settlements.cart_route(manifest, staging, foot + Vector3.LEFT * 20), profile, 1.4),
		seed + " dry west foot road")
	_check(_dry_path(Settlements.cart_route(manifest, foot + Vector3.RIGHT * 20, delivery), profile, 1.4)
		and _dry_path(Settlements.cart_route(manifest, foot + Vector3.RIGHT * 20, fane), profile, 1.4),
		seed + " dry east foot roads")
	_check(inn.x < -90.0 and recipient.x > 100.0 and fane.x > 45.0, seed + " puzzle sites preserve their bank reservations")


func _dry_path(path: Array, profile: Dictionary, margin: float, crossing_z: float = INF) -> bool:
	if path.size() < 2: return false
	for index in range(1, path.size()):
		var a: Vector3 = path[index - 1]
		var b: Vector3 = path[index]
		if a.x <= -19.0 and b.x >= 19.0 and a.z == crossing_z and b.z == crossing_z: continue
		var samples := maxi(1, ceili(a.distance_to(b)))
		for sample in range(samples + 1):
			var point := a.lerp(b, float(sample) / samples)
			var banks := River.edges(profile, point.z)
			if point.x > banks.x - margin and point.x < banks.y + margin: return false
	return true


func _check_cramped_frontage() -> void:
	var world := Surface.new()
	world.session = Session.new("78C720C6", "Fighter", Generator.CAMPAIGN_GEOGRAPHY)
	world.landscape_only = true
	world.district_attachment = Landscape.new(world.session.manifest)
	world._prepare_surface_plan()
	# This cottage's door sits two metres north of the storehouse footprint.
	var cottage := world.settlement_houses[6]
	var yard := cottage + Vector3.BACK * 8.0
	var connects := false
	for road: Dictionary in world.road_paths:
		var points: PackedVector3Array = road.points
		if road.class == "road" and points[0].is_equal_approx(yard):
			connects = absf(points[-1].x - yard.x) > Settlements.HOUSE_HALF.x
			if connects: break
	_check(connects, "cramped cottage frontage connects sideways through its two-metre passage")
	world.free()


func _check_checkpoint() -> void:
	var root := OS.get_cache_dir().path_join("embervale-seeded-district-" + str(OS.get_process_id()))
	var store := Store.new(root)
	var seed := "A186FA43"
	var old := Session.new(seed, "Mage")
	var current := Session.new(seed, "Mage", Generator.DISTRICT_GEOGRAPHY)
	var inn := Generator.position(current.manifest, "inn")
	_check(current.data.position == [inn.x, 0.1, inn.z + 6.0] and current.data.last_safe_position == current.data.position,
		"new journey starts at the generated inn frontage")
	_check(Generator.digest(old.manifest) != Generator.digest(current.manifest), "same seed can retain its old geometry separately")
	for slot in ["legacy", "seeded"]:
		var session := old if slot == "legacy" else current
		_check(store.save_session(session, slot), "writes " + slot + " district checkpoint")
		var loaded: RefCounted = store.load_session(slot)
		_check(loaded != null and loaded.manifest == session.manifest and loaded.data.position == session.data.position,
			"reload retains exact saved manifest and pose " + slot)
		for file in DirAccess.get_files_at(root.path_join(slot)):
			DirAccess.remove_absolute(root.path_join(slot).path_join(file))
		DirAccess.remove_absolute(root.path_join(slot))
	DirAccess.remove_absolute(root)
	var altered := current.manifest.duplicate(true)
	altered.positions.footbridge[2] += 3400
	_check(not Generator.validate(altered).is_empty(), "tampered seeded crossing cannot load as the original recipe")


func _check_live_routes() -> void:
	campaign = ReplayCampaign.new()
	root.add_child(campaign)
	Engine.max_fps = 0
	var directory := OS.get_cache_dir().path_join("embervale-seeded-routes-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(directory)
	await _live_variant("A186FA43", "Fighter", 0)
	if is_instance_valid(campaign.district): campaign.return_from_district(campaign.district)
	await frames(6)
	await _live_variant("A186FA44", "Mage", 1)
	release_all()
	if is_instance_valid(campaign.district): campaign.return_from_district(campaign.district)
	await frames(6)
	for slot in DirAccess.get_directories_at(directory):
		var folder := directory.path_join(slot)
		for filename in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(filename))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(directory)


func _live_variant(seed: String, calling: String, profile: int) -> void:
	campaign.chosen_seed = seed
	campaign.chosen_calling = calling
	label = "%s / seeded %s" % [calling, seed]
	if not await choose_campaign_button("New journey"): return
	app = campaign.district
	await frames(20)
	var manifest: Dictionary = app.session.manifest
	var inn := Generator.position(manifest, "inn")
	check(Generator.seeded_layout(manifest) and manifest.profile == profile, label + " new journey chooses the seeded geography")
	check(app.world.player.is_on_floor() and traveller_position().distance_to(inn + Vector3(0, 0, 6)) < 1.0,
		label + " physically spawns at the moved inn")
	if not await choose_role("carter", "accept", Vector2(0, 2.0)): return
	await cancel_menu()
	if not await choose_role("carter", "signature", Vector2(0, 2.0)): return
	await cancel_menu()
	# Stage travel between remote sites and take the sacks directly from the
	# session; the capsule still walks the real shifted spans and final approaches.
	check(app.session.command_result("take_cargo").accepted, label + " stages afoot delivery")
	var foot := Generator.position(manifest, "footbridge")
	await _stage_approach(foot + Vector3.LEFT * 22.0)
	check(await go_to(22.0, foot.z), label + " physically traverses the moved footbridge")
	if traveller_position().x < 20.0: return
	var fane := Generator.position(manifest, "fane")
	await _stage_approach(fane + Vector3(0, 0, -8.0))
	if not await interact_at("descend", Vector2(fane.x, fane.z - 6), Vector2.DOWN): return
	await frames(15)
	check(app.session.data.space == "dungeon" and app.world.player.is_on_floor(), label + " enters relocated Fane")
	if app.session.data.space != "dungeon": return
	if not await interact_at("ascend", Vector2(0, 3), Vector2.DOWN): return
	await frames(15)
	check(app.session.data.space == "surface" and traveller_position().distance_to(fane + Vector3(0, 0, -6)) < 1.0,
		label + " returns to the matching Fane entrance")
	var village := Generator.position(manifest, "recipient")
	await _stage_approach(village + Vector3(0, 0, 4.8))
	if not await choose_role("recipient", "deliver"): return
	await cancel_menu()
	if not await choose_role("recipient", "testimony"): return
	await cancel_menu()
	check(app.session.data.delivered and app.session.data.evidence.has("testimony"), label + " connects both shipments at the shifted storehouse")
	var bridge := Generator.position(manifest, "bridge")
	var west := Vector2(-21.0, bridge.z)
	if profile == 0:
		check(app.session.command_result("materials").accepted, label + " stages repair supplies")
		await _stage_approach(bridge + Vector3.LEFT * 22.0)
		if not await interact_at("repair", west, Vector2.RIGHT): return
	else:
		var officer := Generator.position(manifest, "officer")
		await _stage_approach(officer + Vector3(0, 0, 4.8))
		if not await choose_role("officer", "agreement"): return
		await cancel_menu()
	check(app.session.data.authority == ("local" if profile == 0 else "hold"), label + " opens the shifted freight span")
	await _stage_approach(bridge + Vector3.RIGHT * 22.0)
	check(await go_to(west.x, west.y), label + " physically traverses the opened freight span")
	if traveller_position().x > -20.0: return
	# Use the independent public dispatch and keeper evidence path. The
	# staged keeper record skips a second east-bank journey in this smoke test.
	app.session.add_evidence("keeper")
	var reeve := Generator.position(manifest, "reeve")
	await _stage_approach(reeve + Vector3(2, 0, 5.4))
	if not await interact_at("order", Vector2(reeve.x + 2, reeve.z + 3.4), Vector2.UP): return
	await cancel_menu()
	if not await choose_role("reeve", "present_case"): return
	var verdict := "publish" if profile == 0 else "restitution"
	if not await press_button(verdict): return
	await cancel_menu()
	await _stage_approach(inn + Vector3(0, 0, 6.0))
	if not await choose_role("innkeeper", "finish"): return
	check(app.session.data.get("completed", false) and app.session.data.case_outcome == verdict and app.modal == "chronicle",
		label + " finishes the receipt case at the moved inn")


func _stage_approach(position: Vector3) -> void:
	release_all()
	stage_pose(position + Vector3.UP * (app.world.terrain_height(position.x, position.z) + 0.12))
	await frames(7)


func _check(pass_case: bool, context: String) -> void:
	checks += 1
	if not pass_case: failures.append(context)
