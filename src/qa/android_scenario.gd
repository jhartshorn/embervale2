extends Node

const Almanac = preload("res://src/game/authored_almanac.gd")

var failures: Array[String] = []
var checks = 0
var app: Node
var manifest_hashes: Dictionary = {}
var controller_device := 0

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

func pad_button(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = controller_device
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await get_tree().process_frame
	await get_tree().process_frame

func pad_axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = controller_device
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func focus_campaign_button(label: String) -> bool:
	var count: int = app.buttons.size()
	if is_instance_valid(app.authored) and is_instance_valid(app.authored.overlay):
		count = app.authored.overlay.find_children("*", "Button", true, false).size()
	for index in count:
		var focused := get_viewport().gui_get_focus_owner()
		if focused is Button and focused.text == label:
			return true
		await pad_button(JOY_BUTTON_DPAD_DOWN)
	return false

func choose_campaign_button(label: String) -> bool:
	var found := await focus_campaign_button(label)
	check(found, label + " is reachable with the D-pad")
	if found: await pad_button(JOY_BUTTON_A)
	return found

func capture_campaign(path: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	check(image != null and image.save_png(path) == OK, "Campaign screenshot captured at " + path)

func check_campaign_title() -> void:
	var previous_profile: String = app.router.profile
	app.router.profile = "south_a"
	await get_tree().process_frame
	await get_tree().process_frame
	if OS.has_feature("android"):
		check(app.menu_hints.text.begins_with("A  Select"), "Android title starts with controller button hints")
	var chosen := get_viewport().gui_get_focus_owner()
	await pad_button(JOY_BUTTON_DPAD_DOWN)
	check(get_viewport().gui_get_focus_owner() != chosen, "Controller D-pad moves title focus")
	check(app.menu_hints.text.begins_with("A  Select"), "Controller input displays the south-face select hint")
	if OS.has_feature("android"):
		var touch_mouse := InputEventMouseMotion.new()
		touch_mouse.device = InputEvent.DEVICE_ID_EMULATION
		touch_mouse.relative = Vector2(64, 0)
		Input.parse_input_event(touch_mouse)
		Input.flush_buffered_events()
		await get_tree().process_frame
		check(app.menu_hints.text.begins_with("A  Select"), "Touch-generated pointer motion keeps controller hints")
	key(KEY_DOWN)
	key(KEY_DOWN, false)
	await get_tree().process_frame
	await get_tree().process_frame
	check(app.menu_hints.text.begins_with("Enter  Select"), "Keyboard navigation shows the keyboard select hint")
	await pad_button(JOY_BUTTON_DPAD_DOWN)
	check(app.menu_hints.text.begins_with("A  Select"), "Controller navigation restores the controller hint immediately")
	app.router.profile = "south_b"
	await get_tree().process_frame
	await get_tree().process_frame
	check(app.menu_hints.text.begins_with("B  Select"), "Alternate face layout updates the rendered hint")
	app.router.profile = previous_profile

func check_campaign_play() -> void:
	if not await choose_campaign_button("Story Mode"): return
	if not await choose_campaign_button("New journey · Fighter"): return
	var journey: Node = app.authored
	check(is_instance_valid(journey), "Controller confirmation starts Story Mode")
	if not is_instance_valid(journey): return
	var spawn_deadline := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < spawn_deadline:
		if journey.playing() and journey.world.player.is_on_floor(): break
		await get_tree().process_frame
	var spawned: bool = journey.playing() and journey.world.player.is_on_floor()
	check(spawned, "Story Mode starts on solid ground")
	if not spawned: return
	check(journey.session.data.calling == "Fighter" and journey.session.area == "surface"
		and journey.session.checkpoint == "wayfarers_rest", "Fighter starts at Wayfarer’s Rest")
	var saved: RefCounted = app.authored_store.load_session(journey.slot)
	check(saved != null and saved.data.calling == "Fighter" and saved.quest.stage == journey.session.quest.stage
		and saved.checkpoint == journey.session.checkpoint, "Story Mode saves the opening checkpoint")
	await frames(8)
	check(journey.hints.text.contains("Select  Atlas") and journey.hints.text.contains("Start  Pause"),
		"Story Mode displays controller atlas and pause hints")
	await capture_campaign("user://campaign-qa-gameplay.png")
	var player: Node3D = journey.world.player
	var initial_position := player.global_position
	pad_axis(JOY_AXIS_LEFT_Y, -0.8)
	await frames(32)
	pad_axis(JOY_AXIS_LEFT_Y, 0.0)
	check(player.global_position.distance_to(initial_position) > 0.8, "Analog left stick moves the player body")
	var initial_heading := player.rotation.y
	pad_axis(JOY_AXIS_RIGHT_X, 0.7)
	await frames(20)
	pad_axis(JOY_AXIS_RIGHT_X, 0.0)
	check(absf(angle_difference(initial_heading, player.rotation.y)) > 0.02, "Analog right stick changes the traveller's aim")
	await pad_button(JOY_BUTTON_BACK)
	var atlas_open: bool = journey.modal == "atlas" and is_instance_valid(journey.map_view)
	check(atlas_open, "Controller map button opens the Story Mode atlas")
	if not atlas_open: return
	check(not journey.map_view.overview and journey.map_view.objective_id == "wayfarers_rest",
		"The atlas opens on nearby roads and marks the opening objective")
	if not await choose_campaign_button("Whole valley"): return
	check(journey.map_view.overview, "The atlas switches to the whole valley")
	# Landmark hit regions are created when the atlas draws.
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		await pad_button(JOY_BUTTON_RIGHT_SHOULDER)
		check(not journey.map_view.inspected.is_empty() and journey.atlas_caption.text == journey.map_view.inspected,
			"Controller shoulder button identifies a place on the atlas")
	await capture_campaign("user://campaign-qa-map.png")
	await pad_button(JOY_BUTTON_BACK)
	check(journey.playing(), "Controller map button closes the atlas")
	await pad_button(JOY_BUTTON_START)
	check(journey.modal == "pause", "Controller start opens the pause menu")
	var paused_tick: int = journey.session.valley_ticks
	await frames(12)
	check(journey.session.valley_ticks == paused_tick, "The valley clock freezes while paused")
	await capture_campaign("user://campaign-qa-pause.png")
	if not await choose_campaign_button("Journal"): return
	check(journey.modal == "journal", "The journal opens from pause")
	await pad_button(JOY_BUTTON_B)
	check(journey.modal == "pause", "Controller back returns to pause")
	if not await choose_campaign_button("Journal"): return
	if not await choose_campaign_button("Wait for a while"): return
	if not await choose_campaign_button("One hour"): return
	var expected := Almanac.until(paused_tick, -1)
	saved = app.authored_store.load_session(journey.slot)
	check(saved != null and saved.valley_ticks == expected and saved.checkpoint == journey.session.checkpoint,
		"Waiting saves one hour at the current Story Mode checkpoint")
	await frames(8)
	check(journey.playing() and journey.session.valley_ticks > expected, "Waiting resumes the valley clock")

func run_campaign(application: Node) -> void:
	app = application
	process_mode = Node.PROCESS_MODE_ALWAYS
	check(not get_tree().quit_on_go_back, "Android Back retains the campaign pause handler")
	await get_tree().create_timer(2.0, true).timeout
	controller_device = maxi(app.router.active_device, 0)
	await check_campaign_title()
	await check_campaign_play()
	write_report("campaign")
	if not OS.has_feature("android"):
		get_tree().quit(0 if failures.is_empty() else 1)
	queue_free()

func choose(id: StringName) -> bool:
	for button in app.menu_buttons:
		if button.name == id:
			button.grab_focus()
			app._route("ui_accept")
			return true
	return false

func mesh_opacity(mesh: MeshInstance3D, alpha: float) -> bool:
	if not mesh.visible or mesh.mesh == null or mesh.mesh.get_surface_count() == 0: return false
	for surface in mesh.mesh.get_surface_count():
		var mat = mesh.material_override if mesh.material_override != null else mesh.get_active_material(surface)
		if not mat is BaseMaterial3D or absf(mat.albedo_color.a - alpha) > 0.01: return false
		if alpha < 1.0 and mat.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA: return false
	return true

func check_castle_floor_geometry() -> void:
	var forts = get_tree().get_nodes_in_group("fort_site")
	check(forts.size() == 1, "Android scene contains one fort")
	if forts.size() != 1: return
	var kit = forts[0].get_node_or_null("CastleWalls")
	if kit == null:
		check(false, "Android fort wall kit exists")
		return
	var floor_found = {"wall": false, "tower": false}
	var clear = true
	var textured = true
	for piece in kit.get_children():
		if absf(piece.position.y) > 0.0001: continue
		var path: String = piece.scene_file_path
		var kind = "wall" if path.ends_with("/wall.glb") else ("tower" if path.ends_with("/tower-square-mid-windows.glb") else "")
		if kind.is_empty() or floor_found[kind]: continue
		for visual in piece.find_children("*", "MeshInstance3D", true, false):
			for surface in visual.mesh.get_surface_count():
				var material = visual.get_active_material(surface)
				if not material is BaseMaterial3D or material.albedo_texture == null: textured = false
				var arrays = visual.mesh.surface_get_arrays(surface)
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				for i in range(0, indices.size(), 3):
					var a: Vector3 = visual.global_transform * vertices[indices[i]]
					var b: Vector3 = visual.global_transform * vertices[indices[i + 1]]
					var c: Vector3 = visual.global_transform * vertices[indices[i + 2]]
					if maxf(a.y, maxf(b.y, c.y)) - minf(a.y, minf(b.y, c.y)) > 0.0001: continue
					if absf(a.y) < 0.001: clear = false
					if absf(a.y - 0.08) < 0.001: floor_found[kind] = true
	check(floor_found.wall and floor_found.tower and clear, "Android fort wall and tower bases clear grass height")
	check(textured, "Android fort models retain shared textured materials")

func check_castle_scene() -> void:
	check_castle_floor_geometry()
	var player = app.world.player
	var saved_position: Vector3 = player.global_position
	var saved_velocity: Vector3 = player.velocity
	player.set_physics_process(false)
	var center: Vector3 = app.world.FORT_CENTER
	var half: float = app.world.FORT_HALF
	player.global_position = center + Vector3(0, 0.1, half + 5)
	await get_tree().process_frame
	await get_tree().process_frame
	var hit = player.move_and_collide(Vector3(0, 0, -10))
	check(hit == null and player.global_position.z < center.z + half, "Android player capsule enters fort gate")
	await get_tree().process_frame
	await get_tree().process_frame
	var walls: Array = app.world.fort_south_walls
	check(not walls.is_empty() and walls.all(func(wall): return mesh_opacity(wall, 0.2)), "Android fort walls fade inside")
	# Capture the actual renderer while the player is inside the fort, allowing
	# inspection of translucent wall geometry rather than relying on state alone.
	player._update_camera()
	await RenderingServer.frame_post_draw
	var fort_image = get_viewport().get_texture().get_image()
	check(fort_image != null and fort_image.save_png("user://castle-qa.png") == OK, "Android fort screenshot captured")
	hit = player.move_and_collide(Vector3(0, 0, 10))
	await get_tree().process_frame
	await get_tree().process_frame
	check(hit == null and walls.all(func(wall): return mesh_opacity(wall, 1.0)), "Android player exits fort and walls restore")
	var towers = get_tree().get_nodes_in_group("castle_watchtower")
	check(towers.size() >= 2, "Android scene contains the watchtowers")
	if not towers.is_empty():
		var tower = towers[0]
		player.global_position = tower.global_position + Vector3(0, 0.1, 3.5)
		await get_tree().process_frame
		await get_tree().process_frame
		hit = player.move_and_collide(Vector3(0, 0, -3))
		await get_tree().process_frame
		await get_tree().process_frame
		check(hit == null and mesh_opacity(tower.arch_mesh, 0.2), "Android tower is enterable and its arch and ceiling fade")
		hit = player.move_and_collide(Vector3(0, 0, 3))
		await get_tree().process_frame
		await get_tree().process_frame
		check(hit == null and mesh_opacity(tower.arch_mesh, 1.0), "Android tower exit restores its arch")
	player.global_position = center + Vector3(0, 0.1, 104 - center.z)
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	app.router.emulation = true
	app.router.emulated_keys[KEY_S] = true
	await frames(30)
	check(absf(Vector2(player.velocity.x, player.velocity.z).length() - 5.25) < 0.15, "Android walking reaches the revised physical speed")
	player.sprinting = true
	await frames(30)
	check(absf(Vector2(player.velocity.x, player.velocity.z).length() - 8.25) < 0.15, "Android running reaches the revised physical speed")
	app.router.clear()
	app.router.emulation = false
	player.sprinting = false
	player.global_position = saved_position
	player.velocity = saved_velocity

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
		if profile == 0: await check_castle_scene()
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
	write_report("standalone")
	app._show_title()
	queue_free()

func write_report(scenario: String) -> void:
	var result = {"run_id": str(Time.get_unix_time_from_system()), "version": str(ProjectSettings.get_setting("application/config/version")), "scenario": scenario, "checks": checks,
		"failures": failures, "manifest_hashes": manifest_hashes, "device": OS.get_model_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "os": OS.get_name(), "pass": failures.is_empty()}
	var file = FileAccess.open("user://qa_report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "\t"))
	file.close()
	print("EMBERVALE_QA_RESULT " + JSON.stringify(result))
	print("EMBERVALE_QA_PATH " + OS.get_user_data_dir())
