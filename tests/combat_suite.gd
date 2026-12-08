extends SceneTree

# Routed Mac replay. Travel, menus, combat and quest interactions use the
# ordinary input paths from the title through the inn epilogue.
const App = preload("res://src/app/main.gd")
const Settlements = preload("res://src/world/settlement_layout.gd")
const CameraRouteInput = preload("res://tests/camera_route_input.gd")
class ReplayApp extends App:
	# Leave the player's settings and other QA runs alone.
	func _load_settings() -> void:
		settings.volume = 0.0
	func _save_settings() -> void: pass

var app: Node
var checks = 0
var failures: Array[String] = []
var keys: Dictionary = {}
var label = ""
const CONTROLLER = 0
const SECOND_CONTROLLER = 1
const RECONNECTED_CONTROLLER = 2

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(description)
		printerr("FAIL · " + description)

func observe_main_quest(_stage: String, _target: String = "") -> void:
	pass

func key(code: Key, pressed: bool) -> void:
	if bool(keys.get(code, false)) == pressed: return
	if pressed and code in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]:
		var camera := root.get_camera_3d()
		if camera != null and camera.get_parent() is CharacterBody3D:
			CameraRouteInput.use_for(camera.get_parent())
	keys[code] = pressed
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func release_all() -> void:
	for code in keys.keys(): key(code, false)

func tap(code: Key) -> void:
	key(code, true)
	key(code, false)

func frames(n: int) -> void:
	for i in n: await physics_frame

func _initialize() -> void:
	call_deferred("run")

func settle_menu() -> void:
	await process_frame
	await process_frame

func press_button(text_or_id: String, device = -1, confirm = JOY_BUTTON_A) -> bool:
	await settle_menu()
	var focus: int = app.menu_buttons.find(root.gui_get_focus_owner())
	for index in app.menu_buttons.size():
		if not is_instance_valid(app.menu_buttons[index]): continue
		var button: Button = app.menu_buttons[index]
		if not button.disabled and (button.text == text_or_id or str(button.name) == text_or_id):
			if device < 0:
				for step in posmod(index - focus, app.menu_buttons.size()): tap(KEY_RIGHT)
			else:
				# Up stays available while the fixture binds Down to confirm.
				for step in posmod(focus - index, app.menu_buttons.size()): joy_button(device, JOY_BUTTON_DPAD_UP)
			if root.gui_get_focus_owner() != button: break
			if device < 0: tap(KEY_K if app.router.emulation else KEY_ENTER)
			else: joy_button(device, confirm)
			await settle_menu()
			return true
	check(false, label + " can choose " + text_or_id + " in " + app.modal)
	return false

func cancel_menu() -> void:
	for step in 2:
		if app.modal.is_empty(): return
		tap(KEY_L if app.router.emulation else KEY_ESCAPE)
		await settle_menu()

