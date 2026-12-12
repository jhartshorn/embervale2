extends "res://tests/combat_suite.gd"
## Exercise legacy save compatibility and streamed districts through private
## setup hooks. The player-facing title only offers Story and Survival modes.

const Campaign = preload("res://src/app/campaign_app.gd")
const CampaignStore = preload("res://src/save/campaign_store.gd")
const TITLE_ACTIONS := ["Story Mode", "Survival Mode", "Settings", "Quit Game"]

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

func choose_checkpoint(entry: Dictionary, in_district := false) -> bool:
	if not await choose_campaign_entry("journey_slot", entry.slot, in_district): return false
	var rows: Array[Button] = app.menu_buttons if in_district else campaign.buttons
	if not rows.any(func(button: Button) -> bool: return button.get_meta("checkpoint_id", "") == entry.id):
		var choose: Callable = press_button if in_district else choose_campaign_button
		for button in rows:
			if button.text.begins_with("Show earlier autosaves"):
				if not await choose.call(button.text): return false
				break
	return await choose_campaign_entry("checkpoint_id", entry.id, in_district)


func choose_campaign_entry(key: String, id: String, in_district := false) -> bool:
	var rows: Array[Button] = app.menu_buttons if in_district else campaign.buttons
	for button in rows:
		if button.get_meta(key, "") != id: continue
		if in_district: return await press_button(button.text)
		return await choose_campaign_button(button.text)
	check(false, "campaign menu offers the selected %s %s" % [key, id])
	return false


func settle_checkpoint_load() -> void:
	for frame in 60:
		if not campaign.checkpoint_loading: break
		await physics_frame
	await settle_menu()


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
	campaign._new_journey()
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
	check(root.gui_get_focus_owner() == campaign.buttons[0] and campaign.buttons[0].text == "Story Mode",
		"a clean profile starts focused on Story Mode")
	campaign._new_journey()
	if not await choose_campaign_button("Mage"): return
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
	campaign._load_menu()
	var entries: Array[Dictionary] = campaign.save_entries().filter(func(entry: Dictionary): return entry.slot == slot)
	if entries.is_empty() or not await choose_checkpoint(entries[0]): return false
	await settle_checkpoint_load()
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
	campaign._continue_journey()
	await settle_checkpoint_load()
	check(campaign.session != null and campaign.session.data.coin == 99, "Continue restores the latest checkpoint")
	await frames(20)
	campaign._pause_menu()
	press_campaign_button("Load Game")
	if not await choose_checkpoint(initial): return
	check(campaign.modal == "Load this checkpoint?" and campaign.session.data.coin == 99,
		"selecting history from pause warns before replacing the live journey")
	if not await choose_campaign_button("Load checkpoint"): return
	await settle_checkpoint_load()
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
		campaign._continue_journey()
		await settle_checkpoint_load()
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
	campaign._load_menu()
	if not await choose_checkpoint(campaign.save_entries()[0]): return
	check(campaign.session == null and notice.text.contains("No complete checkpoint"),
		"Load Game reports damage on the selected checkpoint")
	campaign._title()
	campaign._continue_journey()
	await settle_checkpoint_load()
	check(campaign.session != null and campaign.slot == older.slot
		and notice.text.contains("A different journey was opened"),
		"Continue opens an older journey when the newest has no usable checkpoint")
	campaign._finish_exit(false)
	damage_checkpoint(file_path, false)
	campaign._title()
	campaign._continue_journey()
	await settle_checkpoint_load()
	check(campaign.session != null and campaign.slot == older.slot
		and notice.text.contains("Some other saved journeys could not be read"),
		"Continue discloses a separately unreadable journey without inferring order")
	campaign._finish_exit(false)
	var unreadable_only := CampaignStore.new(folder.path_join("unreadable_only"))
	var unreadable_slot := unreadable_only.directory.path_join("damaged")
	DirAccess.make_dir_recursive_absolute(unreadable_slot)
	var unreadable_path := unreadable_slot.path_join(id + ".json")
	var unreadable := FileAccess.open(unreadable_path, FileAccess.WRITE)
	unreadable.store_string("interrupted checkpoint")
	unreadable.close()
	campaign.store = unreadable_only
	campaign._title()
	check(campaign.buttons.map(func(button: Button): return button.text) == TITLE_ACTIONS,
		"damaged legacy saves do not expose a legacy recovery menu on the title")
	campaign._load_menu()
	check(campaign.panel.find_children("*", "Label", true, false).any(
		func(row: Label) -> bool: return row.text.contains("Checkpoints could not be read")),
		"the legacy load menu shows an unreadable journey without discarding its checkpoint")
	check(FileAccess.get_file_as_string(unreadable_path) == "interrupted checkpoint", "read-only recovery leaves damaged contents untouched")
	campaign.store = store
	DirAccess.remove_absolute(unreadable_path)
	DirAccess.remove_absolute(unreadable_slot)
	DirAccess.remove_absolute(unreadable_only.directory)
	campaign._title()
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
	campaign._title()
	campaign._continue_journey()
	check(campaign.session == null and notice.text.contains("unsupported schema"),
		"Continue reports a newer incompatible journey")
	DirAccess.remove_absolute(file_path)
	DirAccess.remove_absolute(folder)
	campaign._title()


