extends "res://tests/authored_campaign_suite.gd"

const Score := preload("res://src/audio/score.gd")


class Fixture extends App:
	func _load_settings() -> void: pass
	func _save_settings() -> void: pass


func _run() -> void:
	_library()
	var app := Fixture.new()
	root.add_child(app)
	var player := app.music
	player.set_process(false)
	_advance(player, 2.0)
	_check(player.current == "title" and player.voices.size() == 1, "the title starts one player")
	_fades(player)
	_story_and_menus(app)
	_arcade(app)
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("MUSIC · %d checks · %d failures" % [checks, failures.size()])
	quit(int(not failures.is_empty()))


func _library() -> void:
	var cues := ["title", "camp", "victory", "defeat", "lobby"] + Score.STAGES + Score.COMBAT + Layout.BIOMES
	for area in Session.AREA_NAMES:
		if area != "surface": cues.append(area)
	var recordings := {}
	for cue: String in cues:
		var path := "res://assets/audio/music/%s.ogg" % cue
		var stream := load(path) as AudioStreamOggVorbis
		if not _check(stream != null and stream.loop and stream.get_length() >= 40.0, cue + " has a looping score"): continue
		var digest := FileAccess.get_md5(path)
		_check(not recordings.has(digest), cue + " has a distinct recording")
		recordings[digest] = true
		var decoder := stream.instantiate_playback()
		decoder.start(stream.get_length() - 0.02)
		var audio := decoder.mix_audio(1.0, 4096)
		_check(decoder.get_loop_count() == 1 and audio.size() == 4096 and not audio[-1].is_zero_approx(),
			cue + " decodes into the next bar without stopping")
		decoder.stop()


func _advance(player: Node, seconds: float) -> void:
	for i in roundi(seconds * 60): player._process(1.0 / 60.0)


func _power(player: Node) -> float:
	var power := 0.0
	for voice: AudioStreamPlayer in player.voices.values(): power += voice.volume_linear ** 2
	return power


func _fades(player: Node) -> void:
	var title: AudioStreamPlayer = player.voices.title
	player._transition("coast", 2.6)
	player._mix(1.3, 0.4)
	_check(title.playing and player.voices.coast.playing and is_equal_approx(_power(player), 0.16)
		and is_equal_approx(title.volume_linear, player.voices.coast.volume_linear),
		"equal-power overlap at the midpoint")
	var before := title.volume_linear
	player._request("pursuit")
	player._mix(0.0, 0.4)
	_check(is_equal_approx(title.volume_linear, before) and is_zero_approx(player.voices.pursuit.volume_linear),
		"an interrupted crossfade starts from the audible levels")
	player._mix(0.35, 0.4)
	_check(is_equal_approx(_power(player), 0.16) and player.voices.pursuit.volume_linear > 0.2,
		"pursuit is audible in the first half second without a gain dip")
	_check(not player.voices.has("title"), "an interrupted outgoing voice keeps its retirement deadline")
	player._mix(0.5, 0.4)
	_check(player.voices.keys() == ["pursuit"] and not title.playing, "players stop when inaudible")
	for i in 10: player._request("ridge")
	_check(player.current == "pursuit", "a short break in contact holds the pursuit")
	player._request("pursuit")
	for i in 20: player._request("ridge")
	_check(player.current == "ridge", "losing the last hunter brings back the current region")
	player._mix(2.7, 0.4)
	for i in 4:
		player._request("basin")
		player._request("ridge")
	_check(player.voices.keys() == ["ridge"], "pacing on a boundary does not restart the music")
	player._request("hunt")
	for i in 20: player._request("ridge" if i % 2 else "hearth")
	_check(player.current != "hunt", "a border crossing after escape cannot prolong combat music")


func _story_and_menus(app: Node) -> void:
	var player: Node = app.music
	_advance(player, 3.0)
	app._settings_menu()
	app.panel.find_child("SoundEffectsSlider", true, false).value = 0.0
	_advance(player, 1.0)
	_check(player.current == "title" and is_equal_approx(_power(player), 0.16), "muting effects leaves music playing")
	var music := app.panel.find_child("MusicSlider", true, false) as HSlider
	music.value = 0.0
	_advance(player, 0.1)
	_check(player.voices.is_empty(), "zero music releases all streams")
	music.value = 0.7
	_advance(player, 2.0)
	_check(is_equal_approx(_power(player), 0.49), "unmuting music previews its actual level")
	player.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(player.voices.title.stream_paused, "losing focus suspends the score")
	player.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_check(not player.voices.title.stream_paused, "regaining focus resumes the same recording")
	app._launch_handcrafted(Session.new(), "test")
	var journey: Node = app.authored
	journey.world.spawn_checked = true
	_advance(player, 4.0)
	_check(player.current == "hearth", "Wayfarer's Rest uses Hearth Vale")
	journey._pause()
	_advance(player, 1.0)
	_check(player.current == "hearth" and _power(player) < 0.25, "pause lowers the current theme")
	journey._camp_menu()
	_advance(player, 4.0)
	_check(player.current == "camp", "camp exchanges the road theme for a quiet trio")
	journey.dismiss_dialogue()
	app._close_handcrafted()
	_advance(player, 3.0)
	_check(player.voices.keys() == ["title"], "return to title retires the story score")


func _arcade(app: Node) -> void:
	app._open_arcade()
	var run: Node = app.arcade
	_advance(app.music, 3.0)
	_check(app.music.current == "lobby", "Survival has a lobby theme")
	run.start_run(761)
	_advance(app.music, 4.0)
	run._pause()
	_advance(app.music, 0.8)
	run.hud.show_audio_settings(run.settings, Callable(), run.stage, run._resume)
	_advance(app.music, 0.8)
	_check(is_equal_approx(_power(app.music), 0.49), "Survival previews music at gameplay gain")
	run.hud.navigate("back")
	for stage in 4:
		run.run_setup.stage = stage
		_check(Score.survival(run) == Score.STAGES[stage], "stage %d sets its own pace" % stage)
	run.horde.spawn(&"goose", Vector2(10, 0), 1, true)
	_check(Score.survival(run) == "champion", "a pursuing champion escalates the stage")
	var crown = run.horde.spawn(&"boss", Vector2(11, 0), 1, true)
	_advance(app.music, 1.0)
	_check(app.music.current == "crown", "the Crown outranks ordinary champions")
	crown.hp = 0.0
	_check(Score.survival(run) == "champion", "the fallen Crown releases the remaining encounter")
	run.state = "results"
	_check(Score.survival(run) == "victory", "cashing out resolves the score even with surviving mobs")
	run.health = 0
	_check(Score.survival(run) == "defeat", "defeat has a separate resolution")
	app._close_arcade()
