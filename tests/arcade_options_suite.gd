extends SceneTree

const Arcade = preload("res://src/arcade/run.gd")
const Profile = preload("res://src/arcade/profile.gd")
const Router = preload("res://src/input/router.gd")

class BlockedProfile extends Profile:
	var block := false

	func _replace_profile(temporary: String) -> Error:
		return ERR_CANT_CREATE if block else super._replace_profile(temporary)


var scratch := OS.get_cache_dir().path_join("embervale-arcade-options-%s" % Crypto.new().generate_random_bytes(8).hex_encode())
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
	return parent.find_children("*", "Label", true, false).any(func(label: Label) -> bool:
		return label.is_visible_in_tree() and label.text.contains(text))


func _medal_ids(rows: Array) -> Array:
	return rows.filter(func(row: Dictionary) -> bool: return row.earned).map(func(row: Dictionary) -> String: return row.id)


func _codes(host: Profile) -> String:
	var setups := [host.run_setup(Profile.MAX_SEED, Profile.STANDARD), host.run_setup(0, Profile.CROSSFIRE),
		host.run_setup(91, Profile.SPECIALIST), host.run_setup(91, Profile.RELAXED), Profile.daily_setup("2028-02-29")]
	for setup: Dictionary in setups:
		var code := Profile.setup_code(setup)
		var decoded := Profile.decode_setup_code("  %s\n" % code.to_lower())
		_check(not code.is_empty() and code.length() <= 34 and decoded.setup == setup and decoded.error.is_empty(),
			"Code round-trips the complete %s setup" % Profile.setup_label(setup))
	var specialist := Profile.setup_code(setups[2])
	var damaged := specialist.left(-1) + ("A" if specialist.right(1) != "A" else "B")
	var retired_body := specialist.left(-7).replace("EV%d-" % Profile.RULES_VERSION, "EV4-")
	var retired := "%s-%s" % [retired_body, retired_body.sha256_text().left(6).to_upper()]
	_check(Profile.decode_setup_code(damaged).error.contains("checksum")
		and Profile.decode_setup_code(retired).error.contains("earlier Survival Mode rules")
		and Profile.decode_setup_code("EV4-C-SPURIOUS").setup.is_empty(),
		"Import distinguishes checksum failure, retired rules and malformed input")
	return specialist


func _collection() -> void:
	var path := scratch.path_join("forms.json")
	var prior := Profile.daily_setup("2028-02-29")
	prior.rules = 4
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 5, "tickets": 91, "stage": 2, "clears": 3, "secrets": [1],
		"talents": {"heart": 3, "might": 1, "reach": 2}, "seed_records": [{"setup": prior, "runs": 1}]}))
	file.close()
	var profile := BlockedProfile.new(path)
	var setup := profile.run_setup(28, Profile.STANDARD)
	_check(setup.stage == 2 and setup.talents.heart == 3 and profile.tickets == 91 and profile.snapshot().forms.is_empty()
		and profile.last_seed_record().setup == prior and not Profile.can_retry(prior),
		"Keep the version five loadout and history without replaying old combat rules")
	profile.block = true
	profile.finish_run(80, 0, 0, 0, setup, 0, {"secret": true, "form": "war"})
	_check(Profile.new(path).snapshot().forms.is_empty(), "A failed settlement never publishes a partial collection")
	profile.block = false
	for form in ["war", "war", "storm", "invalid"]:
		profile.finish_run(80, 0, 0, 0, setup, 0, {"secret": true, "form": form})
	var saved := Profile.new(path)
	_check(saved.snapshot().forms == ["war", "storm"] and saved.tickets == 99 and saved.snapshot().stages[1].secret != "",
		"Only known forms settle, once each, alongside earlier discoveries and the wallet")


