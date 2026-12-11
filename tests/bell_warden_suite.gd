extends "res://tests/hush_rescue_suite.gd"

const Warden = preload("res://src/combat/bell_warden.gd")
const CampaignSession = preload("res://src/game/campaign_session.gd")

func stage_trial(profile: int, calling: String, far_side: bool = false) -> void:
	campaign.slot = "bell_warden_%d" % profile
	campaign.session = CampaignSession.new("%08X" % profile, calling, CampaignSession.PRIMARY_GEOGRAPHY)
	var district: RefCounted = campaign.store.restore_district(campaign.session)
	district.data.dawn_quest = true
	district.data.kills[district.DAWN_RAIDER] = true
	district.hush_action("dawn_rift")
	Festival.act(district.data.festival, "halia", district.data.authority)
	Festival.act(district.data.festival, Festival.WITHDRAW, district.data.authority)
	district.data.space = "dungeon"
	district.data.position = [1.0, 0.15, -44.4] if far_side else [0.0, 0.15, -19.0]
	district.data.lantern = true
	if far_side:
		district.data.mechanism = true
		district.hush_action("read_mark")
	else:
		district.data.kills[HushRescue.GALLERY_WRAITH] = true
	district.data.kills["fane/skirmisher"] = true
	campaign.session.capture_district(district)
	campaign.session.data.campaign_space = "district"
	campaign._resume_journey()
	app = campaign.district
	for step in 90:
		if app.world.spawn_checked and app.world.player.is_on_floor() and app.playing(): break
		await physics_frame
	await settle_menu()

func check_far_side_release() -> void:
	await stage_trial(0, "Fighter", true)
	if not check_playable("dungeon", "restores a position on the flooded gate’s far side"): return
	check(app.world.crossings.archive.get_meta("open") and app.main_quest_marker().get("id") in ["fane_prep", "fane_warden"],
		"old far-side checkpoints reopen the gate without seeking a release")
	check(not is_instance_valid(app.world.fane_wraith), "a prior gate crossing never adds another guard")
	if not await go_to(0, -39.5): return
	check(app.world.player.position.z > -41, "the restored gateway is physically passable")

func check_gallery_prompts() -> void:
	await stage_trial(0, "Fighter")
	app.session.data.lantern = false
	app.world.player.global_position = Vector3(0, 0.15, -15.5)
	await frames(6)
	await face(Vector2.DOWN)
	await frames(3)
	check(app.quest_guide._detail == "Face the marked target" and not app.quest_guide._heading.begins_with(app.router.hint("interact")),
		"the lantern key waits for the player to face the pedestal")
	if not await focus_target("lantern"): return
	await frames(3)
	check(app.quest_guide.marker_id == "room/lantern" and app.quest_guide._heading.begins_with(app.router.hint("interact"))
		and app.shortcut_label.text.contains("Pack"), "the map keeps the room target and the HUD shows only one lantern prompt")

func check_early_victory() -> void:
	await stage_trial(2, "Mage")
	app.session.data.festival = {}
	app.world.player.global_position = Vector3(0, 0.15, -50.25)
	app.world.player.velocity = Vector3.ZERO
	await frames(6)
	app.world.bell_warden.hit(Warden.MAX_HP)
	await frames(15)
	check(HushRescue.trial_won(app.session.data.hush) and app.session.data.max_hearts == 4
		and app.session.data.hush.capability == "survey" and app.main_quest_marker().get("id") == "archive_stair",
		"an early Warden win earns the heart and marks the near exit while the market is pending")
	var saved: RefCounted = campaign.store.restore_district(campaign.session)
	check(HushRescue.trial_won(saved.data.hush) and saved.data.hush.capability == "survey",
		"the early victory checkpoint restores before the market")
	if not await use_target("archive_stair"): return
	await frames(30)
	if not check_playable("surface", "leaves the Fane before the market"): return
	app._festival_act("halia")
	campaign.store.fail_write = true
	app._festival_act(Festival.WITHDRAW)
	check(not Festival.finished(app.session.data.festival) and app.session.data.hush.capability == "survey",
		"a failed market save rolls back lighting the lens")
	campaign.store.fail_write = false
	app._festival_act(Festival.WITHDRAW)
	check(app.session.data.hush.capability == "hush" and app.session.data.max_hearts == 4,
		"resolving the market lights the earned lens without awarding a second heart")
	# Reconstruct an old win that still expected a visit to the lens bench.
	saved = campaign.store.restore_district(campaign.session)
	saved.data.hush.capability = "survey"
	saved.enable_hush()
	check(saved.data.hush.capability == "hush" and saved.data.max_hearts == 4,
		"a pre-gallery victory between the boss and the bench keeps the lens")

