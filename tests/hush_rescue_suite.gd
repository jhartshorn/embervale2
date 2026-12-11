extends "res://tests/primary_campaign_suite.gd"

# Use the same input replay as the receipt-case regression up to the epilogue.
const Festival = preload("res://src/game/festival_emergency.gd")
const HushRescue = preload("res://src/game/hush_rescue.gd")
const PEOPLE = ["miri", "tavin", "elin"]
const WEST_ROAD = Vector2(-45, -50)

class HushCampaign extends ReplayCampaign:
	func _load_settings() -> void:
		super._load_settings()
		settings.bob = 0.0

class HushStore extends ReplayStore:
	var last_save_ms = 0.0
	var last_save_bytes := 0

	func save_session(session: RefCounted, slot: String) -> bool:
		var start := Time.get_ticks_usec()
		var saved := super.save_session(session, slot)
		last_save_ms = (Time.get_ticks_usec() - start) / 1000.0
		last_save_bytes = 0
		if saved and last_checkpoint.get("slot") == slot:
			var path := directory.path_join(slot).path_join(str(last_checkpoint.id) + ".json")
			var file := FileAccess.open(path, FileAccess.READ)
			if file != null: last_save_bytes = file.get_length()
		return saved

var native_profile = false
var recording_frames = false
var last_draw_usec = 0
var peak_retained_worlds = 0
var draw_intervals: Array[float] = []
var transfers: Array[Dictionary] = []

func check_lifecycle() -> void:
	# The routed regression owns lifecycle assertions. Native setup runs with
	# an accelerated simulation before the measurement window starts.
	if not native_profile: await super.check_lifecycle()

func checkpoint_delivery() -> bool:
	if not native_profile: return await super.checkpoint_delivery()
	# This inherited fixture compares the moving wagon's pose across menu and
	# process-frame boundaries. Keep those few seconds at the usual tick rate.
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	var saved := await super.checkpoint_delivery()
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	return saved

func check_playable(space: String, message: String) -> bool:
	var ready: bool = is_instance_valid(app) and is_instance_valid(app.world) \
		and app.session.data.space == space and app.world.spawn_checked and app.world.player.is_on_floor()
	check(ready, label + " " + message)
	return ready

func target_area(id: String) -> Area3D:
	for found: Node in app.world.find_children("*", "Area3D", true, false):
		var area: Area3D = found
		if area.get_meta("interaction", {}).get("id") == id and area.collision_layer != 0:
			return area
	return null

func focus_target(id: String, offset: Vector2 = Vector2(0, 2.25)) -> bool:
	var area := target_area(id)
	if area == null:
		check(false, label + " materialises " + id)
		return false
	var local: Vector3 = app.world.to_local(area.global_position)
	var approach := Vector2(local.x, local.z) + offset
	var reached := await go_to(approach.x, approach.y)
	if reached: await face(-offset)
	var focused: String = app.world.focused().get("id", "")
	var matched := reached and focused == id
	check(matched, "%s reaches %s at %s, focused %s" % [label, id, approach, focused])
	return matched

func use_target(id: String, offset: Vector2 = Vector2(0, 2.25)) -> bool:
	if not await focus_target(id, offset): return false
	tap(KEY_E)
	await settle_menu()
	return true

func cross_river(east: bool) -> bool:
	var crossing_z: float = app.session.manifest.positions.bridge[2] / 100.0
	var west := Vector2(-23, crossing_z)
	var east_bank := Vector2(23, crossing_z)
	var route: Array[Vector2] = [WEST_ROAD, west, east_bank]
	if not east: route.reverse()
	var surface: Node3D = campaign.world
	for point in route:
		var reached := await go_to(point.x, point.y, 1500, true)
		# A death returns to a refuge, so the approach needs to start over.
		if campaign.world != surface:
			await frames(8)
			var from_east_bank := traveller_position().x > 0.0
			if from_east_bank != east: return await follow_route(route)
			var arrival: Vector2 = route.back()
			return await go_to(arrival.x, arrival.y)
		if not reached: return false
	return true

func fane_point(x: float, z: float) -> Vector2:
	var cm: Array = app.session.manifest.positions.fane
	return Vector2(cm[0], cm[2]) / 100.0 + Vector2(x, z)

