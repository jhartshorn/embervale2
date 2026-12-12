extends "res://tests/primary_campaign_suite.gd"


func run() -> void:
	label = "Hosted opening"
	campaign = ReplayCampaign.new()
	root.add_child(campaign)
	var path := OS.get_cache_dir().path_join("embervale-campaign-district-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(path)
	campaign.authored_store = Campaign.AuthoredStore.new(path + "-story")
	await check_title_settings()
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


func check_title_settings() -> void:
	if not await choose_campaign_button("Settings"): return
	var initial_music: float = campaign.settings.music_volume
	tap(KEY_DOWN)
	tap(KEY_RIGHT)
	await settle_menu()
	check(is_equal_approx(campaign.settings.music_volume, initial_music + 0.1) and is_zero_approx(campaign.settings.volume),
		"the keyboard moves from muted sound effects to music and raises only music")
	if not await choose_campaign_button("Controls"): return
	var rows: Array[Node] = campaign.panel.find_children("*", "Label", true, false)
	check(campaign.world == null and rows.any(func(row: Label) -> bool: return row.text.contains("WASD / Left stick"))
		and rows.any(func(row: Label) -> bool: return row.text == "STORY MODE")
		and rows.any(func(row: Label) -> bool: return row.text == "SURVIVAL MODE")
		and rows.any(func(row: Label) -> bool: return row.text.contains("Dash"))
		and rows.any(func(row: Label) -> bool: return row.text.contains("Raise lantern")),
		"the controls guide includes Story's lantern and Survival's dash")
	tap(KEY_ESCAPE)
	await settle_menu()
	var music := campaign.panel.find_child("MusicSlider", true, false) as HSlider
	check(music != null and is_equal_approx(music.value, initial_music + 0.1),
		"the music slider retains its value when returning from Controls")
	for button: Button in campaign.buttons:
		if button.tooltip_text == "Increase text size": button.grab_focus()
	for scale in [1.1, 1.2, 1.3, 1.4]:
		tap(KEY_ENTER)
		await settle_menu()
		var focused := root.gui_get_focus_owner()
		check(is_equal_approx(campaign.settings.text_scale, scale) and focused != null and focused.tooltip_text == "Increase text size",
			"changing text size to %d%% retains focus on Increase text size" % roundi(scale * 100.0))
	if not await choose_campaign_button("Rebind controls"): return
	if not await choose_campaign_button("Special attack  ·  Q"): return
	tap(KEY_V)
	await settle_menu()
	check(campaign.modal == "Confirm binding" and campaign.router.hint("heavy") == "Q",
		"a keyboard candidate does not change the active binding")
	if not await choose_campaign_button("Apply binding"): return
	check(campaign.router.hint("heavy") == "V" and campaign.router.hint("lantern") == "Q"
		and root.gui_get_focus_owner() == campaign.buttons[3], "applying a keyboard swap restores the action's focus")
	Input.joy_connection_changed.emit(CONTROLLER, true)
	joy_button(CONTROLLER, JOY_BUTTON_A)
	await settle_menu()
	joy_button(CONTROLLER, JOY_BUTTON_B)
	await settle_menu()
	check(campaign.modal == "Confirm binding" and campaign.router.rebind_candidate_hint() == "B",
		"the controller's normal Back button can be a binding candidate")
	joy_button(CONTROLLER, JOY_BUTTON_B)
	await settle_menu()
	check(campaign.modal == "Rebind controls" and campaign.router.hint("heavy") == "Y"
		and root.gui_get_focus_owner() == campaign.buttons[3], "controller Cancel returns to the same action without applying the candidate")
	joy_button(CONTROLLER, JOY_BUTTON_A)
	await settle_menu()
	joy_button(CONTROLLER, JOY_BUTTON_B)
	await settle_menu()
	joy_button(CONTROLLER, JOY_BUTTON_A)
	await settle_menu()
	check(campaign.router.hint("heavy") == "B" and campaign.router.hint("ui_cancel") == "Y",
		"applying Back as a binding moves menu Back to the freed button")
	Input.joy_connection_changed.emit(CONTROLLER, false)
	if not await choose_campaign_button("Restore default bindings"): return
	if not await choose_campaign_button("Restore defaults"): return
	check(campaign.router.hint("heavy") == "Q" and campaign.router.hint("lantern") == "V",
		"the title reset restores the default binding and swapped action")
	tap(KEY_ESCAPE)
	tap(KEY_ESCAPE)
	await settle_menu()
	if not await choose_campaign_button("Story Mode"): return
	check(campaign.buttons.map(func(button: Button): return button.text) == ["New journey · Fighter", "New journey · Mage"],
		"a new Story Mode profile only offers the two callings")
	check(root.gui_get_focus_owner() == campaign.buttons[0] and campaign.menu_scroll.get_global_rect().encloses(campaign.buttons[0].get_global_rect()),
		"at 140% text size the focused calling stays visible")
	tap(KEY_ESCAPE)
	await settle_menu()


func check_hosted_opening() -> void:
	var world: Node3D = campaign.world
	var controller: Node = campaign.district
	var traveller: CharacterBody3D = world.player
	var session: RefCounted = controller.session
	check(controller.inline_surface and controller.world == world.district_content and controller.modal.is_empty(),
		"the opening quests load with the playable campaign surface")
	check(controller.router == campaign.router and controller.store == campaign.store and controller.slot == campaign.slot,
		"the quest controller uses the campaign input router, store and slot")
	check(is_equal_approx(campaign.minimap.text_scale, 1.4), "the minimap uses the same text size as title Settings")

	campaign.settings.volume = 0.5
	campaign._pause_menu()
	if not await choose_campaign_button("Settings"): return
	campaign.buttons[0].pressed.emit()
	check(is_equal_approx(campaign.settings.volume, 0.4) and controller.settings == campaign.settings
		and is_equal_approx(campaign.audio.volume_level, 0.4), "campaign volume applies immediately to the shared soundscape")
	campaign.settings.volume = 0.0
	campaign.audio.set_volume(0.0)
	if not await choose_campaign_button("Controls"): return
	check(campaign.modal == "Controls" and campaign.world == world, "surface settings open the controls guide without unloading the campaign")
	tap(KEY_ESCAPE)
	await settle_menu()
	if not await choose_campaign_button("Rebind controls"): return
	check(campaign.modal == "Rebind controls" and controller.router == campaign.router, "surface settings retain access to control remapping")
	campaign._close()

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
	check(campaign.buttons.size() == 1 and campaign.buttons[0].get_meta("journey_slot", "") == campaign.slot,
		"the integrated load menu groups checkpoints under their journey")
	if not await choose_campaign_entry("journey_slot", campaign.slot): return
	check(campaign.buttons.size() >= 2 and campaign.buttons[0].has_meta("checkpoint_id"),
		"a selected journey shows its latest checkpoint and manual saves")
