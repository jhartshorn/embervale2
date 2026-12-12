extends SceneTree

const Arcade = preload("res://src/arcade/run.gd")
const Profile = preload("res://src/arcade/profile.gd")
const PublicationLock = preload("res://src/arcade/profile_publication_lock.gd")
const Rewards = preload("res://src/arcade/rewards.gd")
const Router = preload("res://src/input/router.gd")

class ProfileAtPublication extends Profile:
	var before_replace: Callable
	var fail_replace := false

	func _replace_profile(temporary: String) -> Error:
		if before_replace.is_valid():
			var callback := before_replace
			before_replace = Callable()
			callback.call()
		if fail_replace: return ERR_CANT_CREATE
		return super._replace_profile(temporary)


var scratch := OS.get_cache_dir().path_join("embervale-arcade-replay-%s" % Crypto.new().generate_random_bytes(8).hex_encode())
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> bool:
	if not condition:
		failures.append(description)
		printerr("FAIL: ", description)
	return condition


func _press(game: Arcade, caption: String) -> bool:
	for button: Button in game.hud._buttons:
		if button.text == caption and button.is_visible_in_tree() and not button.disabled:
			button.pressed.emit()
			return true
	return _check(false, "Visible action: %s" % caption)


func _tap(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event, true)
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	root.push_input(release, true)


func _has_label(parent: Node, text: String) -> bool:
	if parent == null:
		return false
	return parent.find_children("*", "Label", true, false).any(func(label: Label) -> bool:
		return label.is_visible_in_tree() and label.text.contains(text))


func _daily_records() -> void:
	var first := Profile.daily_setup("2028-02-29")
	var second := Profile.daily_setup("2028-03-01")
	_check(Profile.can_retry(first) and Profile.can_retry(second) and first.seed != second.seed
		and first == Profile.daily_setup("2028-02-29") and first.pool.size() == Rewards.WEAPONS.size(),
		"Daily Trial uses a repeatable calendar date and a common spell pool")
	_check(Profile.daily_setup("2026-02-29").is_empty() and Profile.daily_setup("2028-+2-29").is_empty()
		and Profile.daily_setup("2028-04-31").is_empty(), "Daily Trial rejects invalid calendar dates")
	var changed := first.duplicate(true)
	changed.day = second.day
	_check(not Profile.can_retry(changed), "A replay cannot pair a Daily Trial date with another day's seed")
	var path := scratch.path_join("records.json")
	var profile := Profile.new(path)
	var standard := profile.run_setup(first.seed, Profile.STANDARD)
	profile.finish_run(80.0, 7, 0, 0, first)
	profile.finish_run(120.0, 9, 0, 0, standard)
	profile.finish_run(160.0, 4, 0, 0, second)
	profile = Profile.new(path)
	_check(profile.seed_record(first).best_time == 80.0 and profile.seed_record(second).best_kills == 4
		and profile.seed_record(standard).best_kills == 9, "Daily dates and Standard records keep separate bests")
	var history := profile.recent_seed_records()
	history[0].setup.day = "2050-12-31"
	_check(profile.last_seed_record().setup == second, "History snapshots keep saved setups isolated from UI changes")


func _payout_breakdown() -> void:
	var profile := Profile.new(scratch.path_join("wallet-limit.json"))
	profile.finish_run(0, 0, 0, Profile.MAX_COUNTER - 1)
	var setup := profile.run_setup(37, Profile.STANDARD)
	var estimate := profile.ticket_breakdown(620.0, 130, 1, 5, 6)
	_check(estimate == {"time": 15, "kills": 2, "champions": 2, "pickups": 5,
		"milestones": 12, "bonus": 6, "total": 1, "capped": 41}, "Payout details account for every earned and capped ticket")
	_check(profile.finish_run(620.0, 130, 1, 5, setup, 6) == 1 and profile.settled_ticket_breakdown == estimate,
		"Results use the cap applied when the run was saved")
	profile.finish_run(590.0, 136, 0, 0, setup)
	_check(profile.previous_settled_record.best_time == 620.0 and profile.previous_settled_record.best_kills == 130
		and profile.seed_record(setup).best_kills == 136, "A new result can compare both records before updating them")


