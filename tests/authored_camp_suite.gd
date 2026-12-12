extends "res://tests/authored_campaign_suite.gd"


func _run() -> void:
	var directory := OS.get_cache_dir().path_join("embervale-camp-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	var app := App.new()
	root.add_child(app)
	app.store = LegacyStore.new(directory.path_join("legacy"))
	app.authored_store = ReplayStore.new(directory.path_join("story"))
	await process_frame
	if _press_button(app, "Story Mode") and _press_button(app, "New journey · Fighter"):
		await _frames(24)
		await _camp(app.authored)
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("AUTHORED CAMP · %d checks · %d failures" % [checks, failures.size()])
	quit(int(not failures.is_empty()))


func _available(journey: Node, title: String) -> bool:
	for button: Button in journey.overlay.find_children("*", "Button", true, false):
		if button.text == title and not button.disabled: return true
	return false


func _camp(journey: Node) -> void:
	var player: CharacterBody3D = journey.world.player
	var session: RefCounted = journey.session
	journey._journal()
	_check(not _available(journey, "Set up camp") and _available(journey, "Wait for a while"),
		"the inn yard offers waiting but no wilderness camp")
	journey.dismiss_dialogue()
	await _walk_route(player, [Vector2(25, 9), Vector2(49, 33)], "the first bend outside the inn")
	player.action("jump")
	await _frames(5)
	journey._journal()
	_check(not player.is_on_floor() and not _available(journey, "Set up camp"), "cannot camp in midair")
	journey.dismiss_dialogue()
	await _frames(48)
	player.action("slot_2")
	player.action("ability")
	var ward: int = player.ward_ticks
	_check(ward > 0, "a temporary ward is active before camping")
	session.data.hp = 3
	session.data.stamina = 4
	session.data.magicka = 5
	var before: int = session.valley_ticks
	var state: int = journey.camp_rng.state
	journey._journal()
	if not _press_overlay(journey, "Set up camp"): return
	await _check_camp_layout(journey)
	journey._back()
	_check(journey.modal == "journal" and session.valley_ticks == before and session.data.hp == 3
		and journey.camp_rng.state == state, "cancelling returns to the Journal without rolling, healing or advancing time")
	journey.store.fail_write = true
	if not _press_overlay(journey, "Set up camp") or not _press_overlay(journey, "Sleep until dawn"): return
	journey.store.fail_write = false
	_check(session.valley_ticks == before and session.data.hp == 3 and session.data.stamina == 4
		and session.data.magicka == 5 and player.ward_ticks == ward and journey.camp_rng.state == state
		and not journey.world.patrol_danger(),
		"failed checkpoint rolls back the clock, roll and recovery")
	journey.dismiss_dialogue()
	await _sleep(journey)


func _check_camp_layout(journey: Node) -> void:
	var size := root.content_scale_size
	var scale: float = journey.settings.text_scale
	root.content_scale_size = Vector2i(640, 360)
	journey.settings.text_scale = 1.4
	journey.menu_theme = journey.UI.menu_theme(1.4)
	await _frames(3)
	journey._camp_menu()
	await _frames(7)
	var body: ScrollContainer = journey.overlay.find_children("*", "ScrollContainer", true, false)[0]
	_check(body.scroll_vertical == 0 and not body.get_v_scroll_bar().visible,
		"recovery, risk, checkpoint and both choices fit at 140 percent")
	root.content_scale_size = size
	journey.settings.text_scale = scale
	journey.menu_theme = journey.UI.menu_theme(scale)
	await _frames(3)


func _sleep(journey: Node) -> void:
	# Reproduce each die face once, leaving the interruption for actual combat.
	var session: RefCounted = journey.session
	var player: CharacterBody3D = journey.world.player
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var rolls := {}
	for attempt in 100:
		var start := rng.state
		var face := rng.randi_range(1, 6)
		rolls[face] = [start, rng.state]
		if rolls.size() == 6: break
	for face in [2, 3, 4, 5, 6, 1]:
		journey.camp_rng.state = rolls[face][0]
		session.data.hp = 2
		session.data.stamina = 8
		session.data.magicka = 7
		session.data.weapon_ready = false
		var before: int = session.valley_ticks
		var here := player.position
		journey._journal()
		if not _press_overlay(journey, "Set up camp") or not _press_overlay(journey, "Sleep until dawn"): return
		_check(journey.camp_rng.state == rolls[face][1], "one roll per confirmed camp")
		_check(session.data.hp == Session.MAX_HP and session.data.stamina == 100 and session.data.magicka == 100
			and player.position == here and player.ward_ticks == 0, "rest restores resources in place and ends the ward")
		var saved: RefCounted = journey.store.load_session(journey.slot)
		_check(saved != null and saved.valley_ticks == session.valley_ticks and saved.checkpoint == "wayfarers_rest",
			"sleep saves the new time at the existing checkpoint")
		if face != 1:
			_check(journey.playing() and not journey.world.patrol_danger()
				and session.valley_ticks == Session.Almanac.until(before, 6), "a quiet night ends at the next dawn")
		else:
			_check(session.valley_ticks > before and session.valley_ticks < Session.Almanac.until(before, 6),
				"an interrupted daytime camp advances into the night before dawn")
			await _fight(journey)
	# At the final tick of night there is no room to advance before daybreak.
	# An already-defeated post must neither prevent nor be reset by this fight.
	var first_fire: Node3D = journey.world.patrols.campfire
	var last_tick := Session.Almanac.until(session.valley_ticks, 6) - 1
	session.valley_ticks = last_tick
	session.record_patrol_health("night/0/0/6", 0)
	journey.camp_rng.state = rolls[1][0]
	journey._journal()
	if not _press_overlay(journey, "Set up camp") or not _press_overlay(journey, "Sleep until dawn"): return
	_check(session.valley_ticks == last_tick, "a last-tick ambush still takes place this night")
	await _fight(journey)
	_check(not is_instance_valid(first_fire), "camping again removes the previous fire")
	_check(not session.patrol_night() and session.patrols.snapshot(session.valley_ticks).keys() == ["night/0/0/6"]
		and session.patrol_health("night/0/0/6", 28) == 0, "camp casualties leave the regular patrol ledger alone")
	await _walk_route(player, [Vector2(25, 9), Vector2(8, 4)], "back towards the inn")
	_check(journey.world.patrols.campfire == null, "leaving the clearing removes the fire")


func _fight(journey: Node) -> void:
	var session: RefCounted = journey.session
	if not _check(journey.modal == "dialogue" and paused and session.patrol_night()
			and journey.world.patrol_danger(), "wake to a paused warning at night"): return
	var hunters: Array = journey.world.enemies.duplicate()
	_check(is_instance_valid(journey.world.patrols.campfire), "a fire lights the night encounter")
	_check(session.data.weapon_ready and journey.notice_seconds == 0,
		"wake ready for combat without a stale message from the last rest")
	_check(hunters.size() in [1, 2] and hunters.all(func(hunter): return hunter.engaged() and hunter.hp == hunter.max_hp),
		"one or two full-strength hunters start in pursuit")
	if not _press_overlay(journey, "Continue"): return
	journey._journal()
	_check(not _available(journey, "Set up camp") and not _available(journey, "Wait for a while"),
		"cannot sleep or wait away an ambush")
	journey.dismiss_dialogue()
	for frame in 300:
		if session.data.hp < Session.MAX_HP: break
		await physics_frame
	_check(session.data.hp < Session.MAX_HP, "camp hunters reach and wound a stationary player")
	var hp: int = session.data.hp
	for hunter in hunters: hunter.hit(hunter.hp)
	_check(session.data.hp == mini(hp + hunters.size(), Session.MAX_HP), "each defeated hunter grants one HP")
	await _frames(90)
	_check(not journey.world.patrol_danger(), "defeating the ambushers clears immediate danger")