func _medals() -> void:
	var path := scratch.path_join("medals.json")
	var old_setup := Profile.daily_setup("2028-01-01")
	old_setup.rules = 2
	old_setup.erase("stage")
	old_setup.erase("talents")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 3, "tickets": 45, "runs": 1,
		"unlocked": ["lantern", "cheese"], "starter": "cheese", "seed_records": [
			{"setup": old_setup, "runs": 1, "best_time": 344.0, "best_kills": 400}]}))
	file.close()
	var profile := BlockedProfile.new(path)
	_check(profile.tickets == 45 and profile.starter == "cheese" and profile.last_seed_record().setup == old_setup
		and not Profile.can_retry(old_setup) and _medal_ids(profile.medals()).is_empty(),
		"Version three wallet, starter and earlier Daily date migrate without inferring Crown medals")
	var crossfire := profile.run_setup(91, Profile.CROSSFIRE)
	profile.finish_run(345.0, 130, 1, 0, crossfire, 0, {"crown_time": 345.0})
	_check(_medal_ids(profile.settled_medals) == ["first_crown"], "Exactly 5:45 earns the first Crown but misses the Crossfire deadline")
	var before := profile.tickets
	profile.block = true
	var outcome := {"crown_time": 344.9, "bounty_completed": true}
	_check(profile.finish_run(364, 250, 1, 0, crossfire, 6, outcome) == -1 and profile.settled_medals.is_empty()
		and Profile.new(path).tickets == before and _medal_ids(Profile.new(path).medals()) == ["first_crown"],
		"Failed publication leaves the Crossfire and bounty medals pending with their tickets")
	profile.block = false
	var awarded := profile.finish_run(364, 250, 1, 0, crossfire, 6, outcome)
	_check(awarded > 6 and _medal_ids(profile.settled_medals) == ["crossfire_crown", "overtime_bounty"]
		and Profile.new(path).tickets == before + awarded, "Retry publishes the medals and tickets together")
	profile.finish_run(364, 250, 1, 0, crossfire, 6, outcome)
	_check(profile.settled_medals.is_empty(), "Additional clear settles the run without duplicating medals")
	var first := Profile.daily_setup("2028-02-29")
	var second := Profile.daily_setup("2028-03-01")
	var third := Profile.daily_setup("2028-03-02")
	for setup: Dictionary in [first, first, second]:
		profile.finish_run(335.0, 180, 1, 0, setup, 0, {"crown_time": 335.0})
	for index in Profile.MAX_RECORDS:
		profile.finish_run(30, 2, 0, 0, profile.run_setup(index, Profile.STANDARD))
	var reloaded := Profile.new(path)
	_check(reloaded.medals()[-1].progress == "2 / 3 dates" and reloaded.seed_record(first).is_empty(),
		"Daily progress counts a date once and survives recent history eviction")
	reloaded.finish_run(335.0, 180, 1, 0, third, 0, {"crown_time": 335.0})
	_check(_medal_ids(reloaded.settled_medals) == ["daily_crowns"] and Profile.new(path).medals()[-1].progress == "3 / 3 dates",
		"The third distinct date grants the committed Daily medal")