func reach_fane_approach() -> bool:
	var approach: Array[Vector2] = [Vector2(25, 75), fane_point(-16, -10), fane_point(0, -8)]
	for _attempt in 2:
		var surface: Node3D = campaign.world
		var opening_id: int = app.world.get_instance_id()
		var reached := await cross_river(true)
		if reached and not campaign.respawn_pending and traveller_position().x > 0.0:
			surface = campaign.world
			opening_id = app.world.get_instance_id()
			for point in approach:
				reached = await go_to(point.x, point.y, 1500, true)
				if not reached or campaign.respawn_pending or campaign.world != surface: break
		else:
			reached = false
		if campaign.world == surface and not campaign.respawn_pending: return reached
		# A refuge landing can put the traveller back on the opposite bank.
		if not await wait_for_destination(opening_id, "surface"): return false
	return false

func prepare_threshold(profile: int) -> bool:
	if not await press_button("Return to the road"): return false
	observe_main_quest("Mere’s End visit", "hush_visit")
	if profile == 1:
		if not await use_target("hush_sketch"): return false
		await cancel_menu()
	if not await cross_river(true): return false
	if not await go_to(86, -31): return false
	if not await use_target("hush_visit"): return false
	await cancel_menu()
	observe_main_quest("Mere’s End departure", "village_exit")
	if not await go_to(92, -30): return false
	await frames(16)
	if app.session.data.hush.site == "present":
		if not await use_target("hush_transfer", Vector2(-2.25, 0)): return false
		await frames(12)
	check(app.session.data.hush.site == "taken", label + " walks out of the village before the transfer")
	observe_main_quest("Mere’s End boundary", "meadow_boundary")
	if not await use_target("hush_boundary", Vector2(-2.25, 0)): return false
	await cancel_menu()
	observe_main_quest("boundary evidence read")
	if not await cross_river(false): return false
	if not await play_festival(profile): return false
	observe_main_quest("pendant provenance", "lysa")
	if profile == 0:
		if not await use_target("hush_lysa"): return false
		await cancel_menu()
		if not await focus_target("hush_waystone"): return false
		tap(KEY_V)
		await settle_menu()
	else:
		if not await go_to(-111, -30): return false
		var remaining := {"hush_mending_box": "miri_note", "hush_miri_note": "handover", "hush_handover": "fane"}
		for clue in ["hush_mending_box", "hush_miri_note", "hush_handover"]:
			if not await use_target(clue): return false
			await cancel_menu()
			observe_main_quest("pendant clue " + clue, remaining[clue])
	if not await reach_fane_approach(): return false
	if not await focus_target("hush_threshold", Vector2(0, -2.25)): return false
	tap(KEY_V)
	await settle_menu()
	var notice: Label = campaign.get("notification")
	check(app.session.data.hush.crossing == "hidden" and notice.text.contains("upgrade"),
		label + " shows a readable refusal for an unupgraded lantern")
	if not await follow_route([fane_point(4, -10.5), fane_point(0, -10.5)]): return false
	if not await interact_at("descend", fane_point(0, -6), Vector2.DOWN): return false
	await frames(12)
	if not check_playable("dungeon", "returns to the Fane to upgrade the same lantern"): return false
	var fane_ground: Dictionary = app.surface_return_ground
	check(not fane_ground.get("chunks", {}).is_empty(), label + " captures available terrain on entry to the Fane")
	observe_main_quest("Fane inscription", "fane_mark")
	# Approach the second chamber through the centre of its doorway.
	if not await go_to(0, -14.75): return false
	if not await focus_target("hush_mark"): return false
	tap(KEY_V)
	await settle_menu()
	observe_main_quest("Fane inscription read", "fane_sluice" if app.session.data.hush.has("fane_trial") else "fane_upgrade")
	if app.session.data.hush.has("fane_trial"):
		if not await complete_fane_trial(): return false
		if not await follow_route([
			Vector2(0, -56.5), Vector2(0, -23.4), Vector2(2.15, -22), Vector2(2.15, -15.5),
			Vector2(0, -15.5), Vector2(0, 3.5),
		]): return false
	else:
		if not await follow_route([Vector2(2, -15.5), Vector2(-2, -15.5)]): return false
		if not await use_target("hush_upgrade"): return false
		await cancel_menu()
		if not await follow_route([Vector2(-2, -15.5), Vector2(0, -14.75), Vector2(0, 3.5)]): return false
	check(is_same(app.surface_return_ground, fane_ground), label + " keeps the Fane return cache until the stair is used")
	await face(Vector2.DOWN)
	tap(KEY_E)
	await frames(12)
	if not check_playable("surface", "walks back out of the Fane"): return false
	var reused_fane := check_return_ground(fane_ground, "Fane stair")
	if profile == 0:
		check(reused_fane > 0, label + " the Fane stair avoids regenerating its matching terrain")
	observe_main_quest("Fane upgrade exit")
	if profile == 1:
		var path := fane_point(0, -10)
		if not await go_to(path.x, path.y): return false
		if not await use_target("hush_diagram"): return false
		await cancel_menu()
		observe_main_quest("Fane route diagram read", "fane_threshold")
	if not await focus_target("hush_threshold", Vector2(0, -2.25)): return false
	if app.session.data.calling == "Mage":
		tap(KEY_F8)
		tap(KEY_T)
		tap(KEY_F8)
	else:
		tap(KEY_V)
	await settle_menu()
	check(app.session.data.hush.crossing == "revealed", label + " lights the marked threshold with the upgraded lantern")
	observe_main_quest("Hollow Road revealed", "fane_threshold")
	return app.session.data.hush.crossing == "revealed"

