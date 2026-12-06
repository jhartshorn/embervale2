extends "res://tests/finale_interaction_suite.gd"

const CourtBreach = preload("res://src/game/court_breach.gd")
const CourtSite = preload("res://src/world/court_breach_site.gd")


func run() -> void:
	campaign = ReplayCampaign.new()
	root.add_child(campaign)
	var path := OS.get_cache_dir().path_join("embervale-court-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(path)
	for outcome in ["deadline", "defeat", "retreat"]:
		check(await fallback(outcome), outcome + " reaches the final approach with the solo seal available")
	for id in campaign.store.slots():
		var folder := path.path_join(id)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(path)
	campaign.queue_free()
	await settle_menu()
	print("COURT_BREACH_INTERACTION_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func fallback(outcome: String) -> bool:
	campaign.session = _opening("seal")
	campaign.session.data.court_breach = CourtBreach.new_record()
	campaign.slot = campaign.store.new_slot()
	var point := CourtSite.WORLD_POSITION + CourtSite.DEVICE_OFFSET + Vector3(0, 0.15, 2.5)
	var chunk := Vector2i(floori(point.x / 128.0), floori(point.z / 128.0))
	campaign.session.data.campaign_space = "overland"
	campaign.session.data.origin_chunk = [chunk.x, chunk.y]
	campaign.session.data.position = [point.x - chunk.x * 128.0, point.y, point.z - chunk.y * 128.0]
	campaign.session.data.last_safe_position = campaign.session.data.position.duplicate()
	campaign._resume_journey()
	await frames(18)
	check(campaign.world.player.is_on_floor() and campaign.world.focused().get("kind") == "court_breach",
		"the traveller can reach both controls from the courtyard")
	if campaign.world.focused().get("kind") != "court_breach": return false
	tap(KEY_E)
	var choice: String = CourtBreach.METHODS.persuade if outcome == "retreat" else CourtBreach.METHODS.interrupt
	campaign.store.fail_write = true
	if not await choose_campaign_button(choice): return false
	check(not CourtBreach.active(campaign.session.data.court_breach), "a failed write keeps the Crown idle")
	campaign.store.fail_write = false
	if not await choose_campaign_button(choice): return false
	check(CourtBreach.active(campaign.session.data.court_breach), "the escape begins after a verified checkpoint")
	var active_save: RefCounted = campaign.store.load_session(campaign.slot)
	check(active_save != null and CourtBreach.active(active_save.data.court_breach), "active escape is checkpointed")
	if active_save != null and outcome != "defeat":
		_check_saved_choreography(active_save.data.court_breach)
	var fallen := Vector3.INF
	if outcome == "deadline":
		tap(KEY_ESCAPE)
		await settle_menu()
		var resume_tick: int = campaign.session.data.tick
		await frames(50)
		check(campaign.session.data.tick == resume_tick, "the paused menu freezes the escape timer")
		tap(KEY_ESCAPE)
		await frames(CourtBreach.ESCAPE_TICKS + 24)
	elif outcome == "defeat":
		fallen = campaign.world.player.position
		campaign.store.fail_write = true
		campaign.world.player.receive_damage(80, fallen + Vector3.FORWARD)
		check(campaign.session.data.court_breach.outcome == "defeat" and campaign.session.death_gold_amount() > 0,
			"a failed defeat checkpoint keeps both the escape outcome and the dropped gold in play")
		campaign.store.fail_write = false
		await frames(12)
	else:
		tap(KEY_E)
		if not await choose_campaign_button("Retreat through the marked emergency passage"): return false
		check(campaign.finale_record().preparation.get("housing", false), "Varek’s help includes the housing instructions")
	var saved: RefCounted = campaign.store.load_session(campaign.slot)
	if saved == null: return false
	var resolved: Dictionary = saved.data.court_breach
	if outcome == "defeat":
		var lost := floori(float(active_save.data.coin) * 0.5)
		check(saved.death_gold_amount() == lost and int(saved.data.coin) == int(active_save.data.coin) - lost
			and saved.death_gold_position().distance_to(fallen) < 0.25,
			"the retried checkpoint saves the gold where the traveller fell before the scripted recovery")
	check(resolved.outcome == outcome and campaign._world_coordinates(campaign.world.player.position) == [1480, 49],
		"the saved outcome and emergency landing agree")
	var endings := Finale.endings(saved.data.get("finale", {}), saved.data.road_story, saved.data.district.state)
	check(endings.seal.available and campaign._court_complete(), "the solo seal remains reachable")
	return resolved.outcome == outcome and endings.seal.available


func _check_saved_choreography(record: Dictionary) -> void:
	var reconstructed := CourtSite.new()
	root.add_child(reconstructed)
	var live_pose := campaign.world.court_breach_site as Node3D
	check(live_pose != null and live_pose.varek_animator.has_animation("Idle_A"), "the Court antagonist retains an animated rig")
	var state := CourtBreach.varek(record)
	var restored_tick := int(record.opened_tick) + 60
	reconstructed.show_phase(CourtBreach.phase(record, restored_tick), state, 60)
	check(reconstructed.figure.visible and reconstructed.varek_animator.assigned_animation == "Running_A",
		"the restored warning clock places Varek in his run")
	restored_tick = int(record.opened_tick) + 190
	reconstructed.show_phase(CourtBreach.phase(record, restored_tick), state, 190)
	if state == "cooperating":
		check(reconstructed.figure.visible and reconstructed.figure.position.is_equal_approx(CourtSite.VAREK_GATE_POST)
			and reconstructed.varek_animator.assigned_animation == "court/Interact", "Varek reaches the gate and holds it on the aid branch")
	else:
		check(not reconstructed.figure.visible, "Varek is already gone on a mid-breach reload after interruption")
	reconstructed.free()