func check_large_save_library() -> void:
	var original_store: RefCounted = campaign.store
	var path: String = original_store.directory + "-long-history"
	var history := CampaignStore.new(path)
	var snapshot := Campaign.CampaignSession.new("00000000", "Fighter", Campaign.CampaignSession.PRIMARY_GEOGRAPHY)
	check(history.save_checkpoint(snapshot, "first", "manual"), "an older manual save can share the initially recorded history")
	var manual: Dictionary = history.last_checkpoint.duplicate()
	for index in 59:
		snapshot.data.coin = 100 + index
		if not history.save_checkpoint(snapshot, "first"):
			check(false, "can write a 60-checkpoint journey: " + history.error)
			break
	check(history.save_checkpoint(snapshot, "second", "manual"), "a second journey can share the same calling and seed")
	campaign.store = history
	campaign._title()
	check(campaign.buttons.map(func(button: Button): return button.text) == TITLE_ACTIONS,
		"legacy journeys do not add Continue or Load Game to the title")
	if await choose_campaign_button("Story Mode"):
		check(campaign.buttons.map(func(button: Button): return button.text) == ["New journey · Fighter", "New journey · Mage"],
			"legacy saves stay out of the Story Mode library")
		tap(KEY_ESCAPE)
		await settle_menu()
		check(campaign.modal == "Embervale 2" and root.gui_get_focus_owner() == campaign.buttons[0],
			"leaving Story Mode restores title focus")
	campaign._load_menu()
	check(campaign.buttons.size() == 2, "large history opens as two distinct journeys")
	if await choose_campaign_entry("journey_slot", "first"):
		check(campaign.buttons.size() == 3 and campaign.buttons[1].get_meta("checkpoint_id", "") == manual.id,
			"the oldest manual save is directly available with the latest autosave")
		if await choose_campaign_button("Show earlier autosaves (58)"):
			check(campaign.buttons.size() == 61, "the expanded history exposes every immutable checkpoint")
	campaign.store = original_store
	campaign._title()
	for id in ["first", "second"]:
		var folder := path.path_join(id)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(path)


func check_checkpoint_landing() -> void:
	var store: RefCounted = campaign.store
	campaign._begin()
	await frames(24)
	var source_session: RefCounted = campaign.session
	var source_world: Node3D = campaign.world
	var source_player: CharacterBody3D = source_world.player
	var source_slot: String = campaign.slot
	var source_position := source_player.global_position
	var source_tick: int = source_session.data.tick
	var source_saves: int = store.list_checkpoints().filter(func(entry: Dictionary) -> bool: return entry.slot == source_slot).size()
	source_session.data.coin = 913
	var candidate_id: String = store.new_slot()
	var candidate := Campaign.CampaignSession.new("00000001", "Mage", Campaign.CampaignSession.PRIMARY_GEOGRAPHY)
	check(store.save_checkpoint(candidate, candidate_id, "manual"), "candidate has a valid manual checkpoint before a landing rejection")
	var entry: Dictionary = store.last_checkpoint.duplicate()
	campaign._pause_menu()
	press_campaign_button("Load Game")
	if not await choose_checkpoint(entry): return
	if not await choose_campaign_button("Cancel"): return
	var focused := root.gui_get_focus_owner()
	check(campaign.world == source_world and source_session.data.coin == 913
		and focused != null and focused.get_meta("checkpoint_id", "") == entry.id,
		"cancelling a checkpoint confirmation retains unsaved progress and the chosen row")
	if not await choose_campaign_entry("checkpoint_id", entry.id): return
	if not press_campaign_button("Load checkpoint"): return
	await reject_checkpoint_landing(source_world)
	await settle_checkpoint_load()
	check(campaign.world == source_world and campaign.world.player == source_player and campaign.slot == source_slot
		and campaign.session == source_session and campaign.session.data.coin == 913 and campaign.session.data.tick == source_tick
		and source_player.global_position.is_equal_approx(source_position) and paused,
		"rejected pause load restores the identical world, pose, clock and unsaved session")
	check(store.list_checkpoints().filter(func(record: Dictionary) -> bool: return record.slot == source_slot).size() == source_saves,
		"a rejected landing does not publish a new checkpoint for the old journey")
	var notice := campaign.get("notification") as Label
	check(campaign.modal == "Load this checkpoint?" and notice.text.contains("Could not find solid ground"),
		"a rejected pause load keeps a usable menu with a recovery explanation")
	if not await choose_campaign_button("Cancel"): return
	tap(KEY_ESCAPE)
	await settle_menu()
	tap(KEY_ESCAPE)
	await settle_menu()
	if not await choose_campaign_button("Resume"): return
	await frames(8)
	check(campaign.world == source_world and campaign.session.data.tick > source_tick,
		"the original unsaved world resumes after rejecting a checkpoint")
	await check_checkpoint_interruption(entry)
	campaign._finish_exit(false)
	campaign._continue_journey()
	await reject_checkpoint_landing(null)
	await settle_checkpoint_load()
	check(campaign.session == null and campaign.world == null and campaign.modal == "Embervale 2"
		and notice.text.contains("Could not find solid ground"), "rejected Continue restores a usable title and recovery explanation")
	campaign._load_menu()
	check(await choose_campaign_entry("journey_slot", source_slot), "another legacy journey can open after a rejected landing")
	campaign._title()


