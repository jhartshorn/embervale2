extends "res://tests/primary_campaign_suite.gd"


func run() -> void:
	label = "Hosted opening"
	campaign = ReplayCampaign.new()
	root.add_child(campaign)
	var path := OS.get_cache_dir().path_join("embervale-campaign-district-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(path)
	if await start_calling("Fighter", 0):
		await frames(16)
		await check_hosted_opening()
	for slot in campaign.store.slots():
		var folder := path.path_join(slot)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(path)
	paused = false
	campaign.queue_free()
	await settle_menu()
	print("CAMPAIGN DISTRICT · %d checks, %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func check_hosted_opening() -> void:
	var world: Node3D = campaign.world
	var controller: Node = campaign.district
	var traveller: CharacterBody3D = world.player
	var session: RefCounted = controller.session
	check(controller.inline_surface and controller.world == world.district_content and controller.modal.is_empty(),
		"the opening quests load with the playable campaign surface")
	check(controller.router == campaign.router and controller.store == campaign.store and controller.slot == campaign.slot,
		"the quest controller uses the campaign input router, store and slot")
	check(traveller == controller.world.player and traveller.is_on_floor() and root.get_camera_3d() == traveller.camera,
		"the opening uses the campaign player's floor and camera")

	campaign.settings.volume = 0.5
	campaign._pause_menu()
	if not await choose_campaign_button("Settings"): return
	campaign.buttons[0].pressed.emit()
	check(is_equal_approx(campaign.settings.volume, 0.4) and controller.settings == campaign.settings,
		"campaign settings also apply to opening dialogue")
	if not await choose_campaign_button("Controls"): return
	check(controller.modal == "controls" and campaign.world == world, "surface settings open the shared controls guide")
	controller._close()
	campaign._settings_menu(true)
	if not await choose_campaign_button("Advanced"): return
	if not await press_button("Rebind controls"): return
	check(controller.modal == "rebind" and controller.router == campaign.router, "surface settings retain access to control remapping")
	controller._close()

	var before: int = campaign.save_entries().size()
	var tick: int = session.data.tick
	campaign.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await frames(3)
	check(paused and session.data.tick == tick and campaign.save_entries().size() == before,
		"focus loss pauses the shared clock without a checkpoint")
	campaign.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(campaign.save_entries().size() == before + 1, "suspending the campaign stores one recovery checkpoint")
	campaign.notification(Node.NOTIFICATION_APPLICATION_RESUMED)

	if not await choose_role("carter", "accept", Vector2(0, 2.0)): return
	check(session.data.accepted and campaign.session.data.district.state.accepted and campaign.world == world,
		"normal interaction advances the receipt across the shared surface")
	await cancel_menu()
	session.command("take_cargo")
	session.command("deliver")
	for id in ["tally", "ledger", "order", "keeper"]: session.add_evidence(id)
	session.command("publish")
	session.command("finish")
	controller._chronicle_end()
	var actions: Array = controller.menu_buttons.map(func(button: Button) -> String: return button.text)
	check(actions == ["Follow the lead to Mere’s End", "Return to the road"],
		"the receipt epilogue offers the next lead and a return to play")
	var position := traveller.position
	if not await press_button("Return to the road"): return
	await frames(6)
	check(campaign.world == world and world.player == traveller and traveller.position.distance_to(position) < 0.3,
		"closing the epilogue leaves the player on the same ground")

	campaign._pause_menu()
	if not await choose_campaign_button("Save Game"): return
	var saved: RefCounted = campaign.store.load_session(campaign.slot)
	check(saved != null and saved.data.campaign_space == "overland" and saved.data.district.state.completed,
		"campaign pause saves the surface pose with the completed receipt")
	if not await choose_campaign_button("Load Game"): return
	check(campaign.buttons.size() >= 2, "the integrated load menu lists checkpoints from this journey")