func complete_fane_trial() -> bool:
	if not await follow_route([Vector2(2, -15.5), Vector2(-2, -15.5)]): return false
	if not await use_target("hush_sluice", Vector2(2.35, 0)): return false
	if app.modal == "hush_reading" and not await press_button("Drain the archive"): return false
	observe_main_quest("archive drained")
	if not await go_to(0, -19): return false
	if not app.session.data.kills.has("fane/skirmisher"):
		tap(KEY_F8)
		var survived := await fight("fane/skirmisher", app.session.data.calling)
		tap(KEY_F8)
		if not survived: return false
	if not await go_to(0, -36): return false
	if not app.session.data.mechanism:
		var branch_side := 1 if app.session.manifest.rooms[-1].x > 0 else -1
		if not await use_target("mechanism", Vector2(branch_side * 2.6, 0)): return false
	return await fight_bell_warden()


func fight_bell_warden() -> bool:
	if not await follow_route([Vector2(0, -38), Vector2(1.2, -39.1)]): return false
	if not await use_target("hush_fane_prep", Vector2(-2.3, 0)): return false
	if not await press_button("Rest and save at the landing"): return false
	observe_main_quest("Warden landing checkpoint", "fane_warden")
	var exit_z := -52.06 if app.session.data.calling == "Fighter" else -49.90
	if not await follow_route([Vector2(0, -40), Vector2(0, exit_z)]): return false
	await face(Vector2.UP)
	var warden: CharacterBody3D = app.world.bell_warden
	for strike in 9:
		if not is_instance_valid(warden) or warden.hp <= 0: break
		tap(KEY_Q)
		await frames(53)
	var won: bool = app.session.data.hush.fane_trial.warden_defeated
	check(won and app.session.data.max_hearts == 4, label + " defeats the Bell Warden and earns one heart")
	if not won: return false
	if HushRescue.uses_galleries(app.session.data):
		observe_main_quest("Warden defeated", "archive_stair")
		return app.session.data.hush.capability == "hush"
	observe_main_quest("Warden defeated", "fane_upgrade")
	if not await follow_route([Vector2(0, -56.5), Vector2(-3.4, -56.6)]): return false
	return await use_target("hush_upgrade")

func play_festival(profile: int) -> bool:
	if not app.session.data.has("festival"): return true
	var briefing: String = Festival.BRIEFINGS.halia if profile == 0 else Festival.BRIEFINGS.workbench
	if not await use_target("festival_workbench"): return false
	check(app.world.hush_world.festival_arcade.visible and not app.world.hush_world.festival_trace.visible,
		label + " sees the east arcade before the first bell")
	if not native_profile:
		campaign.store.fail_write = true
		if not await press_button(briefing): return false
		campaign.store.fail_write = false
		check(app.session.data.festival.is_empty() and app.world.hush_world.festival_arcade.visible,
			label + " a failed briefing write keeps the pre-bell scene")
		if not await use_target("festival_workbench"): return false
	if not await press_button(briefing): return false
	check(not app.world.hush_world.festival_arcade.visible and app.world.hush_world.festival_trace.visible,
		label + " records the first bell and replaces the arcade with a visible trace")
	observe_main_quest("first bell", "festival_refuge")
	if not await use_target("festival_refuge"): return false
	if profile == 0:
		if not await press_button(Festival.TASKS.family_local.label): return false
		if not native_profile:
			if not await load_here("surface"): return false
			check(Festival.outcomes(app.session.data.festival).family.status == "safe",
				label + " reloads the first rescue at the refuge")
		observe_main_quest("festival intervention checkpoint restored", "festival_refuge")
		if not await use_target("festival_refuge"): return false
		if not await press_button(Festival.TASKS.workers.label): return false
	else:
		if not await press_button(Festival.choices(app.session.data.festival, app.session.data.authority).withdraw): return false
	var record: Dictionary = app.session.data.festival
	var outcomes := Festival.outcomes(record)
	check(Festival.finished(record) and outcomes.arcade.status == "missing" and outcomes.volunteers.status == "missing"
		and outcomes.family.status == ("safe" if profile == 0 else "missing")
		and outcomes.workers.status == ("safe" if profile == 0 else "missing"),
		label + " resolves the second bell and keeps the Fane reachable")
	return Festival.finished(record)


