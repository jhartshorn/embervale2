extends "res://tests/primary_campaign_suite.gd"

const Landscape = preload("res://src/world/district_landscape.gd")
const CORRIDOR_X = -106.0
const INLAND_Z = 173.0
const OUTSIDE_Z = 222.0
const CROSSING_TIMEOUT = 1350

class CrossingStore extends ReplayStore:
	var block_target := ""
	var blocked_writes := 0

	func save_session(value: RefCounted, slot: String) -> bool:
		if value.data.get("campaign_space", "") == block_target:
			blocked_writes += 1
			error = "Injected surface handoff write failure."
			return false
		return super.save_session(value, slot)

var crossings: Array[Dictionary] = []
var native_sample := false


func owner() -> String:
	if is_instance_valid(campaign.district): return "district"
	if is_instance_valid(campaign.world): return "overland"
	return ""


func active_world() -> Node3D:
	if is_instance_valid(campaign.district): return campaign.district.world
	return campaign.world


func player() -> CharacterBody3D:
	var world := active_world()
	return world.player if is_instance_valid(world) else null


func landscape_position() -> Vector3:
	var world := active_world()
	if not is_instance_valid(world) or not is_instance_valid(world.player): return Vector3.INF
	var local: Vector3 = world.player.position
	if owner() == "district": return local
	return Vector3(world.terrain._global_x(local.x) - Landscape.OFFSET.x, local.y,
		world.terrain._global_z(local.z) - Landscape.OFFSET.y)


func ready_on(side: String) -> bool:
	var world := active_world()
	return owner() == side and is_instance_valid(world) and world.spawn_checked \
		and is_instance_valid(world.player) and world.player.is_on_floor()


func wait_on(side: String, limit: int = 180) -> bool:
	for frame in limit:
		if ready_on(side): return true
		await physics_frame
	return false


func walk_to(point: Vector2, limit: int = CROSSING_TIMEOUT) -> Dictionary:
	var last := landscape_position()
	var widest_step := 0.0
	var worst_vertical_step := 0.0
	var in_motion_unavailable := 0
	var longest_unavailable := 0
	var in_motion_airborne := 0
	var longest_airborne := 0
	var held_transition := false
	var previous_owner := owner()
	var transitions := 0
	var previous_tick := int(active_world().session.data.tick)
	var clock_preserved := true
	var last_frame_usec := Time.get_ticks_usec()
	var handoff_ms := 0.0
	for frame in limit:
		var now := Time.get_ticks_usec()
		var here := landscape_position()
		var world := active_world()
		if not is_instance_valid(world) or not world.spawn_checked:
			in_motion_unavailable += 1
			longest_unavailable = maxi(longest_unavailable, in_motion_unavailable)
		else:
			in_motion_unavailable = 0
		if not ready_on(owner()):
			in_motion_airborne += 1
			longest_airborne = maxi(longest_airborne, in_motion_airborne)
		else:
			in_motion_airborne = 0
		if here != Vector3.INF:
			var tick := int(active_world().session.data.tick)
			if last != Vector3.INF:
				widest_step = maxf(widest_step, Vector2(here.x - last.x, here.z - last.z).length())
				worst_vertical_step = maxf(worst_vertical_step, absf(here.y - last.y))
			last = here
			var side := owner()
			if not side.is_empty() and side != previous_owner:
				transitions += 1
				handoff_ms = maxf(handoff_ms, (now - last_frame_usec) / 1000.0)
				held_transition = [KEY_W, KEY_A, KEY_S, KEY_D].any(
					func(code: Key) -> bool: return keys.get(code, false))
				clock_preserved = clock_preserved and tick >= previous_tick and tick <= previous_tick + 2
				previous_owner = side
			previous_tick = tick
			var offset := point - Vector2(here.x, here.z)
			if offset.length() <= 0.45:
				release_all()
				return {"arrived": true, "gap": widest_step, "vertical": worst_vertical_step,
					"held_transition": held_transition, "transitions": transitions,
					"unavailable": longest_unavailable, "airborne": longest_airborne,
					"handoff_ms": handoff_ms, "clock_preserved": clock_preserved}
			key(KEY_A, offset.x < -0.28)
			key(KEY_D, offset.x > 0.28)
			key(KEY_W, offset.y < -0.28)
			key(KEY_S, offset.y > 0.28)
		last_frame_usec = now
		await physics_frame
	release_all()
	return {"arrived": false, "gap": widest_step, "vertical": worst_vertical_step,
		"held_transition": held_transition, "transitions": transitions,
		"unavailable": longest_unavailable, "airborne": longest_airborne,
		"handoff_ms": handoff_ms, "clock_preserved": clock_preserved}


