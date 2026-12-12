extends SceneTree

const Campaign = preload("res://src/app/campaign_app.gd")
const Demo = preload("res://src/app/main.gd")
const Preferences = preload("res://src/input/preferences.gd")

class FixtureCampaign extends Campaign:
	var preference_file: String
	var writes := 0

	func _settings_path() -> String:
		return preference_file

	func _save_settings() -> void:
		writes += 1
		super._save_settings()

class FixtureDemo extends Demo:
	var preference_file: String

	func _settings_path() -> String:
		return preference_file

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, description: String) -> bool:
	checks += 1
	if not condition:
		failures.append(description)
		printerr("FAIL · " + description)
	return condition


func press_step(buttons: Array[Button], hint: String) -> bool:
	for button in buttons:
		if button.tooltip_text == hint:
			button.pressed.emit()
			return true
	return check(false, "Settings provides " + hint)


func press_button(buttons: Array[Button], caption: String) -> bool:
	for button: Button in buttons:
		if button.text == caption:
			button.pressed.emit()
			return true
	return check(false, "Settings offers " + caption)


func change_combat_key(campaign: FixtureCampaign, row: String, key: Key) -> void:
	if not press_button(campaign.buttons, row): return
	check(campaign.capture_hint.text.contains("Press a keyboard key"), "combat binding explains the keyboard input")
	var entry := InputEventKey.new()
	entry.physical_keycode = key
	entry.pressed = true
	campaign._input(entry)
	check(campaign.modal == "Confirm binding", "the entered combat key offers confirmation")
	press_button(campaign.buttons, "Apply binding")


func verify_migration(path: String) -> void:
	var loaded := {}
	var preferences := Preferences.new()
	preferences.load_into(loaded, path)
	check(loaded.volume == 0.5 and loaded.music_volume == 0.4, "new profiles start with effects above music")
	for level in [0.0, 0.25, 1.0]:
		check(Preferences.new().save({"volume": level}, path), "write an old single-volume profile")
		preferences.load_into(loaded, path)
		var expected := minf(0.4, level * 0.8)
		check(loaded.volume == level and is_equal_approx(loaded.music_volume, expected),
			"an old profile keeps its effects mix and any mute or quieter level")
		loaded.volume = 0.5
		check(preferences.save(loaded, path), "edit effects on the migrated profile")
		preferences.load_into(loaded, path)
		check(is_equal_approx(loaded.music_volume, expected), "changing effects leaves migrated music alone")
	for value in ["corrupt", -1, 2]:
		Preferences.new().save({"volume": 0.0, "music_volume": value}, path)
		preferences.load_into(loaded, path)
		check(loaded.music_volume == (0.4 if value is String else clampf(value, 0, 1)),
			"music reloads with a valid gain")


func verify_sliders(path: String) -> void:
	var campaign := FixtureCampaign.new()
	campaign.preference_file = path
	root.add_child(campaign)
	campaign._settings_menu()
	for frame in 4: await process_frame
	var effects := campaign.panel.find_child("SoundEffectsSlider", true, false) as HSlider
	var music := campaign.panel.find_child("MusicSlider", true, false) as HSlider
	if check(effects != null and music != null, "Settings offers separate sound effects and music sliders"):
		var direction := InputEventJoypadButton.new()
		direction.button_index = JOY_BUTTON_DPAD_RIGHT
		direction.pressed = true
		root.push_input(direction, true)
		direction.pressed = false
		root.push_input(direction, true)
		check(is_equal_approx(effects.value, 0.6) and is_equal_approx(music.value, 0.4),
			"the D-pad adjusts the focused effects row alone")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_DOWN
		key.pressed = true
		root.push_input(key, true)
		key.pressed = false
		root.push_input(key, true)
		key.physical_keycode = KEY_LEFT
		key.pressed = true
		root.push_input(key, true)
		key.pressed = false
		root.push_input(key, true)
		check(is_equal_approx(effects.value, 0.6) and is_equal_approx(music.value, 0.3),
			"the arrow keys can move to the music row and lower it")
		var before := campaign.writes
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = music.get_global_rect().get_center()
		mouse.pressed = true
		root.push_input(mouse, true)
		var drag := InputEventMouseMotion.new()
		drag.button_mask = MOUSE_BUTTON_MASK_LEFT
		drag.position = mouse.position + Vector2(music.size.x, 0)
		root.push_input(drag, true)
		check(campaign.settings.music_volume == 1.0 and before == campaign.writes,
			"a pointer drag previews music while deferring the disk write")
		mouse.pressed = false
		mouse.position = drag.position
		root.push_input(mouse, true)
		check(campaign.writes == before + 1, "releasing the thumb saves once")
		effects.value = 0.0
		check(campaign.buttons[0].accessibility_description == "Muted" and campaign.buttons[2].accessibility_description == "100%",
			"focusable controls expose their current level")
		campaign.buttons[0].grab_focus()
		campaign._move_focus("ui_down")
		check(campaign.buttons[2].has_focus(), "Down moves to the next channel without changing either value")
		var saved := {}
		Preferences.new().load_into(saved, path)
		check(saved.music_volume == 1.0 and saved.volume == 0.0, "a muted effects mix leaves music at full volume on reload")
	campaign.queue_free()
	await process_frame