func save_here() -> bool:
	tap(KEY_ESCAPE)
	if app.inline_surface:
		if not await choose_campaign_button("Save Game"): return false
		tap(KEY_ESCAPE)
		await settle_menu()
	else:
		if not await press_button("Save Game"): return false
		await cancel_menu()
	var saved: RefCounted = campaign.store.load_session(campaign.slot)
	return saved != null and saved.data.district.state.space == app.session.data.space

func load_here(expected_space: String) -> bool:
	var saved: RefCounted = campaign.store.load_session(campaign.slot)
	if saved == null:
		check(false, label + " has a verified checkpoint for " + expected_space)
		return false
	tap(KEY_ESCAPE)
	var choose: Callable = choose_campaign_button if app.inline_surface else press_button
	if not await choose.call("Load Game"): return false
	var entries: Array[Dictionary] = campaign.save_entries().filter(func(entry: Dictionary): return entry.slot == campaign.slot)
	if entries.is_empty() or not await choose_checkpoint(entries[0], not app.inline_surface): return false
	if not await choose.call("Load checkpoint"): return false
	await settle_checkpoint_load()
	app = campaign.district
	await frames(10)
	return check_playable(expected_space, "reopens the " + expected_space + " checkpoint from the load menu")

func wait_for_destination(previous_world_id: int, space: String) -> bool:
	for frame in 90:
		if is_instance_valid(app.world) and app.world.get_instance_id() != previous_world_id \
			and not app.hush_transitioning and app.session.data.space == space \
			and app.world.spawn_checked and app.world.player.is_on_floor(): return true
		await physics_frame
	return false

func focus_crossing() -> bool:
	var position := traveller_position()
	var east := fane_point(12, -6)
	if position.x > east.x and position.z > east.y:
		var path := fane_point(14, -8)
		if not await go_to(path.x, path.y): return false
	return await focus_target("hush_enter", Vector2(0, -2.25))

func enter_once() -> bool:
	if not await focus_crossing(): return false
	var before: int = app.world.get_instance_id()
	var start := Time.get_ticks_usec()
	tap(KEY_E)
	if not await wait_for_destination(before, "hush"):
		check(false, "%s crosses into the Hush (space %s, paused %s, checkpoint %s)" %
			[label, app.session.data.space, paused, campaign.store.error])
		return false
	if native_profile: await record_transfer("into_hush", start)
	await settle_menu()
	var evidence: Dictionary = app.session.data.hush.evidence
	var target := "return_threshold" if HushRescue.survival_known(evidence) else "hush_person/miri"
	if app.session.data.get("dawn_quest", false) and app.session.hush_people().miri.status in ["wait", "missing"]:
		target = "hush_person/miri"
	observe_main_quest("crossing into the Hush", target)
	return check_playable("hush", "crosses into the Hush")

