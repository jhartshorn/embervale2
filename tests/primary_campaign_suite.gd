extends "res://tests/combat_suite.gd"

const Campaign = preload("res://src/app/campaign_app.gd")
const CampaignStore = preload("res://src/save/campaign_store.gd")

class ReplayCampaign extends Campaign:
	func _load_settings() -> void:
		settings.volume = 0.0
	func _save_settings() -> void: pass

class ReplayStore extends CampaignStore:
	var fail_write = false

	func save_session(session: RefCounted, slot: String) -> bool:
		if fail_write:
			error = "Test checkpoint write failed."
			return false
		return super.save_session(session, slot)

var campaign: Node

func choose_campaign_button(title: String) -> bool:
	await settle_menu()
	for button: Button in campaign.buttons:
		if button.text != title: continue
		button.grab_focus()
		tap(KEY_ENTER)
		await settle_menu()
		return true
	check(false, "campaign menu offers " + title)
	return false

func start_calling(calling: String, profile: int) -> bool:
	campaign.chosen_calling = calling
	campaign.chosen_seed = "%08X" % profile
	if not await choose_campaign_button("New journey"): return false
	app = campaign.district
	return is_instance_valid(app)

func check_lifecycle() -> void:
	var tick: int = app.session.data.tick
	app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await frames(6)
	var checkpoint: RefCounted = app.store.load_session(app.slot)
	check(checkpoint != null and checkpoint.data.tick == tick and app.session.data.tick == tick,
		"hosted district writes one checkpoint and pauses its clock on suspend")
	app.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await frames(6)

func restore_delivery(slot: String, tick: int) -> bool:
	var saved: RefCounted = app.store.load_session(slot)
	check(saved != null and saved.data.campaign_space == "district" and saved.data.tick == tick,
		label + " saves the active wagon leg to the campaign slot")
	if saved == null or not await press_button("Return to title"): return false
	if not await press_button("Return Without Saving"): return false
	if not await choose_campaign_button("Load Game"): return false
	var entries: Array[Dictionary] = campaign.save_entries().filter(func(entry: Dictionary): return entry.slot == slot)
	if entries.is_empty() or not await choose_campaign_button(entries[0].label): return false
	app = campaign.district
	return is_instance_valid(app)

func check_transfer() -> void:
	if not is_instance_valid(app) or app.modal != "chronicle": return
	var slot: String = app.slot
	var evidence: Dictionary = app.session.data.evidence.duplicate(true)
	var coin: int = app.session.data.coin
	var potions: int = app.session.data.potions
	campaign.store.fail_write = true
	if not await press_button("Take the road to the wider valley"): return
	check(campaign.district == app and campaign.session.data.campaign_space == "district",
		label + " a failed checkpoint write keeps the playable source district")
	campaign.store.fail_write = false
	if not await press_button("Take the road to the wider valley"): return
	await frames(16)
	check(campaign.district == null and is_instance_valid(campaign.world) and campaign.world.player.is_on_floor(),
		label + " reaches the streamed River March road on foot")
	if not is_instance_valid(campaign.world): return
	var saved: RefCounted = campaign.store.load_session(slot)
	check(saved != null and saved.data.campaign_space == "overland" and saved.data.lantern and saved.data.armour == 5
		and saved.data.coin == coin and saved.data.district.state.evidence == evidence,
		label + " keeps the lantern, armour, money and evidence in the same slot")
	if saved == null: return

	campaign._pause_menu()
	if not await choose_campaign_button("Save Game"): return
	campaign._close()
	var path: String = campaign.store.directory.path_join(slot)
	var decayed := FileAccess.open(path.path_join(campaign.store.candidates(slot)[0].copy + ".json"), FileAccess.WRITE)
	decayed.store_string("interrupted write")
	decayed.close()
	campaign.load_journey(slot)
	await frames(16)
	check(is_instance_valid(campaign.world) and campaign.world.player.is_on_floor(),
		label + " reloads an earlier verified overland checkpoint after a torn write")
	if not is_instance_valid(campaign.world): return
	campaign.session.data.hp = 4
	campaign._inventory_menu()
	if not await choose_campaign_button("Use healing potion"): return
	var target: Dictionary = campaign.world.focused()
	# Step north on the road shoulder until the sign is in interaction range.
	key(KEY_W, true)
	for frame in 28:
		await physics_frame
		target = campaign.world.focused()
		if target.get("kind") == "district": break
	key(KEY_W, false)
	check(target.get("kind") == "district", label + " finds the signed route back to the district")
	tap(KEY_E)
	await frames(16)
	app = campaign.district
	check(is_instance_valid(app) and campaign.slot == slot and app.session.data.potions == potions - 1
		and app.session.data.hp == 10 and app.session.data.get("completed", false)
		and app.session.data.evidence == evidence, label + " returns with updated supplies and original receipt outcomes")
	if is_instance_valid(app):
		campaign.load_journey(slot)
		await frames(16)
		app = campaign.district
		check(is_instance_valid(app) and app.session.data.coin == coin and app.session.data.lantern,
			label + " reloads the returned district without repeating rewards")

