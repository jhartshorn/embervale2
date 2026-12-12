extends "res://tests/handheld_ui_suite.gd"


func _run() -> void:
	var directory := OS.get_cache_dir().path_join("embervale-fast-travel-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	var app := App.new()
	root.add_child(app)
	app.store = LegacyStore.new(directory.path_join("legacy"))
	app.authored_store = ReplayStore.new(directory.path_join("story"))
	app.settings.volume = 0.0
	app.router = Router.new({"glyphs": "south_b"})
	app.router.active_device = -1
	app._title()
	await _frames(6)
	if _press_button(app, "Story Mode") and _press_button(app, "New journey · Fighter"):
		await _frames(18)
		await _travel(app.authored)
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("FAST TRAVEL · %d checks · %d failures" % [checks, failures.size()])
	quit(int(not failures.is_empty()))


func _open(j: Node) -> bool:
	await _press(JOY_BUTTON_BACK)
	await _press(JOY_BUTTON_DPAD_RIGHT)
	if not _check(_focused("Fast travel"), "one D-pad step from World reaches fast travel"): return false
	await _press(JOY_BUTTON_A)
	return _check(j.travel != null and paused, "the picker pauses the world")


func _travel(j: Node) -> void:
	if not await _open(j): return
	await _press(JOY_BUTTON_A)
	_check(_focused("Wayfarer’s Rest") and j.travel.details.text.contains("Visit")
		and not j.travel.confirmation.visible, "the opening explains how to unlock places")
	await _press(JOY_BUTTON_B)
	_check(_focused("Fast travel"), "Back restores the atlas control")
	await _press(JOY_BUTTON_B)
	var before: Node = j.world
	_place_player(j.world.player, j.world.anchor("river_bridge"), 0.0)
	j.world.terrain.update_chunks(j.world.player.position)
	await _frames(18)
	var snapshot: Dictionary = j.session.snapshot()
	j.session.data.hp = 7
	if not await _open(j): return
	_check(j.travel.rows.size() == 2 and _focused("Wayfarer’s Rest"),
		"the first choice skips the current place and excludes unvisited sites")
	_check(j.page_hints.get_node("BindingGlyphs")._caps == ["L1", "R1", "B", "A"],
		"controls respect the player's face button layout")
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	_check(_focused("Alder Bridge") and j.travel.details.text.contains("here"), "shoulders wrap onto the current site")
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	_check(_focused("Travel") and j.travel.status.text.contains("Wayfarer’s Rest")
		and j.travel.details.text.contains("checkpoint"), "confirm names the arrival and save effect")
	await _press(JOY_BUTTON_B)
	_check(_focused("Wayfarer’s Rest") and j.world == before, "cancel preserves selection and location")
	await _press(JOY_BUTTON_A)
	j.store.fail_write = true
	await _press(JOY_BUTTON_A)
	_check(j.travel.details.text.contains("Could not save") and j.world == before and paused
		and j.session.checkpoint == snapshot.anchor, "a failed save leaves the player in place with a retry")
	j.store.fail_write = false
	await _press(JOY_BUTTON_A)
	await _frames(18)
	if not _check(j.playing() and j.world != before and j.world.global_map_point().length() < 6.0,
			"the new world starts at the inn"): return
	var loaded: RefCounted = j.store.load_session(j.slot)
	_check(loaded.visited == snapshot.visited and loaded.checkpoint == "wayfarers_rest"
		and loaded.quest.stage == snapshot.quest.stage and j.session.quest == snapshot.quest and j.session.data.hp == 7
		and not loaded.exploration.is_revealed(Vector2(70, 24)), "no rest, quest change or explored shortcut")
	await _key(KEY_M)
	await _key(KEY_RIGHT)
	await _key(KEY_ENTER)
	if not _check(_focused("Alder Bridge"), "keyboard reaches the visited bridge"): return
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	await _frames(18)
	loaded = j.store.load_session(j.slot)
	_check(loaded.checkpoint == "river_bridge" and j.world.global_map_point().distance_to(Vector2(140, 48)) < 6,
		"keyboard travel saves the new checkpoint")
	await _pointer(j)
	await _story_selection(j)
	await _pursuit(j)
	await _full_map(j)


func _click_at(point: Vector2, twice := false) -> void:
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = point
		click.global_position = point
		click.pressed = down
		click.double_click = twice and down
		root.push_input(click, true)
		await _frames(3)


func _pointer(j: Node) -> void:
	j.world.record_visit(Vector2(-188, -97))
	if not await _open(j): return
	var chart: Control = j.travel.chart
	await _click_at(chart.global_position + chart._markers.back().point)
	_check(_focused("Wayfarer’s Rest") and not j.travel.confirmation.visible, "clicking a marker previews its destination")
	var point: Vector2 = j.travel.rows[1].get_global_rect().get_center()
	await _click_at(point)
	await _click_at(point, true)
	_check(j.travel != null and j.travel.confirmation.visible and j.session.checkpoint == "river_bridge",
		"a double click on a row cannot confirm the trip")
	j.dismiss_dialogue()


func _story_selection(j: Node) -> void:
	j.world.record_visit(Vector2(-352, 5))
	j.session.side_quests = {"last_graft": {"step": 1}}
	j._atlas(true, {"id": "last_graft", "site": "orra", "title": "The Last Graft", "complete": false})
	await _frames(6)
	for i in j.map_view._markers.size():
		await _press(JOY_BUTTON_RIGHT_SHOULDER)
		if j.map_view.inspected.ends_with("(2)"): break
	var inspected: String = j.map_view.inspected
	await _press(JOY_BUTTON_DPAD_RIGHT)
	await _press(JOY_BUTTON_A)
	_check(inspected.ends_with("(2)") and _focused("Orra’s Cloister"), "numbered story markers select the same destination")
	await _press(JOY_BUTTON_B)
	_check(j.map_view.inspected == inspected and _focused("Fast travel"), "Back keeps the inspected story marker")
	j.dismiss_dialogue()


func _pursuit(j: Node) -> void:
	var point: Vector3 = j.world.surface.road_position(Vector2(75, 46))
	_place_player(j.world.player, point, 0)
	j._atlas()
	var hunter := preload("res://src/world/authored_patrols.gd").Hunter.new()
	hunter.position = point + Vector3.RIGHT * 4
	j.world.enemies.append(hunter)
	await _frames(6)
	await _press(JOY_BUTTON_DPAD_RIGHT)
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_A)
	_check(j.travel.details.text.contains("patrol") and not j.travel.confirmation.visible, "pursuit blocks fast travel")
	j.world.enemies.erase(hunter)
	hunter.free()
	j.dismiss_dialogue()