func return_once(expected_followers: int = 0) -> bool:
	if not await focus_target("hush_return", Vector2(2.25, 0)): return false
	if expected_followers > 0:
		for frame in 300:
			if app.world.hush_survivors_at_return().size() == expected_followers: break
			await physics_frame
		if app.world.hush_survivors_at_return().size() != expected_followers:
			check(false, label + " escorts every recruited person to the return")
			return false
		await frames(2)
	tap(KEY_E)
	await settle_menu()
	var ready: Array = app.world.hush_survivors_at_return()
	var confirmation := "Return to the surface"
	var reconsider := ""
	if app.session.data.get("dawn_quest", false):
		var miri_state: String = app.session.hush_people().miri.status
		if not ready.is_empty():
			confirmation = "Bring Miri to safety" if ready == ["miri"] else "Return with those at the arch"
		elif miri_state != "returned":
			confirmation = "Cross without Miri"
		if "miri" not in ready and miri_state != "returned":
			reconsider = "Wait for Miri" if miri_state == "follow" else "Stay in the Hush"
		if "tavin" in ready or "elin" in ready:
			check(app.modal_root.find_children("*", "Label", true, false).any(func(item):
				return item.text.contains("closes that option") and item.text.contains("Tavin and Elin")),
				label + " the arch names the watch consequence before crossing")
			reconsider = "Change who comes with you"
	var button := root.gui_get_focus_owner() as Button
	check(button != null and button.text == (confirmation if reconsider.is_empty() else reconsider),
		label + " focuses reconsideration when crossing could leave Miri or cost the far-side watch")
	if not focus_return_confirmation(confirmation): return false
	var before: int = app.world.get_instance_id()
	var return_ground: Dictionary = app.surface_return_ground
	if expected_followers > 0 and not native_profile:
		var potions: int = app.session.data.potions
		campaign.store.fail_write = true
		tap(KEY_ENTER)
		await frames(12)
		campaign.store.fail_write = false
		var kept_source: bool = is_instance_valid(app.world) and app.world.get_instance_id() == before \
			and app.session.data.space == "hush"
		check(kept_source and not app.session.data.hush.reward_claimed and app.session.data.potions == potions
			and is_same(app.surface_return_ground, return_ground)
			and app.world.hush_survivors_at_return().size() == expected_followers,
			label + " failed extraction checkpoint preserves the group and return ground for retry")
		if not kept_source: return false
		tap(KEY_E)
		await settle_menu()
		if not focus_return_confirmation(confirmation): return false
	var start := Time.get_ticks_usec()
	tap(KEY_ENTER)
	if not await wait_for_destination(before, "surface"):
		check(false, label + " crosses back to the surface")
		return false
	var reused := check_return_ground(return_ground)
	if native_profile: await record_transfer("to_surface", start, reused)
	check(campaign.session.surface_refuge().id == "fane_refuge", label + " sets the Fane refuge on return to the surface")
	await settle_menu()
	observe_main_quest("Hush expedition back on the surface")
	return check_playable("surface", "crosses back to the surface")

func check_return_ground(previous: Dictionary, passage: String = "Hush crossing") -> int:
	check(app.surface_return_ground.is_empty(), label + " releases the ground cache after the " + passage)
	var resident: Dictionary = campaign.world.terrain.capture_return_ground()
	if previous.get("origin") != resident.origin or previous.get("seed") != resident.seed:
		var distinct := true
		for key: Vector2i in previous.get("chunks", {}):
			if resident.chunks.has(key) and is_same(resident.chunks[key], previous.chunks[key]): distinct = false
		check(distinct, label + " rebuilds ground when its seed or origin differs")
		return 0
	var reused := 0
	var eligible := 0
	for key: Vector2i in previous.chunks:
		if not resident.chunks.has(key): continue
		eligible += 1
		if is_same(resident.chunks[key], previous.chunks[key]): reused += 1
	check(reused == eligible, label + " reinstalls all matching ground arrays in the validated destination")
	return reused

func focus_return_confirmation(text: String) -> bool:
	for index in app.menu_buttons.size():
		var button := root.gui_get_focus_owner() as Button
		if button != null and button.text == text: return true
		tap(KEY_RIGHT)
	check(false, label + " can explicitly focus " + text)
	return false

func failed_arrivals() -> bool:
	if not await focus_crossing(): return false
	var before: Node = app.world
	var opening: Dictionary = app.session.data.hush.duplicate(true)
	var slot: String = campaign.slot
	tap(KEY_E)
	for frame in 8:
		if app.hush_transitioning and app.world != before: break
		await physics_frame
	if not app.hush_transitioning or app.world == before:
		check(false, label + " exposes the pending destination for collision failure")
		return false
	app.world.box(app.world.geometry, traveller_position() + Vector3.UP, Vector3(3, 3, 3), Color.BLACK)
	await frames(12)
	check(app.world == before and app.session.data.hush == opening, label + " restores the source after a blocked arrival")
	if app.world != before: return false
	tap(KEY_E)
	for frame in 8:
		if app.hush_transitioning: break
		await physics_frame
	if not app.hush_transitioning:
		check(false, label + " starts a transfer before simulated suspension")
		return false
	app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await frames(10)
	var saved: RefCounted = campaign.store.load_session(slot)
	check(app.system_paused and app.world == before and saved != null and saved.data.district.state.space == "surface",
		label + " suspends during transfer with a recoverable surface checkpoint")
	app.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await frames(4)
	campaign.store.fail_write = true
	tap(KEY_E)
	await frames(12)
	campaign.store.fail_write = false
	check(app.world == before and app.session.data.hush == opening, label + " rolls back an unpublishable crossing")
	return app.world == before

