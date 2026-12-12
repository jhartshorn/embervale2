extends "res://tests/authored_campaign_suite.gd"

const Tales := preload("res://src/world/keeper_roads.gd")
const Training := preload("res://src/game/keeper_training.gd")


func _run() -> void:
	_check(Tales.ROADS.size() == 30 and Tales.ECHOES.size() == 12, "thirty encounters and twelve memories")
	_check(Tales.valid({}), "accept older saves")
	for bad in [{"roads": 2}, {"roads": {"cloth": "trail"}}, {"roads": {"atlas": "lost"}},
			{"roads": {"foreign": "left"}}, {"echoes": {"fane": false}}, {"echoes": {"lost": true}},
			{"echoes": []}, {"roads": {"atlas": 1}}]:
		_check(not Tales.valid(bad), "reject " + str(bad))
	var file := OS.get_cache_dir().path_join("ev-roads-%s-%s" % [OS.get_process_id(), Time.get_ticks_usec()])
	var app := App.new()
	root.add_child(app)
	app.authored_store = ReplayStore.new(file.path_join("authored"))
	app.store = LegacyStore.new(file.path_join("legacy"))
	await process_frame
	if _press_button(app, "Story Mode") and _press_button(app, "New journey · Mage"):
		await _frames(28)
		var journey: Node = app.authored
		if _check(journey != null and journey.playing() and journey.world.get("roads_scene") != null, "open the road from Story Mode"):
			await _roads(journey)
			await _memories(journey)
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("KEEPER ROADS · %d checks · %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _stand(journey: Node, point: Vector2) -> void:
	var w: Node = journey.world
	var foot: Vector3 = w.surface.to_global(w.waysides._ground(point))
	_place_player(w.player, foot + Vector3.UP * 0.16, 0.0)
	w.terrain.update_chunks(w.player.position)
	await _frames(21)
	_check(w.player.is_on_floor() and w.coastal_hazard(w.player.position).is_empty(), "dry ground at " + str(point))
	_check(w.roads_scene._near.size() < 5, "only nearby scenes stream at " + str(point))


func _roads(journey: Node) -> void:
	var w: Node = journey.world
	w.patrols.process_mode = Node.PROCESS_MODE_DISABLED
	w.toggle_lamp()
	_check(not w.lamp_raised and not w.roads_scene._tracks.visible, "no memories before the lamp")
	for id: String in Tales.ROADS:
		var data: Dictionary = Tales.ROADS[id]
		await _stand(journey, data.at + Vector2.DOWN * (1.65 if id == "atlas" else 1.0))
		if id == "atlas":
			journey.session.quest.stage = Quest.TIDEWATCH
			journey.session.enter_area("surface", "wayfarers_rest")
			w.toggle_lamp()
		if not _check(w.focused().get("id") == "road_" + id, "reach " + id): continue
		journey.interact()
		if not _check(journey.modal == "choice", "consider " + id): return
		if id == "cloth":
			_press_overlay(journey, "Decide later")
			_check(not journey.session.tales.has("roads"), "deferring changes nothing")
			journey.interact()
			journey.store.fail_write = true
			_press_overlay(journey, data.left[0])
			journey.store.fail_write = false
			_check(not journey.session.tales.has("roads"), "failed answer keeps both options")
			journey.interact()
		if data.has("trail"):
			if not _press_overlay(journey, data.trail.action): return
			var pending: RefCounted = journey.store.load_session(journey.slot)
			if not _check(pending and pending.tales.roads.get(id) == "trail" and
					Tales.journal(pending.tales).contains(data.trail.hint), "save clue for " + id): return
			_check(w.roads_scene._near.has("road_" + id), "trail visible from the start of " + id)
			if id == "atlas":
				_check(w.roads_scene._tracks.visible and w.roads_scene._track_goal == data.trail.turn,
					"the storm map leads to the fork before the chest")
				# Walk the actual directions shown by the lamp. The direct
				# line to the chest would strand the player on a steep bank.
				for frame in 960:
					if w.focused().get("id") == "road_atlas": break
					var goal: Vector2 = w.roads_scene._track_goal
					Dungeons.walk(w.player, w.surface.to_global(w.waysides._ground(goal)))
					await physics_frame
				Dungeons.stop()
				_check(w.roads_scene._track_goal == data.trail.at, "the fork turns north to the chest")
				w.toggle_lamp()
			else:
				await _stand(journey, data.trail.at + Vector2.DOWN)
			if not _check(w.focused().get("id") == "road_" + id, "find clue at " + id): continue
			journey.interact()
		var answer := "right" if journey.session.tales.get("roads", {}).size() % 2 else "left"
		if not _press_overlay(journey, data[answer][0]): return
		if not _check(journey.modal == "dialogue" and journey.session.tales.roads.get(id) == answer, "resolve " + id): return
		journey.dismiss_dialogue()
		var marks: int = Training.progress(journey.session).marks
		journey.interact()
		_check(journey.modal == "dialogue" and Training.progress(journey.session).marks == marks, "reread once without extra credit " + id)
		journey.dismiss_dialogue()
	_check("stormbound" in Training.progress(journey.session).gear, "the relic is available at camp")


func _memories(journey: Node) -> void:
	var w: Node = journey.world
	journey.session.quest.stage = Quest.TIDEWATCH
	journey.session.enter_area("surface", "wayfarers_rest")
	w.toggle_lamp()
	_check(w.lamp_raised and w.roads_scene._tracks.visible, "raising lamp shows the way")
	for id: String in Tales.ECHOES:
		var data: Dictionary = Tales.ECHOES[id]
		await _stand(journey, data.at + Vector2.DOWN)
		if not _check(w.focused().get("id") == "echo_" + id, "find " + id): continue
		w.toggle_lamp()
		_check(w.focused().get("id") != "echo_" + id, "lowering the lamp hides " + id)
		w.toggle_lamp()
		if id == "span":
			journey.store.fail_write = true
			journey.interact()
			journey.store.fail_write = false
			_check(not journey.session.tales.has("echoes"), "failed write does not materialise a span")
		journey.interact()
		if not _check(journey.session.tales.get("echoes", {}).has(id), "record " + id): return
		journey.dismiss_dialogue()
		if id == "span":
			w.toggle_lamp()
			# Camera-relative movement, after rebase from the Highwater switchbacks.
			var shore: Vector3 = w.surface.to_global(Tales.Views.EAST + Vector3.RIGHT * 1.2)
			_check(await _walk_to(w.player, Vector2(shore.x, shore.z)) and w.player.is_on_floor(), "cross east with lamp down")
			shore = w.surface.to_global(Tales.Views.WEST - Vector3.RIGHT * 1.2)
			_check(await _walk_to(w.player, Vector2(shore.x, shore.z)) and w.player.is_on_floor(), "cross west with lamp down")
			w.toggle_lamp()
	var resumed: RefCounted = journey.store.load_session(journey.slot)
	_check(resumed and resumed.tales == journey.session.tales and resumed.checkpoint == "wayfarers_rest", "all roads and memories survive together without moving the checkpoint")
	_check(not w.roads_scene._tracks.visible, "the last discovery rests the footprints")