func _play(shared_code: String) -> void:
	root.content_scale_size = Vector2i(960, 540)
	var game := Arcade.new()
	game.configure(Router.new(), {"text_scale": 1.4, "volume": 0.0, "bob": 0.0}, scratch.path_join("player.json"))
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	_check(_has_label(game.hud, "Survival Mode") and _has_label(game.hud, "The Turnip Commons")
		and _has_label(game.hud, game.profile.snapshot().next_goal),
		"The lobby identifies Survival Mode, the stage and its next goal")
	_press(game, "Challenges")
	_check(game.state == "lobby" and _has_label(game.hud, "Take 65% damage"), "The lobby explains Relaxed before launch")
	_press(game, "Relaxed")
	var relaxed := game.run_setup.duplicate(true)
	game._take_damage(20)
	_check(relaxed.challenge == Profile.RELAXED and game.health == 87 and is_equal_approx(game.invulnerable, 1.1),
		"Relaxed applies the smaller hit and longer recovery")
	game.elapsed = 45.0
	game._pause()
	_check(_has_label(game.hud, "1 ticket to bank"), "Pause shows the exact single ticket payout")
	game._finish("Run complete")
	_check(_has_label(game.hud, "+1 ticket ") and not _has_label(game.hud, "+1 tickets"), "Results use singular ticket wording")
	_check(game.run_earned == 1 and game.profile.tickets == 1 and game.profile.seed_record(relaxed).runs == 1,
		"Relaxed earns the regular wallet settlement and its own record")
	_press(game, "Retry seed")
	_check(game.run_setup == relaxed and game.health == 100, "Retry preserves the full Relaxed setup")
	game._finish("Run complete")
	_press(game, "Back to lobby")
	_check(_has_label(game.hud, "·   1 ticket") and not _has_label(game.hud, "1 tickets"), "The lobby shows the single banked ticket")
	_press(game, "Records")
	_press(game, "Enter setup code")
	var entry := game.hud.find_child("ArcadeSetupCodeEntry", true, false) as LineEdit
	if _check(entry != null, "The code page exposes a text field"):
		entry.text = "BAD CODE"
		_press(game, "Preview setup")
		_check(game.state == "setup_code" and _has_label(game.hud, "invalid"), "The lobby can recover from a bad code")
		entry = game.hud.find_child("ArcadeSetupCodeEntry", true, false) as LineEdit
		entry.grab_focus()
		entry.text = shared_code
		_tap(KEY_ENTER)
		await process_frame
		_check(game.state == "setup_preview" and _has_label(game.hud, "Starter · Legal Thunder")
			and _has_label(game.hud, "The Turnip Commons") and _has_label(game.hud, "No talents")
			and _has_label(game.hud, "Draft pool") and _has_label(game.hud, "Three-spell"),
			"Keyboard submission previews the imported starter, pool and preset before play")
		_press(game, "Play shared setup")
		_check(game.state == "run" and game.run_setup == Profile.decode_setup_code(shared_code).setup
			and game.rewards.ranks == {"thunder": 1} and game.profile.starter == "lantern" and game.profile.tickets == 1
			and game.profile.unlocked == ["lantern"], "A shared run uses its imported loadout and keeps local shop state intact")
		game._take_damage(20)
		_check(game.health == 80 and is_equal_approx(game.invulnerable, 0.72), "A shared Three-spell run uses the ordinary damage rules")
		game.elapsed = 325.0
		game.first_crown_at = 320.0
		game._finish("Run complete")
		await process_frame
		await process_frame
		_tap(KEY_UP)
		var copy := root.gui_get_focus_owner() as Button
		_check(_has_label(game.hud, "Medal earned · Crown Collector") and copy != null and copy.text == "Copy setup code",
			"Settled results show the new medal and expose setup copy by keyboard")
		_press(game, "Back to lobby")
		_press(game, "Records")
		_press(game, "Medals")
		_check(game.state == "medals" and _has_label(game.hud, "Earned") and _has_label(game.hud, "0 / 3 dates"),
			"The medals page shows earned status and the separate Daily goal")
	await _ordinary_modes(game)
	await _crowded_hud(game, Vector2i(960, 540), "Champion’s cache · 29 m NW")
	await _crowded_hud(game, Vector2i(720, 400), "Gravitational malpractice! XP crystals incoming.")
	await _pending_progress(game)
	await _progress_menus(game)
	await _compact_relaxed_preview(game)
	game.queue_free()
	await process_frame


func _ordinary_modes(game: Arcade) -> void:
	for caption in ["Start run", "Daily Trial"]:
		game._show_lobby()
		if caption == "Daily Trial":
			_press(game, "Challenges")
		_press(game, caption)
		game._take_damage(20)
		_check(game.health == 80 and is_equal_approx(game.invulnerable, 0.72), "%s keeps ordinary damage and recovery" % caption)