func show_survival(profile: int) -> bool:
	if not await go_to(83, -31): return false
	if profile == 1:
		if not await use_target("hush_roster"): return false
		await cancel_menu()
		observe_main_quest("Hush roster read", "hush_message")
		if not await use_target("hush_message"): return false
		await cancel_menu()
		observe_main_quest("Hush survival proved", "return_threshold")
	return true

func tell_person(person: String, order: String) -> bool:
	var offset := Vector2(2.25, 0) if person == "elin" else Vector2(0, 2.25)
	if not await use_target("hush_person/" + person, offset): return false
	if not await press_button(order): return false
	await cancel_menu()
	return true

func active_survivors() -> Array:
	var ids := []
	for actor in get_nodes_in_group("hush_survivor"):
		if app.world.is_ancestor_of(actor): ids.append(actor.get_meta("person_id"))
	ids.sort()
	return ids

func check_journal(words: Array[String]) -> void:
	tap(KEY_J)
	await settle_menu()
	var journal: Control = campaign.panel if app.inline_surface else app.modal_root
	if not is_instance_valid(journal):
		check(false, label + " opens the journal through its shortcut")
		return
	var labels := journal.find_children("*", "Label", true, false)
	var text := "\n".join(labels.map(func(entry): return entry.text))
	var listed := words.all(func(word): return text.containsn(word))
	check(listed, label + " journal lists the returned villagers at the refuge")
	if app.inline_surface:
		tap(KEY_ESCAPE)
		await settle_menu()
	else:
		await cancel_menu()

func complete_rescue(profile: int) -> bool:
	if not await show_survival(profile): return false
	if native_profile:
		if not await go_to(103, -31): return false
		recording_frames = false
		await RenderingServer.frame_post_draw
		var saved := root.get_texture().get_image().save_png("build/hush-rescue-mac.png")
		check(saved == OK, "writes the native Hush rescue capture")
		last_draw_usec = 0
		recording_frames = true
	if not await tell_person("miri", "Follow me"): return false
	observe_main_quest("Miri following", "return_threshold")
	var gather: Vector3 = app.world.hush_anchor("hush_gather")
	if not await go_to(gather.x - 2.4, gather.z): return false
	for frame in 300:
		if app.session.hush_people().miri.last_safe_anchor == "hush_gather": break
		await physics_frame
	check(app.session.hush_people().miri.last_safe_anchor == "hush_gather", label + " leads Miri to the gathering point")
	if not await use_target("hush_person/miri", Vector2(-2.2, 0)): return false
	if not await press_button("Wait here"): return false
	if not native_profile:
		check(await save_here(), label + " saves while the group waits in the Hush")
		if not await load_here("hush"): return false
		check(app.session.hush_people().miri.status == "wait" and app.session.hush_people().miri.anchor == "hush_gather",
			label + " reloads Miri at the last safe gathering point")
		observe_main_quest("waiting Hush companion checkpoint restored")
		if not await return_once(): return false
		check(active_survivors().is_empty(), label + " leaves the waiting group behind while returning alone")
		if not await enter_once(): return false
	for person in PEOPLE:
		if not await tell_person(person, "Follow me"): return false
	observe_main_quest("all Hush companions following")
	var potions: int = app.session.data.potions
	if not await return_once(PEOPLE.size()): return false
	var returned: Array = active_survivors()
	var people: Dictionary = app.session.hush_people().duplicate(true)
	check(returned == ["elin", "miri", "tavin"] and people.values().all(func(person): return person.status == "returned"),
		label + " materialises exactly the three returned survivors at the refuge")
	check(app.session.data.hush.reward_claimed and app.session.data.potions == potions + 1,
		label + " grants the group’s draught exactly once")
	var refuge := "Back in the valley" if app.session.data.get("dawn_quest", false) else "At the Sunken Fane refuge"
	await check_journal([refuge, "Miri", "Tavin", "Elin"])
	if not native_profile:
		if not await load_here("surface"): return false
		if not await enter_once(): return false
		check(active_survivors().is_empty(), label + " leaves rescued people at the refuge after re-entry")
		if not await return_once(): return false
		check(active_survivors() == returned and app.session.hush_people() == people
			and app.session.data.potions == potions + 1, label + " preserves unique people and rewards through reload and repeated crossing")
	return returned.size() == PEOPLE.size()