func joy_button(device: int, button: JoyButton) -> void:
	for down in [true, false]:
		var event = InputEventJoypadButton.new()
		event.device = device
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func check_controller_routing() -> void:
	Input.joy_connection_changed.emit(CONTROLLER, true)
	joy_button(CONTROLLER, JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner() == app.menu_buttons[1], "synthetic D-pad navigates the title")
	await press_button("Settings", CONTROLLER)
	await press_button("Advanced", CONTROLLER)
	var router: RefCounted = app.router
	check(router.hint("ui_accept") == "A" and router.hint("ui_cancel") == "B"
		and router.hint("primary") == "X" and router.hint("heavy") == "Y", "south-A profile maps all four face hints")
	await press_button("Lower face button  ·  A", CONTROLLER)
	check(router.hint("ui_accept") == "B" and router.hint("ui_cancel") == "A"
		and router.hint("primary") == "Y" and router.hint("heavy") == "X", "south-B profile maps all four face hints")
	await press_button("Rebind controls", CONTROLLER)
	await press_button("Interact  ·  B", CONTROLLER)
	joy_button(SECOND_CONTROLLER, JOY_BUTTON_X)
	check(router.pending_rebind == "interact", "inactive controller cannot capture a pending rebind")
	joy_button(CONTROLLER, JOY_BUTTON_DPAD_DOWN)
	await settle_menu()
	check(app.modal == "rebind_confirm" and router.hint("ui_accept") == "B", "the candidate leaves current buttons active until Apply")
	await press_button("Apply binding", CONTROLLER)
	check(router.pending_rebind.is_empty() and router.hint("ui_accept") == "▼", "D-pad confirmation remap updates the menu hint")
	joy_button(CONTROLLER, JOY_BUTTON_DPAD_DOWN)
	await settle_menu()
	check(router.pending_rebind == "interact", "remapped D-pad button confirms the focused menu action")
	# Restore the default confirmation through the same rebind prompt.
	joy_button(CONTROLLER, JOY_BUTTON_A)
	await settle_menu()
	await press_button("Apply binding", CONTROLLER, JOY_BUTTON_DPAD_DOWN)
	joy_button(CONTROLLER, JOY_BUTTON_B)
	await press_button("Lower face button  ·  B", CONTROLLER)
	joy_button(CONTROLLER, JOY_BUTTON_B)
	joy_button(CONTROLLER, JOY_BUTTON_B)
	check(app.modal == "title", "controller backs out through advanced settings to the title")

func check_lifecycle() -> void:
	app.router.guard_held = true
	Input.joy_connection_changed.emit(CONTROLLER, false)
	check(app.modal == "pause" and app.router.active_device == -1 and not app.router.guard_held,
		"active controller disconnect clears held actions and pauses play")
	await settle_menu()
	Input.joy_connection_changed.emit(RECONNECTED_CONTROLLER, true)
	joy_button(CONTROLLER, JOY_BUTTON_A)
	check(app.modal == "pause", "reconnected controller supersedes the old device ID")
	joy_button(RECONNECTED_CONTROLLER, JOY_BUTTON_A)
	await frames(8)
	check(app.modal.is_empty() and app.router.active_device == RECONNECTED_CONTROLLER, "reconnected controller can resume play")
	var saved_tick: int = app.session.data.tick
	app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await frames(12)
	var saved: RefCounted = app.store.load_session(app.slot)
	check(app.system_paused and app.session.data.tick == saved_tick and saved != null and saved.data.tick == saved_tick,
		"application suspend checkpoints and freezes the world clock")
	app.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await frames(8)
	check(not app.system_paused and app.session.data.tick > saved_tick, "application resume restarts the world clock")

func traveller_position() -> Vector3:
	return app.world.traveller_position() if app.world.has_method("traveller_position") else app.world.player.position

func stage_pose(point: Vector3) -> void:
	var avatar: CharacterBody3D = app.world.player
	avatar.global_position = app.world.to_global(point)
	avatar.last_ground = avatar.position
	avatar.velocity = Vector3.ZERO
	avatar.reset_physics_interpolation()

func go_to(x: float, z: float, timeout: int = 1500, stop_on_respawn: bool = false) -> bool:
	var space: String = app.session.data.space
	var deaths: int = app.session.data.death_serial
	var traveller: CharacterBody3D = app.world.player if stop_on_respawn else null
	for i in timeout:
		if app.session.data.space != space or app.session.data.death_serial != deaths: break
		if stop_on_respawn and (not is_instance_valid(app.world) or app.world.player != traveller):
			release_all()
			return false
		var position := traveller_position()
		var delta = Vector2(x-position.x, z-position.z)
		if delta.length() < 0.8:
			release_all()
			await frames(6)
			return true
		key(KEY_A, delta.x < -0.4)
		key(KEY_D, delta.x > 0.4)
		key(KEY_W, delta.y < -0.4)
		key(KEY_S, delta.y > 0.4)
		await physics_frame
	release_all()
	printerr("Route blocked at ", traveller_position(), " on the way to ", Vector2(x, z))
	return false

