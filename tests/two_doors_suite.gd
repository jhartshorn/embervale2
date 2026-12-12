extends "res://tests/keeper_homeward_suite.gd"
## Warp to the porch, then use the standard interactions and indoor controls.
const Doors = preload("res://src/world/two_doors.gd")
const Tales = preload("res://src/game/keeper_tales.gd")


func _run() -> void:
	var folder := OS.get_cache_dir().path_join("ev-two-doors-" + str(OS.get_process_id()))
	var app := App.new()
	root.add_child(app)
	app.authored_store = ReplayStore.new(folder.path_join("story"))
	app.store = LegacyStore.new(folder.path_join("old"))
	await process_frame
	var session := Session.new()
	session.quest.stage = Quest.LARCHGLASS_JAM
	session.enter_area("surface", "reedharbor")
	_check(not Tales.valid({"doors": "chart"}, session.quest), "no clue without the key")
	_check(Doors.notes(session).is_empty(), "keep the mystery unspoiled")
	app._launch_handcrafted(session, app.authored_store.new_slot())
	await _frames(24)
	var journey: Node = app.authored
	await _enter(journey, Doors.SOUNDING)
	await _walk(journey, Vector2(-2.26, 1.23), "home_note_reedharbor_0_2")
	await _leave(journey)
	session.quest.stage = Quest.LARCHGLASS_FEEDER
	_check(Tales.notes(session, "V").contains(Doors.TITLE), "notebook directs old saves to the key")
	for value: Variant in [null, false, 0, "impossible", [], {}]:
		_check(not Tales.valid({"doors": value}, session.quest), "reject malformed door records")
	await _enter(journey, Doors.MENDING)
	await _walk(journey, Vector2(1.08, -1.64), "tale_door_lise")
	await _interact_focused(journey, "tale_door_lise", "Lise")
	_check(session.tales.get("doors") == "lise", "start with Lise")
	await _leave(journey)
	await _chart(journey, "paired")
	# A fresh record takes the other order.
	session.tales.erase("doors")
	await _chart(journey, "chart")
	await _enter(journey, Doors.MENDING)
	await _walk(journey, Vector2(1.08, -1.64), "tale_door_lise")
	await _interact_focused(journey, "tale_door_lise", "Lise")
	_check(session.tales.get("doors") == "paired", "Lise recognises the chart")
	await _walk(journey, Vector2(0, -3.18), "tale_door_lock")
	await _interact_focused(journey, "tale_door_lock", "The cold hearth")
	_check(session.tales.get("doors") == "paired", "the key needs lamplight")
	_key(journey, KEY_V)
	await _frames(6)
	_check(journey.world.home.has_node("TwoDoors/UnderStillmere") and journey.world.home.get_node("TwoDoors/UnderStillmere").is_visible_in_tree(), "lamp shows the lower house")
	await _interact_focused(journey, "tale_door_lock", "Behind the door")
	await _walk(journey, Vector2(-1.07, -1.62), "tale_door_oren")
	if session.tales.get("doors") == "opening":
		journey.interact()
		_press_overlay(journey, "Decide later")
		_check(journey.modal.is_empty() and session.tales.doors == "opening", "decision can wait")
		journey.store.fail_write = true
		journey.interact()
		_press_overlay(journey, Doors.LEAVE)
		journey.store.fail_write = false
		_check(journey.modal.is_empty() and session.tales.doors == "opening", "choice can be retried after a failed save")
		var opened: Dictionary = session.snapshot()
		for outcome: String in [Doors.VISIT, Doors.LETTER, Doors.LEAVE]:
			journey.session = journey.store.restore_snapshot(opened)
			journey._mount_world()
			await _frames(23)
			await _end(journey, outcome)
	else:
		_check(false, "unlock the door")
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("TWO DOORS · %d checks · %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _enter(journey: Node, room: String) -> void:
	var world: Node3D = journey.world
	var porch: Dictionary = world.doorways.doors[room]
	await _stand(world, porch.at + porch.normal * 0.74)
	_check(world.focused().get("id") == "door_" + room, "threshold of " + room)
	journey.interact()
	await _frames(12)
	_check(world.home and world.home.building_id == room, "enter " + room)


func _walk(journey: Node, dest: Vector2, id: String) -> void:
	var world: Node3D = journey.world
	_check(await _walk_to(world.player, dest), "walk to " + id)
	var focus: String = world.focused().get("id", "")
	_check(focus == id, "expected %s, saw %s" % [id, focus])


func _leave(journey: Node) -> void:
	await _walk(journey, Vector2(0, 4.0), "home_exit")
	journey.interact()
	await _frames(10)
	_check(not journey.world.home, "cross back through the ordinary exit")


func _chart(journey: Node, stage: String) -> void:
	await _enter(journey, Doors.SOUNDING)
	await _walk(journey, Vector2(-2.26, 1.23), "tale_door_chart")
	await _interact_focused(journey, "tale_door_chart", Doors.TITLE)
	_check(journey.session.tales.get("doors") == stage, "trace the shoreline to " + stage)
	await _interact_focused(journey, "home_note_reedharbor_0_2", "Sounding Room")
	await _leave(journey)


func _end(journey: Node, label: String) -> void:
	await _enter(journey, Doors.MENDING)
	_key(journey, KEY_V)
	await _walk(journey, Vector2(-1.07, -1.62), "tale_door_oren")
	journey.interact()
	if not _check(journey.modal == "choice", "choose after reload"): return
	_press_overlay(journey, label)
	_check(journey.modal == "dialogue", "ending dialogue for " + label)
	journey.dismiss_dialogue()
	await _frames(8)
	_key(journey, KEY_V)
	var expected: String = {Doors.VISIT: "visit", Doors.LETTER: "delivered", Doors.LEAVE: "leave"}[label]
	if label == Doors.LETTER:
		var letter: RefCounted = journey.store.load_session(journey.slot)
		_check(letter.tales.doors == "letter" and Doors.notes(letter).contains("Lower"), "letter remains to deliver")
	await _walk(journey, Vector2(1.08, -1.64), "tale_door_lise")
	await _interact_focused(journey, "tale_door_lise", "Lise")
	var loaded: RefCounted = journey.store.load_session(journey.slot)
	_check(loaded.checkpoint == "reedharbor" and loaded.tales.doors == expected, "save " + label)
	_check(loaded.quest.stage == Quest.LARCHGLASS_FEEDER, "main story intact")
	await _leave(journey)
	journey.session = loaded
	journey._mount_world()
	await _frames(23)
	await _enter(journey, Doors.MENDING)
	var scene: Node3D = journey.world.home.get_node("TwoDoors")
	_check(scene.get_node("UnderStillmere").visible == (label == Doors.VISIT), "only a reunion joins both halves")
	_check(scene.has_node("Uphill/Order") == (label == Doors.LETTER), "the letter stays above the fire")
	_key(journey, KEY_V)
	await _walk(journey, Vector2(-1.07, -1.62), "tale_door_oren")
	await _interact_focused(journey, "tale_door_oren", "Oren")
	await _leave(journey)