func resume_after_torn_copy() -> bool:
	var slot: String = campaign.slot
	var candidates: Array = campaign.store.candidates(slot)
	if candidates.size() < 2:
		check(false, label + " writes both checkpoint copies around the crossing")
		return false
	var path: String = campaign.store.directory.path_join(slot).path_join(candidates[0].copy + ".json")
	var copy := FileAccess.open(path, FileAccess.WRITE)
	if copy == null:
		check(false, label + " opens the newest checkpoint copy for interrupted-write simulation")
		return false
	copy.store_string("interrupted write")
	copy.close()
	return await load_here("surface")

func force_exit_during_arrival() -> bool:
	var directory: String = campaign.store.directory
	var marker := directory.path_join("arrived-before-publication")
	var engine_log := directory.path_join("interrupted-godot.log")
	var output: Array = []
	var status := OS.execute(OS.get_executable_path(), ["--headless", "--fixed-fps", "60", "--path",
		ProjectSettings.globalize_path("res://"), "--script", "res://tests/hush_rescue_suite.gd", "--log-file", engine_log, "--",
		"--qa-local", "--interrupt-hush", directory, campaign.slot], output, true)
	var died_in_transfer := status != 0 and FileAccess.file_exists(marker)
	DirAccess.remove_absolute(marker)
	DirAccess.remove_absolute(engine_log)
	check(died_in_transfer, label + " terminates a real process with the Hush destination staged")
	if not died_in_transfer:
		for line in output: printerr(line)
		return false
	return await load_here("surface")

func interrupted_runner(directory: String, slot: String) -> void:
	Engine.max_fps = 0
	campaign.store = ReplayStore.new(directory)
	campaign.load_journey(slot)
	app = campaign.district
	await frames(12)
	if not check_playable("surface", "interruption runner opens the surface checkpoint (%s)" % campaign.store.error) \
		or not await focus_crossing():
		quit(2)
		return
	tap(KEY_E)
	for frame in 8:
		if app.hush_transitioning and is_instance_valid(app.hush_source_world) and app.world.hush_staging:
			var marker := FileAccess.open(directory.path_join("arrived-before-publication"), FileAccess.WRITE)
			if marker != null:
				marker.store_string("staged")
				marker.close()
				OS.kill(OS.get_process_id())
			break
		await physics_frame
	quit(3)

func sample_draw() -> void:
	if not recording_frames: return
	var now := Time.get_ticks_usec()
	if last_draw_usec > 0: draw_intervals.append((now - last_draw_usec) / 1000.0)
	last_draw_usec = now
	var retained := int(is_instance_valid(app.world)) + int(is_instance_valid(app.hush_source_world))
	peak_retained_worlds = maxi(peak_retained_worlds, retained)

func sampled_rss_mib() -> float:
	var output: Array = []
	if OS.execute("/bin/ps", ["-o", "rss=", "-p", str(OS.get_process_id())], output) != 0 or output.is_empty(): return -1.0
	return snappedf(float(str(output[0]).strip_edges()) / 1024.0, 0.1)

func record_transfer(direction: String, began: int, reused_ground: int = 0) -> void:
	var physics_ms := (Time.get_ticks_usec() - began) / 1000.0
	await RenderingServer.frame_post_draw
	var rendered_ms := (Time.get_ticks_usec() - began) / 1000.0
	var worlds := int(is_instance_valid(campaign.world) or is_instance_valid(app.world))
	worlds += int(is_instance_valid(app.hush_source_world))
	var rss := sampled_rss_mib()
	last_draw_usec = 0
	var survivors := 0
	for area in app.world.find_children("*", "Area3D", true, false):
		if str(area.get_meta("interaction", {}).get("id", "")).begins_with("hush_person/"):
			survivors += 1
	transfers.append({"direction": direction, "ready_ms": physics_ms, "rendered_ms": rendered_ms,
		"process_rss_mib": rss, "resident_worlds": worlds, "base_npcs": app.world.npcs.size(),
		"ground_chunks_reused": reused_ground,
		"survivor_targets": survivors, "checkpoint_ms": campaign.store.last_save_ms,
		"checkpoint_bytes": campaign.store.last_save_bytes})