func check_checkpoint_interruption(entry: Dictionary) -> void:
	campaign._pause_menu()
	var source_world: Node3D = campaign.world
	var source_session: RefCounted = campaign.session
	var source_tick: int = source_session.data.tick
	var source_slot: String = campaign.slot
	var checkpoints: Array[Dictionary] = campaign.store.list_checkpoints()
	if not press_campaign_button("Load Game") or not await choose_checkpoint(entry): return
	if not press_campaign_button("Load checkpoint"): return
	campaign.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await settle_checkpoint_load()
	var notice := campaign.get("notification") as Label
	check(campaign.world == source_world and campaign.session == source_session and campaign.slot == source_slot
		and campaign.system_paused and paused and campaign.checkpoint_source.is_empty()
		and notice.text.contains("Loading was interrupted"),
		"suspending during the loading overlay keeps the live world and explains the interruption")
	check(campaign.store.list_checkpoints() == checkpoints, "an interrupted load does not autosave either journey")
	campaign.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	if not press_campaign_button("Load checkpoint"): return
	var destination := await staged_checkpoint_world(source_world)
	if destination == null: return
	campaign.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await settle_checkpoint_load()
	check(campaign.modal == "Quit Game" and campaign.world == source_world and campaign.session == source_session
		and source_session.data.tick == source_tick and source_session.data.coin == 913 and paused,
		"closing during staged landing restores the original unsaved journey before asking to quit")
	check(not is_instance_valid(destination) and campaign.checkpoint_source.is_empty()
		and campaign.store.list_checkpoints() == checkpoints,
		"closing the staged load frees the candidate and preserves checkpoint history")
	if not await choose_campaign_button("Cancel"): return
	if not press_campaign_button("Load Game") or not await choose_checkpoint(entry): return
	if not press_campaign_button("Load checkpoint"): return
	await settle_checkpoint_load()
	await frames(8)
	check(campaign.slot == entry.slot and campaign.session != source_session
		and not is_instance_valid(source_world) and campaign.world.spawn_checked and campaign.world.player.is_on_floor(),
		"the same checkpoint can land successfully after an interrupted load and releases the previous world")


func reject_checkpoint_landing(source_world: Node3D) -> void:
	var destination := await staged_checkpoint_world(source_world)
	if destination != null: destination.spawn_failed = true


func staged_checkpoint_world(source_world: Node3D) -> Node3D:
	for frame in 30:
		if campaign.checkpoint_loading and is_instance_valid(campaign.world) and campaign.world != source_world:
			return campaign.world
		await process_frame
	check(false, "the fixture can reach the staged candidate before publishing it")
	return null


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
	campaign.authored_store = Campaign.AuthoredStore.new(path + "-story")
	campaign._title()
	await check_initial_setup()
	await check_overland_save_history()
	await check_continue_recovery()
	await check_large_save_library()
	await check_checkpoint_landing()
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
