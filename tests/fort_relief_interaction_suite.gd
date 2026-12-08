extends "res://tests/finale_interaction_suite.gd"

const Relief = preload("res://src/game/fort_relief.gd")
const FortSite = preload("res://src/world/fort_relief_site.gd")


func run() -> void:
	campaign = ReplayCampaign.new()
	root.add_child(campaign)
	var path := OS.get_cache_dir().path_join("embervale-fort-relief-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(path)
	for plan in ["bypass", "escort", "defend", "failed"]:
		check(await check_plan(plan), plan + " reaches the watchtower orders")
	for calling in ["Fighter", "Mage"]:
		check(await run_live_defence(calling), calling + " clears the gate with ordinary combat inputs")
	for id in campaign.store.slots():
		var folder := path.path_join(id)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(path)
	campaign.queue_free()
	await settle_menu()
	print("FORT_RELIEF_INTERACTION_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func check_plan(plan: String) -> bool:
	campaign.session = _opening("seal")
	campaign.session.data.road_story = {}
	campaign.slot = campaign.store.new_slot()
	if not await open_station(Relief.GATE): return false
	check_fort_marker(Relief.GATE, "uncommitted deployment board")
	var choice: String = Relief.PLANS["defend" if plan == "failed" else plan].choice if plan != "bypass" else Relief.actions({}, Relief.GATE).bypass
	if not await choose_campaign_button(choice): return false
	if plan == "escort":
		if not await run_escort(): return false
	elif plan == "defend":
		if not await run_defend(): return false
	elif plan == "failed":
		var site: Node3D = campaign.world.fort_relief_site
		check(site.raiders.size() == 2, "local commitment starts exactly two raiders")
		campaign.world.player.receive_damage(80, campaign.world.player.position + Vector3.FORWARD)
		await frames(12)
		check(campaign.session.data.fort_relief.resolution == "failed", "defeat commits local failure")
	if not await open_station(Relief.WATCHTOWER): return false
	check_fort_marker(Relief.WATCHTOWER, plan + " outcome routes to the watchtower orders")
	if not await choose_campaign_button(Story.ACTIONS[0].orders): return false
	var saved: RefCounted = campaign.store.load_session(campaign.slot)
	check(saved != null and saved.data.road_story.nessa_fort == "orders" and Relief.finished(saved.data.fort_relief),
		"the outcome and independent evidence survive a reload")
	return saved != null and saved.data.road_story.nessa_fort == "orders"


func check_fort_marker(id: String, stage: String) -> void:
	var marker: Dictionary = campaign.main_quest_marker()
	var point: Vector3 = marker.get("position", Vector3.INF)
	check(marker.get("id") == id and point.is_finite() and not str(marker.get("action", "")).is_empty(),
		"%s points to %s (found %s)" % [stage, id, marker.get("id", "")])


func run_escort() -> bool:
	var site: Node3D = campaign.world.fort_relief_site
	var initial_potions: int = campaign.session.data.potions
	check_fort_marker("nessa_relief_crews", "escort begins at the moving crews")
	for z in [-58.5, -63.0, -68.0, -73.0, -74.0]:
		key(KEY_W, true)
		for index in 180:
			await physics_frame
			if campaign.world.terrain._global_z(campaign.world.player.position.z) <= z: break
		key(KEY_W, false)
		await frames(56)
		if z == -63.0:
			var progress: float = site.progress
			check(progress > 0.0 and progress < 1.0 and campaign.store.save_session(campaign.session, campaign.slot),
				"the convoy checkpoints while underway")
			campaign.load_journey(campaign.slot)
			await frames(18)
			site = campaign.world.fort_relief_site
			check(site.progress >= progress or is_equal_approx(site.progress, progress),
				"travel and convoy restore together (%.6f → %.6f)" % [progress, site.progress])
			check_fort_marker("nessa_relief_crews", "escort checkpoint restored")
	check(site.task_ready(campaign.session.data.fort_relief),
		"both crews physically reach the refuge through the fort gate (%.2f, player %s)" % [site.progress,
			campaign._world_coordinates(campaign.world.player.position)])
	if not site.task_ready(campaign.session.data.fort_relief): return false
	check_fort_marker(Relief.WATCHTOWER, "crews have reached the refuge")
	await face(Vector2.UP)
	check(campaign.world.focused().get("id") == Relief.WATCHTOWER, "escort arrives within interaction range of the foot-route evidence")
	if campaign.world.focused().get("id") != Relief.WATCHTOWER: return false
	tap(KEY_E)
	if not await choose_campaign_button(Relief.PLANS.escort.task): return false
	tap(KEY_E)
	if not await choose_campaign_button(Relief.actions(campaign.session.data.fort_relief, Relief.WATCHTOWER).resolve): return false
	check(campaign.session.data.potions == initial_potions + 2, "escort reward writes with the resolved refuge")
	return true


func run_defend() -> bool:
	var site: Node3D = campaign.world.fort_relief_site
	check(site.raiders.size() == 2, "committed gate spawns both scheduled Hollowed")
	if site.raiders.size() != 2: return false
	check(site.raiders[0].kind == "skirmisher" and site.raiders[1].kind == "ogre",
		"the gate assault pairs a skeleton with an ogre")
	check(site.raiders[0].visual_variant == "" and site.raiders[1].visual_variant == "gate_ogre"
		and site.raiders[1].animator.has_animation("Attack"),
		"only the gate ogre has the animated siege armour model")
	check_fort_marker(FortSite.RAIDER_IDS[0], "gate defence begins at the first raider")
	# Use the normal enemy damage path to isolate defeat accounting from the
	# separate keyboard combat gauntlets.
	site.raiders[0].hit(100)
	await frames(8)
	check_fort_marker(FortSite.RAIDER_IDS[1], "the surviving gate raider becomes the target")
	site.raiders[1].hit(site.raiders[1].hp)
	await frames(8)
	check(site.task_ready(campaign.session.data.fort_relief), "the signal requires both actual enemy defeats")
	check_fort_marker(Relief.GATE, "both raiders down redirects to the signal board")
	tap(KEY_E)
	if not await choose_campaign_button(Relief.PLANS.defend.task): return false
	tap(KEY_E)
	var resolution: String = Relief.actions(campaign.session.data.fort_relief, Relief.GATE).resolve
	var current_coin: int = campaign.session.data.coin
	campaign.store.fail_write = true
	if not await choose_campaign_button(resolution): return false
	check(campaign.session.data.coin == current_coin and not Relief.finished(campaign.session.data.fort_relief), "failed checkpoint writes no gold and keeps the gate confirmation retryable")
	campaign.store.fail_write = false
	if not await choose_campaign_button(resolution): return false
	check(campaign.session.data.coin == current_coin + 18, "confirmed defence writes a single gold reward")
	return true


func run_live_defence(calling: String) -> bool:
	release_all()
	var mage := calling == "Mage"
	campaign.session = _opening("seal", calling, "00000001" if mage else "00000000")
	campaign.session.data.road_story = {}
	campaign.slot = campaign.store.new_slot()
	Session.DistrictSession.grant_heart_capacity(campaign.session.data, 1)
	if not await open_station(Relief.GATE) or not await choose_campaign_button(Relief.PLANS.defend.choice):
		return false
	var site: Node3D = campaign.world.fort_relief_site
	var raiders: Array = site.raiders.duplicate()
	var player: CharacterBody3D = campaign.world.player
	var serial: int = campaign.session.data.attack_serial
	var dodged := false
	for tick in 2200:
		if not is_instance_valid(site) or campaign.session.data.fort_relief.resolution == "failed": break
		var foe: Node3D = null
		var distance := INF
		for enemy in raiders:
			if not is_instance_valid(enemy) or enemy.hp <= 0: continue
			var range_to_enemy: float = player.global_position.distance_to(enemy.global_position)
			if range_to_enemy < distance:
				foe = enemy
				distance = range_to_enemy
		if foe == null: break
		var separation: Vector3 = foe.global_position - player.global_position
		var aim := Vector2(separation.x, separation.z).normalized()
		_set_direction(aim, [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN])
		var swinging: bool = foe.phase in ["windup", "active"]
		var ogre: bool = foe.kind == "ogre"
		var move := Vector2.ZERO
		if mage:
			if distance < 4.0: move = -aim
			elif distance > 9.0: move = aim
		elif ogre and swinging:
			if distance < 3.65:
				move = -aim
				dodged = true
		elif distance > (2.35 if ogre else 1.65):
			move = aim
		_set_direction(move, [KEY_A, KEY_D, KEY_W, KEY_S])
		if player.attack_tick < 0 and not move.is_equal_approx(-aim) and (mage or not (ogre and swinging)):
			if distance < (11.0 if mage else 2.45):
				if player.combat_ready("heavy"): tap(KEY_Q)
				elif player.combat_ready("primary"): _tap_quick_attack()
		await physics_frame
	release_all()
	await frames(8)
	var cleared: bool = is_instance_valid(site) and site.task_ready(campaign.session.data.fort_relief)
	check(cleared and campaign.session.data.attack_serial > serial and campaign.session.data.fort_relief.resolution != "failed",
		"%s defeats both raiders using the starter weapon without death (health %d)" % [calling, campaign.session.data.hp])
	if not mage:
		check(dodged, "Fighter steps away from an ogre windup before closing for a hit")
	if not cleared: return false
	if not await open_station(Relief.GATE) or not await choose_campaign_button(Relief.PLANS.defend.task):
		return false
	check(campaign.session.data.fort_relief.task, calling + " earns the signal after both real defeats")
	return campaign.session.data.fort_relief.task


func _set_direction(direction: Vector2, controls: Array[Key]) -> void:
	key(controls[0], direction.x < -0.38)
	key(controls[1], direction.x > 0.38)
	key(controls[2], direction.y < -0.38)
	key(controls[3], direction.y > 0.38)


func _tap_quick_attack() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