func verify_menu_writes(path: String) -> void:
	var campaign := FixtureCampaign.new()
	campaign.preference_file = path
	root.add_child(campaign)
	var demo := FixtureDemo.new()
	demo.preference_file = path
	root.add_child(demo)

	check(campaign.settings.volume == 0.5 and demo.settings.volume == 0.5 and demo.slot == "old-demo",
		"both entry points read the same initial settings")
	demo.slot = "recent-demo"
	demo._settings_menu(true)
	if press_step(demo.menu_buttons, "Decrease sound effects"):
		check(is_equal_approx(demo.settings.volume, 0.4), "the standalone settings menu applies the volume")
		press_step(demo.menu_buttons, "Increase music")
		check(is_equal_approx(demo.settings.music_volume, 0.5) and is_equal_approx(demo.settings.volume, 0.4),
			"the standalone music slider is independent")
		campaign._settings_menu()
		if press_step(campaign.buttons, "Increase text size"):
			var reopened := {}
			Preferences.new().load_into(reopened, path)
			check(is_equal_approx(reopened.volume, 0.4) and is_equal_approx(reopened.music_volume, 0.5)
				and is_equal_approx(reopened.text_scale, 1.1)
				and reopened.get("last_slot") == "recent-demo" and reopened.get("future_ui") == {"enabled": true},
				"the older campaign menu saves its own edit and preserves the standalone changes")
	campaign.router.source = "controller"
	campaign._rebind_menu()
	change_combat_key(campaign, "Quick attack key  ·  X", KEY_N)
	change_combat_key(campaign, "Guard key  ·  Tab", KEY_U)
	var combat_preferences := {}
	Preferences.new().load_into(combat_preferences, path)
	check(combat_preferences.get("keys", {}).get("primary") == KEY_N
		and combat_preferences.get("keys", {}).get("guard") == KEY_U
		and campaign.router.hint("primary") == "N / LMB" and campaign.router.hint("guard") == "U / RMB",
		"confirming the keyboard combat rows publishes the same bindings shown in play")
	if press_button(campaign.buttons, "Restore default bindings"):
		press_button(campaign.buttons, "Restore defaults")
	combat_preferences.clear()
	Preferences.new().load_into(combat_preferences, path)
	check(not combat_preferences.has("keys") and campaign.router.rebind_hint("primary") == "X"
		and campaign.router.rebind_hint("guard") == "Tab" and combat_preferences.get("last_slot") == "recent-demo",
		"reset restores the keyboard combat defaults while retaining unrelated settings")
	campaign.queue_free()
	demo.queue_free()
	await process_frame


func run() -> void:
	var scratch := OS.get_cache_dir().path_join("embervale-settings-" + Crypto.new().generate_random_bytes(8).hex_encode())
	var path := scratch.path_join("settings.json")
	if check(DirAccess.make_dir_recursive_absolute(scratch) == OK, "create a private settings directory"):
		verify_migration(scratch.path_join("legacy.json"))
		await verify_sliders(scratch.path_join("sliders.json"))
		if check(Preferences.new().save({"volume": 0.5, "last_slot": "old-demo", "future_ui": {"enabled": true}}, path),
				"write the initial shared settings"):
			await verify_menu_writes(path)
		for file in DirAccess.get_files_at(scratch): DirAccess.remove_absolute(scratch.path_join(file))
		DirAccess.remove_absolute(scratch)
	print("SETTINGS_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
