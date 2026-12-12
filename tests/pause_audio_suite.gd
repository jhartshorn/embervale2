extends "res://tests/authored_campaign_suite.gd"


class Fixture extends App:
	var saved: Dictionary
	var blocked := false
	var path := OS.get_cache_dir().path_join("embervale-pause-audio-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])

	func _load_settings() -> void: pass

	func _settings_path() -> String:
		return path.path_join("settings.json") if blocked else path

	func _save_settings() -> void:
		super._save_settings()
		saved = settings.duplicate(true)


func _run() -> void:
	var app := Fixture.new()
	root.add_child(app)
	app._launch_handcrafted(Session.new(), "test")
	await _frames(8)
	var story := app.authored
	var bus := AudioServer.get_bus_index(story.audio.bus)
	story.ambience.bell()
	story.audio.combat("hurt")
	_check(bus > 0 and story.audio.get_child(-1).bus == story.audio.bus
		and story.ambience.get_child(-1).bus == story.audio.bus, "combat and ambient effects share the effects bus")
	story._pause()
	await _frames(3)
	story._audio_settings()
	await _frames(4)
	var effects := story.overlay.find_child("SoundEffectsSlider", true, false) as HSlider
	app.blocked = true
	effects.value = 0.2
	await _frames(4)
	_check(story.audio_warning.is_visible_in_tree(), "a failed save warns the player inside Story pause")
	app.blocked = false
	effects.value = 0
	_check(not story.audio_warning.visible, "a successful write dismisses the warning")
	_check(AudioServer.is_bus_mute(bus) and is_zero_approx(app.saved.volume), "Story mute is immediate and saved")
	story._back()
	await _frames(5)
	_check(story.modal == "pause" and root.gui_get_focus_owner().text == "Audio settings", "Story returns to the right pause row")
	story.dismiss_dialogue()
	app._close_handcrafted()
	_check(AudioServer.get_bus_index(story.audio.bus) == -1, "returning to title releases the effects bus")
	app._open_arcade()
	var run := app.arcade
	run.start_run(7123)
	run._pause()
	await _frames(5)
	run.hud.navigate("down")
	run.hud.navigate("accept")
	await _frames(5)
	run.hud.navigate("right")
	_check(is_instance_valid(run.stage.speaker) and is_equal_approx(run.stage.speaker.volume_linear, 0.1)
		and is_equal_approx(app.saved.volume, 0.1), "a run started muted can enable sound from pause")
	var music := run.hud.find_child("MusicSlider", true, false) as HSlider
	if _check(is_instance_valid(music), "Survival offers both sliders"):
		app.blocked = true
		music.value = 0.1
		await _frames(4)
		_check(run.hud.audio_warning.is_visible_in_tree(), "a failed save warns the player inside Survival pause")
		app.blocked = false
		music.value = 0.28
		_check(not run.hud.audio_warning.visible, "Survival clears the warning on recovery")
		_check(is_equal_approx(app.saved.music_volume, 0.28) and is_equal_approx(run.stage.speaker.volume_linear, 0.1),
			"changing the score leaves Survival effects alone")
		run.hud.navigate("back")
		await _frames(4)
		_check(run.state == "pause" and root.gui_get_focus_owner().text == "Audio settings", "Survival restores audio settings focus")
		run.hud.navigate("back")
		_check(run.state == "run", "Back resumes the same run")
	for file in [app.path, app.path + ".previous"]:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(file)
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("PAUSE AUDIO · %d checks · %d failures" % [checks, failures.size()])
	quit(int(not failures.is_empty()))