func _play() -> void:
	var path := scratch.path_join("play.json")
	var game := Arcade.new()
	game.configure(Router.new(), {"text_scale": 1.4, "volume": 0.0, "bob": 0.0}, path)
	game.profile.finish_run(0, 0, 0, 150)
	game.profile.purchase("thunder")
	var retired := game.profile.run_setup(88, Profile.CROSSFIRE)
	retired.rules = 1
	game.profile.finish_run(89.0, 7, 0, 0, retired)
	root.content_scale_size = Vector2i(1280, 720)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	await _stale_daily_lobby(game)
	if not _press(game, "Daily Trial") or not _check(game.state == "run", "The lobby launches its advertised Daily Trial"):
		game.queue_free()
		return
	var daily := game.run_setup.duplicate(true)
	_check(daily == Profile.daily_setup(daily.day) and game.rewards.ranks == {daily.starter: 1}
		and daily.challenge == Profile.DAILY and not game.horde.crossfire,
		"The Daily Trial applies its public setup despite the equipped shop starter")
	root.content_scale_size = Vector2i(960, 540)
	await process_frame
	await _reroll_and_hud(game)
	await _scroll_with_touch(game)
	game.elapsed = 45.0
	game.kills = 4
	game._pause()
	var pause_spells := game.hud.find_child("BuildSpells", true, false)
	_check(pause_spells != null and pause_spells.get_children().any(func(row: Node) -> bool:
		return _has_label(row, "Turnip Trebuchet") and _has_label(row, "Pairing with Forbidden Gravy")),
		"The pause build associates the active pairing with its spell")
	_press(game, "End run")
	_press(game, "End run")
	var spells := game.hud.find_child("BuildSpells", true, false)
	_check(game.state == "results" and _has_label(game.hud, "Daily Trial · %s UTC" % daily.day)
		and _has_label(spells, "0 damage · 0 KOs") and _has_label(game.hud, "Survival +1"),
		"The Daily Trial results show the date, credited tickets and even an unused spell")
	_press(game, "Back to lobby")
	_press(game, "Records")
	if _press(game, "Run history"):
		_check(game.state == "history" and _has_label(game.hud, "Earlier rules")
			and game.hud._buttons.filter(func(button: Button) -> bool: return button.text == "Retry seed").size() == 1,
			"History keeps the earlier-rules entry visible with no replay action")
		_press(game, "Retry seed")
		_check(game.state == "run" and game.run_setup == daily and game.elapsed == 0.0,
			"History starts the exact Daily Trial setup on a fresh timeline")
		game.elapsed = 85.0
		game.kills = 8
		game._finish("Run complete")
		_check(_has_label(game.hud, "New setup best · survival time and KOs"), "Record improvements appear only against an earlier comparable attempt")
	_check(Profile.new(path).seed_record(daily).get("runs") == 2, "Daily Trial attempts survive a profile reload")
	await _history_focus(game)
	game.queue_free()
	await process_frame


func _history_focus(game: Arcade) -> void:
	game.profile = Profile.new(scratch.path_join("full-history.json"))
	for index in Profile.MAX_RECORDS:
		var setup := game.profile.run_setup(1000 + index, Profile.CROSSFIRE)
		if index % 3 == 1:
			setup.rules = 1
		game.profile.finish_run(20.0 + index, index, 0, 0, setup)
	game._show_lobby()
	_press(game, "Records")
	_press(game, "Run history")
	var ordered := true
	for index in range(Profile.MAX_RECORDS - 1, -1, -1):
		await process_frame
		await process_frame
		var focused := root.gui_get_focus_owner()
		ordered = ordered and focused != null and focused.accessibility_name.ends_with("%08X" % (1000 + index))
		ordered = ordered and game.hud._results_scroll.get_global_rect().encloses(focused.get_global_rect())
		ordered = ordered and (focused is Button) == (index % 3 != 1)
		_tap(KEY_DOWN)
	await process_frame
	var lobby := root.gui_get_focus_owner() as Button
	_check(ordered and lobby != null and lobby.text == "Back to lobby" and root.get_visible_rect().encloses(lobby.get_global_rect()),
		"Keyboard Down follows all 24 history rows, including earlier rules, before reaching the fixed footer")
	_tap(KEY_UP)
	await process_frame
	_tap(KEY_ENTER)
	_check(game.state == "run" and game.run_setup.seed == 1000 and game.horde.crossfire,
		"Keyboard Up returns from the history footer to retry the oldest setup exactly")