func _crowded_hud(game: Arcade, viewport_size: Vector2i, notice: String) -> void:
	root.content_scale_size = viewport_size
	await process_frame
	game.hud.update_controls("WASD", "Space", "Esc")
	game.hud.update_run({"elapsed": 162.0, "arena": "Test arena", "health": 100, "max_health": 100,
		"level": 12, "xp": 24, "xp_goal": 58, "sauce_seconds": 9, "lane_prompt": "Leave lane · 2 s",
		"objective": "Soup pot champion in 48 s", "sites": 2,
		"ward": "Ward · 10 m NW · 0/8 s · 33 s", "deflect": true, "notice": notice,
		"abilities": ["Disrespectful Lantern 5", "Wheel of Brie 5", "Bell of Bad Decisions 5",
			"Turnip Trebuchet 5", "Legal Thunder 5"]})
	await process_frame
	await process_frame
	var ward := game.hud._ward_label.get_global_rect()
	var sauce := game.hud._sauce_label.get_global_rect()
	var deflect := game.hud._deflect_label.get_global_rect()
	var vitals_card := game.hud._vitals.get_parent() as PanelContainer
	var clock_card := game.hud._ward_label.get_parent().get_parent().get_parent() as PanelContainer
	var mage := Rect2(root.get_visible_rect().get_center() - Vector2(25, 30), Vector2(50, 60))
	_check(game.hud._ward_label.is_visible_in_tree() and game.hud._sauce_label.is_visible_in_tree()
		and game.hud._deflect_label.is_visible_in_tree() and game.hud._notice.text == notice
		and root.get_visible_rect().encloses(ward) and root.get_visible_rect().encloses(sauce) and root.get_visible_rect().encloses(deflect)
		and not ward.intersects(sauce) and not clock_card.get_global_rect().intersects(vitals_card.get_global_rect())
		and not game.hud._notice_card.get_global_rect().intersects(mage) and not clock_card.get_global_rect().intersects(mage),
		"Large-text %s fits ward, sauce, deflect, vitals and notices around the mage (clock %s, vitals %s, sauce %s, ward %s, deflect %s, notice %s)" % [
			viewport_size, clock_card.get_global_rect(), vitals_card.get_global_rect(), sauce, ward, deflect,
			game.hud._notice_card.get_global_rect()])
	if viewport_size.x < 820:
		_check(game.hud._health_label.text == "HP 100/100" and game.hud._ability_label.text == "5 spells · See Pause",
			"Narrow vitals and spell count preserve room for notices and arena action")


func _pending_progress(game: Arcade) -> void:
	root.content_scale_size = Vector2i(960, 540)
	var profile := BlockedProfile.new(scratch.path_join("pending.json"))
	profile.block = true
	game.profile = profile
	game.elapsed = 325.0
	game.first_crown_at = 320.0
	game.ticket_drops = 3
	game._finish("Run complete")
	_press(game, "Discard unsaved rewards")
	_check(_has_label(game.hud, "tickets, records, medals and unlocks will be lost"),
		"Discard confirmation states the full consequence of losing settlement")
	_press(game, "Keep pending rewards")
	profile.block = false
	_press(game, "Retry saving rewards")
	_check(_has_label(game.hud, "Pickups, caches and ward +3") and _has_label(game.hud, "Medal earned · Crown Collector"),
		"Successful retry identifies the combined ticket source and new medal")


func _progress_menus(game: Arcade) -> void:
	root.content_scale_size = Vector2i(720, 400)
	game.profile = Profile.new(scratch.path_join("progress.json"))
	game.profile.finish_run(61, 78, 1, 3, game.profile.run_setup(37, Profile.STANDARD), 0, {"secret": true})
	game._show_lobby()
	for frame in 3:
		await process_frame
	var launch := root.gui_get_focus_owner() as Button
	_check(launch != null and launch.text == "Start run" and game.hud._results_scroll.get_global_rect().encloses(launch.get_global_rect()),
		"Initial 140% Start run selection fits inside the 720×400 lobby")
	_check(_has_label(game.hud, "Select The Jam Orchard in Stages"), "The lobby directs the player to their unlocked stage")
	_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	await process_frame
	await process_frame
	_check(_has_label(game.hud, "The Jam Orchard") and _has_label(game.hud, Profile.Progression.STAGES[2].requirement)
		and _has_label(game.hud, "Cleared") and _has_label(game.hud, Profile.Progression.STAGES[0].secret),
		"Stages shows cleared stages, collected secrets and the next locked destination")
	_tap(KEY_DOWN)
	await process_frame
	_tap(KEY_ENTER)
	await process_frame
	await process_frame
	var selected := root.gui_get_focus_owner()
	_check(game.profile.snapshot().stage == 1 and selected != null and selected.get_meta("focus_id", "") == "1"
		and game.hud._results_scroll.get_global_rect().encloses(selected.get_global_rect()),
		"Choosing a stage keeps the selected row visible")
	_tap(KEY_ESCAPE)
	_press(game, "Talents")
	await process_frame
	await process_frame
	var wallet := game.profile.tickets
	_tap(KEY_ENTER)
	await process_frame
	await process_frame
	_check(game.profile.tickets == wallet - 4 and _has_label(game.hud, "Heart  ·  1/5")
		and root.gui_get_focus_owner().get_meta("focus_id", "") == "heart",
		"Buying the first permanent rank refreshes its cost and preserves focus")
	_press(game, "Back to lobby")
	_press(game, "Start run")
	_check(game.arena.arena_name == "The Jam Orchard" and game.health == 108,
		"The purchased talent and selected stage carry into the next run")
	game.exploration.count = 2
	game._pause()
	_check(_has_label(game.hud, "Shrines 2/5") and _has_label(game.hud, "The Jam Orchard")
		and _has_label(game.hud, "tickets to bank") and _has_label(game.hud, Profile.Progression.STAGES[2].requirement),
		"Pause shows the hunt, payout and unlock target")
	_press(game, "Resume run")
	game.elapsed = 180.0
	game._pause()
	_check(_has_label(game.hud, "The Soup Fen secured"), "Pause marks a completed stage goal before settlement")
	game._finish("Run complete")
	_check(_has_label(game.hud, "Unlocked The Soup Fen") and _has_label(game.hud, "Beat the Crown in the Fen"),
		"Results show the new stage and next objective")
	await process_frame
	await process_frame
	var advance := root.gui_get_focus_owner() as Button
	_check(advance != null and advance.text == "Play The Soup Fen"
		and root.get_visible_rect().encloses(advance.get_global_rect()), "The newly opened stage is the primary action")
	_tap(KEY_ENTER)
	_check(game.state == "run" and game.run_setup.stage == 2 and game.profile.snapshot().stage == 2 and game.health == 108,
		"The new stage starts directly with permanent talents and remains selected")
	game.elapsed = 330.0
	game.first_crown_at = 325.0
	game._finish("Run complete")
	await process_frame
	await process_frame
	advance = root.gui_get_focus_owner() as Button
	_check(advance != null and advance.text == "Play The Unlicensed Cemetery"
		and game.hud._buttons.all(func(action: Button) -> bool:
			return action.text == "Copy setup code" or root.get_visible_rect().encloses(action.get_global_rect())),
		"The longest stage name and adjacent actions fit the compact 140% results screen")