func follow_route(points: Array[Vector2]) -> bool:
	for point in points:
		if not await go_to(point.x, point.y): return false
	return true

func follow_district_road(points: Array[Vector3]) -> bool:
	for point in points:
		var start := traveller_position()
		var steps := maxi(1, ceili(Vector2(start.x, start.z).distance_to(Vector2(point.x, point.z)) / 5.0))
		for index in range(1, steps + 1):
			var next := start.lerp(point, float(index) / steps)
			if not await go_to(next.x, next.z): return false
	return true

func walk_fane_to_village() -> bool:
	if not app._hosted(): return await follow_route([Vector2(55, 79), Vector2(103, 79), Vector2(109, -30)])
	var manifest: Dictionary = app.session.manifest
	var road := Settlements.fane_path(manifest)
	road.reverse()
	var delivery := App.Session.Generator.position(manifest, "recipient") + Vector3(-6, 0, 3)
	var approach := Settlements.cart_route(manifest, road.back(), delivery)
	road.append_array(approach.slice(1))
	return await follow_district_road(road)

func walk_village_to_reeve(crossing_z: float) -> bool:
	if app._hosted():
		var manifest: Dictionary = app.session.manifest
		var delivery := App.Session.Generator.position(manifest, "recipient") + Vector3(-6, 0, 3)
		var road := Settlements.cart_route(manifest, delivery, Vector3(19, 0, crossing_z))
		if not await follow_district_road(road): return false
	else:
		if not await follow_route([Vector2(86, -31), Vector2(24, crossing_z)]): return false
	return await follow_route([Vector2(-23, crossing_z), Vector2(-45, -50)])

func face(direction: Vector2) -> void:
	var look_key = KEY_RIGHT if direction.x > 0 else KEY_LEFT
	if absf(direction.y) >= absf(direction.x): look_key = KEY_DOWN if direction.y > 0 else KEY_UP
	key(look_key, true)
	await frames(2)
	key(look_key, false)

func interact_at(id: String, point: Vector2, toward: Vector2) -> bool:
	var reached = await go_to(point.x, point.y)
	if reached: await face(toward)
	var focused: Dictionary = app.world.focused()
	var matched = reached and focused.get("id", "") == id
	check(matched, label + " reaches and focuses " + id + " (found " + str(focused.get("id", "")) + ")")
	if matched:
		tap(KEY_K if app.router.emulation else KEY_E)
		await settle_menu()
	return matched

func choose_role(id: String, choice: String, offset = Vector2(0, 2.4)) -> bool:
	var npc: Node3D = app.world.npcs[id].node
	var point = Vector2(npc.position.x, npc.position.z) + offset
	if not await interact_at(id, point, -offset): return false
	return await press_button(choice)

func heal_with_inventory() -> bool:
	release_all()
	var before: int = app.session.data.hp
	var potions: int = app.session.data.potions
	tap(KEY_L)
	await process_frame
	await process_frame
	if app.modal != "character": return false
	# The healing draught is the first focused control on the inventory tab.
	tap(KEY_K)
	await process_frame
	await process_frame
	tap(KEY_L)
	await process_frame
	return app.session.data.hp > before and app.session.data.potions == potions - 1

