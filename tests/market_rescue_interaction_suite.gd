extends "res://tests/road_story_suite.gd"


func play_dawn_festival(_profile: int, _escort_count: int) -> bool:
	if not await use_target("festival_workbench"): return false
	check(app.modal == "festival" and app.session.data.festival.is_empty(), "Halia briefs the player before the first bell")
	if not await press_button(Festival.BRIEFINGS.halia): return false
	for group in ["workers", "volunteers"]:
		tap(KEY_J)
		await settle_menu()
		if not await press_button("Track " + Festival.GROUPS[group].name): return false
		await frames(6)
		observe_main_quest("chosen market group", "festival_" + group)
	if not await use_target("festival_volunteers"): return false
	check(not app.session.data.festival.has("escort"), "approaching a group does not commit a rescue")
	if not await press_button(Festival.TASKS.volunteers.label): return false
	observe_main_quest("shelter supersedes the group pin", "festival_refuge")
	if not await escort_market_group("volunteers", false): return false
	check(Festival.volunteer_choices(app.session.data.festival).size() == 2, "the volunteers offer both rescue routes")
	if not await press_button("Send volunteers for the workers"): return false
	var groups := Festival.outcomes(app.session.data.festival)
	check(groups.workers.status == "safe" and groups.family.status == "missing", "volunteers return with the chosen group")
	return true


func track_neighbour(profile: int) -> bool:
	var calling := "Fighter" if profile == 0 else "Mage"
	label = "Market volunteers / %s / seed %08X" % [calling, profile]
	section_start = Session.START_TICK
	if not await start_calling(calling, profile): return false
	await frames(16)
	if not await play_dawn_opening(profile) or not await enter_once(): return false
	if not await go_to(83, -31) or not await tell_person("miri", "Follow me"): return false
	tap(KEY_J)
	await settle_menu()
	if not await press_button("Find Tavin"): return false
	await frames(6)
	observe_main_quest("Tavin selected", "hush_person/tavin")
	if not await tell_person("tavin", "Follow me"): return false
	observe_main_quest("Tavin follows", "return_threshold")
	if not await return_once(2): return false
	return active_survivors() == ["miri", "tavin"]


func run() -> void:
	campaign = HushCampaign.new()
	campaign.legacy_quest = false
	root.add_child(campaign)
	Engine.max_fps = 0
	var directory := OS.get_cache_dir().path_join("embervale-market-%d" % OS.get_process_id())
	campaign.store = ReplayStore.new(directory)
	for profile in [0, 1]:
		check(await track_neighbour(profile), label + " brings Miri and Tavin home")
		release_all()
		campaign._unload_space()
		campaign.session = null
		campaign._title()
	for slot in campaign.store.slots():
		var folder := directory.path_join(slot)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(directory)
	paused = false
	campaign.queue_free()
	await settle_menu()
	print("MARKET_RESCUE_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
