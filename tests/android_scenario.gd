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

func choose(id: StringName) -> bool:
	for button in app.menu_buttons:
		if button.name == id:
			button.grab_focus()
			app._route("ui_accept")
			return true
	return false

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
		app._dialogue("carter")
		check(choose(&"accept") and app.session.data.accepted, "Carter's offer accepted through normal menu confirmation")
		app._close()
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
		if profile == 0:
			for evidence in ["tally", "ledger", "order", "keeper"]: app._record(evidence)
		else:
			app._dialogue("recipient")
			check(choose(&"testimony"), "recipient testimony is accessible through the reconstructed delivery conversation")
			app._record("signature")
		app._execute("lantern")
		app._execute("mechanism")
		app._execute("register")
		if profile == 1: app._execute("stone")
		var outcome = "publish" if profile == 0 else "restitution"
		app._dialogue("reeve")
		check(choose(&"present_case") and app.session.data.case_outcome.is_empty(), "the reeve answers the evidence before the player chooses terms")
		check(choose(StringName(outcome)) and app.session.data.case_outcome == outcome, "Evidence unlocks the chosen resolution: " + outcome)
		app._dialogue("innkeeper")
		check(choose(&"finish") and app.modal == "chronicle" and app.session.data.get("completed", false), "Return conversation acknowledges the completed adventure")
		app._close()
		await frames(10)
		check(app.world.delivered_grain.visible and not app.world.wagon_grain.visible, "Delivery visibly moves the grain into the village")
		var saved_tick = app.session.data.tick
		check(app.store.save_session(app.session, app.slot), "Android checkpoint write")
		var restored = app.store.load_session(app.slot)
		check(restored != null, "Android checkpoint recovery")
		if restored != null:
			check(restored.data.tick == saved_tick and restored.data.lantern and restored.data.delivered and restored.data.case_outcome == outcome and restored.data.get("completed", false), "Android saves preserve the delivery, chosen conclusion and epilogue")
	var result = {"run_id": str(Time.get_unix_time_from_system()), "version": str(ProjectSettings.get_setting("application/config/version")), "checks": checks,
		"failures": failures, "manifest_hashes": manifest_hashes, "device": OS.get_model_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "os": OS.get_name(), "pass": failures.is_empty()}
	var file = FileAccess.open("user://qa_report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "\t"))
	file.close()
	print("EMBERVALE_QA_RESULT " + JSON.stringify(result))
	print("EMBERVALE_QA_PATH " + OS.get_user_data_dir())
	app._show_title()
	queue_free()