func _stale_daily_lobby(game: Arcade) -> void:
	var stale_daily := Profile.daily_setup("2000-01-01")
	game.hud.show_lobby(game.profile.snapshot(), game.profile.shop(), stale_daily)
	_press(game, "Challenges")
	_press(game, "Daily Trial")
	await process_frame
	await process_frame
	var day_notice := game.hud.find_child("ArcadeDailyNotice", true, false) as Label
	var day_setup := game.hud.find_child("ArcadeDailySetup", true, false) as Label
	var focused := root.gui_get_focus_owner() as Button
	_check(game.state == "lobby" and focused != null and focused.text == "Daily Trial"
		and day_notice != null and day_setup != null and day_setup.text.contains(Profile.daily_setup().day),
		"A stale daily action refreshes the date and focuses the new trial before launching")
	_check(day_notice != null and day_setup != null and root.get_visible_rect().encloses(day_notice.get_global_rect())
		and root.get_visible_rect().encloses(day_setup.get_global_rect()),
		"At 1280 × 720, the large-text lobby shows the updated date and starter with the focused action (%s, %s in %s)" % [
			day_notice.get_global_rect() if day_notice != null else Rect2(), day_setup.get_global_rect() if day_setup != null else Rect2(),
			root.get_visible_rect()])


func _reroll_and_hud(game: Arcade) -> void:
	game.rewards.add_choice()
	game._show_upgrades()
	await process_frame
	await process_frame
	var reroll := game.hud._reroll_button
	var reroll_rect := reroll.get_global_rect() if reroll != null else Rect2()
	if _check(reroll != null and root.get_visible_rect().encloses(reroll_rect),
			"Compact large-text draft keeps its reroll action visible (%s inside %s)" % [reroll_rect, root.get_visible_rect()]):
		var point := reroll.get_global_rect().get_center()
		var available := game.rewards.rerolls_left
		var pending := game.rewards.pending
		game.hud.touch_upgrade_at(point)
		_check(game.rewards.rerolls_left == available and game.hud._upgrade_confirm_hint.text == "Tap again to reroll",
			"Tapping reroll previews the spend before it changes the draft")
		game.hud.touch_upgrade_at(point)
		_check(game.rewards.rerolls_left == available - 1 and game.rewards.pending == pending and game.state == "upgrade",
			"The second tap spends one reroll and keeps the level-up active")
	game._choose_upgrade(game.rewards.choices()[0].id)
	await _check_crowded_hud(game, Vector2i(1280, 720))
	await _check_crowded_hud(game, Vector2i(960, 540))


