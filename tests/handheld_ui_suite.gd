extends "res://tests/authored_campaign_suite.gd"
## Use a separate profile and Godot's actual input dispatch, including the
## Android Back key + lifecycle pair. No Android device or controller required.

const Router := preload("res://src/input/router.gd")
const DEVICE := 9
const TITLE_ACTIONS := ["Story Mode", "Survival Mode", "Settings", "Quit Game"]


func _press(id: int) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = DEVICE
		event.button_index = id
		event.pressed = down
		Input.parse_input_event(event)
		await _frames(4)


func _trigger(value: float, axis := JOY_AXIS_TRIGGER_LEFT) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = DEVICE
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	await _frames(4)


func _focused(caption: String) -> bool:
	var item := root.gui_get_focus_owner() as Button
	return item != null and item.text == caption and root.get_visible_rect().encloses(item.get_global_rect())


func _run() -> void:
	var app := App.new()
	root.add_child(app)
	var path := OS.get_cache_dir().path_join("embervale-handheld-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	app.store = LegacyStore.new(path.path_join("procedural"))
	app.authored_store = ReplayStore.new(path.path_join("authored"))
	app.settings.text_scale = 1.4
	app.settings.volume = 0.0
	app.router = Router.new({"glyphs": "south_b"})
	app.router._controller_first = true
	app.router.active_device = -1
	app.router.set_emulation(false)
	app.menu_theme = app._create_theme()
	root.content_scale_size = Vector2i(720, 405)
	app._title()
	await _frames(6)
	_check(app.buttons.map(func(button: Button): return button.text) == TITLE_ACTIONS and _focused("Story Mode"),
		"the title starts with Story Mode and exposes only the two modes, settings and quit")
	var expected := ["B", "Right stick"] if app.menu_scroll.get_v_scroll_bar().visible else ["B"]
	_check(app.menu_hints.get_node("BindingGlyphs")._caps == expected,
		"the title uses the configured south button before the first event")
	await _press(JOY_BUTTON_DPAD_DOWN)
	_check(_focused("Survival Mode"), "Survival Mode is second in controller navigation")
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	_check(app.modal == "Settings", "the controller can open Settings from the title")
	await _press(JOY_BUTTON_DPAD_DOWN)
	var initial_music: float = app.settings.music_volume
	var decrease_music := app.buttons[2] as Button
	app.menu_scroll.scroll_vertical = 10000
	await _frames(4)
	_check(not app.menu_scroll.get_global_rect().intersects(decrease_music.get_global_rect()),
		"right-stick scrolling can move the selection off screen")
	await _press(JOY_BUTTON_A)
	_check(decrease_music.has_focus() and app.menu_scroll.get_global_rect().encloses(decrease_music.get_global_rect())
		and is_equal_approx(app.settings.music_volume, initial_music),
		"confirm reveals a hidden action first")
	_press_button(app, "Controls")
	await _frames(6)
	await _press(JOY_BUTTON_B)
	_check(_focused("Controls"), "back restores the controls row")
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	_check(app.modal == "Rebind controls" and app.buttons[1].text.begins_with("Pause / Back  ·")
		and app.buttons[1].get_node("BindingGlyphs")._caps == ["A"]
		and app.buttons[3].text.begins_with("Special attack  ·"), "bindings match the field and draw only the actual button")
	for i in 4: await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	var binding_label: Label = app.capture_hint.get_parent().get_child(0)
	_check(binding_label.text == "Equipped ability  ·  L1" and binding_label.get_node("BindingGlyphs")._caps == ["L1"]
		and app.menu_scroll.get_global_rect().encloses(binding_label.get_global_rect())
		and app.menu_hints.text.is_empty() and app.menu_back.text == "A  Cancel (press twice)",
		"capture keeps the selected action and cancel shortcut visible without menu navigation hints")
	await _press(JOY_BUTTON_B)
	await _press(JOY_BUTTON_B)
	_check(_focused("Equipped ability  ·  L1"), "cancelling returns to the same binding")
	for i in 2: await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	_check(app.capture_hint.text == "Press a keyboard key." and app.menu_back.text == "A  Cancel"
		and app.menu_scroll.get_global_rect().encloses(app.capture_hint.get_global_rect()),
		"keyboard capture offers a single press to cancel")
	await _press(JOY_BUTTON_B)
	await _press(JOY_BUTTON_B)
	_check(_focused("Rebind controls"), "back restores the rebind row")
	await _press(JOY_BUTTON_B)
	_check(_focused("Settings"), "back restores the settings row")
	root.content_scale_size = Vector2i(1280, 720)
	app._title()
	await _frames(6)
	await _press(JOY_BUTTON_A)
	_check(_focused("New journey · Fighter"), "confirm opens a new journey without an empty load row")
	await _press(JOY_BUTTON_A)
	await _frames(20)
	if is_instance_valid(app.authored):
		await _check_field(app.authored)
		await _check_story_saves(app)
	else:
		_check(false, "the title launched Story Mode")
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("HANDHELD UI · %d checks · %d failures" % [checks, failures.size()])
	quit(int(not failures.is_empty()))


func _check_story_saves(app: Node) -> void:
	var fighter: String = app.authored.slot
	app.authored.return_to_title.emit()
	await _frames(6)
	_check(_focused("Story Mode") and app.buttons.map(func(button: Button): return button.text) == TITLE_ACTIONS,
		"returning with a saved journey keeps the title simple")
	await _press(JOY_BUTTON_A)
	_check(_focused("Continue") and not app.buttons.any(func(button: Button): return button.text == "Load Game"),
		"one Story Mode save focuses Continue without an extra history row")
	await _press(JOY_BUTTON_A)
	if not _check(is_instance_valid(app.authored) and app.authored.slot == fighter,
			"Continue loads the saved story"): return
	app.authored.return_to_title.emit()
	await _frames(6)
	var mage: String = app.authored_store.new_slot()
	if not _check(app.authored_store.save_session(Session.new("Mage"), mage), "second story save is available"): return
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_DPAD_DOWN)
	_check(_focused("Load Game"), "a second story unlocks the save list inside Story Mode")
	root.content_scale_size = Vector2i(720, 405)
	app._handcrafted_menu("Load Game")
	await _frames(6)
	for i in 2: await _press(JOY_BUTTON_DPAD_DOWN)
	var mage_row: Control = app.buttons.back().get_parent()
	_check(_focused("New journey · Mage") and app.menu_scroll.get_global_rect().encloses(mage_row.get_global_rect()),
		"the focused Mage row includes its description at 140 percent")
	for i in 2: await _press(JOY_BUTTON_DPAD_UP)
	await _press(JOY_BUTTON_A)
	if not _check(app.buttons.size() == 2 and app.buttons[0].text.contains("Mage") and app.buttons[1].text.contains("Fighter"),
			"the latest story comes first and the earlier story is selectable"): return
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	if not _check(is_instance_valid(app.authored) and app.authored.slot == fighter,
			"selecting the older save opens that story"): return
	app.authored.return_to_title.emit()
	await _frames(6)
	await _check_unavailable_saves(app, fighter, mage)