func fight(id: String, calling: String) -> bool:
	var target: Node3D
	for e in app.world.enemies:
		if e.id == id: target = e
	if target == null: return false
	var strikes = 0
	var warnings = 0
	var observed_attack = false
	for tick in 1800:
		if app.session.data.space != "dungeon" or not is_instance_valid(target): break
		if target.hp <= 0: break
		if int(app.session.data.hp) <= 5 and int(app.session.data.potions) > 0:
			var healed = await heal_with_inventory()
			check(healed, calling + " heals through the inventory")
		var player = app.world.player
		var delta: Vector3 = target.global_position - player.global_position
		var distance = Vector2(delta.x, delta.z).length()
		if target.phase == "windup" and target.telegraph.visible: warnings += 1
		# Look with the emulated right stick while movement closes the distance.
		key(KEY_UP, delta.z < -0.2 and absf(delta.z) >= absf(delta.x))
		key(KEY_DOWN, delta.z > 0.2 and absf(delta.z) >= absf(delta.x))
		key(KEY_LEFT, delta.x < -0.2 and absf(delta.x) > absf(delta.z))
		key(KEY_RIGHT, delta.x > 0.2 and absf(delta.x) > absf(delta.z))
		var desired = 1.65 if calling == "Fighter" else 6.5
		var move = distance > desired
		key(KEY_A, move and delta.x < -0.5)
		key(KEY_D, move and delta.x > 0.5)
		key(KEY_W, move and delta.z < -0.5)
		key(KEY_S, move and delta.z > 0.5)
		key(KEY_Z, target.phase == "windup" and distance < 2.5)
		if tick % 52 == 0 and distance < (2.15 if calling == "Fighter" else 13.0):
			tap(KEY_J)
			strikes += 1
		if player.attack_tick >= 0: observed_attack = true
		await physics_frame
	release_all()
	if calling == "Fighter": check(warnings > 0, calling + " sees " + id + " attack warning")
	check(strikes > 0 and observed_attack, calling + " uses normal attack control against " + id)
	return app.session.data.kills.has(id)

func approach_receipt_lantern() -> bool:
	return await go_to(0, -15.8)

func replay_fane(calling: String) -> bool:
	check(await approach_receipt_lantern(), calling + " walks from Fane entry to lantern")
	# Face north and interact with the actual lantern pedestal.
	key(KEY_UP, true)
	await frames(2)
	key(KEY_UP, false)
	tap(KEY_K)
	await frames(3)
	check(app.session.data.lantern, calling + " acquires lantern through normal interaction")
	observe_main_quest("lantern acquired", "room/mechanism")
	var first = await fight("fane/skirmisher", calling)
	check(first, calling + " defeats Fane skirmisher with ordinary controls")
	if not first: return false
	check(await go_to(2, -15.5), calling + " moves aside of lantern pedestal")
	check(await go_to(2, -21.0), calling + " walks past lantern pedestal")
	check(await go_to(0, -36.0), calling + " walks to the Fane mechanism")
	var branch_side = 1 if app.session.manifest.rooms[-1].x > 0 else -1
	key(KEY_RIGHT if branch_side < 0 else KEY_LEFT, true)
	await frames(2)
	key(KEY_RIGHT if branch_side < 0 else KEY_LEFT, false)
	tap(KEY_K)
	await frames(3)
	check(app.session.data.mechanism, calling + " opens archive with normal interaction")
	if not app.session.data.mechanism: return false
	observe_main_quest("archive opened", "room/archive")
	var second = await fight("fane/guardian", calling)
	check(second, calling + " defeats Fane guardian with ordinary controls")
	if not second: return false
	check(await go_to(0, -71.5), calling + " walks into the archive")
	key(KEY_UP, true)
	await frames(2)
	key(KEY_UP, false)
	# Stop based on the real interaction focus, rather than relying on the
	# movement helper's loose tolerance at the edge of the 3.8 m range.
	for attempt in 30:
		if app.world.focused().get("id", "") == "register": break
		key(KEY_W, true)
		await physics_frame
	key(KEY_W, false)
	await frames(2)
	check(app.world.focused().get("id", "") == "register", calling + " can focus the archive register")
	tap(KEY_K)
	await frames(3)
	check(app.session.data.evidence.has("register"), calling + " reads the archive register")
	if not app.modal.is_empty(): tap(KEY_L)
	await settle_menu()
	observe_main_quest("receipt archive read")
	check(await go_to(2, -21.0), calling + " returns towards the entrance")
	check(await go_to(2, -15.5), calling + " passes the lantern on the return")
	check(await go_to(0, 3.5), calling + " walks back to Fane entrance")
	key(KEY_DOWN, true)
	await frames(2)
	key(KEY_DOWN, false)
	tap(KEY_K)
	await frames(10)
	check(app.session.data.space == "surface", calling + " exits Fane through the entrance")
	return app.session.data.space == "surface" and app.session.data.evidence.has("register")