func check_save_recovery(mode: String) -> void:
	await stage_trial(0, "Fighter")
	app.world.player.global_position = Vector3(0, 0.15, -50.25)
	app.world.player.velocity = Vector3.ZERO
	await frames(6)
	campaign.store.fail_write = true
	app.world.bell_warden.hit(Warden.MAX_HP)
	await frames(15)
	check(app._uncommitted_victory(), mode + " starts with a fallen Warden and unsaved rewards")
	var slot: String = campaign.slot
	campaign.store.fail_write = false
	if mode == "Suspend":
		app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		app.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	else:
		tap(KEY_ESCAPE)
		if mode == "Save and Return" and not await press_button("Return to title"): return
		if not await press_button(mode): return
	var saved: RefCounted = campaign.store.load_session(slot)
	var expected := "auto" if mode == "Suspend" else "manual"
	check(saved != null and campaign.store.last_checkpoint.get("kind") == expected
		and HushRescue.trial_won(saved.data.district.state.hush)
		and saved.data.district.state.hush.capability == "hush" and saved.data.max_hearts == 4,
		mode + " retries the victory and records the heart and lens on disk")

func wait_phase(phase: String, limit: int = 220) -> bool:
	for frame in limit:
		if app.world.bell_warden.phase == phase: return true
		await physics_frame
	return false