func _check_unavailable_saves(app: Node, fighter: String, mage: String) -> void:
	var store: Store = app.authored_store
	var future: Dictionary = store.candidates(mage)[0].payload
	future.schema = Session.SCHEMA + 1
	future.revision = "2"
	var encoded := JSON.stringify(future)
	var path: String = store.directory.path_join(mage + "/b.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"payload": encoded, "sha256": encoded.sha256_text()}))
	file.close()
	var original := FileAccess.get_sha256(path)
	await _press(JOY_BUTTON_A)
	_check(_focused("Continue") and app.buttons.size() == 3 and _story_notice(app, "need another version"),
		"an incompatible copy shows a warning and excludes that slot from the load list")
	_check(store.load_session(mage) == null and not store.save_session(Session.new("Mage"), mage)
		and FileAccess.get_sha256(path) == original, "the incompatible save is protected")
	await _press(JOY_BUTTON_A)
	if not _check(is_instance_valid(app.authored) and app.authored.slot == fighter,
			"Continue still opens the other compatible journey"): return
	app.authored.return_to_title.emit()
	await _frames(6)
	for suffix in ["a", "b"]:
		file = FileAccess.open(store.directory.path_join(fighter + "/" + suffix + ".json"), FileAccess.WRITE)
		file.store_string("truncated")
		file.close()
	root.content_scale_size = Vector2i(640, 360)
	await _press(JOY_BUTTON_A)
	_check(_focused("New journey · Fighter") and app.buttons.size() == 2 and _story_notice(app, "can’t be opened")
		and app.menu_scroll.get_global_rect().encloses(app.buttons.front().get_parent().get_global_rect()),
		"mixed save warnings fit with the first calling and no broken Continue action")
	app.router = Router.new({})
	app._title()
	await _frames(6)
	await _key(KEY_ENTER)
	_check(_focused("New journey · Fighter") and _story_notice(app, "can’t be opened")
		and app.menu_scroll.get_global_rect().encloses(app.buttons.front().get_parent().get_global_rect()),
		"the longer keyboard footer leaves the warning and calling visible")
	for key in [KEY_ESCAPE, KEY_DOWN, KEY_DOWN, KEY_ENTER, KEY_ESCAPE]:
		await _key(key)
	_check(_focused("Settings") and app.menu_scroll.get_global_rect().encloses(root.gui_get_focus_owner().get_global_rect()),
		"returning from Settings keeps its title action fully visible")
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("truncated")
	file.close()
	app._handcrafted_menu()
	await _frames(6)
	_check(_focused("Continue") and _story_notice(app, "could not be read") and store.load_session(mage) != null
		and store.checkpoint_copy_damaged, "a single damaged copy still allows recovery of that journey")


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await _frames(5)


func _story_notice(app: Node, fragment: String) -> bool:
	for label: Label in app.menu_scroll.find_children("*", "Label", true, false):
		if label.text.contains(fragment) and app.menu_scroll.get_global_rect().encloses(label.get_global_rect()):
			return true
	return false


func _check_field(j: Node) -> void:
	_check(j.hints.get_node("BindingGlyphs")._caps == ["Select", "Start"], "field controls use gamepad glyphs")
	_check(j.minimap.visible and not j.minimap.get_rect().intersects(j.guide.card_bounds()), "quest and compass are separate")
	await _trigger(1.0)
	_check(j.router.guard_held, "L2 holds guard during play")
	await _press(JOY_BUTTON_START)
	_check(_focused("Resume") and not j.router.guard_held, "pause clears a held trigger")
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	_check(j.map_view is Atlas and not j.map_view.overview, "pause opens the nearby atlas")
	var nearby_size: Vector2 = j.map_view.size
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	_check(not j.map_view.inspected.is_empty() and j.atlas_caption.text == j.map_view.inspected
		and j.map_view.size == nearby_size, "the shoulder button identifies a place without moving the map")
	await _press(JOY_BUTTON_LEFT_SHOULDER)
	_check(j.map_view.inspected == j.map_view._markers.back().title, "browsing wraps at the first place")
	await _press(JOY_BUTTON_A)
	_check(j.map_view.overview and j.map_view.inspected.is_empty() and j.page_title.text == "World",
		"World fits the explored ground and clears focus")
	var full: Rect2 = j.map_view.map_area()
	await _trigger(0.0)
	await _trigger(1.0, JOY_AXIS_TRIGGER_RIGHT)
	await _trigger(0.0, JOY_AXIS_TRIGGER_RIGHT)
	_check(j.map_view.map_area().size.y < full.size.y, "R2 zooms into World")
	await _trigger(1.0)
	await _frames(20)
	_check(j.map_view.map_area().is_equal_approx(full) and not j.router.guard_held,
		"L2 stops at the explored extent without guarding")
	await _trigger(0.0)
	await _key(KEY_EQUAL)
	_check(j.map_view.map_area().size.y < full.size.y, "keyboard zooms in")
	await _key(KEY_MINUS)
	_check(j.map_view.map_area().is_equal_approx(full), "keyboard zooms back to World")
	await _trigger(1.0)
	await _press(JOY_BUTTON_B)
	_check(_focused("Atlas"), "back preserves the atlas selection")
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_B)
	_check(_focused("Wayside notes"), "back restores the original journal row")
	var back := InputEventKey.new()
	back.physical_keycode = KEY_ESCAPE
	back.pressed = true
	j._input(back)
	j.lifecycle(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(6)
	_check(j.modal == "pause" and _focused("Journal"), "one Android Back request only returns one level")
	await _press(JOY_BUTTON_B)
	_check(j.playing() and not j.router.guard_held, "a held trigger does not leak through resume")
	await _trigger(0.0)
	await _trigger(1.0)
	_check(j.router.guard_held, "guard works again after releasing L2")
	await _trigger(0.0)
	_check(not j.router.guard_held, "release drops guard")
	root.content_scale_size = Vector2i(640, 360)
	await _frames(5)
	var places: Array = j.session.exploration.snapshot()
	for story in SideQuests.leads(j.session.side_quests):
		j._atlas(true, story)
		await _frames(6)
		var view: Atlas = j.map_view
		var sheet := Atlas.Map.sheet_rect(view.size, Atlas.ASPECT, view.text_scale)
		var key_width := view.size.x - 40.0 - sheet.end.x - sheet.position.x
		_check(key_width >= 212.0 and sheet.size.y >= 105.0 and _focused("Back to story"),
			"640×360 with large text keeps the regional bearing for " + story.title)
		j.dismiss_dialogue()
	_check(j.session.exploration.snapshot() == places, "looking up distant leads leaves the map unchanged")
	root.content_scale_size = Vector2i(720, 405)
	j._pause()
	await _frames(6)
	for i in 4: await _press(JOY_BUTTON_DPAD_DOWN)
	_check(_focused("Return to title"), "compact pause reaches the last action")
	for label: Label in j.overlay.find_children("*", "Label", true, false):
		if label.text.begins_with("Checkpoint") or label.text.begins_with("Save at"):
			var scroll := label.get_parent().get_parent() as ScrollContainer
			_check(scroll.get_global_rect().encloses(label.get_global_rect()), "compact pause reveals " + label.text)
	j.dismiss_dialogue()
	await _check_combat(j)


func _check_combat(j: Node) -> void:
	j.session.quest.stage = Quest.HUSH_SHADOW_GUARD
	j.session.enter_area("hush", "hush_watch_beacon")
	j._mount_world()
	await _frames(12)
	var ward: Node3D = j.world.hush_ward
	_place_player(j.world.player, ward.global_position + Vector3(0, 0.2, 3.2), 0.0)
	await _frames(22)
	_check(ward.engaged() and j.ward_card.visible and j.combat_hud.visible
		and not j.minimap.visible and not j.guide.visible and not j.hints.is_visible_in_tree(),
		"the active encounter replaces exploration prompts")
	var lesson: Label = j.get("notification")
	var notice: Rect2 = lesson.get_parent().get_rect()
	_check(j.ward_meter.value == ward.hp and j.combat_status.text == ward.status()
		and lesson.is_visible_in_tree() and root.get_visible_rect().encloses(notice)
		and not notice.intersects(j.combat_hud.get_rect()) and not notice.intersects(j.ward_card.get_rect())
		and not notice.has_point(root.get_visible_rect().get_center()),
		"the large-text combat lesson leaves the player and both meters visible")
	_place_player(j.world.player, j.world.anchor("hush_watch_beacon") + Vector3.UP * 0.2, 0)
	await _frames(75)
	_check(not ward.engaged() and j.guide.visible and j.minimap.visible and not j.ward_card.visible,
		"the guide and map return when leaving the fight")
