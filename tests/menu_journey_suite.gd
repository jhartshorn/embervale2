extends "res://tests/authored_campaign_suite.gd"
## Exercise the real title and Story Mode actions, including input while the tree is paused.


func _run() -> void:
	var app := App.new()
	root.add_child(app)
	var path := OS.get_cache_dir().path_join("embervale-menu-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	app.store = LegacyStore.new(path.path_join("legacy"))
	app.authored_store = ReplayStore.new(path.path_join("authored"))
	app.settings.volume = 0.0
	await _frames(4)
	await _check_artwork(app)
	if _press_button(app, "Story Mode"):
		await _frames(4)
		await _check_failed_save(app)
		await _start_story(app, "Fighter")
		if _press_button(app, "Story Mode"):
			await _frames(4)
			await _start_story(app, "Mage")
	# Returning from the field builds the title again. Let its background
	# requests finish even when fixed-step frames outrun the decoder.
	var title := app.find_child("MenuBackdrop", true, false)
	var deadline := Time.get_ticks_msec() + 5000
	while is_instance_valid(title) and title.get_child_count() < 3 and Time.get_ticks_msec() < deadline:
		OS.delay_msec(5)
		await process_frame
	_check(is_instance_valid(title) and title.has_node("Survival") and title.has_node("Story"),
		"the restored title prepares both paintings before the next selection")
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("MENU JOURNEY · %d checks · %d failures" % [checks, failures.size()])
	quit(int(not failures.is_empty()))


func _tap(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event, true)


func _check_artwork(app: App) -> void:
	var backdrop := app.find_child("MenuBackdrop", true, false) as Control
	if not _check(is_instance_valid(backdrop) and backdrop.is_visible_in_tree(), "title shows its backdrop"): return
	var title := backdrop.get_node_or_null("Title") as TextureRect
	_check(is_instance_valid(title) and title.texture != null and title.texture.resource_path == "res://assets/ui/valley_dawn.png"
		and title.is_visible_in_tree() and is_equal_approx(title.modulate.a, 1.0), "title begins with the dawn painting")
	var paintings := {"Story": "village_bridge", "Survival": "turnip_twilight"}
	for mode: String in paintings:
		if not _press_button(app, mode + " Mode"): return
		var host: Node = app.arcade.hud if is_instance_valid(app.arcade) else app.canvas
		if not _check(is_instance_valid(backdrop) and host.is_ancestor_of(backdrop),
				mode + " keeps the original backdrop through the menu handoff"): return
		var art := backdrop.get_node_or_null(mode) as TextureRect
		_check(is_instance_valid(art) and art.texture != null
			and art.texture.resource_path == "res://assets/ui/%s.png" % paintings[mode],
			mode + " loads its own painting")
		await _check_fade(title, art, mode, 1.0)
		_tap(KEY_ESCAPE)
		await _check_fade(title, art, mode, 0.0)
		_check(app.modal == "Embervale 2" and is_instance_valid(backdrop) and app.canvas.is_ancestor_of(backdrop),
			mode + " returns the same backdrop to the title")
		if not is_instance_valid(art) or not _press_button(app, mode + " Mode"): return
		await _frames(10)
		var blend := art.modulate.a
		_tap(KEY_ESCAPE)
		_check(blend > 0.0 and blend < 1.0 and is_equal_approx(art.modulate.a, blend),
			mode + " reverses an unfinished fade without a cut")
		await _frames(50)
		_check(is_instance_valid(art) and is_zero_approx(art.modulate.a), mode + " clears an interrupted fade")


func _check_fade(title: TextureRect, art: TextureRect, mode: String, target: float) -> void:
	var label := mode + (" entry" if target > 0.0 else " return")
	await _frames(12)
	_check(is_instance_valid(art) and art.is_visible_in_tree() and art.modulate.a > 0.0 and art.modulate.a < 1.0
		and is_instance_valid(title) and title.is_visible_in_tree() and is_equal_approx(title.modulate.a, 1.0),
		label + " blends the painting over an opaque title")
	await _frames(40)
	_check(is_instance_valid(art) and is_equal_approx(art.modulate.a, target), label + " completes the fade")


func _check_failed_save(app: App) -> void:
	var store := app.authored_store as ReplayStore
	store.fail_write = true
	_press_button(app, "New journey · Fighter")
	store.fail_write = false
	_check(not is_instance_valid(app.authored) and store.story_library().entries.is_empty()
		and not is_instance_valid(app.journey_loading) and app.modal == "Story Mode",
		"a failed save stays in Story Mode without starting a loader")
	await _frames(3)
	_check(is_instance_valid(app.menu_hints) and app.menu_hints.is_visible_in_tree()
		and app.menu_hints.text.contains("Could not save"), "Story Mode explains a failed save before retry")


func _start_story(app: App, calling: String) -> void:
	var count: int = app.authored_store.story_library().entries.size()
	var caption := "New journey · " + calling
	for button: Button in app.buttons:
		if button.text == caption: button.grab_focus()
	var selected := root.gui_get_focus_owner() as Button
	if not _check(selected != null and selected.text == caption and not selected.disabled,
			calling + " can be selected from Story Mode"): return
	_tap(KEY_ENTER)
	var story := app.authored
	var modal := app.journey_loading
	if not _check(is_instance_valid(modal) and modal.is_visible_in_tree() and is_instance_valid(story) and not story.playing()
			and modal.mouse_filter == Control.MOUSE_FILTER_STOP and modal.get_global_rect().encloses(root.get_visible_rect()),
			calling + " immediately covers the menu before field play"): return
	var labels := modal.find_children("*", "Label", true, false)
	_check(labels.size() == 1 and labels[0].is_visible_in_tree() and labels[0].text == "Preparing your journey…",
		calling + " shows a preparation message")
	var spinner := modal.find_child("Spinner", true, false) as App.JourneyLoading.Spinner
	if not _check(is_instance_valid(spinner), calling + " includes a spinner"): return
	var angle := spinner.angle
	# A second activation may already be queued before the menu is freed.
	if is_instance_valid(selected): selected.pressed.emit()
	_tap(KEY_ENTER)
	_tap(KEY_ESCAPE)
	await process_frame
	await physics_frame
	_check(app.modal == "Story Mode" and app.journey_loading == modal and is_instance_valid(story)
		and app.authored == story and not story.playing(),
		calling + " ignores repeated confirmation and Back while preparing")
	_check(is_instance_valid(spinner) and spinner.is_visible_in_tree() and spinner.size.x > 0
		and root.get_visible_rect().encloses(spinner.get_global_rect()) and not is_equal_approx(angle, spinner.angle),
		calling + " visibly advances the spinner while the menu is paused")
	var covered := true
	var first_angle := INF
	var animated := false
	for frame in 120:
		if not is_instance_valid(story) or story.playing(): break
		covered = covered and is_instance_valid(modal) and modal.is_visible_in_tree()
		if is_instance_valid(story.world) and not story.world.construction_complete and is_instance_valid(spinner):
			if first_angle == INF:
				first_angle = spinner.angle
				_tap(KEY_ESCAPE)
			elif not is_equal_approx(first_angle, spinner.angle):
				animated = true
		await process_frame
	_check(covered, calling + " keeps the modal visible throughout preparation")
	_check(animated, calling + " keeps the spinner moving during world construction")
	await _frames(4)
	_check(not is_instance_valid(modal) and not is_instance_valid(app.journey_loading),
		calling + " removes the loading modal")
	if not _check(is_instance_valid(app.authored) and app.authored.session.data.calling == calling
			and app.authored.playing() and app.authored.field.is_visible_in_tree() and app.authored.world.player.is_on_floor()
			and app.authored_store.story_library().entries.size() == count + 1,
			calling + " starts one playable journey with one checkpoint"): return
	app.authored.return_to_title.emit()
	await _frames(4)