func _check_crowded_hud(game: Arcade, viewport_size: Vector2i) -> void:
	root.content_scale_size = viewport_size
	await process_frame
	game.hud.update_controls("Left stick", "R1", "Start")
	game.hud.update_run({"arena": "Test arena", "elapsed": 315.0, "boss_max_health": 100, "boss_health": 30, "boss_count": 2,
		"boss_enraged": true, "lane_prompt": "Leave lane · 2 s", "notice": "Gravitational malpractice! XP crystals incoming.",
		"objective": "Overtime bounty · 98 / 120 KOs · 4 s", "abilities": ["Disrespectful Lantern 5",
			"Wheel of Brie 5", "Bell of Bad Decisions 5", "Turnip Trebuchet 5", "Legal Thunder 5"]})
	await process_frame
	await process_frame
	var notice_rect := game.hud._notice_card.get_global_rect()
	var boss_rect := game.hud._boss_card.get_global_rect()
	var objective_rect := game.hud._objective.get_global_rect()
	var warning_rect := game.hud._lane_label.get_global_rect()
	var mage_area := Rect2(root.get_visible_rect().get_center() - Vector2(25, 30), Vector2(50, 60))
	_check(game.hud._boss_label.text.ends_with("Enraged") and game.hud._lane_label.is_visible_in_tree()
		and game.hud._notice.is_visible_in_tree() and game.hud._objective.is_visible_in_tree()
		and root.get_visible_rect().encloses(notice_rect)
		and not boss_rect.intersects(warning_rect) and not boss_rect.intersects(objective_rect)
		and not boss_rect.intersects(mage_area) and not notice_rect.intersects(mage_area)
		and not game.hud._powers_card.get_global_rect().intersects(notice_rect)
		and not game.hud._controls_label.get_global_rect().intersects(notice_rect)
		and not game.hud._pause_button.get_global_rect().intersects(notice_rect),
		"%s HUD shows the Crown, lane and bounty above the mage and keeps the pickup notice clear below (%s, %s, %s)" % [
			viewport_size, boss_rect, notice_rect, mage_area])


func _scroll_with_touch(game: Arcade) -> void:
	root.content_scale_size = Vector2i(720, 400)
	await process_frame
	# The two evolution choices now fit without scrolling. Swipe a full draft.
	game.rewards.add_choice()
	game._show_upgrades()
	await process_frame
	await process_frame
	var body := game.hud._upgrade_scroll
	var area := body.get_global_rect()
	var finger := InputEventScreenTouch.new()
	finger.index = 4
	finger.pressed = true
	finger.position = Vector2(area.end.x - 42, area.end.y - 20)
	root.push_input(finger, true)
	var drag := InputEventScreenDrag.new()
	drag.index = finger.index
	drag.relative = Vector2(0, -110)
	drag.position = finger.position + drag.relative
	root.push_input(drag, true)
	var release := finger.duplicate() as InputEventScreenTouch
	release.pressed = false
	release.position = drag.position
	root.push_input(release, true)
	await process_frame
	_check(body.scroll_vertical > 0 and game.state == "upgrade" and game.rewards.pending == 1,
		"A raw touch swipe scrolls large-text choices without selecting an upgrade (%d, %d, %s, %d, %s)" % [
			body.scroll_vertical, game.upgrade_touch_scroll, game.state, game.rewards.pending, area])
	game._choose_upgrade(game.rewards.choices()[0].id)
	game.rewards.ranks.turnip = Rewards.MAX_WEAPON_RANK
	game.rewards.ranks.gravy = Rewards.PAIRING_RANK
	game.rewards.evolved_spell = "turnip"
	game.rewards.add_choice()
	game._show_upgrades()
	await process_frame
	game._choose_upgrade(game.rewards.choices()[0].id)
	root.content_scale_size = Vector2i(960, 540)
	await process_frame


