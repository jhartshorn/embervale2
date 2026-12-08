extends "res://tests/combat_suite.gd"

const Campaign = preload("res://src/app/campaign_app.gd")
const CampaignStore = preload("res://src/save/campaign_store.gd")

class ReplayCampaign extends Campaign:
	var legacy_quest = true

	func _new_campaign_session(seed: String, geography: String) -> RefCounted:
		var current := super._new_campaign_session(seed, geography)
		if legacy_quest and current.is_primary():
			current.data.district.state.erase("dawn_quest")
		return current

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

func choose_campaign_button(title: String, after_press: Callable = Callable()) -> bool:
	await settle_menu()
	for button: Button in campaign.buttons:
		if button.text != title: continue
		button.grab_focus()
		tap(KEY_ENTER)
		if after_press.is_valid(): await after_press.call()
		await settle_menu()
		return true
	check(false, "campaign menu offers " + title)
	return false

func check_journey_loading() -> void:
	var loading: ColorRect = campaign.journey_loading
	var labels: Array = loading.find_children("*", "Label", true, false) if is_instance_valid(loading) else []
	check(is_instance_valid(loading) and loading.is_visible_in_tree() and labels.size() == 1
		and labels[0].text == "Preparing your journey…" and campaign.session == null and campaign.world == null,
		label + " shows the loading message before creating the journey")
	await process_frame
	check(is_instance_valid(loading) and loading.is_visible_in_tree() and campaign.world == null,
		label + " gives the loading message a frame before mounting the world")

func start_campaign_setup(calling: String, seed: String) -> bool:
	if not await choose_campaign_button("New journey"): return false
	if not await choose_campaign_button(calling): return false
	if campaign.journey_seed != seed:
		var shown: String = "Random" if campaign.journey_seed.is_empty() else campaign.journey_seed
		if not await choose_campaign_button("World seed · " + shown): return false
		for digit in seed:
			if not await choose_campaign_button(digit): return false
	if not await choose_campaign_button("Begin journey", check_journey_loading): return false
	check(not is_instance_valid(campaign.journey_loading) and is_instance_valid(campaign.world),
		label + " clears the loading message after mounting the world")
	app = campaign.district
	return is_instance_valid(app)

func start_calling(calling: String, profile: int) -> bool:
	return await start_campaign_setup(calling, "%08X" % profile)

func check_initial_setup() -> void:
	await settle_menu()
	check(root.gui_get_focus_owner() == campaign.buttons[0] and campaign.buttons[0].text == "New journey",
		"a clean profile starts focused on New journey")
	if not await choose_campaign_button("New journey") or not await choose_campaign_button("Mage"): return
	if not await choose_campaign_button("World seed · Random") or not await choose_campaign_button("F"): return
	tap(KEY_ESCAPE)
	await settle_menu()
	check(campaign.journey_seed.is_empty() and campaign.journey_calling == "Mage",
		"leaving an unfinished seed edit keeps the calling and random seed")
	tap(KEY_ESCAPE)
	await settle_menu()
	check(campaign.session == null and campaign.chosen_calling == "Fighter"
		and campaign.chosen_seed.is_empty() and campaign.store.slots().is_empty(),
		"cancelling New journey leaves the default calling and save slots alone")

func check_lifecycle() -> void:
	var tick: int = app.session.data.tick
	campaign.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await frames(6)
	var checkpoint: RefCounted = campaign.store.load_session(campaign.slot)
	check(checkpoint != null and checkpoint.data.tick == tick and app.session.data.tick == tick,
		"the campaign writes one checkpoint and pauses the quest clock on suspend")
	campaign.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await frames(6)

func save_delivery_checkpoint(label_text: String) -> bool:
	return await choose_campaign_button(label_text)

func restore_delivery(slot: String, tick: int) -> bool:
	var saved: RefCounted = app.store.load_session(slot)
	check(saved != null and saved.data.campaign_space == "overland" and saved.data.tick == tick,
		label + " saves the active wagon leg to the streamed campaign slot")
	if saved == null or not await choose_campaign_button("Return to title"): return false
	if not await choose_campaign_button("Return Without Saving"): return false
	if not await choose_campaign_button("Load Game"): return false
	var entries: Array[Dictionary] = campaign.save_entries().filter(func(entry: Dictionary): return entry.slot == slot)
	if entries.is_empty() or not await choose_campaign_button(entries[0].label): return false
	app = campaign.district
	return is_instance_valid(app)

