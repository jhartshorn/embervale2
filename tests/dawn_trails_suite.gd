extends "res://tests/road_story_suite.gd"

# Start at the Fane with Miri, then use real map, menu, walking and lantern input.
# The long title-to-inn journeys separately exercise the entire western approach.
func run() -> void:
	campaign = HushCampaign.new()
	campaign.legacy_quest = false
	root.add_child(campaign)
	var path := OS.get_cache_dir().path_join("embervale-trails-%d" % OS.get_process_id())
	campaign.store = ReplayStore.new(path)
	label = "Miri’s trail"
	check_forks()
	check(await play_trail(), "Thornrest alone leads to Varek and a safe journey home")
	release_all()
	campaign.queue_free()
	paused = false
	await settle_menu()
	for folder in DirAccess.get_directories_at(path):
		for file in DirAccess.get_files_at(path.path_join(folder)):
			DirAccess.remove_absolute(path.path_join(folder).path_join(file))
		DirAccess.remove_absolute(path.path_join(folder))
	DirAccess.remove_absolute(path)
	print("DAWN_TRAILS_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func check_forks() -> void:
	for route in [["nessa_fort"], ["thornrest"], ["thornrest", "nessa_fort"], ["nessa_fort", "thornrest"]]:
		var road := {}
		var state := {"district": {"state": {"dawn_quest": true}}, "road_story": road}
		check(not Story.commit(road, "pale_court", "shutoff", true), "no unearned Court access")
		for stop: String in route:
			check(stop in Story.available_stops(state) and Story.commit(road, stop, "refuge" if stop == "thornrest" else "nessa", true),
				"available lead " + stop)
			check(not Story.commit(road, stop, "refuge" if stop == "thornrest" else "nessa", true), "no double reward")
		check("pale_court" in Story.available_stops(state) and Story.commit(road, "pale_court", "shutoff", true),
			"either lead unlocks the Court")
		check(not Story.commit(road, "thornrest", "anchor", true) and not Story.commit(road, "nessa_fort", "orders", true),
			"stopping the draw closes both leads")
		check(Story.commit(road, "last_relay", "seal", true) and Story.commit(road, "wayfarers_rest", "report", true)
			and Story.valid(road, true) and Story.available_stops(state).is_empty(), "the report ends every route")
	check(not Story.valid({"thornrest": "refuge"}), "legacy quest retains its linear order")
	check(not Story.valid({"thornrest": "refuge", "last_relay": "seal"}, true), "seal requires the Court")
	for invalid in [{"progress": 1.2}, {"mended": 4}, {"mended": 1.5}, {"progress": "yes"}]:
		check(not Story.valid_thornrest({"plan": "anchor", "outcome": ""}.merged(invalid), {}), "reject corrupt road work")


func rescued_journey(second_trip := "workers") -> RefCounted:
	var journey := Session.new("00000000", "Mage", Session.PRIMARY_GEOGRAPHY)
	var current: RefCounted = campaign.store.restore_district(journey)
	current.dawn_opening_action("dawn_alarm")
	current.data.kills["dawn/raider"] = true
	current.dawn_opening_action("dawn_ward")
	for action in ["halia", "volunteers", second_trip]: Festival.act(current.data.festival, action, "")
	current.data.lantern = true
	current.data.space = "dungeon"
	current.hush_action("read_mark")
	current.hush_action("release_sluice")
	current.hush_action("warden_victory")
	current.hush_action("upgrade")
	current.data.space = "surface"
	current.hush_action("reveal")
	current.hush_transfer("hush", Vector3(80, 0.15, -31))
	current.hush_action("miri_witness")
	current.hush_action("follow", "miri")
	current.hush_gather("miri", "hush_entry")
	var landing := Session.RespawnRefuges.HushWorld.anchor_position(current.manifest, current.data, "surface_refuge")
	current.hush_transfer("surface", landing + Vector3.UP * 0.15, ["miri"])
	journey.capture_district(current)
	journey.place_surface_from_district(current)
	return journey


func play_trail() -> bool:
	campaign.session = rescued_journey(Festival.WITHDRAW)
	campaign.slot = campaign.store.new_slot()
	campaign._resume_journey()
	await frames(20)
	app = campaign.district
	check(campaign._write_checkpoint(), "the rescue checkpoint is valid " + campaign.store.error)
	observe_main_quest("first lead", "nessa_fort")
	tap(KEY_J)
	if not await choose_campaign_button("Track Thornrest"): return false
	await frames(6)
	observe_main_quest("follow the other witness", "thornrest")
	if not await take_trail("the eastern crossroads"): return false
	observe_main_quest("on the eastern road", "thornrest")
	check(campaign._road_waypoint() == "thornrest" and campaign.road_story_record().is_empty(), "shortcut keeps the pin and grants no progress")
	if not await on_road(1100, 0) or not await on_road(1240, 0): return false
	check(campaign.world.story_posts.has("nessa_fort") and campaign.world.story_posts.has("thornrest"), "both leads are present")
	tap(KEY_J)
	if not await choose_campaign_button("Plan to keep a crossing open"): return false
	if not await choose_campaign_button("Track Forest relay"): return false
	check(campaign._road_waypoint() == "forest_relay" and campaign.main_quest_marker().get("input") == "lantern",
		"the chosen relay has a live map pin and lantern prompt")
	tap(KEY_ESCAPE)
	await settle_menu()
	if not await play_thornrest("anchor"): return false
	observe_main_quest("the crew has already lit the pinned stone", "court_confrontation")
	campaign.load_journey(campaign.slot)
	await frames(18)
	app = campaign.district
	observe_main_quest("skipping the fort", "court_confrontation")
	check(not campaign.road_story_record().has("nessa_fort") and not campaign.session.data.progression.milestones.has("nessa_fort"),
		"no invented fort action or XP")
	if not await on_road(1480, 0): return false
	tap(KEY_J)
	if not await choose_campaign_button("Track Nessa’s fort"): return false
	tap(KEY_J)
	if not await choose_campaign_button("Plan to keep a crossing open"): return false
	if not await choose_campaign_button("Track Western Road relay"): return false
	tap(KEY_ESCAPE)
	await settle_menu()
	check(campaign.session.data.road_pin == "nessa_fort" and campaign._road_waypoint() == "western_relay",
		"the detour to the controls starts with two competing pins")
	if not await stop_from_service_walk(): return false
	if not await prepare_relay_release(true): return false
	if not await choose_campaign_button(Story.ACTIONS[3].seal): return false
	tap(KEY_ENTER)
	await settle_menu()
	check(not campaign.road_story_record().has("last_relay") and campaign.modal == "Last Road relay",
		"another confirm returns to the choice without stranding Tavin and Elin")
	if not await choose_campaign_button(Story.ACTIONS[3].seal) or not await choose_campaign_button("Commit to " + Finale.TITLES.seal): return false
	if not await take_trail("Wayfarer’s Rest"): return false
	observe_main_quest("shortcut home", "innkeeper")
	if not await use_target("innkeeper", Vector2(0, -2.2)): return false
	if not await press_button(Story.ACTIONS[4].report): return false
	var saved: RefCounted = campaign.store.load_session(campaign.slot)
	return saved != null and saved.data.road_story.has("wayfarers_rest") and not saved.data.road_story.has("nessa_fort")


func stop_from_service_walk() -> bool:
	if not await use_court_service_walk(): return false
	tap(KEY_E)
	await settle_menu()
	check(campaign.buttons.any(func(button): return button.text == "Track Nessa’s fort"),
		"the backup controls warn about the skipped fort too")
	campaign.store.fail_write = true
	var attempted := await choose_campaign_button("Stop the Crown from here")
	campaign.store.fail_write = false
	if not attempted: return false
	check(campaign.modal == "Backup controls" and not campaign.road_story_record().has("pale_court"),
		"a failed write keeps the player at the tablet with the Crown intact")
	if not await choose_campaign_button("Stop the Crown from here"): return false
	check(campaign.road_story_record().get("pale_court") == "tablet" and campaign.finale_record().preparation.has("housing"),
		"the backup controls alone teach the safe crossing")
	observe_main_quest("escape without confronting Varek", "court_escape")
	return await walk_main_marker("court_escape", func():
		return campaign.session.data.court_breach.outcome == "exit", CourtBreach.ESCAPE_TICKS + 1)