func checkpoint_delivery() -> bool:
	for tick in 2000:
		if app.session.data.cart.status == "travelling": break
		await physics_frame
	var cart: Dictionary = app.session.data.cart
	check(cart.status == "travelling", label + " sets today's wagon in motion")
	if cart.status != "travelling": return false
	await frames(300)
	tap(KEY_ESCAPE)
	await settle_menu()
	var position: Vector3 = app.session.cart_position()
	var route: Dictionary = app.session.data.cart.duplicate(true)
	var evidence: Dictionary = app.session.data.evidence.duplicate(true)
	var health: int = app.session.data.hp
	var tick: int = app.session.data.tick
	var save_label := "Save Game" if app._hosted() else "Save checkpoint"
	if not await save_delivery_checkpoint(save_label): return false
	var slot: String = app.slot
	if not await restore_delivery(slot, tick): return false
	await frames(8)
	var loaded_cart: Dictionary = app.session.data.cart
	observe_main_quest("moving wagon checkpoint restored", "recipient")
	check(app.slot == slot and loaded_cart.status == route.status and int(loaded_cart.start) == int(route.start)
		and int(loaded_cart.end) == int(route.end) and int(loaded_cart.trip) == int(route.trip)
		and int(loaded_cart.route_version) == int(route.route_version) and app.session.data.cargo == "wagon",
		label + " reloads the same active wagon leg with its cargo")
	check(app.session.data.evidence == evidence and app.session.data.hp == health and app.session.data.armour == 5,
		label + " reloads the evidence, quarter-heart health and purchased armour")
	var resumed_position: Vector3 = app.session.cart_position()
	check(resumed_position.distance_to(position) < 2.0, label + " resumes the wagon at its saved position")
	await frames(90)
	check(app.session.cart_position().distance_to(resumed_position) > 1.0, label + " wagon keeps moving after reload")
	return app.slot == slot and app.session.data.cart.status == "travelling"

func save_delivery_checkpoint(label_text: String) -> bool:
	return await press_button(label_text)

func restore_delivery(slot: String, tick: int) -> bool:
	var saved: RefCounted = app.store.load_session(slot)
	check(saved != null and saved.data.tick == tick, label + " saves the active leg through the pause menu")
	if saved == null: return false
	check_legacy_delivery(saved)
	# Return through the title and load the saved slot using ordinary navigation.
	if not await press_button("Return to title"): return false
	if not await press_button("ContinueJourney"): return false
	return await press_button("%s · %s · %s" % [saved.manifest.seed, saved.data.calling, saved.time_text()])