func _check_bounty_retry() -> void:
	var game := Arcade.new()
	game.configure(Router.new(), {"volume": 0.0, "bob": 0.0}, scratch.path_join("bounty.json"))
	root.add_child(game)
	game.start_run(351)
	game.set_process(false)
	game.set_physics_process(false)
	for x in [-3.0, 3.0]:
		var crown := game.horde.spawn(&"boss", Vector2(x, 0), 20, true)
		crown.hp = 0.0
	game._collect_defeats()
	var invitations := game.drops.filter(func(drop): return drop.invitation)
	var first := game.cashout_cache
	_check(invitations.size() == 2 and first in invitations, "Overlapping Crowns drop two protected invitations")
	if first != null:
		game.drops.erase(first)
		game._collect(first)
	_check(game.cashout_cache != null and game.cashout_cache != first and game.cashout_queued,
		"Collecting a Crown cache queues its decision and leaves the other invitation tracked")
	game.elapsed = 300.0
	game.kills = 250
	game.state = "cashout"
	_check(game._overtime_terms().contains("120 KOs in 35 s"), "The first Crown offers the timed bounty")
	game._action("continue_run", null)
	var deadline := game.bounty_deadline
	game._action("continue_run", null)
	_check(game.bounty_start_kills == 250 and game.bounty_deadline == deadline and deadline == 335.0,
		"Repeated activation has no effect")
	game.elapsed = 320.0
	game.state = "cashout"
	_check(game._overtime_terms().contains("0/120 KOs") and not game._overtime_terms().contains("extra tickets"),
		"A second cache during an active attempt shows its current progress")
	game._action("continue_run", null)
	_check(game.bounty_deadline == deadline, "A later cache cannot restart an active attempt")
	game.kills = 369
	game.elapsed = deadline
	game._check_bounty(1.0 / 60.0)
	_check(game._bounty_result().contains("expired") and game.bounty_tickets == 0,
		"An expired attempt preserves zero bonus")
	game.elapsed = 600.0
	game.state = "cashout"
	_check(game._overtime_terms().contains("120 KOs in 35 s"), "A later Crown offers another chance after expiry")
	game._action("continue_run", null)
	_check(game.bounty_deadline == 635.0 and game.bounty_start_kills == 369,
		"The new attempt starts from the current clock and KOs")
	game.elapsed = 635.0
	game.kills += Arcade.OVERTIME_BOUNTY_KOS
	game._check_bounty(1.0 / 60.0)
	game._finish("The horde got you")
	game._save_result()
	_check(game.profile.runs == 1 and game.profile.settled_ticket_breakdown.bonus == Arcade.OVERTIME_BOUNTY_TICKETS,
		"The retried bounty can succeed at the deadline and settles once on defeat")
	game.queue_free()


func _run_profile_worker(args: PackedStringArray) -> void:
	if args.size() != 4:
		quit(2)
		return
	var path := args[2]
	var contender := Profile.new(path)
	var setup := contender.run_setup(112, Profile.CROSSFIRE)
	match args[1]:
		"contend":
			for attempt in 3:
				_check(contender.finish_run(120.0, 65, 0, 0, setup) == -1 and contender.error.contains("busy"),
					"A repeated write reports the live lock in the other process")
			var independent := Profile.new(args[3])
			_check(independent.finish_run(40, 0, 0, 0) == 1 and independent.runs == 1,
				"A second profile path can publish while the first is owned")
		"abandon":
			_check(not PublicationLock.acquire(path).is_empty(), "A separate process can leave ownership behind")
		"retry":
			_check(contender.finish_run(120.0, 65, 0, 0, setup) == 4,
				"The contender settles the same result after the owner has published")
		_:
			quit(2)
			return
	quit(0 if failures.is_empty() else 1)


func _profile_worker(mode: String, path: String, independent: String = "") -> bool:
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path",
		ProjectSettings.globalize_path("res://"), "--script", "res://tests/arcade_replay_suite.gd", "--",
		"--profile-worker", mode, path, independent], output, true)
	if code != 0:
		printerr("Profile worker ", mode, " returned ", code, "\n", "".join(output))
	return code == 0


