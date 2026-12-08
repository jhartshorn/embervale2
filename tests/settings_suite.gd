extends SceneTree

const Campaign = preload("res://src/app/campaign_app.gd")
const Demo = preload("res://src/app/main.gd")
const Preferences = preload("res://src/input/preferences.gd")

class FixtureCampaign extends Campaign:
	var preference_file: String

	func _settings_path() -> String:
		return preference_file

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
	if press_step(demo.menu_buttons, "Decrease volume"):
		check(is_equal_approx(demo.settings.volume, 0.4), "the standalone settings menu applies the volume")
		campaign._settings_menu()
		if press_step(campaign.buttons, "Increase text size"):
			var reopened := {}
			Preferences.new().load_into(reopened, path)
			check(is_equal_approx(reopened.volume, 0.4) and is_equal_approx(reopened.text_scale, 1.1)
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
		if check(Preferences.new().save({"volume": 0.5, "last_slot": "old-demo", "future_ui": {"enabled": true}}, path),
				"write the initial shared settings"):
			await verify_menu_writes(path)
		for file in DirAccess.get_files_at(scratch): DirAccess.remove_absolute(scratch.path_join(file))
		DirAccess.remove_absolute(scratch)
	print("SETTINGS_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