func check_legacy_delivery(saved: RefCounted) -> void:
	# One reconstructed old checkpoint exercises the migrations together on a
	# journey created by normal play. Its route predates the settlement roads.
	var fixture: Dictionary = saved.snapshot()
	fixture.revision = "1"
	fixture.state.hp = 51 if saved.data.calling == "Fighter" else 40
	for field in ["max_hearts", "building_layout_version", "tracked_quest", "quest_unlocks",
		"quest_tracking_version", "quest_catalog_version", "quest_progress"]:
		fixture.state.erase(field)
	fixture.state.cart.erase("route_version")
	fixture.state.cart.erase("approach_from_parked")
	var slot: String = app.store.new_slot()
	var slot_dir: String = app.store.directory.path_join(slot)
	DirAccess.make_dir_recursive_absolute(slot_dir)
	var file = FileAccess.open(slot_dir.path_join("a.json"), FileAccess.WRITE)
	if file == null:
		check(false, label + " writes the legacy migration fixture")
		remove_slot(slot)
		return
	var json = JSON.stringify(fixture)
	file.store_string(JSON.stringify({"payload": json, "sha256": json.sha256_text()}))
	file.close()
	var loaded: RefCounted = app.store.load_session(slot)
	check(loaded != null, label + " loads older schema-one save fields with no incompatibility")
	if loaded != null:
		check(loaded.data.hp == 7 and loaded.data.max_hearts == 3 and loaded.data.armour == 5,
			label + " migrates old health to quarters while keeping armour")
		check(loaded.data.accepted and loaded.data.evidence == saved.data.evidence and loaded.data.tracked_quest == "main/receipt",
			label + " preserves the receipt evidence and restores the main journal selection")
		var old_position: Vector3 = loaded.cart_position()
		loaded.advance(90)
		var progressed: Vector3 = loaded.cart_position()
		check(loaded.data.cart.get("route_version", 0) == 0 and loaded.data.cargo == "wagon" and progressed.distance_to(old_position) > 1.0,
			label + " continues its old active wagon leg")
		check(app.store.save_session(loaded, slot), label + " resaves the migrated journey")
		var again: RefCounted = app.store.load_session(slot)
		check(again != null and again.data.hp == 7 and again.cart_position().is_equal_approx(progressed),
			label + " reopens migrated health and wagon position without another conversion or jump")
		if again != null:
			again.advance(int(again.data.cart.end) - int(again.data.tick))
			check(again.data.delivered and again.data.supply == 3 and again.data.cart.route_version == 1,
				label + " finishes the legacy wagon leg and switches to the new route version")
	remove_slot(slot)

func remove_slot(slot: String) -> void:
	var path: String = app.store.directory.path_join(slot)
	for file in DirAccess.get_files_at(path): DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)

func start_calling(calling: String, profile: int) -> bool:
	await settle_menu()
	if app.chosen_calling != calling or app.chosen_seed != "%08X" % profile:
		if not await press_button("Advanced"): return false
		if app.chosen_calling != calling:
			if not await press_button("Calling  ·  " + app.chosen_calling): return false
		if app.chosen_seed != "%08X" % profile:
			if not await press_button("Edit seed  ·  " + app.chosen_seed): return false
			for digit in "%08X" % profile:
				if not await press_button(digit): return false
		tap(KEY_L if app.router.emulation else KEY_ESCAPE)
	return await press_button("New journey")

func cross_wagon_route(crossing_z: float, _profile: int) -> bool:
	return await follow_route([Vector2(-23, crossing_z), Vector2(23, crossing_z)])