func _check_profile_lock() -> void:
	if OS.get_name() != "macOS": return
	var path := scratch.path_join("competing.json")
	var independent := scratch.path_join("independent.json")
	var owner := ProfileAtPublication.new(path)
	_check(owner.finish_run(0, 0, 0, 20) == 20, "Establish a previously settled balance")
	var original := FileAccess.get_file_as_bytes(path)
	owner.before_replace = func():
		_check(DirAccess.dir_exists_absolute(PublicationLock.path_for(path)),
			"Ownership covers the gap between comparison and rename")
		_check(_profile_worker("contend", path, independent),
			"A separate process is refused in that gap and can still write another profile")
		_check(FileAccess.get_file_as_bytes(path) == original,
			"Neither the owner nor the refused writer has changed the published bytes before rename")
	var setup := owner.run_setup(111, Profile.STANDARD)
	_check(owner.finish_run(600, 130, 0, 1, setup, 6) == 36 and not DirAccess.dir_exists_absolute(PublicationLock.path_for(path)),
		"The owner publishes the updated outcome and releases the lock")
	_check(_profile_worker("retry", path), "A busy result can be retried after release")
	var latest := Profile.new(path)
	var contender_setup := latest.run_setup(112, Profile.CROSSFIRE)
	_check(latest.tickets == 60 and latest.runs == 3 and latest.seed_record(setup).runs == 1
		and latest.seed_record(contender_setup).runs == 1 and Profile.new(independent).tickets == 1,
		"Both results and the unrelated profile retain their exact credits")

	var lock_path := PublicationLock.path_for(path)
	_check(_profile_worker("abandon", path) and DirAccess.dir_exists_absolute(lock_path),
		"An exited separate process leaves a real stale lock")
	_check(owner.finish_run(40, 0, 0, 0) == 1 and owner.tickets == 61 and not DirAccess.dir_exists_absolute(lock_path),
		"A verified dead owner cannot block the next save")

	var unsafe := lock_path.path_join("unknown")
	_check(DirAccess.make_dir_absolute(lock_path) == OK, "Stage unknown lock contents")
	var marker := FileAccess.open(unsafe, FileAccess.WRITE)
	if marker != null:
		marker.store_string("leave this data")
		marker.close()
	var prior := FileAccess.get_file_as_bytes(path)
	_check(owner.finish_run(80, 0, 0, 0) == -1 and FileAccess.get_file_as_bytes(path) == prior
		and FileAccess.get_file_as_string(unsafe) == "leave this data",
		"Unverifiable ownership leaves the profile and unfamiliar lock data intact")
	DirAccess.remove_absolute(unsafe)
	# Exercise recovery from the empty directory left by interrupted release.
	owner.fail_replace = true
	_check(owner.finish_run(80, 0, 0, 0) == -1 and FileAccess.get_file_as_bytes(path) == prior
		and not DirAccess.dir_exists_absolute(lock_path),
		"A failed rename preserves the original and releases ownership")
	owner.fail_replace = false
	_check(owner.finish_run(80, 0, 0, 0) == 2 and owner.tickets == 63,
		"Retry after a rejected rename credits the pending outcome once")

	var damaged_path := scratch.path_join("damaged-competing.json")
	var damaged := FileAccess.open(damaged_path, FileAccess.WRITE)
	if not _check(damaged != null, "Stage isolated malformed Arcade data"): return
	damaged.store_string("bad profile")
	damaged.close()
	var damaged_owner := PublicationLock.acquire(damaged_path)
	var recovery := Profile.new(damaged_path)
	_check(not damaged_owner.is_empty() and recovery.finish_run(80, 0, 0, 0) == -1
		and FileAccess.get_file_as_string(damaged_path) == "bad profile",
		"A busy writer cannot repair a damaged profile")
	PublicationLock.release(damaged_path, damaged_owner)
	var awarded := recovery.finish_run(80, 0, 0, 0)
	var archives := Array(DirAccess.get_files_at(scratch)).filter(func(file: String) -> bool:
		return file.begins_with("damaged-competing.json.") and file.ends_with(".recovery"))
	_check(awarded == 2 and recovery.tickets == 2 and archives.size() == 1
		and FileAccess.get_file_as_string(scratch.path_join(archives[0])) == "bad profile",
		"Retry publishes one award and keeps an exact archive of the damaged bytes")


func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	if not arguments.is_empty() and arguments[0] == "--profile-worker":
		_run_profile_worker(arguments)
		return
	if not _check(DirAccess.make_dir_recursive_absolute(scratch) == OK, "Create isolated replay test data"):
		quit(1)
		return
	_daily_records()
	_payout_breakdown()
	_check_profile_lock()
	await _play()
	_check_bounty_retry()
	for file in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file))
	DirAccess.remove_absolute(scratch)
	print("ARCADE_REPLAY_RESULT ", JSON.stringify({"failures": failures}))
	quit(0 if failures.is_empty() else 1)
