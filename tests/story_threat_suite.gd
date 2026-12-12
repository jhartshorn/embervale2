extends "res://tests/authored_campaign_suite.gd"

const Score := preload("res://src/audio/score.gd")
const Threat := preload("res://src/audio/story_threat.gd")


func _run() -> void:
	var app := App.new()
	root.add_child(app)
	var scratch := OS.get_cache_dir().path_join("embervale-threat-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	app.authored_store = ReplayStore.new(scratch)
	app._launch_handcrafted(Session.new(), "test")
	await _frames(8)
	_patrols(app.authored)
	await _guard(app.authored)
	await _ward(app.authored)
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("STORY THREAT · %d checks · %d failures" % [checks, failures.size()])
	quit(int(not failures.is_empty()))


func _patrols(journey: Node) -> void:
	var world: Node3D = journey.world
	var player: CharacterBody3D = world.player
	var shelter := player.global_position
	world.reset_patrols()
	player.global_position = world.surface.to_global(world.surface.road_position(Vector2(49, 33)))
	var clearing := player.global_position
	var approaches: Array[Vector3] = [clearing + Vector3.LEFT * 6, clearing + Vector3.RIGHT * 6]
	world.patrols.ambush_camp(approaches)
	_check(Threat.current(journey) == "pursuit", "both ambushers remember their target before the first attack")
	_check(Score.story(journey) == "pursuit", "day patrols get the daytime pursuit theme")
	var before: int = journey.session.valley_ticks
	journey.session.valley_ticks = 0
	_check(Score.story(journey) == "hunt", "the same encounter at midnight has a darker pursuit theme")
	journey.session.valley_ticks = before
	var first: Node3D = world.enemies[0]
	var second: Node3D = world.enemies[1]
	first.hit(first.hp)
	_check(Threat.current(journey) == "pursuit", "the other attacker keeps the chase alive")
	second.search_ticks = 0
	_check(world.patrol_danger() and Threat.current(journey) == "", "a nearby idle hunter does not trigger a chase")
	second.hit(1)
	_check(Threat.current(journey) == "pursuit", "hitting a hunter provokes immediate pursuit")
	player.global_position = shelter
	_check(Threat.current(journey) == "", "shelter ends the chase before the next enemy update")
	player.global_position = clearing
	second.retreating = true
	_check(Threat.current(journey) == "", "a retiring patrol cannot keep the chase alive")
	second.retreating = false
	second.hit(second.hp)
	_check(Threat.current(journey) == "", "corpses are silent")


func _guard(journey: Node) -> void:
	journey.session.quest.stage = Quest.FANE_ARCHIVE_RECORD
	journey.session.enter_area("fane", "entry")
	journey._mount_world()
	await _frames(8)
	var guard: Node3D = journey.world.dungeon_guard
	_check(Threat.current(journey) == "", "a guard across the dungeon has not noticed the player")
	journey.world.player.global_position = guard.global_position + Vector3.BACK * 1.4
	await _frames(4)
	_check(Threat.current(journey) == "pursuit", "approaching a room guard provokes a fight")
	_check(Score.story(journey) == "siege", "an alert room guard overrides dungeon exploration")
	journey.session.data.hp = 0
	_check(Threat.current(journey) == "", "a defeated player is no longer being chased")
	journey.session.data.hp = Session.MAX_HP
	guard.hit(guard.hp)
	_check(Threat.current(journey) == "", "a cleared room is quiet before the next checkpoint")


func _ward(journey: Node) -> void:
	journey.session.quest.stage = Quest.HUSH_SHADOW_GUARD
	journey.session.enter_area("hush", "entry")
	journey._mount_world()
	await _frames(8)
	var ward: Node3D = journey.world.hush_ward
	_check(Threat.current(journey) == "", "a dormant ward is quiet")
	journey.world.player.global_position = ward.global_position + Vector3.BACK * 2.5
	await _frames(4)
	_check(Threat.current(journey) == "boss", "approaching the Drowned Watcher starts the boss cue")
	await _frames(155)
	_check(ward.vulnerable() and Threat.current(journey) == "boss", "the boss cue continues during the opening to strike")
	ward.hit(ward.hp)
	_check(Threat.current(journey) == "", "a fallen ward releases the boss cue")
