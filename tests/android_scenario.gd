extends Node

var failures: Array[String] = []
var checks = 0
var app: Node
var manifest_hashes: Dictionary = {}

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		printerr("EMBERVALE_QA_FAIL " + description)

func frames(count: int) -> void:
	for index in count: await get_tree().physics_frame

func key(code: int, pressed: bool = true) -> void:
	var event = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func run(application: Node) -> void:
	app = application
	process_mode = Node.PROCESS_MODE_ALWAYS
	check(not get_tree().quit_on_go_back, "Android Back retains the in-game pause handler")
	await get_tree().create_timer(2, true).timeout
	for profile in 2:
		app.chosen_seed = "%08X" % profile
		app.chosen_calling = "Fighter" if profile == 0 else "Mage"
		app._begin()
		await frames(30)
		var focus_deadline = Time.get_ticks_msec() + 15000
		while app.system_paused and Time.get_ticks_msec() < focus_deadline: await frames(1)
		await frames(6)
		check(app.world.player.is_on_floor(), "Spawn collision profile " + str(profile))
		manifest_hashes[app.chosen_seed] = app.Session.Generator.digest(app.session.manifest)
		var old_tick = app.session.data.tick
		print("EMBERVALE_QA_INPUT ", profile, " focus=", app.get_viewport().gui_get_focus_owner(), " emulation=", app.router.emulation, " paused=", get_tree().paused)
		key(KEY_I)
		await get_tree().process_frame
		await get_tree().process_frame
		key(KEY_I, false)
		await frames(4)
		check(app.modal == "character", "Keyboard opens the real inventory profile %d (modal %s, focus %s)" % [profile, app.modal, app.system_paused])
		var paused_tick = app.session.data.tick
		await frames(4)
		check(app.session.data.tick == paused_tick, "Modal freezes game time")
		key(KEY_ESCAPE)
		await get_tree().process_frame
		await get_tree().process_frame
		key(KEY_ESCAPE, false)
		await frames(8)
		check(app.session.data.tick > old_tick, "Clock resumes after inventory")
		app.router.emulation = true
		app.router.source = "controller"
		var start_z = app.world.player.position.z
		app.router.emulated_keys[KEY_W] = true
		await frames(120)
		app.router.clear()
		check(app.world.player.position.z < start_z - 5, "Emulated stick moves the actual body")
		app.router.emulation = false
		app._execute("accept")
		if profile == 0:
			app._execute("materials")
			app._execute("repair")
			app.session.advance(6000)
		else:
			app._execute("take_cargo")
			app._execute("deliver")
		check(app.session.data.delivered and app.session.data.supply == 3, "Delivery profile " + str(profile))
		var previous_coin = app.session.data.coin
		app._execute("reward")
		app._execute("reward")
		check(app.session.data.coin == previous_coin + 35, "Reward once on Android")
		for evidence in ["tally", "ledger", "order", "keeper"]: app._record(evidence)
		app._execute("publish")
		app._execute("lantern")
		app._execute("mechanism")
		check(app.session.data.case_outcome == "publish", "Supported investigation outcome")
		app._dialogue("innkeeper")
		for button in app.menu_buttons.duplicate():
			if button.text == "Ask where the forgotten road leads": button.pressed.emit(); break
		check(app.modal == "chronicle", "Return conversation acknowledges the completed adventure")
		app._close()
		await frames(10)
		check(app.world.delivered_grain.visible and not app.world.wagon_grain.visible, "Delivery visibly moves the grain into the village")
		var saved_tick = app.session.data.tick
		check(app.store.save_session(app.session, app.slot), "Android checkpoint write")
		var restored = app.store.load_session(app.slot)
		check(restored != null, "Android checkpoint recovery")
		if restored != null:
			check(restored.data.tick == saved_tick and restored.data.lantern and restored.data.delivered, "Android saved state is complete")
	var result = {"run_id": str(Time.get_unix_time_from_system()), "version": "0.1.0", "checks": checks,
		"failures": failures, "manifest_hashes": manifest_hashes, "device": OS.get_model_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "os": OS.get_name(), "pass": failures.is_empty()}
	var file = FileAccess.open("user://qa_report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "\t"))
	file.close()
	print("EMBERVALE_QA_RESULT " + JSON.stringify(result))
	print("EMBERVALE_QA_PATH " + OS.get_user_data_dir())
	app._show_title()
	queue_free()