func check_opening_checkpoint() -> void:
	if not is_instance_valid(app) or app.modal != "chronicle": return
	var slot: String = campaign.slot
	var evidence: Dictionary = app.session.data.evidence.duplicate(true)
	var coin: int = app.session.data.coin
	var world: Node3D = campaign.world
	var traveller: CharacterBody3D = world.player
	var position := traveller.position
	if not await press_button("Return to the road"): return
	await frames(12)
	check(campaign.world == world and world.player == traveller and traveller.is_on_floor()
		and traveller.position.distance_to(position) < 0.3 and app.modal.is_empty(),
		label + " leaves the inn epilogue on the same campaign ground")

	campaign._pause_menu()
	var prior: int = campaign.save_entries().size()
	campaign.store.fail_write = true
	var selected := await choose_campaign_button("Save Game")
	campaign.store.fail_write = false
	if not selected: return
	check(campaign.world == world and campaign.save_entries().size() == prior,
		label + " a failed surface checkpoint keeps the current journey and previous saves")
	for checkpoint in 2:
		if not await choose_campaign_button("Save Game"): return
	var saved: RefCounted = campaign.store.load_session(slot)
	check(saved != null and saved.data.campaign_space == "overland" and saved.data.lantern and saved.data.armour == 5
		and saved.data.coin == coin and saved.data.district.state.evidence == evidence,
		label + " keeps the lantern, armour, money and receipt evidence in the same slot")
	if saved == null: return

	var entries: Array[Dictionary] = campaign.save_entries().filter(func(entry: Dictionary): return entry.slot == slot)
	var path: String = campaign.store.directory.path_join(slot).path_join(entries[0].id + ".json")
	var decayed := FileAccess.open(path, FileAccess.WRITE)
	if decayed == null:
		check(false, label + " can prepare the interrupted-write fixture")
		return
	decayed.store_string("interrupted write")
	decayed.close()
	campaign.load_journey(slot)
	await frames(20)
	app = campaign.district
	check(is_instance_valid(campaign.world) and campaign.world.player.is_on_floor() and is_instance_valid(app)
		and campaign.slot == slot and campaign.world.player.position.distance_to(position) < 1.0,
		label + " recovers the prior campaign checkpoint at the inn after a torn write")
	check(is_instance_valid(app) and app.session.data.coin == coin and app.session.data.lantern
		and app.session.data.get("completed", false) and app.session.data.evidence == evidence,
		label + " restores the receipt outcomes without repeating rewards")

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


func check_continue_recovery() -> void:
	var store: RefCounted = campaign.store
	var available: Array[Dictionary] = store.list_checkpoints()
	if available.is_empty(): return
	var older := available[0]
	var newer: RefCounted = store.load_session(older.slot)
	var notice := campaign.get("notification") as Label
	if newer == null or not store.save_checkpoint(newer, older.slot):
		check(false, "can write another checkpoint in the same journey")
		return
	var latest_path: String = store.directory.path_join(older.slot).path_join(store.last_checkpoint.id + ".json")
	for keep_header in [true, false]:
		if damage_checkpoint(latest_path, keep_header).is_empty(): return
		campaign._title()
		press_campaign_button("Continue")
		check(campaign.session != null and campaign.slot == older.slot
			and notice.text.contains("An earlier checkpoint was opened"),
			"Continue explains same-journey recovery with metadata preserved: %s" % keep_header)
		campaign._finish_exit(false)
	DirAccess.remove_absolute(latest_path)

	var newer_slot: String = store.new_slot()
	if newer == null or not store.save_checkpoint(newer, newer_slot):
		check(false, "can write a newer journey for the Continue recovery fixture")
		return
	var id: String = store.last_checkpoint.id
	var folder: String = store.directory.path_join(newer_slot)
	var file_path := folder.path_join(id + ".json")
	var saved := damage_checkpoint(file_path)
	if saved.is_empty(): return
	available = store.list_checkpoints()
	check(available[0].slot == newer_slot, "a damaged body still leaves the newest journey in the title list")
	campaign._title()
	press_campaign_button("Load Game")
	press_campaign_button(campaign.save_entries()[0].label)
	check(campaign.session == null and notice.text.contains("No complete checkpoint"),
		"Load Game reports damage on the selected checkpoint")
	campaign._title()
	press_campaign_button("Continue")
	check(campaign.session != null and campaign.slot == older.slot
		and notice.text.contains("An earlier journey was opened"),
		"Continue opens an older journey when the newest has no usable checkpoint")
	campaign._finish_exit(false)
	var future: Dictionary = JSON.parse_string(saved)
	var payload: Dictionary = JSON.parse_string(future.payload)
	payload.schema = Campaign.CampaignSession.SCHEMA + 1
	var encoded := JSON.stringify(payload)
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	if file == null:
		check(false, "can write the incompatible checkpoint fixture")
		return
	file.store_string(saved.get_slice("\n", 0) + "\n"
		+ JSON.stringify({"payload": encoded, "sha256": encoded.sha256_text()}).substr(1))
	file.close()
	press_campaign_button("Continue")
	check(campaign.session == null and notice.text.contains("unsupported schema"),
		"Continue reports a newer incompatible journey")
	DirAccess.remove_absolute(file_path)
	DirAccess.remove_absolute(folder)
	campaign._title()


func damage_checkpoint(path: String, keep_header: bool = true) -> String:
	var saved := FileAccess.get_file_as_string(path)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null or saved.is_empty():
		check(false, "can simulate an interrupted checkpoint")
		return ""
	var header := saved.get_slice("\n", 0) + "\n" if keep_header else ""
	file.store_string(header + "interrupted checkpoint")
	file.close()
	return saved


func run() -> void:
	campaign = ReplayCampaign.new()
	root.add_child(campaign)
	Engine.max_fps = 0
	var path := OS.get_cache_dir().path_join("embervale-primary-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(path)
	campaign._title()
	await check_initial_setup()
	await check_overland_save_history()
	check_continue_recovery()
	for profile in [0, 1]:
		await run_calling("Fighter" if profile == 0 else "Mage", profile)
		release_all()
		await check_opening_checkpoint()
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
