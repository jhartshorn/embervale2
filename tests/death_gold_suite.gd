extends "res://tests/continuous_district_suite.gd"

const Journey = preload("res://src/game/campaign_session.gd")
const Navigation = preload("res://src/app/navigation_landmarks.gd")
const HushWorld = preload("res://src/world/hush_world.gd")


class FailedRefugeWorld extends Campaign.CampaignWorld:
	func _finish_spawn() -> void:
		spawn_failed = true


class RefugeReplayCampaign extends ReplayCampaign:
	var fail_refuge := false

	func _mount_surface(existing: Node3D = null, staging: bool = false) -> void:
		if not fail_refuge:
			super._mount_surface(existing, staging)
			return
		var failed := FailedRefugeWorld.new()
		failed.app = self
		failed.session = session
		failed.router = router
		failed.opening = district
		failed.opening_session = district.session
		failed.process_mode = Node.PROCESS_MODE_PAUSABLE
		super._mount_surface(failed, staging)


func run() -> void:
	campaign = RefugeReplayCampaign.new()
	root.add_child(campaign)
	Engine.max_fps = 0
	var path := OS.get_cache_dir().path_join("embervale-death-gold-%d" % OS.get_process_id())
	campaign.store = CrossingStore.new(path)
	check_legacy_checkpoint()
	check_distant_cache()
	check_site_cache()
	check_river_guidance()
	await check_overlapping_refuges()
	await check_surface_recovery()
	await check_failed_refuge()
	await check_fane_recovery()
	await check_hush_recovery()
	campaign.queue_free()
	paused = false
	await settle_menu()
	await check_demo_recovery(path.path_join("demo"))
	for folder in DirAccess.get_directories_at(path):
		var slot_path := path.path_join(folder)
		for file in DirAccess.get_files_at(slot_path): DirAccess.remove_absolute(slot_path.path_join(file))
		DirAccess.remove_absolute(slot_path)
	DirAccess.remove_absolute(path)
	print("DEATH_GOLD_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func check_failed_refuge() -> void:
	campaign._begin(Journey.PRIMARY_GEOGRAPHY, "00000000")
	if not await await_surface():
		check(false, "the failed-refuge fixture starts on safe ground")
		return
	var slot: String = campaign.slot
	campaign.session.data.coin = 41
	if not campaign._write_checkpoint("manual"):
		check(false, "the failed-refuge fixture can write a safe checkpoint")
		return
	var writes: int = campaign.store.write_attempts
	campaign.fail_refuge = true
	campaign.defeat()
	await frames(10)
	campaign.fail_refuge = false
	var messages: Array[Node] = campaign.panel.find_children("*", "Label", true, false)
	check(campaign.world.spawn_failed and not campaign.respawn_pending and campaign.modal == "Recover journey"
		and messages.any(func(label: Label): return label.is_visible_in_tree() and "safe landing" in label.text),
		"an invalid refuge landing leaves a visible explanation in the recovery menu")
	tap(KEY_ESCAPE)
	await settle_menu()
	check(campaign.modal == "Recover journey" and campaign.buttons.size() == 2,
		"the recovery menu stays open and offers Load Game and Return to title")
	check(campaign.store.write_attempts == writes, "a failed refuge landing does not replace the checkpoint")
	press_campaign_button("Load Game")
	var entries: Array[Dictionary] = campaign.save_entries().filter(func(entry: Dictionary): return entry.slot == slot)
	if entries.is_empty() or not await choose_checkpoint(entries[0]): return
	if not await choose_campaign_button("Load checkpoint"): return
	await settle_checkpoint_load()
	check(await await_surface() and campaign.session.data.coin == 41,
		"the prior checkpoint remains playable after a failed refuge landing")


func check_legacy_checkpoint() -> void:
	var snapshot: Dictionary = Journey.new("00000000", "Fighter", Journey.PRIMARY_GEOGRAPHY).snapshot()
	snapshot.revision = "1"
	snapshot.state.erase("death_cache")
	snapshot.state.erase("surface_refuge")
	var old_point := Vector3(-108.0, 0.1, 23.0)
	snapshot.state.coin = 28
	snapshot.state.district.state.coin = 28
	snapshot.state.district.state.death_serial = 1
	snapshot.state.district.state.death_cache = {
		"id": "1", "coin": 10, "space": "surface", "position": [old_point.x, old_point.y, old_point.z],
	}
	check(campaign.store.validate(snapshot).is_empty(), "a campaign checkpoint can load an older district gold cache")
	var restored: RefCounted = campaign.store.restore_snapshot(snapshot)
	check(restored.surface_refuge().get("id") == "wayfarers_rest",
		"a primary checkpoint from before named refuges defaults to Wayfarer’s Rest")
	var invalid: Dictionary = restored.snapshot()
	invalid.revision = "1"
	invalid.state.surface_refuge = "unknown_refuge"
	check(campaign.store.validate(invalid).contains("surface refuge"), "a checkpoint rejects an unknown refuge ID")
	var offset := Landscape.offset_for(snapshot.state.district.manifest)
	var origin: Array = restored.data.origin_chunk
	var expected := old_point + Vector3(offset.x - origin[0] * Journey.CHUNK_SIZE, 0, offset.y - origin[1] * Journey.CHUNK_SIZE)
	check(restored.death_gold_position().distance_to(expected) < 0.01
		and restored.data.district.state.death_cache.is_empty(), "legacy gold moves into the streamed surface coordinate frame")
	check(restored.recover_death_gold(expected + Vector3.UP * 4).is_empty()
		and int(restored.data.coin) == 28, "gold cannot be taken through a different floor")
	check(not restored.recover_death_gold(expected).is_empty() and int(restored.data.coin) == 38,
		"legacy gold can still be claimed at the saved location")


func check_distant_cache() -> void:
	var journey := Journey.new()
	var far_chunk := 1 << 39
	journey.data.origin_chunk = [far_chunk, 0]
	journey.drop_death_gold(Vector3(60.0, 0.2, 0.0))
	journey.data.origin_chunk = [far_chunk + 1, 0]
	var point := Vector3(-68.0, 0.2, 0.0)
	check(journey.death_gold_position().is_equal_approx(point), "the cache keeps metre precision at a distant floating origin")
	journey.data.coin = Journey.Loot.MAX_GOLD - 3
	journey.recover_death_gold(point)
	check(int(journey.data.coin) == Journey.Loot.MAX_GOLD and journey.death_gold_amount() == 16,
		"gold that exceeds the purse limit stays recoverable")


func check_site_cache() -> void:
	var journey := Journey.new("00000000", "Fighter", Journey.PRIMARY_GEOGRAPHY)
	var mine := Journey.AbandonedMine.key(10, -8)
	var other := Journey.AbandonedMine.key(12, -8)
	var entrance := Vector3(41.0, 2.0, 29.0)
	var point := Vector3(-5.0, 0.1, 8.0)
	journey.data[Journey.AbandonedMine.MINES_FIELD] = {
		mine: {"chunk": [10, -8], "return_position": [entrance.x, entrance.y, entrance.z]},
	}
	journey.data.origin_chunk = [10, -8]
	journey.data.campaign_space = Journey.AbandonedMine.ID
	journey.data[Journey.AbandonedMine.ACTIVE_FIELD] = mine
	journey.drop_death_gold(point)
	check(journey.death_gold_position().is_equal_approx(point), "the active mine has its own gold cache")
	journey.data[Journey.AbandonedMine.ACTIVE_FIELD] = other
	check(journey.death_gold_position() == Vector3.INF and journey.recover_death_gold(point).is_empty(),
		"another mine cannot recover gold at identical interior coordinates")
	journey.data.campaign_space = "overland"
	check(journey.death_gold_position() == Vector3.INF and journey.death_gold_surface_position().is_equal_approx(entrance),
		"the surface points back to the original mine entrance")


func check_river_guidance() -> void:
	for seed in ["00000000", "00000001"]:
		var district := Journey.DistrictSession.new(seed, "Fighter", Journey.Generator.CAMPAIGN_GEOGRAPHY)
		var footbridge := Journey.Generator.position(district.manifest, "footbridge")
		var causeway := Journey.Generator.position(district.manifest, "causeway")
		var destination := causeway + Vector3(34.0, 0.0, 2.0)
		var west_bank := causeway + Vector3(-34.0, 0.0, -2.0)
		var approach := Navigation.district_river_waypoint(district, west_bank, destination)
		check(approach.get("via") == "South footbridge" and approach.position.z == footbridge.z
			and approach.position.x < footbridge.x, seed + " routes around the closed river crossings")
		var crossing := Navigation.district_river_waypoint(district, footbridge, destination)
		check(crossing.get("via") == "South footbridge" and crossing.position.x > footbridge.x,
			seed + " keeps guidance ahead of the traveller as they cross the footbridge")
		check(Navigation.district_river_waypoint(district, footbridge + Vector3.RIGHT * 34.0, destination).is_empty(),
			seed + " restores direct gold guidance on the destination bank")
		district.data.authority = "hold"
		var opened := Navigation.district_river_waypoint(district, west_bank, destination)
		check(opened.get("via") == "Northern causeway" and opened.position.z == causeway.z,
			seed + " uses an opened crossing when it is closer")


func check_overlapping_refuges() -> void:
	campaign._begin(Journey.PRIMARY_GEOGRAPHY, "4FCBA466")
	if not await await_surface():
		check(false, "the overlapping-refuge surface loads")
		return
	var refuges: Array[Dictionary] = campaign.session.surface_refuges()
	var inn := Journey.RespawnRefuges.find(refuges, "wayfarers_rest")
	var road := Journey.RespawnRefuges.find(refuges, "wayfarers_road")
	var road_point: Vector2 = road.position
	check(surface_xz().distance_to(road_point) < Campaign.CampaignWorld.REFUGE_REACH,
		"the opening position is within range of both refuges")
	await frames(25)
	# The first save is synchronous. Refuge changes use a separate worker
	# store, so verify the journey's checkpoint history for both writes.
	var slot: String = campaign.slot
	var in_slot := func(entry: Dictionary): return entry.slot == slot
	campaign._finish_periodic_checkpoint(true)
	check(campaign.session.surface_refuge().id == inn.id and campaign.store.list_checkpoints().filter(in_slot).size() == 1,
		"standing at Wayfarer's Rest keeps the closest refuge and writes a single starting autosave")
	if not await stage_on_ground(road_point):
		check(false, "the nearby road refuge has grounded terrain")
		return
	await frames(15)
	campaign._finish_periodic_checkpoint(true)
	var saved: RefCounted = campaign.store.load_session(slot)
	check(campaign.session.surface_refuge().id == road.id and campaign.store.list_checkpoints().filter(in_slot).size() == 2
		and saved != null and saved.surface_refuge().id == road.id,
		"moving closer to the nearby camp activates it and writes a single additional checkpoint")


func check_surface_recovery() -> void:
	campaign._begin(Journey.PRIMARY_GEOGRAPHY, "00000000")
	if not await await_surface():
		check(false, "the opening surface loads")
		return
	app = campaign.district
	var opening_app: Node = app
	var resident: Node3D = campaign.world
	var traveller: CharacterBody3D = resident.player
	var starting_refuge: Dictionary = campaign.session.surface_refuge()
	check(starting_refuge.get("id") == "wayfarers_rest", "Wayfarer’s Rest is the primary journey’s starting refuge")
	var opening_offset: Vector2 = resident.terrain.district_attachment.offset
	var first_fall := opening_offset + Landscape.SOUTH_GATE - Vector2(0, 16)
	if not await stage_on_ground(first_fall):
		check(false, "the first death fixture has grounded opening terrain")
		return
	campaign.session.data.coin = 39
	var first := surface_position()
	check(resident.opening_sites_active(), "the first death takes place within the opening district")
	traveller.receive_damage(80, traveller.global_position + Vector3.FORWARD)
	await frames(14)
	app = campaign.district
	check(app == opening_app and campaign.world != resident, "respawn rebuilds surface terrain while keeping the opening session live")
	check(surface_ready() and surface_xz().distance_to(starting_refuge.position) < 1.0
		and int(campaign.session.data.hp) == campaign.session.max_hp(), "lethal damage restores health at Wayfarer’s Rest")
	check(int(campaign.session.data.coin) == 20 and int(app.session.data.coin) == 20
		and cache_world_position().distance_to(first) < 0.25, "an odd wallet leaves 19 gold where the traveller fell")
	check(campaign.death_gold_guide.is_visible_in_tree()
		and campaign.minimap.landmarks.any(func(mark: Dictionary): return mark.get("kind") == "death_gold"),
		"the campaign HUD and minimap point back to the dropped gold")
	var after_death: RefCounted = campaign.store.load_session(campaign.slot)
	check(after_death != null and int(after_death.data.coin) == 20 and after_death.death_gold_position() != Vector3.INF,
		"the normal respawn checkpoints the lowered wallet and the cache together")

	var refuge := await walk_into_refuge("thornrest")
	if refuge.is_empty(): return
	var old_origin: Array = campaign.session.data.origin_chunk.duplicate()
	if not await stage_on_ground(Vector2(1750, 0)):
		check(false, "the distant King's Road has grounded terrain")
		return
	check(campaign.session.data.origin_chunk != old_origin and not campaign.world.opening_sites_active()
		and cache_world_position().distance_to(first) < 0.25, "streaming and origin shifts preserve the location of dropped gold")
	await frames(130)
	var slot: String = campaign.slot
	check(campaign._write_checkpoint("manual"), "a streamed checkpoint saves the first drop")
	campaign.load_journey(slot)
	if not await await_surface():
		check(false, "the streamed checkpoint reloads at the King's Road")
		return
	check(cache_world_position().distance_to(first) < 0.25 and int(campaign.session.data.coin) == 20,
		"after reloading in the new origin, the marker still points to the first drop")
	check(campaign.session.surface_refuge().get("id") == refuge.id and surface_xz().distance_to(Vector2(1750, 0)) < 1.0,
		"open-ground travel, a routine save and reloading retain Thornrest as the refuge")

	traveller = campaign.world.player
	var second := surface_position()
	traveller.receive_damage(80, traveller.global_position + Vector3.FORWARD)
	await frames(14)
	traveller = campaign.world.player
	check(int(campaign.session.data.coin) == 10 and cache_world_position().distance_to(second) < 0.25,
		"the next death leaves only half the current wallet at the new location")
	check(surface_ready() and surface_xz().distance_to(refuge.position) < 1.0,
		"death after returning from an open-ground save respawns the traveller at Thornrest")
	check(campaign.session.recover_death_gold(local_point(Vector2(first.x, first.z)) + Vector3.UP * first.y).is_empty(),
		"the first cache can no longer be recovered")
	if not await stage_on_ground(Vector2(second.x, second.z - 1.3)):
		check(false, "the King's Road can be reached beside the new cache")
		return
	await face(Vector2.DOWN)
	var focus: Dictionary = campaign.world.focused()
	var beacon: Node3D = traveller.death_gold_beacon
	check(focus.get("id") == "death_gold" and is_instance_valid(beacon) and beacon.is_visible_in_tree(),
		"the visible beacon offers recovery from nearby")
	tap(KEY_E)
	await frames(8)
	check(int(campaign.session.data.coin) == 20 and campaign.session.death_gold_position() == Vector3.INF
		and not campaign.death_gold_guide.is_visible_in_tree() and (not is_instance_valid(beacon) or not beacon.is_visible_in_tree()),
		"interacting recovers the new cache and clears guidance")
	tap(KEY_E)
	await frames(4)
	check(int(campaign.session.data.coin) == 20, "interacting again cannot duplicate the recovered gold")
	var after_recovery: RefCounted = campaign.store.load_session(slot)
	check(after_recovery != null and int(after_recovery.data.coin) == 20
		and after_recovery.death_gold_position() == Vector3.INF, "recovery survives reloading the latest checkpoint")

	campaign.world.player.receive_damage(80, campaign.world.player.global_position + Vector3.FORWARD)
	await frames(12)
	check(campaign.session.death_gold_position() != Vector3.INF, "another death can create a new cache after recovery")
	campaign.session.data.coin = 1
	campaign.world.player.receive_damage(80, campaign.world.player.global_position + Vector3.FORWARD)
	await frames(12)
	check(int(campaign.session.data.coin) == 1 and campaign.session.death_gold_position() == Vector3.INF
		and not campaign.death_gold_guide.is_visible_in_tree(), "a death with less than two gold still forfeits the previous cache")


func surface_xz() -> Vector2:
	var point := surface_position()
	return Vector2(point.x, point.z)


func walk_into_refuge(id: String) -> Dictionary:
	var refuges: Array[Dictionary] = campaign.session.surface_refuges()
	var intended: Dictionary = {}
	for refuge: Dictionary in refuges:
		if refuge.id == id:
			intended = refuge
			break
	if intended.is_empty():
		check(false, "the campaign has a named Thornrest refuge")
		return {}
	var point: Vector2 = intended.position
	var reach := Campaign.CampaignWorld.REFUGE_REACH
	if not await stage_on_ground(point + Vector2.DOWN * (reach + 4.0)):
		check(false, "Thornrest can be approached from dry ground")
		return {}
	check(campaign.session.surface_refuge().get("id") != id, "walking near Thornrest does not activate it from outside its reach")
	key(KEY_W, true)
	for frame in 130:
		if campaign.session.surface_refuge().get("id") == id: break
		await physics_frame
	release_all()
	var activated: bool = campaign.session.surface_refuge().get("id") == id
	check(activated and surface_ready() and surface_xz().distance_to(point) <= reach + 0.25,
		"walking into Thornrest activates its refuge automatically")
	await settle_menu()
	var marker: Node3D = campaign.world.refuge_markers.get(id)
	check(is_instance_valid(marker) and marker.is_visible_in_tree()
		and campaign.minimap.landmarks.any(func(mark: Dictionary):
			return mark.get("kind") == "active_respawn_refuge" and mark.get("name") == intended.name),
		"Thornrest shows a world marker and an active refuge symbol on the minimap")
	return intended if activated else {}


func cache_world_position() -> Vector3:
	var local: Vector3 = campaign.session.death_gold_position()
	if local == Vector3.INF: return local
	var terrain: Node3D = campaign.world.terrain
	return Vector3(terrain._global_x(local.x), local.y, terrain._global_z(local.z))


func check_fane_recovery() -> void:
	campaign.session = Journey.new("00000001", "Mage", Journey.PRIMARY_GEOGRAPHY)
	var opening: RefCounted = campaign.store.restore_district(campaign.session)
	opening.data.space = "dungeon"
	opening.data.position = [0.0, 0.15, -3.0]
	campaign.session.capture_district(opening)
	campaign.session.data.campaign_space = "district"
	campaign.slot = campaign.store.new_slot()
	campaign._resume_journey()
	app = campaign.district
	if not await await_district_ground():
		check(false, "the campaign Fane loads")
		return
	await check_district_recovery("campaign Fane", "death_gold")
	await check_blocked_fane_landing()


func check_blocked_fane_landing() -> void:
	if not await interact_at("ascend", Vector2(0, 3.5), Vector2.DOWN) or not await await_surface(): return
	var fane := Journey.Generator.position(app.session.manifest, "fane")
	if not await go_to(fane.x, fane.z - 6.0): return
	await face(Vector2.DOWN)
	if app.world.focused().get("id") != "descend":
		check(false, "the blocked Fane fixture can use its surface stair")
		return
	# Allow the normal surface clock to record the grounded approach as safe.
	await frames(125)
	campaign.session.data.coin = 61
	campaign.sync_opening_pose()
	var before: Vector3 = surface_position()
	var saved: bool = campaign._write_checkpoint("manual")
	check(saved, "the Fane fixture starts with a verified surface checkpoint")
	if not saved: return
	var slot: String = campaign.slot
	var stable: Dictionary = campaign.store.last_checkpoint.duplicate()
	var checkpoint_path: String = campaign.store.directory.path_join(slot).path_join(stable.id + ".json")
	var original := FileAccess.get_file_as_string(checkpoint_path)
	tap(KEY_E)
	if not is_instance_valid(app.world) or app.session.data.space != "dungeon":
		check(false, "the live stair mounts a Fane landing for collision validation")
		return
	var rejected: Node3D = app.world
	var landing: Vector3 = rejected.player.position
	rejected.box(rejected.geometry, landing + Vector3.UP, Vector3(3, 3, 3), Color.BLACK)
	check(await await_surface() and not is_instance_valid(rejected)
		and campaign.session.data.coin == 61 and surface_position().distance_to(before) < 0.6,
		"a blocked Fane stair returns the traveller to nearby usable surface ground with their gold")
	var restored: RefCounted = campaign.store.load_checkpoint(slot, stable.id)
	check(restored != null and restored.data.campaign_space == "overland" and restored.data.coin == 61
		and FileAccess.get_file_as_string(checkpoint_path) == original,
		"Fane landing recovery leaves the prior surface checkpoint untouched")
	if not await interact_at("descend", Vector2(fane.x, fane.z - 6.0), Vector2.DOWN): return
	check(await await_district_ground() and app.session.data.space == "dungeon",
		"the same Fane stair works once the obstruction has gone")


func check_hush_recovery() -> void:
	label = "campaign Hush"
	campaign.session = Journey.new("00000001", "Fighter", Journey.PRIMARY_GEOGRAPHY)
	var opening: RefCounted = campaign.store.restore_district(campaign.session)
	opening.data.dawn_quest = true
	opening.data.kills[opening.DAWN_RAIDER] = true
	opening.hush_action("dawn_rift")
	var festival: Dictionary = opening.data.festival
	HushWorld.Festival.act(festival, "halia", opening.data.authority)
	HushWorld.Festival.act(festival, HushWorld.Festival.WITHDRAW, opening.data.authority)
	opening.data.lantern = true
	opening.data.space = "dungeon"
	opening.data.kills[opening.HushRescue.GALLERY_GUARD] = true
	opening.data.kills[opening.HushRescue.GALLERY_WRAITH] = true
	check(opening.hush_action("warden_victory").accepted and opening.data.hush.capability == "hush",
		"the hosted Hush fixture earns the lens through the two galleries and Warden")
	opening.data.space = "surface"
	opening.hush_action("reveal")
	var entry := HushWorld.anchor_position(opening.manifest, opening.data, "hush_entry")
	var crossed: Dictionary = opening.hush_transfer("hush", entry)
	check(crossed.accepted, "the hosted Hush fixture enters through a revealed crossing")
	if not crossed.accepted: return
	campaign.session.capture_district(opening)
	campaign.session.data.campaign_space = "district"
	campaign.slot = campaign.store.new_slot()
	campaign._resume_journey()
	app = campaign.district
	if not await await_district_ground() or not await go_to(entry.x + 7.0, entry.z):
		check(false, "the traveller can walk out from the Hush landing")
		return
	var traveller: CharacterBody3D = app.world.player
	var fallen := traveller.position
	var wallet: int = app.session.data.coin
	var dropped := floori(wallet * 0.5)
	traveller.receive_damage(80, traveller.global_position + Vector3.FORWARD)
	await frames(15)
	var saved: RefCounted = campaign.store.load_session(campaign.slot)
	check(saved != null and int(saved.data.coin) == wallet - dropped
		and saved.death_gold_position("hush").distance_to(fallen) < 0.25
		and saved.data.district.state.hush.safe_anchor == "hush_entry",
		"the Hush respawn checkpoints the lost gold and preserves the entry anchor")
	var beacon: Node3D = app.world.player.death_gold_beacon
	check(app.world.player.position.distance_to(entry) < 0.3 and app.death_gold_guide.is_visible_in_tree()
		and is_instance_valid(beacon) and beacon.is_visible_in_tree(), "the Hush respawn reveals the route and the glow")
	if not await interact_at("death_gold", Vector2(fallen.x - 1.5, fallen.z), Vector2.RIGHT): return
	await frames(6)
	saved = campaign.store.load_session(campaign.slot)
	check(saved != null and int(saved.data.coin) == wallet and saved.death_gold_position("hush") == Vector3.INF
		and not app.death_gold_guide.is_visible_in_tree(), "the Hush interaction recovers and checkpoints the gold")
	await check_hush_return_failures()


func check_hush_return_failures() -> void:
	var threshold: Vector3 = app.world.hush_anchor("return_threshold")
	var approach := Vector2(threshold.x + 2.25, threshold.z)
	var source: Node3D = app.world
	var player: CharacterBody3D = source.player
	var current: RefCounted = app.session
	var opening: Dictionary = current.data.hush.duplicate(true)
	var gold: int = current.data.coin
	var slot: String = campaign.slot
	var stable: Dictionary = campaign.store.last_checkpoint.duplicate()
	var checkpoint_path: String = campaign.store.directory.path_join(slot).path_join(stable.id + ".json")
	var original := FileAccess.get_file_as_string(checkpoint_path)
	var writes: int = campaign.store.write_attempts
	for failure in ["write", "suspend"]:
		if not await interact_at("hush_return", approach, Vector2.LEFT): return
		var button := root.gui_get_focus_owner() as Button
		if button == null or button.text != "Stay in the Hush":
			check(false, "the return menu defaults to staying while Miri is still missing")
			return
		tap(KEY_RIGHT)
		button = root.gui_get_focus_owner() as Button
		if button == null or button.text != "Cross without Miri":
			check(false, "the Hush return menu offers an explicit crossing without Miri")
			return
		var position := player.global_position
		campaign.store.fail_write = failure == "write"
		tap(KEY_ENTER)
		if failure == "suspend":
			for _frame in 8:
				if app.hush_transitioning and app.world != source: break
				await physics_frame
			check(app.hush_transitioning and app.world != source, "suspend reaches a staged Hush destination")
			app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		await frames(18)
		campaign.store.fail_write = false
		check(app.world == source and app.world.player == player and app.session == current
			and player.global_position.distance_to(position) < 0.08 and app.session.data.hush == opening
			and app.session.data.coin == gold and not app.hush_transitioning,
			"Hush return %s failure preserves the same traveller, pose, quest state and gold" % failure)
		if failure == "suspend": app.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	var retained: RefCounted = campaign.store.load_session(slot)
	check(campaign.store.write_attempts == writes + 1 and FileAccess.get_file_as_string(checkpoint_path) == original
		and retained != null and retained.data.district.state.space == "hush",
		"neither Hush return failure publishes a surface checkpoint")
	if not await interact_at("hush_return", approach, Vector2.LEFT): return
	if not await press_button("Cross without Miri"): return
	check(await await_surface(), "the Hush return can be retried onto solid ground")
	retained = campaign.store.load_session(slot)
	check(campaign.store.write_attempts == writes + 2 and not is_instance_valid(source) and retained != null
		and retained.data.district.state.space == "surface" and retained.data.coin == gold,
		"successful Hush return frees the original world and publishes once")


func check_demo_recovery(path: String) -> void:
	app = ReplayApp.new()
	root.add_child(app)
	app.store = App.Store.new(path)
	app._begin()
	app._portal("dungeon", Vector3(0, 0.15, -3))
	if await await_district_ground():
		await check_district_recovery("standalone demo", "cache")
	else:
		check(false, "the standalone demo Fane loads")
	for id in app.store.slots(): remove_slot(id)
	DirAccess.remove_absolute(path)
	app.queue_free()
	await settle_menu()


func await_district_ground() -> bool:
	for frame in 40:
		if is_instance_valid(app.world) and app.world.spawn_checked and app.world.player.is_on_floor(): return true
		await physics_frame
	return false


func check_district_recovery(name: String, target_id: String) -> void:
	label = name
	var traveller: CharacterBody3D = app.world.player
	var fallen := traveller.position
	traveller.receive_damage(80, traveller.global_position + Vector3.FORWARD)
	await frames(15)
	check(int(app.session.data.coin) == 19 and app.world.player.position.distance_to(Journey.DistrictSession.FANE_ENTRY) < 0.3
		and app.death_gold_guide.is_visible_in_tree(), name + " respawns at the Fane stairs before any landing checkpoint is set")
	if is_instance_valid(campaign):
		check(campaign.session.death_gold_position("dungeon").distance_to(fallen) < 0.25
			and campaign.session.death_gold_position("hush") == Vector3.INF, "the Fane cache is isolated from the Hush")
		check(campaign.session.death_gold_surface_position() != Vector3.INF,
			"the surface route can point to the Fane entrance")
	if not await interact_at(target_id, Vector2(0, -1.7), Vector2.UP): return
	await frames(6)
	check(int(app.session.data.coin) == 38 and not app.death_gold_guide.is_visible_in_tree(),
		name + " recovers the gold through the normal interaction")