func _full_map(j: Node) -> void:
	root.content_scale_size = Vector2i(640, 360)
	j.settings.text_scale = 1.4
	j.menu_theme = j.UI.menu_theme(1.4)
	for site in j.geography.landmarks(): j.world.record_visit(site.point)
	if not await _open(j): return
	await _key(KEY_BRACKETRIGHT)
	_check(j.page_title.get_line_count() == 1 and j.page_hints.get_global_rect().end.x < root.get_visible_rect().end.x,
		"keyboard paging leaves room for the title")
	for i in j.travel.rows.size():
		var index: int = j.travel.chart.selection
		if index == j.travel.rows.size() - 1: break
		await _press(JOY_BUTTON_RIGHT_SHOULDER)
		_check(j.travel.chart.selection > index, "page forward stops at the last row before wrapping")
		if j.travel.chart.selection <= index: break
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	_check(j.travel.chart.selection == 0, "page forward wraps at the end")
	var seen := {}
	for i in j.travel.rows.size():
		var picker: Control = j.travel
		var row: Button = root.gui_get_focus_owner()
		var site: Dictionary = picker.chart.places[picker.chart.selection]
		_check(row.text == site.title and picker.scroll.get_global_rect().encloses(row.get_global_rect())
			and root.get_visible_rect().encloses(picker.details.get_global_rect()), "large-text focus and marker agree at " + site.title)
		seen[site.id] = true
		await _press(JOY_BUTTON_DPAD_DOWN)
	_check(seen.size() == j.geography.landmarks().size(), "all destinations reachable on a small display")
	await _press(JOY_BUTTON_B)
	_check(j.atlas_caption.get_parent().get_global_rect().encloses(j.atlas_caption.get_global_rect())
		and root.get_visible_rect().encloses(j.atlas_caption.get_global_rect()), "compact atlas shows both shoulder hints")
	await _press(JOY_BUTTON_B)
	j.session.enter_area("fane", "entry")
	j._mount_world()
	await _frames(18)
	await _press(JOY_BUTTON_BACK)
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_DPAD_RIGHT)
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_A)
	_check(j.travel != null and j.travel.details.text.contains("outside") and not j.travel.confirmation.visible,
		"dungeon World view explains why travel is unavailable")
	j.dismiss_dialogue()