func check_crossing(result: Dictionary, destination: String) -> bool:
	var reached := bool(result.arrived) and owner() == destination
	check(reached, "%s walks into %s without a menu or interaction (%s)" %
		[label, destination, landscape_position()])
	check(result.transitions == 1 and result.held_transition,
		label + " held movement crosses the ownership boundary exactly once")
	check(result.clock_preserved, label + " preserves the live clock at ownership transfer")
	check(result.gap < 1.2 and result.vertical < 0.9,
		"%s world pose stays continuous through the seam (horizontal %.2f m, vertical %.2f m)" %
		[label, result.gap, result.vertical])
	if reached:
		crossings.append({"profile": label, "destination": destination, "pose_step": snappedf(result.gap, 0.001),
			"vertical_step": snappedf(result.vertical, 0.001), "unavailable_ticks": result.unavailable,
			"airborne_ticks": result.airborne, "handoff_ms": snappedf(result.handoff_ms, 0.1)})
		check(int(result.unavailable) <= 8 and int(result.airborne) <= 18 and root.get_camera_3d() == player().camera,
			"%s stays playable through the seam (%d staged, %d without floor contact)" %
			[label, int(result.unavailable), int(result.airborne)])
	return reached


func stage_inland(point: Vector2 = Vector2(CORRIDOR_X, INLAND_Z)) -> void:
	# Start the seam probe on authored terrain. Long stretches of story travel
	# are covered separately by the normal receipt and Hush replays.
	var avatar := player()
	var district_world := active_world()
	var height: float = district_world.terrain_height(point.x, point.y)
	avatar.position = Vector3(point.x, height + 0.12, point.y)
	avatar.velocity = Vector3.ZERO
	avatar.reset_physics_interpolation()
	await frames(12)


func latest_checkpoint(slot: String) -> Dictionary:
	if campaign.store.has_method("list_checkpoints"):
		for checkpoint: Dictionary in campaign.store.list_checkpoints():
			if checkpoint.slot == slot: return checkpoint
		return {}
	var candidates: Array = campaign.store.candidates(slot)
	if candidates.is_empty(): return {}
	return {"id": candidates[0].copy, "revision": candidates[0].revision}


func load_exact_checkpoint(slot: String, id: String) -> RefCounted:
	if campaign.store.has_method("load_checkpoint"):
		return campaign.store.load_checkpoint(slot, id)
	return campaign.store.load_session(slot)


func check_reload(side: String, slot: String) -> bool:
	await frames(14)
	var previous := latest_checkpoint(slot)
	tap(KEY_ESCAPE)
	await settle_menu()
	if side == "district":
		app = campaign.district
		var label_text := "Save Game" if app.menu_buttons.any(func(button: Button) -> bool: return button.text == "Save Game") \
			else "Save checkpoint"
		if not await press_button(label_text): return false
	else:
		var label_text := "Save Game" if campaign.buttons.any(func(button: Button) -> bool: return button.text == "Save Game") \
			else "Save checkpoint"
		if not await choose_campaign_button(label_text): return false
	var current := latest_checkpoint(slot)
	check(not current.is_empty() and current.get("kind", "manual") == "manual"
		and int(current.revision) > int(previous.get("revision", 0)),
		label + " can explicitly save on the " + side + " side")
	var before := landscape_position()
	var before_yaw := player().rotation.y
	var saved: RefCounted = campaign.store.load_session(slot)
	check(saved != null and saved.data.campaign_space == side, label + " checkpoints ownership on the " + side + " side")
	if saved == null or saved.data.campaign_space != side: return false
	var before_calling: String = saved.data.calling
	var before_progress: Dictionary = saved.data.progression.duplicate(true)
	campaign.load_journey(slot)
	if not await wait_on(side):
		check(false, label + " reloads onto solid " + side + " ground")
		return false
	check(landscape_position().distance_to(before) < 1.25
		and absf(wrapf(player().rotation.y - before_yaw, -PI, PI)) < 0.12
		and campaign.session.data.calling == before_calling,
		label + " reload preserves coordinates and calling on the " + side + " side")
	check(campaign.session.data.progression == before_progress,
		label + " reload preserves progression on the " + side + " side")
	return true