func press_campaign_button(title: String) -> bool:
	for candidate in campaign.buttons:
		if candidate.text != title: continue
		candidate.pressed.emit()
		return true
	check(false, "campaign menu offers " + title)
	return false


func check_overland_save_history() -> void:
	campaign._begin()
	await frames(20)
	var slot: String = campaign.slot
	var prior: int = campaign.save_entries().size()
	check(prior == 1, "a new journey makes one starting autosave")
	campaign.session.data.coin = 99
	campaign.autosave_elapsed = Campaign.AUTOSAVE_INTERVAL - 0.25
	campaign._pause_menu()
	await frames(20)
	check(campaign.save_entries().size() == prior, "paused time does not advance the autosave timer")
	campaign._close()
	await frames(30)
	var entries: Array[Dictionary] = campaign.save_entries()
	check(entries.size() == prior + 1 and entries[0].kind == "auto", "active play makes a periodic autosave")
	if entries.size() != prior + 1: return
	var initial := entries[1]
	campaign.session.data.coin = 77
	campaign.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(campaign.modal == "Quit Game" and not auto_accept_quit, "the native window close request opens a save prompt")
	press_campaign_button("Cancel")
	check(campaign.modal == "Paused" and campaign.session.data.coin == 77, "cancel preserves the live journey")
	press_campaign_button("Return to title")
	press_campaign_button("Return Without Saving")
	check(campaign.session == null and campaign.save_entries().size() == prior + 1, "return without saving leaves the history unchanged")
	press_campaign_button("Continue")
	check(campaign.session.data.coin == 99, "Continue restores the latest checkpoint")
	await frames(20)
	campaign._pause_menu()
	press_campaign_button("Load Game")
	press_campaign_button(initial.label)
	check(campaign.slot == slot and campaign.session.data.coin != 99, "Load Game restores the selected earlier checkpoint")
	await frames(20)
	campaign._pause_menu()
	press_campaign_button("Return to title")
	campaign.store.fail_write = true
	press_campaign_button("Save and Return")
	check(campaign.modal == "Exit to title" and campaign.session != null, "a failed save leaves the exit prompt open")
	campaign.store.fail_write = false
	press_campaign_button("Save and Return")
	entries = campaign.save_entries()
	check(campaign.session == null and entries.size() == prior + 2 and entries[0].kind == "manual", "save and return adds a manual checkpoint after loading older progress")


func run() -> void:
	campaign = ReplayCampaign.new()
	root.add_child(campaign)
	Engine.max_fps = 0
	var path := OS.get_cache_dir().path_join("embervale-primary-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(path)
	await check_overland_save_history()
	for profile in [0, 1]:
		await run_calling("Fighter" if profile == 0 else "Mage", profile)
		release_all()
		await check_transfer()
		if is_instance_valid(campaign.district): campaign.return_from_district(campaign.district)
	for id in campaign.store.slots():
		var folder := path.path_join(id)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(path)
	paused = false
	campaign.queue_free()
	await settle_menu()
	OS.delay_msec(100)
	await settle_menu()
	print("PRIMARY_CAMPAIGN_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