func run_calling(calling: String, profile: int) -> void:
	label = "%s / seed %08X" % [calling, profile]
	if not await start_calling(calling, profile): return
	await frames(15)
	check(app.session.data.calling == calling and app.session.manifest.profile == profile and app.session.data.tick < 95500,
		label + " starts a fresh journey at the inn through the title")
	if profile == 0 and calling == "Fighter": await check_lifecycle()
	observe_main_quest("new journey", "carter")
	if not await choose_role("carter", "accept", Vector2(0, 2.0)): return
	await cancel_menu()
	observe_main_quest("grain delivery accepted", "cart")
	if not await choose_role("carter", "signature", Vector2(0, 2.0)): return
	await cancel_menu()
	if not await interact_at("tally", Vector2(-76, -6.6), Vector2.UP): return
	check(app.session.data.evidence.has("tally"), label + " reads the publicly accessible weighhouse tally")
	await cancel_menu()
	var price: int = app.session.data.coin
	if not await choose_role("miller", "armour"): return
	check(app.session.data.armour == 5 and app.session.data.coin == price - 18, label + " purchases the armour upgrade")
	if profile == 0:
		if not await press_button("materials"): return
		await cancel_menu()
		observe_main_quest("timber collected")
	else:
		await cancel_menu()
		check(await follow_route([Vector2(-49, -17), Vector2(-49, -77)]), label + " walks to the Hold officer's approach")
		if not await choose_role("officer", "agreement"): return
		await cancel_menu()
	var crossing_z: float = app.session.manifest.positions.bridge[2] / 100.0
	if profile == 0:
		if not await interact_at("repair", Vector2(-20.5, crossing_z), Vector2.RIGHT): return
	check(app.session.data.authority == ("local" if profile == 0 else "hold"), label + " opens the profile's freight crossing")
	observe_main_quest("freight crossing opened")
	if not await checkpoint_delivery(): return
	check(await cross_wagon_route(crossing_z, profile), label + " walks the opened bridge bank to bank")
	if not await follow_route([Vector2(25, 75), Vector2(39, 77), Vector2(55, 77), Vector2(55, 81)]):
		check(false, label + " reaches the Fane grounds")
		return
	if not await interact_at("descend", Vector2(55, 81), Vector2.DOWN): return
	await frames(15)
	check(app.session.data.space == "dungeon", label + " enters the Fane through its doorway")
	if app.session.data.space != "dungeon": return
	observe_main_quest("receipt Fane entered", "room/lantern")
	tap(KEY_F8)
	check(app.router.emulation, label + " switches to routed controller emulation for combat")
	if not await replay_fane(calling): return
	tap(KEY_F8)
	check(app.session.data.delivered and app.session.data.cargo == "recipient", label + " the resumed wagon delivers while the player explores")
	observe_main_quest("returned from the receipt Fane")
	if not await walk_fane_to_village():
		check(false, label + " reaches Mere's End")
		return
	if not await choose_role("recipient", "reward"): return
	check(app.session.data.reward_claimed, label + " receives payment for today's grain")
	await cancel_menu()
	if not await walk_village_to_reeve(crossing_z):
		check(false, label + " returns west over the freight crossing")
		return
	if not await interact_at("stone", Vector2(-95, -36.5), Vector2.UP): return
	await cancel_menu()
	if not await interact_at("order", Vector2(-73, -51.6), Vector2.UP): return
	check(app.session.data.evidence.has("order"), label + " reads the reeve's dispatch outside the closed office")
	await cancel_menu()
	if not await choose_role("reeve", "present_case"): return
	var outcome = "publish" if profile == 0 else "restitution"
	if not await press_button(outcome): return
	check(app.session.data.case_outcome == outcome, label + " records the chosen verdict")
	await cancel_menu()
	observe_main_quest("receipt verdict recorded", "innkeeper")
	if not await choose_role("innkeeper", "finish"): return
	check(app.session.data.get("completed", false) and app.modal == "chronicle",
		label + " reaches the inn epilogue")

func run() -> void:
	app = ReplayApp.new()
	root.add_child(app)
	Engine.max_fps = 0
	var save_path = "user://qa_replay_" + Crypto.new().generate_random_bytes(8).hex_encode()
	app.store = App.Store.new(save_path)
	await process_frame
	await check_controller_routing()
	await run_calling("Fighter", 0)
	release_all()
	app._show_title()
	await run_calling("Mage", 1)
	release_all()
	app._show_title()
	await run_calling("Fighter", 1)
	release_all()
	app._show_title()
	await run_calling("Mage", 0)
	release_all()
	for slot in app.store.slots(): remove_slot(slot)
	DirAccess.remove_absolute(save_path)
	paused = false
	app.queue_free()
	await settle_menu()
	# A fixed-step replay can terminate before Dummy audio has released the
	# paused ambient playback created by the app during startup.
	OS.delay_msec(100)
	await settle_menu()
	print("COMBAT_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
