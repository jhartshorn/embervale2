extends "res://tests/authored_campaign_suite.gd"

const Training := preload("res://src/game/keeper_training.gd")
const Patrols := preload("res://src/world/authored_patrols.gd")
const Combat := preload("res://src/combat/player_combat.gd")


func _run() -> void:
	var folder := OS.get_cache_dir().path_join("embervale-keeper-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	for calling: String in Training.MOVES:
		_lesson_checks(calling)
		var app := App.new()
		root.add_child(app)
		app.store = LegacyStore.new(folder.path_join("legacy"))
		app.authored_store = ReplayStore.new(folder.path_join(calling))
		await process_frame
		if _press_button(app, "Story Mode") and _press_button(app, "New journey · " + calling):
			await _frames(28)
			var journey: Node = app.authored
			if _check(journey != null and journey.playing(), "enter " + calling):
				await _test_menu(journey)
				journey = await _resume(app, journey)
				if journey:
					_check(journey.world.player.combat_name("ability") == Training.SKILLS[Training.MOVES[calling][0]][0],
						"Continue restores equipped " + calling + " move")
					_check(journey.world.player.keeper.active.path == "ebb", "Continue restores the path")
					_check(Combat.Loot.equipped_gear(journey.session.data) == "waysteel", "Continue restores the weapon")
					await _combat(journey)
		app.queue_free()
		await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("KEEPER TRAINING · %d checks · %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _lesson_checks(calling: String) -> void:
	var session := Session.new(calling)
	var moves: Array = Training.MOVES[calling]
	var other: Array = Training.MOVES["Mage" if calling == "Fighter" else "Fighter"]
	_check(Training.valid({}, calling), "older journeys begin with shove and ward")
	for invalid in [{"slot_2": "shove"}, {"slot_1": "ward"}, {"slot_1": other[0]},
			{"gear": 3}, {"path": "unknown"}, {"extra": "field"}, [], null]:
		_check(not Training.valid(invalid, calling), "reject malformed training " + str(invalid))
	var earned := Training.progress(session)
	_check(earned.level == 1 and earned.marks == 0, "fresh story begins without marks")
	session.training = {"slot_1": moves[4], "gear": "stormbound"}
	var starter := Training.loadout(session, earned)
	_check(starter.slot_1 == "shove" and starter.gear == "", "unearned choices give no advantage")
	var swapped := Training.changed(starter, "slot_1", "ward")
	_check(swapped.slot_1 == "ward" and swapped.slot_2 == "shove", "switching duplicate abilities swaps slots")
	session.tales = {"roads": {"atlas": "trail"}, "echoes": {"found": true}}
	earned = Training.progress(session)
	_check(earned.level == 2 and earned.marks == 1 and "stormbound" not in earned.gear, "clues do not earn treasure")
	session.tales.roads.atlas = "right"
	_check("stormbound" in Training.progress(session).gear, "recovering the map treasure earns a legendary weapon")
	session.tales.roads = {"a": "right", "b": "left", "c": "right"}
	session.coast_story = "complete"
	earned = Training.progress(session)
	_check(earned.level == 4 and earned.gear.size() == 4, "three road completions offer the other legendary route")
	_check(not Training.requirement(earned, "slot_1", moves[2]).is_empty(), "Iven’s lesson needs the keeper")
	session.tales = {}
	session.coast_story = "unstarted"
	session.quest.stage = Quest.HUSH_RETURN
	earned = Training.progress(session)
	_check(earned.level == 4 and Training.requirement(earned, "slot_1", moves[2]).is_empty(), "Iven teaches the third skill")
	session.quest.stage = Quest.REEDHARBOR_SOUNDING
	earned = Training.progress(session)
	_check(earned.level == 6 and earned.marks == 12, "both callings can master the art on the main road alone")
	for id in moves:
		_check(Training.requirement(earned, "slot_1", id).is_empty(), "unlocked " + id)
	_check(Training.cost({"path": "ebb"}, "guard") == 32 and Training.damage({"path": "surge"}, 40) == 50,
		"mastery choices affect spending and damage")


func _select(journey: Node, prefix: String) -> bool:
	for button: Button in journey.overlay.find_children("*", "Button", true, false):
		if button.text.begins_with(prefix):
			button.pressed.emit()
			return _check(true, "can select " + prefix)
	return _check(false, "missing " + prefix)


func _test_menu(journey: Node) -> void:
	var session: RefCounted = journey.session
	var first: String = Training.SKILLS[Training.MOVES[session.data.calling][0]][0]
	var size := root.content_scale_size
	var scale: float = journey.settings.text_scale
	root.content_scale_size = Vector2i(640, 360)
	journey.settings.text_scale = 1.4
	journey.menu_theme = journey.UI.menu_theme(1.4)
	await _frames(3)
	journey._journal()
	if not _select(journey, "Keeper training"): return
	await _frames(5)
	var selected := root.gui_get_focus_owner() as Button
	_check(selected != null and selected.text.begins_with("First ability"), "training opens focused")
	var controller := InputEventJoypadButton.new()
	controller.pressed = true
	controller.button_index = JOY_BUTTON_A
	journey._input(controller)
	await _frames(5)
	_check(journey.page_title.text == "First ability", "controller opens first slot")
	_check(journey.page_title.get_parent().get_global_rect().end.x <= journey.overlay.size.x, "large-text heading fits")
	if not _select(journey, first): return
	_check(journey.modal == "dialogue" and session.training.is_empty(), "locked ability explains requirement")
	journey._back()
	session.quest.stage = Quest.REEDHARBOR_SOUNDING
	session.keepsakes["pinwheel"] = true
	journey.store.fail_write = true
	if not _select(journey, first): return
	_check(journey.modal == "dialogue" and session.training.is_empty() and journey.world.player.combat_name("ability") == "Shove",
		"failed save restores the previous loadout")
	journey.store.fail_write = false
	journey._back()
	if not _select(journey, first): return
	_check(journey.world.player.combat_name("ability") == first, "equipped first move")
	if not _select(journey, "Specialisation") or not _select(journey, "Low tide"): return
	if not _select(journey, "Equipment"): return
	await _frames(6)
	for button: Button in journey.overlay.find_children("*", "Button", true, false):
		_check(button.size.x <= journey.overlay.size.x, "equipment buttons fit")
	if not _select(journey, "Waysteel"): return
	_check(Combat.attack_damage(session.data, Combat.HEAVY_CLEAVE, "str") == 34, "weapon bonus reaches normal attacks")
	journey._back()
	_check(journey.modal == "journal", "training returns to journal")
	journey._camp_menu()
	if not _press_overlay(journey, "Train"): return
	journey._back()
	_check(journey.modal == "camp", "training returns to camp")
	journey.dismiss_dialogue()
	root.content_scale_size = size
	journey.settings.text_scale = scale
	journey.menu_theme = journey.UI.menu_theme(scale)
	await _frames(3)


func _combat(journey: Node) -> void:
	var world: Node3D = journey.world
	var player: CharacterBody3D = world.player
	var session: RefCounted = journey.session
	var origin: Vector3 = world.surface.to_global(world.surface.road_position(Vector2(49, 33))) + Vector3.UP * 0.10
	player.global_position = origin
	player.last_ground = origin
	player.rotation.y = -PI / 2
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await _frames(6)
	var foes := []
	for i in 3:
		var foe := Patrols.Hunter.new()
		foe.camp = true
		foe.world = world
		foe.kind = "ogre"
		foe.id = "test_keeper_" + str(i)
		foe.position = player.position + [Vector3(2, 0, 0), Vector3(-1.4, 0, 0), Vector3(4.8, 0, 0)][i]
		world.add_child(foe)
		foe.set_physics_process(false)
		world.enemies.append(foe)
		foes.append(foe)
	for id: String in Training.MOVES[session.data.calling]:
		for foe in foes:
			foe.hp = 112
			foe.stagger = 0
		player.reset_keeper_effects()
		session.training = {"slot_2": id, "path": "surge"}
		session.data.stamina = 100
		session.data.magicka = 100
		player.refresh_training()
		player.action("slot_2")
		var resource: String = player._resource_key()
		var hp: int = session.data.hp
		player.action("ability")
		var remaining: int = session.data[resource]
		_check(remaining == 100 - Training.SKILLS[id][1], "spent the correct amount for " + id)
		player.action("ability")
		_check(session.data[resource] == remaining, "rapid repeats cannot double-cast " + id)
		match id:
			"bash": _check(foes[0].stagger == 60 and foes[0].hp == 83, "bash interrupts and hits harder at high tide")
			"counter":
				player.receive_strike(4, foes[1].global_position, foes[0])
				await _frames(2)
				_check(session.data.hp == hp and foes[0].hp == 47 and foes[1].hp == 112, "parry hits the caster even behind another foe")
				player.reset_keeper_effects()
				player.action("ability")
				player.receive_damage(1, foes[1].global_position)
				await _frames(2)
				_check(session.data.hp == hp and foes[1].hp == 112, "parrying a jet never retaliates against a bystander")
			"whirlwind": _check(foes[0].hp < 112 and foes[1].hp < 112 and foes[2].hp == 112, "circle strikes behind")
			"guard":
				player.receive_damage(4, foes[1].global_position)
				player.receive_damage(3, foes[0].global_position)
				_check(session.data.hp == hp, "guard stops repeated hits from both sides")
			"spectral": _check(foes[0].hp < 112 and foes[1].hp == 112 and foes[2].hp < 112, "line pierces both foes")
			"chain": _check(foes[0].hp < 112 and foes[1].hp < 112 and foes[2].hp < 112, "lightning leaps to new foes")
			"mirror":
				player.receive_damage(3, foes[1].global_position)
				_check(session.data.hp == hp, "mirror accepts the first blow")
				player.receive_damage(1, foes[0].global_position)
				_check(session.data.hp == hp - 1, "mirror breaks after one blow")
			"frost":
				var chilled: int = foes[0].hp
				await _frames(33)
				_check(foes[0].hp < chilled and foes[1].stagger > 0 and foes[2].hp == 112, "frost pulses and chills")
			"teleport": _check(player.global_position.distance_to(origin) > 4.0, "blink moves along the clear road")
			"guardian":
				var struck: int = foes[2].hp
				await _frames(62)
				_check(struck < 112 and foes[2].hp < struck, "knight strikes every second")
		await _frames(2)
	player.reset_keeper_effects()
	_check(player.keeper._remaining.is_empty() and player.keeper._effects.is_empty(), "reset removes lingering abilities")