func percentile(samples: Array, fraction: float) -> float:
	if samples.is_empty(): return -1.0
	var sorted := samples.duplicate()
	sorted.sort()
	return snappedf(float(sorted[ceili(float(sorted.size()) * fraction) - 1]), 0.001)

func print_profile() -> void:
	var warm: Array = transfers.slice(2)
	var time_ms: Array = warm.map(func(sample): return sample.rendered_ms)
	var rss: Array = transfers.map(func(sample): return sample.process_rss_mib)
	print("HUSH_PROFILE ", JSON.stringify({"viewport": str(root.get_visible_rect().size),
		"engine": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method(),
		"fps_cap": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode(),
		"mac_model": OS.get_model_name(), "processor": OS.get_processor_name(), "os": OS.get_version(),
		"frames": draw_intervals.size(), "frame_ms_p50": percentile(draw_intervals, 0.5),
		"frame_ms_p95": percentile(draw_intervals, 0.95), "frame_ms_p99": percentile(draw_intervals, 0.99),
		"frame_ms_max": percentile(draw_intervals, 1),
		"over_16_67_ms": draw_intervals.filter(func(ms: float): return ms > 1000.0 / 60.0).size(),
		"over_33_33_ms": draw_intervals.filter(func(ms: float): return ms > 1000.0 / 30.0).size(),
		"warm_transfer_ms_p99": percentile(time_ms, 0.99), "warm_transfer_ms_max": percentile(time_ms, 1),
		"peak_sampled_rss_mib": percentile(rss, 1), "peak_sampled_retained_worlds": peak_retained_worlds,
		"transfers": transfers,
		"godot_peak_static_mib": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0, 0.1)}))

func run_hush(calling: String, profile: int) -> bool:
	await run_calling(calling, profile)
	release_all()
	if not is_instance_valid(app) or app.modal != "chronicle":
		check(false, label + " finishes the receipt case before seeking Mere’s End")
		return false
	if not await prepare_threshold(profile): return false
	if native_profile:
		Engine.time_scale = 1.0
		Engine.physics_ticks_per_second = 60
		recording_frames = true
	if not native_profile:
		check(await save_here(), label + " records a safe surface threshold checkpoint")
		if not await failed_arrivals(): return false
		if calling == "Fighter" and not await force_exit_during_arrival(): return false
	if not await enter_once(): return false
	if not native_profile and calling == "Fighter":
		if not await resume_after_torn_copy(): return false
		if not await enter_once(): return false
	if not await complete_rescue(profile): return false
	if native_profile:
		for trip in 10:
			if not await enter_once() or not await return_once(): return false
		recording_frames = false
		print_profile()
	return true

func run() -> void:
	var args := OS.get_cmdline_user_args()
	native_profile = "--hush-profile" in args
	campaign = HushCampaign.new()
	root.add_child(campaign)
	var interrupted := args.find("--interrupt-hush")
	if interrupted >= 0 and args.size() == interrupted + 3:
		await interrupted_runner(args[interrupted + 1], args[interrupted + 2])
		return
	Engine.max_fps = 60 if native_profile else 0
	if native_profile:
		Engine.physics_ticks_per_second = 240
		Engine.max_physics_steps_per_frame = 16
		Engine.time_scale = 4.0
		RenderingServer.frame_post_draw.connect(sample_draw)
	var path := OS.get_cache_dir().path_join("embervale-hush-" + str(OS.get_process_id()))
	campaign.store = HushStore.new(path)
	var cases := [[0, "Fighter"]] if native_profile else [[0, "Fighter"], [0, "Mage"], [1, "Fighter"], [1, "Mage"]]
	for fixture in cases:
		check(await run_hush(fixture[1], fixture[0]), label + " completes the full routed rescue fixture")
		release_all()
		if is_instance_valid(campaign.district): campaign.return_from_district(campaign.district)
	for id in campaign.store.slots():
		var folder := path.path_join(id)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(path)
	paused = false
	campaign.queue_free()
	await settle_menu()
	print("HUSH_RESCUE_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