func check_unfinished() -> void:
	var opening: Dictionary = active_world().session.data if owner() == "district" else campaign.session.data.district.state
	check(not bool(opening.accepted) and not bool(opening.get("completed", false)) and not bool(opening.delivered)
		and String(opening.case_outcome).is_empty(), label + " preserves the unstarted receipt and delivery")
	check(campaign.session.data.get("road_story", {}).is_empty(), label + " crossing alone grants no eastern story progress")


func run_round_trip(profile: int) -> void:
	var calling := "Fighter" if profile == 0 else "Mage"
	label = "%s / seed %08X" % [calling, profile]
	if not await start_calling(calling, profile) or not await wait_on("district"):
		check(false, label + " starts a new journey on district ground")
		return
	var slot: String = campaign.slot
	tap(KEY_2)
	await frames(4)
	check(int(active_world().session.data.selected_ability) == 1, label + " equips Ward before travelling")
	check_unfinished()
	if profile == 0 and not native_sample:
		var walk := await walk_to(Vector2(CORRIDOR_X, INLAND_Z), 3800)
		check(walk.arrived and walk.transitions == 0,
			"%s walks from the new-journey inn to the southern fringe (%s)" % [label, landscape_position()])
		if not bool(walk.arrived): await stage_inland()
	else:
		await stage_inland()
	check(ready_on("district"), label + " southern fringe has solid authored ground")
	var paused_position := landscape_position()
	var paused_tick: int = campaign.district.session.data.tick
	tap(KEY_ESCAPE)
	key(KEY_S, true)
	await frames(12)
	key(KEY_S, false)
	check(owner() == "district" and landscape_position().distance_to(paused_position) < 0.03
		and int(campaign.district.session.data.tick) == paused_tick, label + " pause holds the fringe pose and clock")
	tap(KEY_ESCAPE)
	await frames(4)
	var source := active_world()
	var outside := await walk_to(Vector2(CORRIDOR_X, OUTSIDE_Z))
	if not check_crossing(outside, "overland"): return
	check(not is_instance_valid(source) or not source.is_inside_tree(), label + " retires the source district after arrival")
	check(active_world().terrain.chunks.size() <= 9, label + " arriving leaves a bounded terrain window")
	check(int(campaign.session.data.selected_ability) == 1, label + " preserves the selected ability in overland")
	check_unfinished()
	await frames(12)
	if not await check_reload("overland", slot): return
	source = active_world()
	var returned := await walk_to(Vector2(CORRIDOR_X, INLAND_Z))
	if not check_crossing(returned, "district"): return
	check(not is_instance_valid(source) or not source.is_inside_tree(), label + " retires the source overland after arrival")
	check(int(active_world().session.data.selected_ability) == 1, label + " preserves the selected ability in the district")
	check_unfinished()
	await frames(12)
	if await check_reload("district", slot):
		check_unfinished()
		if profile == 1:
			await run_wagon_catch_up()
			await check_other_edges()


func check_other_edges() -> void:
	for probe in [["north", Vector2(-150, -173), Vector2(-150, -223)],
			["west", Vector2(-207, 122), Vector2(-263, 122)],
			["east", Vector2(207, 110), Vector2(263, 110)]]:
		if owner() != "district": return
		label = "Mage / seed 00000001 / %s edge" % probe[0]
		await stage_inland(probe[1])
		check(ready_on("district"), label + " starts on solid ground")
		var crossed := await walk_to(probe[2])
		if not check_crossing(crossed, "overland"): return
		var returned := await walk_to(probe[1])
		if not check_crossing(returned, "district"): return


