extends "res://tests/primary_campaign_suite.gd"

const Session = preload("res://src/game/campaign_session.gd")
const Route = preload("res://src/world/campaign_route.gd")
const Finale = preload("res://src/game/campaign_finale.gd")
const Story = preload("res://src/game/campaign_story.gd")


func run() -> void:
	campaign = ReplayCampaign.new()
	root.add_child(campaign)
	var path := OS.get_cache_dir().path_join("embervale-finale-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(path)
	for ending: String in Finale.TITLES:
		check(await run_ending(ending), ending + " prepares and confirms through campaign interaction")
	for id in campaign.store.slots():
		var folder := path.path_join(id)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(path)
	campaign.queue_free()
	await settle_menu()
	print("FINALE_INTERACTION_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func _opening(ending: String, calling: String = "Mage", seed: String = "00000001") -> RefCounted:
	var journey := Session.new(seed, calling, Session.PRIMARY_GEOGRAPHY)
	journey.data.erase("court_breach")
	var district: RefCounted = campaign.store.restore_district(journey)
	district.data.erase("festival")
	district.data.erase("dawn_quest")
	district.data.hush.erase("fane_trial")
	district.data.completed = true
	district.data.delivered = true
	district.data.cargo = "recipient"
	district.data.case_outcome = "restitution"
	district.data.lantern = true
	district.hush_action("visit")
	district.hush_action("take_village")
	for action in ["boundary", "lysa", "route_diagram"]: district.hush_action(action)
	district.data.space = "dungeon"
	district.hush_action("read_mark")
	district.hush_action("upgrade")
	district.data.space = "surface"
	district.hush_action("reveal")
	var village := Session.Generator.position(district.manifest, "recipient")
	district.hush_transfer("hush", village + Vector3(-28, 0.15, 9.1))
	district.hush_action("miri_witness")
	if ending != "open":
		if ending == "bargain":
			for id in ["tavin", "elin"]:
				district.hush_action("follow", id)
				district.hush_gather(id, "hush_entry")
		district.hush_transfer("surface", Vector3(70, 0.15, 84), ["tavin", "elin"] if ending == "bargain" else [])
	journey.capture_district(district)
	if district.data.space == "surface": journey.place_surface_from_district(district)
	else: journey.data.campaign_space = "district"
	journey.data.road_story = {"nessa_fort": "orders", "thornrest": "refuge", "pale_court": "tablet"}
	return journey


func open_station(id: String) -> bool:
	var point := Route.position(campaign.session.manifest.route, id)
	var chunk := Vector2i(floori(point.x / 128.0), floori(point.z / 128.0))
	campaign.session.data.campaign_space = "overland"
	campaign.session.data.origin_chunk = [chunk.x, chunk.y]
	campaign.session.data.position = [point.x - chunk.x * 128.0, 0.15, point.z + 2.4 - chunk.y * 128.0]
	campaign.session.data.last_safe_position = campaign.session.data.position.duplicate()
	campaign.session.data.yaw = 0.0
	campaign._resume_journey()
	await frames(18)
	var focus: Dictionary = campaign.world.focused()
	check(campaign.world.player.is_on_floor() and focus.get("id") == id, "reaches the physical station " + id)
	if focus.get("id") != id: return false
	tap(KEY_E)
	await settle_menu()
	return campaign.panel != null


func run_ending(ending: String) -> bool:
	campaign.session = _opening(ending)
	campaign.slot = campaign.store.new_slot()
	if ending == "open":
		campaign._resume_journey()
		app = campaign.district
		await frames(18)
		var focus: Dictionary = app.world.focused()
		check(focus.get("id") == "hush_gather", "finds the gathering post on the Hush side")
		if focus.get("id") != "hush_gather": return false
		tap(KEY_E)
		if not await press_button("Ask Tavin and Elin to hold the far side"): return false
		check(campaign.finale_record().preparation.get("hush_watch", false), "persists Hush-side consent")
		var exit: Dictionary = app.session.hush_transfer("surface", Vector3(70, 0.15, 84))
		if not exit.accepted: return false
		campaign.session.capture_district(app.session)
	if ending in ["restore", "open"]:
		for id: String in ["western_relay", "forest_relay"]:
			if not await open_station(id): return false
			if not await choose_campaign_button("Turn the alignment wheel"): return false
			if not await choose_campaign_button("Secure the local coupling"): return false
			check(campaign.world.finale_stations[id].last_status == "ready", "ready state is visible at " + id)
	if ending == "restore":
		if not await open_station("pale_court"): return false
		if not await choose_campaign_button("Study the Crown housing’s operating instructions"): return false
	if not await open_station("last_relay"): return false
	check(is_instance_valid(campaign.world.listener_presence), "the Listener is visible before commitment")
	if ending == "bargain":
		var presence: Node3D = campaign.world.listener_presence
		if is_instance_valid(presence):
			var configured_motion: float = presence.motion
			presence.motion = 0.0
			check(not presence.is_processing() and presence.figure.position.is_zero_approx()
				and presence.cloth_shards.size() == 6 and presence.aperture != null, "the Listener keeps its complete still pose with motion disabled")
			presence.motion = configured_motion
	if ending in ["restore", "open"]:
		if not await choose_campaign_button("Turn the alignment wheel"): return false
		if not await choose_campaign_button("Secure the local coupling"): return false
	if ending == "open":
		if not await choose_campaign_button("Mark the evacuation lane on both sides of the crossing"): return false
		if not await choose_campaign_button("Ask the Thornrest relief crew to hold the surface approach"): return false
	if ending == "bargain":
		if not await choose_campaign_button("Read the Listener’s terms for Miri"): return false
	if not await choose_campaign_button(Story.ACTIONS[3][ending]): return false
	var title: String = Finale.TITLES[ending]
	if not await choose_campaign_button("Commit to " + title): return false
	check(is_instance_valid(campaign.world.listener_presence) == (ending == "bargain"), "only the bargain retains the Listener at the relay")
	var saved: RefCounted = campaign.store.load_session(campaign.slot)
	check(saved != null and saved.data.road_story.get("last_relay") == ending, "checkpoint records " + title)
	if saved == null: return false
	var outcome: Dictionary = saved.data.finale.result
	check(outcome.passage == Finale.PASSAGES[ending] and campaign.world.finale_stations["last_relay"].last_status == outcome.passage,
		"the final station shows the committed passage")
	var district: Dictionary = saved.data.district.state
	if ending == "bargain":
		check(outcome.returned == ["miri"] and district.hush.people.miri.status == "returned"
			and district.hush.reward_claimed and saved.data.potions == 4, "named bargain rescue and only one reward persist")
	else:
		check(outcome.returned.is_empty() and district.hush.people.miri.status != "returned", "the commitment preserves actual survivor outcomes")
	campaign.session = saved
	saved.place_surface_from_district(campaign.store.restore_district(saved))
	# Inspect a real threshold after loading the ending on the streamed surface.
	var threshold := Route.position(saved.manifest.route, "fane_threshold")
	var chunk := Vector2i(floori(threshold.x / 128.0), floori(threshold.z / 128.0))
	saved.data.origin_chunk = [chunk.x, chunk.y]
	saved.data.position = [threshold.x - chunk.x * 128.0, 0.15, threshold.z + 4.0 - chunk.y * 128.0]
	saved.data.last_safe_position = saved.data.position.duplicate()
	campaign._resume_journey()
	app = campaign.district
	await frames(18)
	check(app.world.hush_world.crossing_gate.collision_layer == (0 if ending == "seal" else 8),
		"the reloaded district reflects the actual passage")
	if ending == "open": return await revise_hush_watch()
	return true


func open_watcher(id: String, offset: Vector2) -> bool:
	var actor: CharacterBody3D = app.world.hush_world.people[id].actor
	var approach := Vector2(actor.position.x, actor.position.z) + offset
	if not await go_to(approach.x, approach.y): return false
	await face(-offset)
	var target: Dictionary = app.world.focused()
	check(target.get("id") == "hush_person/" + id, "physically reaches %s to give a watch order, focused %s" % [id, target.get("id", "")])
	if target.get("id") != "hush_person/" + id: return false
	tap(KEY_E)
	await settle_menu()
	return app.modal == "hush_person"


func open_arch_confirmation() -> bool:
	var threshold: Vector3 = app.world.hush_anchor("return_threshold")
	if not await go_to(threshold.x + 2.25, threshold.z): return false
	await face(Vector2.LEFT)
	tap(KEY_E)
	await settle_menu()
	return app.modal == "hush_return"


func revise_hush_watch() -> bool:
	check(app.world.hush_world.crossing_gate.get_meta("interaction").title.contains("Both on watch"),
		"the initial committed passage reports both watchers on approach")
	# Stage the Hush arrival, then give orders and leave through the live arch.
	var staged: RefCounted = app.session
	if not staged.hush_transfer("hush", app.world.hush_anchor("hush_entry")).accepted: return false
	campaign.session.capture_district(staged)
	campaign.session.data.campaign_space = "district"
	campaign._resume_journey()
	app = campaign.district
	await frames(18)
	var gather: Vector3 = app.world.hush_anchor("hush_gather")
	check(app.world.hush_world.survivor_at_gathering_point("tavin")
		and app.world.hush_world.survivor_at_gathering_point("elin"),
		"the committed outcome puts both actors at the gathering point")
	if not await open_watcher("tavin", Vector2(0, -2.25)) or not await press_button("Follow me"): return false
	if not await open_watcher("elin", Vector2(1.05, 0)) or not await press_button("Follow me"): return false
	check(app.hush_crossing_prompt().contains("unguarded"), "calling both watchers away immediately removes live coverage")
	if not await go_to(gather.x + 7.0, gather.z): return false
	await frames(120)
	if not await open_watcher("tavin", Vector2(0, -2.25)): return false
	check(not app.menu_buttons.any(func(button): return button.text == "Take your post"),
		"the duty order is unavailable away from the gathering point")
	if not await press_button("Close"): return false
	key(KEY_SHIFT, true)
	if not await open_arch_confirmation(): return false
	var approaching: Array = app.modal_root.find_children("*", "Label", true, false).filter(func(node):
		return node.text.begins_with("On the way to the arch ·"))
	check(approaching.size() == 1 and (approaching[0].text.contains("Tavin") or approaching[0].text.contains("Elin")),
		"the live arch distinguishes followers who have yet to arrive")
	if not await press_button("Wait for arrivals"): return false
	if not await go_to(gather.x, gather.z + 1.0): return false
	await frames(100)
	if not await open_watcher("elin", Vector2(1.05, 0)) or not await press_button("Take your post"): return false
	check(app.hush_crossing_prompt().contains("One on watch"), "giving the order at the post restores one watcher")
	if not await open_watcher("tavin", Vector2(0, -2.25)) or not await press_button("Wait here"): return false
	if not await open_arch_confirmation() or not await press_button("Return to the surface"): return false
	for frame in 180:
		if app.session.data.space == "surface" and not app.hush_transitioning: break
		await physics_frame
	var reloaded: RefCounted = campaign.store.load_session(campaign.slot)
	check(reloaded != null and Finale.hush_watchers(reloaded.data.district.state) == ["elin"],
		"crossing checkpoints the reposted watcher and the other neighbour’s waiting state")
	check(app.session.data.space == "surface"
		and app.world.hush_world.crossing_gate.get_meta("interaction").title.contains("One on watch"),
		"the surface crossing prompt reflects present coverage after reassignment")
	return app.session.data.space == "surface"
