extends "res://tests/authored_campaign_suite.gd"
## Use a separate profile and Godot's actual input dispatch, including the
## Android Back key + lifecycle pair. No Android device or controller required.

const Router := preload("res://src/input/router.gd")
const DEVICE := 9


func _press(id: int) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = DEVICE
		event.button_index = id
		event.pressed = down
		Input.parse_input_event(event)
		await _frames(4)


func _trigger(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = DEVICE
	event.axis = JOY_AXIS_TRIGGER_LEFT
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
	_check(_focused("Handcrafted campaign") and app.menu_hints.get_node("BindingGlyphs")._caps == ["B", "Right stick"],
		"the title uses the configured south button before the first event")
	app.menu_scroll.scroll_vertical = 10000
	await _frames(4)
	_check(not _focused("Handcrafted campaign"), "right-stick scrolling can move the selection off screen")
	await _press(JOY_BUTTON_A)
	_check(app.modal == "Embervale 2" and _focused("Handcrafted campaign"), "confirm reveals a hidden action first")
	_press_button(app, "Settings")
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
		app._close_handcrafted()
		await _frames(6)
		_check(_focused("Resume  ·  Fighter"), "title focuses the last handcrafted journey")
		await _press(JOY_BUTTON_A)
		_check(is_instance_valid(app.authored), "resume loads the saved journey directly")
	else:
		_check(false, "the title launched the authored journey")
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("HANDHELD UI · %d checks · %d failures" % [checks, failures.size()])
	quit(int(not failures.is_empty()))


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
	_check(j.map_view.overview and j.map_view.inspected.is_empty(), "the same button reveals a fresh valley view")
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
	root.content_scale_size = Vector2i(720, 405)
	j._pause()
	await _frames(6)
	for i in 3: await _press(JOY_BUTTON_DPAD_DOWN)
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