func test_trial(profile: int, calling: String) -> bool:
	label = calling + " · " + "%08X" % profile
	await stage_trial(profile, calling)
	if not check_playable("dungeon", "stages at the shallow Fane chamber"): return false
	var warden: CharacterBody3D = app.world.bell_warden
	check(is_instance_valid(warden) and warden.hp == Warden.MAX_HP and warden in app.world.enemies,
		label + " builds a targetable Bell Warden only for the new trial")
	if not is_instance_valid(warden): return false
	check(not warden.readout.visible and not warden.seal.visible
		and app.world.hush_world.find_children("*", "Label3D", true, false).is_empty(),
		label + " the approach has no floating site names or idle combat callouts")
	for retired in ["hush_mark", "hush_sluice", "mechanism", "hush_upgrade", "shortcut"]:
		check(target_area(retired) == null, label + " removes obsolete interaction " + retired)
	check(app.world.crossings.archive.get_meta("open") and not app.session.data.hush.evidence.has("read_mark"),
		label + " two guard defeats open the physical archive route without puzzle interactions")
	if not await follow_route([Vector2(0, -19), Vector2(0, -34), Vector2(0.6, -39.1)]): return false
	app.session.data.hp = 7
	if not await use_target("hush_fane_prep", Vector2(-2.3, 0)): return false
	if not await press_button("Rest and save at the landing"): return false
	check(app.session.data.hp == 12 and app.session.data.last_safe_space == "dungeon",
		label + " prepares and checkpoints on the landing using normal interaction")
	var ready_pose: Array = app.session.data.last_safe_position.duplicate()
	if not await follow_route([Vector2(0, -40), Vector2(0, -49.75)]): return false
	check(await wait_phase("windup"), label + " reaches the arena through the open gate and sees a windup")
	if warden.phase != "windup": return false
	check(warden.warning_ring.visible and not warden.warning_lane.visible
		and warden.readout.is_visible_in_tree() and warden.readout.text.contains("LEAVE THE RING")
		and warden.readout.no_depth_test and warden.readout.layers == Warden.InteractionCue.SCENE_LAYER,
		label + " starting strike shows the ring and a warning only in the player view")
	var phase_time: float = warden.phase_time
	var pose_time: float = warden.animator.current_animation_position
	check(warden.animator.current_animation == "Strike",
		label + " plays the distinct animated bell strike during its ring tell")
	var hp_before: int = app.session.data.hp
	tap(KEY_ESCAPE)
	await settle_menu()
	await frames(22)
	check(app.modal == "pause" and warden.phase_time == phase_time and app.session.data.hp == hp_before
		and is_equal_approx(warden.animator.current_animation_position, pose_time),
		label + " pauses the warning, animation and combat damage in the menu")
	await cancel_menu()
	key(KEY_D, true)
	await frames(45)
	key(KEY_D, false)
	await frames(32)
	check(app.session.data.hp == hp_before, label + " steps off the marked stone before impact")
	if not await follow_route([Vector2(0, -49.6), Vector2(0, -52.55 if calling == "Fighter" else -50.0)]): return false
	await face(Vector2.UP)
	tap(KEY_Q)
	await frames(40)
	check(warden.hp < Warden.MAX_HP, label + " starter combat attacks damage the Warden")
	if not await follow_route([Vector2(0,-46.0), Vector2(0,-42.2), Vector2(2.0,-39.1)]): return false
	check(warden.hp == Warden.MAX_HP and warden.phase == "idle", label + " disengages and resets the Warden on retreat")
	if not await use_target("hush_fane_prep", Vector2(-2.3, 0)): return false
	if not await press_button("Rest and save at the landing"): return false
	ready_pose = app.session.data.fane_checkpoint.duplicate()
	var before_defeat: int = app.session.data.death_serial
	app.session.data.hp = 1
	if not await follow_route([Vector2(0,-40), Vector2(0,-47.65)]): return false
	await frames(180)
	check(app.session.data.death_serial == before_defeat + 1 and app.session.data.hp == 12 and HushRescue.archive_open(app.session.data)
		and app.world.player.position.z > -41.0 and ready_pose[2] > -41.0,
		label + " a real Warden defeat respawns on the landing and keeps the gallery route open")
	warden = app.world.bell_warden
	if not is_instance_valid(warden): return false

	if not await follow_route([Vector2(0,-40), Vector2(0,-52.55 if calling == "Fighter" else -49.90)]): return false
	await face(Vector2.UP)
	campaign.store.fail_write = profile == 0
	var saw_toll := false
	var lived := true
	var attack_serial: int = app.session.data.attack_serial
	for attempt in 10:
		if warden.hp <= 0: break
		tap(KEY_Q)
		for frame in 53:
			await physics_frame
			if not is_instance_valid(warden) or app.session.data.death_serial != before_defeat + 1:
				lived = false
				break
			if warden.warning_lane.visible and warden.readout.visible and warden.readout.text.contains("TOLL"):
				saw_toll = warden.animator.current_animation == "Toll"
		if not lived: break
	check(lived and is_instance_valid(warden) and warden.hp == 0 and not warden.readout.visible,
		label + " defeats the Warden with starter gear and three hearts")
	if not lived or not is_instance_valid(warden) or warden.hp > 0:
		printerr("Warden attempt: hero hp=", app.session.data.hp, " attacks=", app.session.data.attack_serial - attack_serial,
			" modal=", app.modal, " pose=", app.world.player.position,
			" boss hp=", warden.hp if is_instance_valid(warden) else "retired")
		campaign.store.fail_write = false
		return false
	check(saw_toll, label + " encounters the cracked bell’s different floor warning")
	if campaign.store.fail_write:
		check(not app.session.data.hush.fane_trial.warden_defeated and app.session.data.max_hearts == 3,
			label + " failed victory write rolls back both trial fact and permanent heart")
		check(app.session.data.hush.capability == "survey" and app.main_quest_marker().get("id") == "hush_warden_seal",
			label + " the lens rolls back too and the guide points to the retry")
		check(warden.seal.collision_layer == 8 and warden.seal.get_node("RevealedSurveyMarks").is_visible_in_tree(),
			"the retry seal is visible and active while the save is pending")
		var tried_exit := await use_target("archive_stair")
		campaign.store.fail_write = false
		if not tried_exit: return false
		check(app.session.data.space == "dungeon" and app.main_quest_marker().get("id") == "hush_warden_seal",
			"taking the exit cannot discard the unrecorded victory")
		if not await go_to(0, -56): return false
		if not await focus_target("hush_warden_seal"): return false
		await frames(3)
		check(app.quest_guide._heading.begins_with(app.router.hint("interact")) and app.quest_guide._detail != "Face the marked target",
			"facing the retry seal shows the current interaction binding")
		tap(KEY_E)
		await frames(10)
	check(not warden.seal.visible and warden.seal.collision_layer == 0,
		"the retry seal and prompt disappear when the victory is safe")
	check(app.session.data.hush.fane_trial.warden_defeated and app.session.data.max_hearts == 4,
		label + " commits victory and a single permanent heart together")
	check(app.session.data.hush.capability == "hush" and app.main_quest_marker().get("id") == "archive_stair",
		label + " the Warden awards the lens and marks the north stair")
	var slot: String = campaign.slot
	campaign.load_journey(slot)
	await frames(18)
	app = campaign.district
	var reloaded: bool = is_instance_valid(app) and not is_instance_valid(app.world.bell_warden) \
		and app.session.data.max_hearts == 4 and app.session.data.hush.capability == "hush"
	check(reloaded,
		label + " reload keeps the upgraded lens and single heart and does not respawn the guardian")
	if not reloaded: return false
	var landing := Vector3(ready_pose[0], ready_pose[1], ready_pose[2])
	check(app.world.player.position.distance_to(landing) > 10.0
		and app.session.local_respawn_position().distance_to(landing) < 0.03,
		label + " reload keeps the travelled pose and archive landing checkpoint separately")
	var traveller: CharacterBody3D = app.world.player
	traveller.receive_damage(80, traveller.global_position + Vector3.FORWARD)
	await frames(18)
	check(app.world.player.is_on_floor() and app.world.player.position.distance_to(landing) < 0.3,
		label + " a defeat after reloading still returns to the archive landing")
	return true

