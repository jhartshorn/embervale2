extends "res://tests/hush_rescue_suite.gd"

const Warden = preload("res://src/combat/bell_warden.gd")
const Sluice = preload("res://src/world/fane_sluice.gd")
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
	district.data.mechanism = true
	if far_side: district.hush_action("read_mark")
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
	var marker: Dictionary = app.main_quest_marker()
	check(marker.get("id") == "fane_sluice_release" and not app.world.crossings.archive.get_meta("open"),
		"a flooded archive position points to the accessible release")
	if not await use_target("hush_sluice_release", Vector2(0, 1.4)): return
	check(app.world.crossings.archive.get_meta("open") and app.main_quest_marker().get("id") in ["fane_prep", "fane_warden"],
		"using the marked release reopens the gate and resumes the Warden approach")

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
	var sluice: Node3D = app.world.hush_world.sluice
	check(not warden.readout.visible and not warden.seal.visible and sluice.water.visible
		and app.world.hush_world.find_children("*", "Label3D", true, false).is_empty(),
		label + " the flooded chamber has no floating site names or idle combat callouts")
	check(not app.world.crossings.archive.get_meta("open"), label + " flooded archive shuts even with original receipt mechanism already active")
	if not await focus_target("hush_mark", Vector2(0, 2.2)): return false
	tap(KEY_V)
	await settle_menu()
	if not await use_target("hush_sluice", Vector2(2.35, 0)): return false
	await frames(10)
	check(Sluice.drained(app.session.data) and app.world.crossings.archive.get_meta("open")
		and not sluice.water.visible and not is_zero_approx(sluice.wheel.rotation.z),
		label + " marked drain opens the physical archive route")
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
	check(app.session.data.death_serial == before_defeat + 1 and app.session.data.hp == 12 and Sluice.drained(app.session.data)
		and app.world.player.position.z > -41.0 and ready_pose[2] > -41.0,
		label + " a real Warden defeat respawns on the landing and preserves the drained route")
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
	check(lived and is_instance_valid(warden) and warden.hp == 0 and warden.seal.collision_layer == 8
		and warden.seal.get_node("RevealedSurveyMarks").is_visible_in_tree() and not warden.readout.visible,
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
		campaign.store.fail_write = false
		if not await use_target("hush_warden_seal", Vector2(0, 2.25)): return false
		await frames(10)
	check(app.session.data.hush.fane_trial.warden_defeated and app.session.data.max_hearts == 4,
		label + " commits victory and a single permanent heart together")
	if not await follow_route([Vector2(0,-55.7), Vector2(-3.4,-56.3)]): return false
	if not await use_target("hush_upgrade", Vector2(0, 2.25)): return false
	check(app.session.data.hush.capability == "hush", label + " fits the lantern’s second lens behind the arena")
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
	app.session.hush_action("read_mark")
	app.session.hush_action("drain_sluice")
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