func run_wagon_catch_up() -> void:
	var district: RefCounted = active_world().session
	district.command("accept")
	district.command("agreement")
	for step in 35:
		if district.data.cart.status == "travelling": break
		district.advance(60)
	check(district.data.cart.status == "travelling" and not district.data.delivered,
		label + " starts a normal scheduled delivery before leaving the district")
	if district.data.cart.status != "travelling": return
	var arrival: int = district.data.cart.end
	var xp: int = district.data.progression.xp
	var outside := await walk_to(Vector2(CORRIDOR_X, OUTSIDE_Z))
	check(bool(outside.arrived) and owner() == "overland", label + " leaves during an active wagon leg")
	if owner() != "overland": return
	check(not campaign.session.data.district.state.delivered and int(campaign.session.data.tick) < arrival,
		label + " leaves the outstanding delivery in the district checkpoint")
	campaign.session.advance(maxi(0, arrival - int(campaign.session.data.tick)) + 5)
	var returned := await walk_to(Vector2(CORRIDOR_X, INLAND_Z))
	check(bool(returned.arrived) and owner() == "district", label + " returns on foot after the scheduled arrival")
	if owner() != "district": return
	district = active_world().session
	check(district.data.delivered and district.data.cargo == "recipient"
		and int(district.data.progression.xp) == xp + district.Progression.MILESTONES.grain_delivery
		and not district.data.get("completed", false), label + " catches up delivery and credits its XP exactly once")


func reset_to_title() -> void:
	campaign._unload_space()
	campaign.session = null
	campaign.canvas.show()
	campaign._title()
	await settle_menu()


func run_failed_crossing() -> void:
	label = "Failed handoff"
	if not await start_calling("Fighter", 0x5A5A5A5A) or not await wait_on("district"):
		check(false, label + " starts on district ground")
		return
	var slot: String = campaign.slot
	await stage_inland()
	await frames(12)
	check(campaign.district._save(true), "%s can save before attempting to leave (%s)" % [label, campaign.store.error])
	var original := latest_checkpoint(slot)
	var before := load_exact_checkpoint(slot, original.get("id", ""))
	var before_error: String = campaign.store.error
	var attempts: int = campaign.store.blocked_writes
	campaign.store.block_target = "overland"
	var source := active_world()
	var failed := await walk_to(Vector2(CORRIDOR_X, OUTSIDE_Z), 800)
	check(not failed.held_transition and owner() == "district" and active_world() == source
		and campaign.store.blocked_writes > attempts and ready_on("district"),
		label + " keeps the source playable when the destination write is rejected")
	var after := load_exact_checkpoint(slot, original.get("id", ""))
	check(before != null and after != null and after.data.campaign_space == "district"
		and after.data.progression == before.data.progression,
		"%s keeps a valid district checkpoint (%s then %s)" % [label, before_error, campaign.store.error])
	check_unfinished()
	campaign.store.block_target = ""
	var retried := await walk_to(Vector2(CORRIDOR_X, OUTSIDE_Z))
	if not bool(retried.arrived) or owner() != "overland":
		if owner() == "district":
			await walk_to(Vector2(CORRIDOR_X, INLAND_Z))
			retried = await walk_to(Vector2(CORRIDOR_X, OUTSIDE_Z))
	check(bool(retried.arrived) and ready_on("overland"), label + " can retry and reach overland after writes recover")


func run() -> void:
	native_sample = "--seam-native-sample" in OS.get_cmdline_user_args()
	campaign = ReplayCampaign.new()
	root.add_child(campaign)
	Engine.max_fps = 0
	var path := OS.get_cache_dir().path_join("embervale-continuous-district-" + str(OS.get_process_id()))
	campaign.store = CrossingStore.new(path)
	await run_round_trip(0)
	if not native_sample:
		await reset_to_title()
		await run_round_trip(1)
		await reset_to_title()
		await run_failed_crossing()
	release_all()
	for id in campaign.store.slots():
		var folder := path.path_join(id)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(path)
	paused = false
	campaign.queue_free()
	await settle_menu()
	print("CONTINUOUS_DISTRICT_RESULT ", JSON.stringify({"checks": checks, "failures": failures, "crossings": crossings}))
	quit(0 if failures.is_empty() else 1)