func _compact_relaxed_preview(game: Arcade) -> void:
	root.content_scale_size = Vector2i(720, 400)
	await process_frame
	var setup := game.profile.run_setup(37, Profile.RELAXED)
	setup.pool.append("thunder")
	var code := Profile.setup_code(setup)
	game._show_lobby()
	_press(game, "Records")
	_press(game, "Enter setup code")
	var entry := game.hud.find_child("ArcadeSetupCodeEntry", true, false) as LineEdit
	entry.text = code
	_press(game, "Preview setup")
	await process_frame
	await process_frame
	var terms := game.hud.find_child("ArcadeSharePresetTerms", true, false) as Label
	var pool := game.hud.find_child("ArcadeSharedDraftPool", true, false) as Label
	var actions := game.hud._buttons
	var play := root.gui_get_focus_owner() as Button
	var scroll := game.hud._results_scroll
	_check(game.state == "setup_preview" and play != null and play.text == "Play shared setup"
		and terms != null and scroll.get_global_rect().encloses(terms.get_global_rect())
		and actions.all(func(action: Button) -> bool: return root.get_visible_rect().encloses(action.get_global_rect())),
		"720×400 large-text shared preview displays Relaxed terms and both reachable actions before Enter can launch")
	_tap(KEY_DOWN)
	await process_frame
	await process_frame
	_check(pool != null and scroll.get_global_rect().encloses(pool.get_global_rect()) and root.gui_get_focus_owner() == play,
		"Down reveals the entire shared pool and keeps the launch action focused")
	_tap(KEY_ENTER)
	_check(game.state == "run" and game.run_setup == Profile.decode_setup_code(code).setup,
		"Enter on the compact preview launches the exact shared Relaxed setup")


func _run() -> void:
	if not _check(DirAccess.make_dir_recursive_absolute(scratch) == OK, "Create isolated options test data"):
		quit(1)
		return
	var host := Profile.new(scratch.path_join("host.json"))
	host.finish_run(0, 0, 0, 150)
	host.purchase("thunder")
	var code := _codes(host)
	_collection()
	_medals()
	await _play(code)
	for name in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(name))
	DirAccess.remove_absolute(scratch)
	print("ARCADE_OPTIONS_RESULT ", JSON.stringify({"failures": failures}))
	quit(0 if failures.is_empty() else 1)