func capture_warden(suffix: String) -> void:
	await RenderingServer.frame_post_draw
	var file := ProjectSettings.globalize_path("res://build/bell-warden-" + suffix + ".png")
	root.get_texture().get_image().save_png(file)

# Render the two warning shapes at the ordinary camera zoom. This fixture
# stages an arena pose to review readability independently of the input replay.
func capture_warnings() -> void:
	await stage_trial(0, "Fighter")
	app.world.player.global_position = Vector3(0, 0.15, -50.25)
	app.world.player.velocity = Vector3.ZERO
	var warden: CharacterBody3D = app.world.bell_warden
	check(await wait_phase("windup") and warden.warning_ring.visible, "native capture sees the strike warning")
	await capture_warden("strike")
	warden.hit(Warden.MAX_HP / 2)
	check(warden.warning_lane.visible, "native capture sees the cracked toll warning")
	await capture_warden("toll")

func run() -> void:
	campaign = HushCampaign.new()
	root.add_child(campaign)
	Engine.max_fps = 0 if DisplayServer.get_name() == "headless" else 60
	var directory := OS.get_cache_dir().path_join("embervale-warden-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(directory)
	if "--warden-capture" in OS.get_cmdline_user_args():
		await capture_warnings()
	else:
		for profile in [0, 1]:
			check(await test_trial(profile, "Fighter" if profile == 0 else "Mage"), label + " completes the focused Warden route")
			release_all()
			if is_instance_valid(campaign.district): campaign.return_from_district(campaign.district)
			await frames(2)
		await check_gallery_prompts()
		if is_instance_valid(campaign.district): campaign.return_from_district(campaign.district)
		await frames(2)
		for mode in ["Save Game", "Save and Return", "Suspend"]:
			await check_save_recovery(mode)
			if is_instance_valid(campaign.district): campaign.return_from_district(campaign.district)
			await frames(2)
		await check_early_victory()
		if is_instance_valid(campaign.district): campaign.return_from_district(campaign.district)
		await frames(2)
		await check_far_side_release()
	for slot in campaign.store.slots():
		var folder := directory.path_join(slot)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(directory)
	campaign.queue_free()
	await process_frame
	print("BELL_WARDEN_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
