extends SceneTree

const Generator = preload("res://src/world/generator.gd")
const SettlementLayout = preload("res://src/world/settlement_layout.gd")
const Session = preload("res://src/game/session.gd")
const App = preload("res://src/app/main.gd")
const Router = preload("res://src/input/router.gd")
const Preferences = preload("res://src/input/preferences.gd")
const Store = preload("res://src/save/store.gd")
var failures: Array[String] = []
var assertions = 0

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		printerr("FAIL · " + message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	check(Generator.fnv("") == 0x811C9DC5, "empty FNV vector")
	check(Generator.fnv("hello") == 0x4F9F2CAB, "hello FNV vector")
	check(Generator.canonical_seed("  ffffffff ") == "FFFFFFFF", "seed canonicalisation")
	check(Generator.canonical_seed("１２３４５６７８").is_empty(), "reject non-ASCII seed")
	for ordinal in 2048:
		var seed = "%08X" % ordinal
		var manifest = Generator.make(seed)
		check(Generator.validate(manifest).is_empty(), "manifest " + seed)
		check(Generator.digest(manifest) == Generator.digest(Generator.make(seed)), "repeatability " + seed)
	check(Generator.make("00000000").profile == 0, "reference seed zero")
	check(Generator.make("00000001").profile == 1, "reference seed one")
	check(Generator.validate(Generator.make("FFFFFFFF", true)).is_empty(), "safe fallback with maximum seed")
	var cast = {}
	for name in Generator.make("00000000").names.values(): cast[name] = true
	check(cast.size() == 8, "eight distinct speaking names")
	for profile in 2:
		var session = Session.new("%08X" % profile)
		check(session.data.tick == 95400, "initial clock")
		session.advance(900)
		check(session.data.cart.status == "approaching", "autonomous departure")
		session.advance(900)
		check(session.data.cart.status == "waiting", "blocked cart waits")
		session.command("agreement")
		session.advance(1)
		check(session.data.cart.status == "travelling", "opened crossing resumes cart")
		session.advance(2400)
		check(session.data.delivered and session.data.supply == 3, "offscreen delivery")
		var coin = session.data.coin
		session.command("reward")
		session.command("reward")
		check(session.data.coin == coin + 35, "reward exactly once")
		check(session.command("take_cargo").contains("accounted"), "arrival wins over stale pickup")
	var carried = Session.new()
	carried.command("take_cargo")
	carried.command("deliver")
	check(carried.data.authority == "unsettled", "foot delivery preserves authority")
	carried.command("materials")
	carried.command("repair")
	check(carried.data.authority == "local" and carried.data.delivered, "repair after foot delivery")
	for id in ["tally", "ledger", "order", "keeper"]: carried.add_evidence(id)
	check(carried.can_conclude(), "independent evidence route")
	carried.command("publish")
	var coin_after = carried.data.coin
	carried.command("restitution")
	check(carried.data.coin == coin_after, "case settlement once")
	carried.command("lantern")
	carried.command("mechanism")
	carried.command("register")
	check(carried.data.lantern and carried.data.mechanism, "shared exploration capability")
	var store = Store.new("user://qa_suite_saves")
	check_quest_tracking(store)
	check_main_receipt_leads(store)
	check_written_pendant_leads()
	check_heart_health(store)
	check_legacy_inn_saves(store)
	check_legacy_castle_saves(store)
	check_compact_fort_saves(store)
	check_legacy_wagon_saves(store)
	check_new_wagon_transitions()
	check_wagon_building_clearance()
	var slot = "suite_roundtrip"
	check(store.save_session(carried, slot), "snapshot write: " + store.error)
	var loaded = store.load_session(slot)
	check(loaded != null, "snapshot load: " + store.error)
	if loaded != null:
		check(loaded.data.case_outcome == "publish" and loaded.data.delivered, "outcome survives reload")
		check(loaded.manifest == carried.manifest, "manifest survives reload")
		check(loaded.data.tick == carried.data.tick, "clock survives reload")
	var legacy_slot = store.new_slot()
	var legacy = carried.snapshot()
	legacy.revision = "1"
	legacy.state.erase("completed")
	DirAccess.make_dir_recursive_absolute(store.directory.path_join(legacy_slot))
	write_fixture(store.directory.path_join(legacy_slot + "/a.json"), legacy)
	var legacy_session = store.load_session(legacy_slot)
	check(legacy_session != null and legacy_session.can_finish() and not legacy_session.data.get("completed", false), "older resolved checkpoints can still play the new return conversation")
	# Recovery keeps the previous complete copy when the newest write is cut.
	var recovery_slot = store.new_slot()
	check(store.save_session(carried, recovery_slot), "recovery baseline")
	carried.data.coin += 1
	check(store.save_session(carried, recovery_slot), "second recovery revision")
	var records = store.candidates(recovery_slot)
	var latest_path = store.directory.path_join(recovery_slot + "/" + records[0].copy + ".json")
	var file = FileAccess.open(latest_path, FileAccess.WRITE)
	file.store_string("{\"payload\":")
	file.close()
	var recovered = store.load_session(recovery_slot)
	check(recovered != null and recovered.data.coin == carried.data.coin - 1, "recover after truncated inactive copy")
	check(store.save_session(carried, recovery_slot), "rewrite failed copy without overwriting valid baseline")
	var incompatible_slot = store.new_slot()
	check(store.save_session(carried, incompatible_slot), "incompatibility baseline")
	var unsupported = carried.snapshot()
	unsupported.schema = 999
	unsupported.revision = "2"
	write_fixture(store.directory.path_join(incompatible_slot + "/b.json"), unsupported)
	check(store.load_session(incompatible_slot) == null and store.error.contains("unsupported"), "newer schema blocks silent fallback")
	check(not store.save_session(carried, incompatible_slot), "newer schema is preserved on accidental save")
	var variant = carried.snapshot()
	variant.revision = "1"
	variant.manifest.home = "A previously generated village"
	variant.manifest_hash = Generator.digest(variant.manifest)
	check(store.validate(variant).is_empty(), "stored geography and labels survive a new-game generator change")
	variant.state.hp = -1
	check(not store.validate(variant).is_empty(), "reject impossible health")
	variant.state.hp = carried.max_hp()
	variant.state.tick = "9223372036854775808"
	check(not store.validate(variant).is_empty(), "reject tick overflow")
	for malformed in [{"position": [0, 0]}, {"cart": false}, {"evidence": []}, {"selected_ability": 2}, {"hp": 1000}, {"hp": 2.5}, {"max_hearts": 2}, {"max_hearts": 21}, {"delivered": "yes"}, {"completed": "yes"}, {"completed": true, "case_outcome": ""}]:
		var invalid = carried.snapshot()
		invalid.revision = "1"
		invalid.state.merge(malformed, true)
		check(not store.validate(invalid).is_empty(), "reject malformed saved state " + str(malformed))
	for invalid_cart_field in [{"route_version": 999}, {"route_version": "1"}, {"parked_at_approach": "yes"}, {"approach_from_parked": 1}]:
		var invalid = carried.snapshot()
		invalid.revision = "1"
		invalid.state.cart.merge(invalid_cart_field, true)
		check(not store.validate(invalid).is_empty(), "reject malformed saved wagon route field " + str(invalid_cart_field))
	var future_slot = store.new_slot()
	var future = carried.snapshot()
	future.revision = "1"
	future.state.cart.route_version = 999
	DirAccess.make_dir_recursive_absolute(store.directory.path_join(future_slot))
	write_fixture(store.directory.path_join(future_slot + "/a.json"), future)
	check(store.load_session(future_slot) == null and store.error.contains("different generator"), "newer wagon route version blocks silent fallback")
	check(not store.save_session(carried, future_slot), "newer wagon route version is preserved against overwrite")
	var unrevealed = Session.new()
	check(unrevealed.lead_target() == "carter", "a new journey points to the person offering the job")
	var opening_hint: String = unrevealed.current_hint(0)
	unrevealed.command("accept")
	check(unrevealed.lead_target() != "carter" and unrevealed.current_hint(0) != opening_hint, "accepting the job replaces the opening objective and hint")
	var after_accept: Dictionary = unrevealed.objectives()
	check(not str(after_accept.delivery).is_empty() and not str(after_accept.investigation).is_empty(), "the journal has separate delivery and investigation objectives")
	unrevealed.add_evidence("blank_sign")
	check(not unrevealed.can_conclude(), "the blank road sign establishes a question without proving an accusation")
	unrevealed.command("register")
	check(not unrevealed.data.evidence.has("register"), "unopened archive never grants charter evidence")
	unrevealed.command("publish")
	check(unrevealed.data.case_outcome.is_empty() and not unrevealed.data.case_reward, "unsupported accusation grants neither a reveal nor a reward")
	unrevealed.command("persuade")
	var roll = unrevealed.data.checks.reeve.roll
	unrevealed.command("persuade")
	check(unrevealed.data.checks.reeve.roll == roll, "persistent check cannot be rerolled")
	var alternate = Session.new("00000001", "Mage")
	for id in ["testimony", "signature"]: alternate.add_evidence(id)
	alternate.command("lantern")
	alternate.command("mechanism")
	alternate.command("register")
	alternate.command("stone")
	check(alternate.can_conclude(), "firsthand testimony and physical archive clues support the alternate route")
	alternate.command("restitution")
	alternate.command("finish")
	check(alternate.data.case_outcome == "restitution" and not alternate.data.get("completed", false), "the accusation can be resolved early, but a missing delivery keeps the quest open")
	alternate.command("take_cargo")
	alternate.command("deliver")
	alternate.command("finish")
	check(alternate.data.get("completed", false) and not alternate.data.reward_claimed, "the epilogue follows both story outcomes without requiring payment")
	var finished_slot = store.new_slot()
	check(store.save_session(alternate, finished_slot), "save the completed alternate path")
	var finished = store.load_session(finished_slot)
	check(finished != null and finished.data.get("completed", false) and finished.data.case_outcome == "restitution", "the completed epilogue and chosen resolution survive reload")
	var dying = Session.new()
	dying.data.coin = 39
	dying.defeat()
	check(dying.data.coin == 20 and dying.data.death_cache.coin == 19, "odd-coin defeat")
	dying.collect_cache()
	dying.collect_cache()
	check(dying.data.coin == 39, "cache pays once")
	dying.defeat()
	var first_cache = dying.data.death_cache.id
	dying.defeat()
	check(dying.data.death_cache.id != first_cache and dying.data.death_cache.coin == 10, "second defeat replaces the earlier coin cache")
	check_controller_layout()
	check_mixed_input_guard()
	check_keyboard_combat_bindings()
	check_displaced_bindings()
	check_preferences()
	check_preference_writers()
	var router = Router.new()
	router.emulation = true
	var press = InputEventKey.new()
	press.physical_keycode = KEY_K
	press.pressed = true
	check(router.parse(press, true) == "ui_accept", "emulated lower face confirms without hardware")
	router.profile = "south_b"
	check(router.hint("interact") == "B", "ABXY glyph profile")
	router.emulated_keys[KEY_W] = true
	check(router.movement().y < 0, "emulated movement without joypad list")
	router.clear()
	check(router.movement().length() == 0, "emulation releases on clear")
	router.settings.joy = {"interact": JOY_BUTTON_Y}
	check(router.hint("ui_accept") == router.hint("interact"), "menu hints follow remapped confirmation")
	router.emulation = false
	router.source = "keyboard"
	router.pending_rebind = "interact"
	press.physical_keycode = KEY_W
	check(router.parse(press, true) == "rebind_reserved", "remapping cannot steal a fixed movement key")
	press.physical_keycode = KEY_SPACE
	check(router.parse(press, true) == "rebind_candidate" and router.confirm_rebind() == "interact" and router.hint("jump") == "E", "keyboard remapping swaps the conflicting gameplay binding")
	router.pending_rebind = "jump"
	press.physical_keycode = KEY_ESCAPE
	check(router.parse(press, true) == "rebind_cancelled" and router.cancel_rebind() == "jump" and router.pending_rebind.is_empty(), "Escape cancels remapping")
	var face_button := InputEventJoypadButton.new()
	face_button.device = 2
	face_button.button_index = JOY_BUTTON_A
	face_button.pressed = true
	router.parse(face_button, true)
	check(router.uses_controller(), "an intentional button press immediately changes the hints to controller")
	var touch := InputEventMouseButton.new()
	touch.device = InputEvent.DEVICE_ID_EMULATION
	touch.button_index = MOUSE_BUTTON_LEFT
	touch.pressed = true
	check(router.parse(touch, false).is_empty() and router.uses_controller(), "a touch-generated mouse event keeps controller hints and does not attack")
	router.parse(press, true)
	check(not router.uses_controller(), "an intentional key press immediately restores keyboard hints")
	check(router.accept_system_back(0) and not router.accept_system_back(15) and router.accept_system_back(250),
		"duplicate Android Back callbacks trigger one navigation action")
	var unavailable_route = Session.new("00000000")
	unavailable_route.data.cart.status = "arrived"
	var empty_path: Array[Vector3] = []
	unavailable_route.cart_route_cache["bridge"] = empty_path
	check(unavailable_route.cart_position().distance_to(Generator.position(unavailable_route.manifest, "recipient") + Vector3(-6, 0, 3)) < 0.001, "an arrived wagon remains stable if its planned route is unavailable")
	print("EMBERVALE_TEST_RESULT " + JSON.stringify({"assertions": assertions, "failures": failures, "manifest_hashes": {"00000000": Generator.digest(Generator.make("00000000")), "00000001": Generator.digest(Generator.make("00000001"))}}))
	quit(0 if failures.is_empty() else 1)

func check_controller_layout() -> void:
	var router := Router.new()
	var button := InputEventJoypadButton.new()
	button.device = 2
	button.pressed = true
	router.active_device = button.device
	var key := InputEventKey.new()
	key.pressed = true
	for binding in [
		[JOY_BUTTON_X, KEY_J, "primary", ""],
		[JOY_BUTTON_Y, KEY_I, "heavy", ""],
		[JOY_BUTTON_RIGHT_SHOULDER, KEY_E, "jump", "ui_next"],
		[JOY_BUTTON_DPAD_DOWN, KEY_G, "ready", "ui_down"],
	]:
		button.button_index = binding[0]
		key.physical_keycode = binding[1]
		check(router.parse(button, false) == binding[2] and router.parse(button, true) == binding[3],
			"physical button routes %s in its proper context" % binding[2])
		router.set_emulation(true)
		check(router.parse(key, false) == binding[2] and router.parse(key, true) == binding[3],
			"emulated button routes %s in its proper context" % binding[2])
		router.set_emulation(false)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	key.physical_keycode = KEY_Q
	check(router.parse(click, false) == "primary" and router.parse(key, false) == "heavy",
		"mouse quick attack and keyboard heavy attack remain available")
	router.set_emulation(true)
	key.physical_keycode = KEY_X
	check(router.parse(key, false).is_empty() and router.parse(key, true) == "zoom_in",
		"emulated right trigger is reserved for map zoom")

	var previous_defaults := Router.new({"joy": {"ready": JOY_BUTTON_X, "jump": JOY_BUTTON_Y, "heavy": JOY_BUTTON_RIGHT_SHOULDER}})
	previous_defaults.source = "controller"
	check(previous_defaults.hint("primary") == "X" and previous_defaults.hint("heavy") == "Y"
		and previous_defaults.hint("jump") == "R1" and previous_defaults.hint("ready") == "▼",
		"saved values that match the old defaults adopt the new layout")
	var customised := Router.new({"joy": {"interact": JOY_BUTTON_Y, "jump": JOY_BUTTON_A}})
	customised.active_device = button.device
	button.button_index = JOY_BUTTON_Y
	check(customised.parse(button, false) == "interact" and customised.parse(button, true) == "ui_accept",
		"a legacy rebind keeps the chosen face button for interact and confirm")
	button.button_index = JOY_BUTTON_A
	check(customised.parse(button, false) == "jump", "a legacy swap keeps the custom jump position")
	button.button_index = JOY_BUTTON_RIGHT_SHOULDER
	check(customised.parse(button, false) == "heavy", "heavy stays reachable when a legacy rebind occupies its new default")
	check(customised.parse(button, true) == "ui_next" and customised.hint("ui_next") == "R1",
		"a custom jump binding leaves the default right-shoulder tab shortcut available")
	customised.pending_rebind = "interact"
	check(customised.parse(button, true) == "rebind_candidate" and customised.confirm_rebind() == "interact"
		and customised.parse(button, true) == "ui_accept",
		"a remapped confirm can take the right shoulder")
	button.button_index = JOY_BUTTON_A
	check(customised.parse(button, true) == "ui_next" and customised.hint("ui_next") == "A",
		"next tab follows the jump button when the right shoulder is used for confirm")

func check_mixed_input_guard() -> void:
	var router := Router.new()
	router.active_device = 12
	router.clear()
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_RIGHT
	mouse.pressed = true
	check(router.parse(mouse, false) == "guard", "right mouse press starts guard with a controller connected")
	check(router.triggers().is_empty() and router.guard_held, "a neutral controller leaves mouse guard held")

	var left_trigger := InputEventJoypadMotion.new()
	left_trigger.device = router.active_device
	left_trigger.axis = JOY_AXIS_TRIGGER_LEFT
	left_trigger.axis_value = 0.8
	Input.parse_input_event(left_trigger.duplicate())
	Input.flush_buffered_events()
	check(router.triggers() == ["guard"] and router.guard_held, "left trigger starts guard while the mouse is held")
	mouse.pressed = false
	router.parse(mouse, false)
	check(router.triggers().is_empty() and router.guard_held, "releasing the mouse leaves held trigger guard active")
	left_trigger.axis_value = 0.0
	Input.parse_input_event(left_trigger.duplicate())
	Input.flush_buffered_events()
	check(router.triggers().is_empty() and not router.guard_held, "releasing both inputs ends guard")

	mouse.pressed = true
	router.parse(mouse, false)
	check(router.guard_held and router.joy_connection_changed(router.active_device, false) and not router.guard_held,
		"disconnect clears guard inputs")
	router.active_device = -1
	router.joy_connection_changed(13, true)
	left_trigger.device = 13
	left_trigger.axis_value = 0.8
	Input.parse_input_event(left_trigger.duplicate())
	Input.flush_buffered_events()
	mouse.pressed = true
	router.parse(mouse, false)
	check(router.triggers().is_empty() and router.guard_held, "reconnect waits for trigger neutral while mouse guard works")
	left_trigger.axis_value = 0.0
	Input.parse_input_event(left_trigger.duplicate())
	Input.flush_buffered_events()
	router.triggers()
	left_trigger.axis_value = 0.8
	Input.parse_input_event(left_trigger.duplicate())
	Input.flush_buffered_events()
	check(router.triggers() == ["guard"], "a fresh trigger press works after reconnect")
	left_trigger.axis_value = 0.0
	Input.parse_input_event(left_trigger.duplicate())
	Input.flush_buffered_events()
	router.clear()
	check(not router.guard_held, "clear releases all guard sources")

func check_keyboard_combat_bindings() -> void:
	var router := Router.new()
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_X
	check(router.parse(key, false) == "primary" and router.parse(key, true).is_empty()
		and router.hint("primary") == "X / LMB", "the quick key attacks during play and leaves menus alone")
	key.physical_keycode = KEY_TAB
	check(router.parse(key, true).is_empty() and not router.guard_held, "menu Tab cannot arm guard")
	check(router.parse(key, false) == "guard" and router.guard_held and router.hint("guard") == "Tab / RMB",
		"keyboard Tab starts held frontal guard and advertises both bindings")
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_RIGHT
	mouse.pressed = true
	router.parse(mouse, false)
	key.pressed = false
	router.parse(key, false)
	check(router.guard_held, "a keyboard release leaves mouse guard held")
	key.pressed = true
	router.parse(key, false)
	mouse.pressed = false
	router.parse(mouse, false)
	check(router.guard_held, "a mouse release leaves keyboard guard held")
	key.pressed = false
	router.parse(key, false)
	check(not router.guard_held, "releasing both sources lowers guard")

	router.active_device = 14
	var trigger := InputEventJoypadMotion.new()
	trigger.device = 14
	trigger.axis = JOY_AXIS_TRIGGER_LEFT
	key.pressed = true
	router.parse(key, false)
	router.triggers()
	trigger.axis_value = 0.8
	Input.parse_input_event(trigger.duplicate())
	Input.flush_buffered_events()
	check(router.triggers() == ["guard"], "the physical trigger route can coexist with keyboard guard")
	trigger.axis_value = 0.0
	Input.parse_input_event(trigger.duplicate())
	Input.flush_buffered_events()
	check(router.triggers().is_empty() and router.guard_held, "trigger release cannot lower a held keyboard guard")
	router.joy_connection_changed(14, false)
	key.echo = true
	check(router.parse(key, false).is_empty() and not router.guard_held,
		"disconnect clears guard and a held key echo cannot rearm it")
	key.echo = false

	# Older key files could already use the two keys added as defaults here.
	router = Router.new({"keys": {"heavy": KEY_X, "ability": KEY_TAB}})
	key.physical_keycode = KEY_X
	check(router.parse(key, false) == "heavy" and router.hint("primary") == "Q / LMB",
		"migration keeps an earlier quick key conflict and relocates its default")
	key.physical_keycode = KEY_TAB
	check(router.parse(key, false) == "ability" and router.hint("guard") == "F / RMB",
		"migration keeps an earlier guard key conflict and relocates its default")
	router.pending_rebind = "guard"
	key.physical_keycode = KEY_V
	check(router.parse(key, true) == "rebind_candidate" and router.confirm_rebind() == "guard"
		and router.hint("guard") == "V / RMB" and router.hint("lantern") == "F",
		"rebinding guard swaps the current keyboard lantern binding")
	key.physical_keycode = KEY_F
	check(router.parse(key, false) == "lantern", "the swapped lantern remains reachable")
	router.pending_rebind = "primary"
	var gamepad := InputEventJoypadButton.new()
	gamepad.device = 14
	gamepad.button_index = JOY_BUTTON_X
	gamepad.pressed = true
	check(router.parse(gamepad, true) == "rebind_keyboard_only" and router.rebind_candidate == null,
		"the keyboard-only quick row cannot replace the gamepad attack")
	gamepad.button_index = JOY_BUTTON_B
	check(router.parse(gamepad, true) == "rebind_cancelled", "controller back cancels keyboard-only capture")
	router.cancel_rebind()
	router.reset_bindings()
	router.set_emulation(true)
	key.physical_keycode = KEY_X
	check(router.parse(key, false).is_empty() and router.parse(key, true) == "zoom_in",
		"F8 keeps X for its existing map trigger")
	key.physical_keycode = KEY_Z
	check(router.parse(key, false) == "guard" and router.guard_held, "F8 keeps its emulated guard hold")
	key.physical_keycode = KEY_J
	check(router.parse(key, false) == "primary", "F8 keeps the emulated controller quick attack")
	router.set_emulation(false)
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	check(router.parse(mouse, false) == "primary" and not router.guard_held and router.hint("guard") == "Tab / RMB",
		"after resetting the defaults and leaving F8 mode, mouse and keyboard combat both work")

func check_preferences() -> void:
	var path := "user://qa_preferences_test_%d.json" % OS.get_process_id()
	var preferences := Preferences.new()
	var original := {"text_scale": 1.4, "volume": 0.0, "last_slot": "old-demo", "unknown": {"flag": true},
		"keys": {"heavy": KEY_V}, "joy_layout": 1, "joy": {"interact": JOY_BUTTON_DPAD_UP}, "fov": 120, "bob": -1}
	check(preferences.save(original, path), "preferences persist through verified publication")
	var settings := Preferences.DEFAULTS.duplicate()
	preferences.load_into(settings, path)
	var router := Router.new(settings)
	check(settings.get("last_slot") == "old-demo" and settings.get("unknown") == {"flag": true}
		and settings.text_scale == 1.4 and settings.volume == 0.0 and settings.fov == 100.0 and settings.bob == 0.0
		and router.hint("lantern") == "Q", "shared settings preserve other consumers' values, clamp old numbers and migrate controls")
	preferences.remember_live(settings)
	settings.text_scale = 1.2
	var current := FileAccess.get_file_as_string(path)
	check(DirAccess.make_dir_absolute(path + ".previous") == OK, "a directory blocks the predecessor publication")
	check(not preferences.save(settings, path) and FileAccess.get_file_as_string(path) == current,
		"a blocked predecessor publication leaves the current settings readable")
	DirAccess.remove_absolute(path + ".previous")
	check(preferences.save(settings, path), "settings keep a recoverable previous publication")
	var damaged := FileAccess.open(path, FileAccess.WRITE)
	if damaged == null:
		check(false, "can damage a settings fixture")
		return
	damaged.store_string("{interrupted")
	damaged.close()
	var recovered := Preferences.DEFAULTS.duplicate()
	Preferences.new().load_into(recovered, path)
	check(recovered.text_scale == 1.4 and recovered.get("last_slot") == "old-demo" and recovered.get("unknown") == {"flag": true},
		"a damaged preference file restores the last readable values")
	var backup := FileAccess.get_file_as_string(path + ".previous")
	DirAccess.remove_absolute(path)
	check(DirAccess.make_dir_absolute(path) == OK, "a directory blocks the new settings publication")
	settings.text_scale = 1.3
	check(not preferences.save(settings, path), "a failed settings rename reports failure")
	check(FileAccess.get_file_as_string(path + ".previous") == backup, "a failed publish preserves the readable predecessor byte for byte")
	recovered = Preferences.DEFAULTS.duplicate()
	Preferences.new().load_into(recovered, path)
	check(recovered.text_scale == 1.4 and recovered.last_slot == "old-demo", "the predecessor remains loadable after publication fails")
	DirAccess.remove_absolute(path)
	check(preferences.save(settings, path), "the failed settings edit can be retried")
	recovered = Preferences.DEFAULTS.duplicate()
	Preferences.new().load_into(recovered, path)
	check(recovered.text_scale == 1.3 and recovered.last_slot == "old-demo", "retry publishes the pending edit without losing other preferences")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path + ".previous")


func check_preference_writers() -> void:
	var path := "user://qa_preferences_writers_%d.json" % OS.get_process_id()
	var first := Preferences.new()
	var second := Preferences.new()
	var first_settings := Preferences.DEFAULTS.duplicate()
	var second_settings := Preferences.DEFAULTS.duplicate()
	check(Preferences.new().save({"last_slot": "old-demo", "unknown": {"flag": false}, "keys": {"heavy": KEY_V}}, path),
		"can create the shared settings fixture")
	first.load_into(first_settings, path)
	second.load_into(second_settings, path)
	var first_router := Router.new(first_settings)
	first.remember_live(first_settings)
	second_settings.volume = 0.25
	second_settings.last_slot = "new-demo"
	second_settings.unknown.flag = true
	second_settings.keys = {"heavy": KEY_G}
	check(second.save(second_settings, path), "one settings writer publishes an edit")
	first_settings.text_scale = 1.4
	check(first.save(first_settings, path), "an earlier writer can publish a different edit")
	var reopened := {}
	Preferences.new().load_into(reopened, path)
	check(reopened.volume == 0.25 and reopened.text_scale == 1.4 and reopened.last_slot == "new-demo"
		and reopened.unknown.flag and reopened.keys.heavy == KEY_G,
		"an earlier writer keeps newer settings, remaps, unknown fields and the standalone slot")
	first_router.reset_bindings()
	check(first.save(first_settings, path), "resetting remaps saves through a stale writer")
	reopened.clear()
	Preferences.new().load_into(reopened, path)
	check(not reopened.has("keys") and reopened.volume == 0.25 and reopened.last_slot == "new-demo",
		"an explicit binding reset removes the complete map and keeps other edits")
	first_settings.joy = {"jump": JOY_BUTTON_Y, "heavy": JOY_BUTTON_RIGHT_SHOULDER}
	check(first.save(first_settings, path), "a controller remap publishes after a legacy file is opened")
	reopened.clear()
	Preferences.new().load_into(reopened, path)
	var published_layout: int = reopened.joy_layout
	var reopened_router := Router.new(reopened)
	reopened_router.source = "controller"
	check(published_layout == 2 and reopened_router.hint("jump") == "Y" and reopened_router.hint("heavy") == "R1",
		"the layout marker travels with the remap and prevents a legacy migration from erasing it")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path + ".previous")


func check_displaced_bindings() -> void:
	var router := Router.new({
		"keys": {"interact": KEY_V, "heavy": KEY_J},
		"joy": {"interact": JOY_BUTTON_DPAD_UP},
		"joy_layout": 1,
	})
	var key := InputEventKey.new()
	key.pressed = true
	for fixture in [[KEY_V, "interact"], [KEY_E, "lantern"], [KEY_J, "heavy"], [KEY_Q, "journal"]]:
		key.physical_keycode = fixture[0]
		check(router.parse(key, false) == fixture[1] and router.hint(fixture[1]) == OS.get_keycode_string(fixture[0]),
			"older keyboard bindings recover %s and its hint" % fixture[1])

	var button := InputEventJoypadButton.new()
	button.device = 2
	button.pressed = true
	router.active_device = button.device
	button.button_index = JOY_BUTTON_DPAD_UP
	check(router.parse(button, false) == "interact" and router.parse(button, true) == "ui_accept",
		"an older D-pad Up rebind keeps interaction and menu confirmation")
	button.button_index = JOY_BUTTON_A
	check(router.parse(button, false) == "lantern" and router.hint("lantern") == "A",
		"the displaced controller lantern uses the freed button and advertises it")

	router = Router.new()
	router.active_device = button.device
	router.pending_rebind = "interact"
	key.physical_keycode = KEY_V
	check(router.parse(key, true) == "rebind_candidate" and router.confirm_rebind() == "interact"
		and router.parse(key, false) == "interact",
		"keyboard rebind can swap with the lantern")
	key.physical_keycode = KEY_E
	check(router.parse(key, false) == "lantern" and router.hint("lantern") == OS.get_keycode_string(KEY_E),
		"swapping keyboard controls keeps the lantern reachable")
	router.pending_rebind = "heavy"
	key.physical_keycode = KEY_J
	check(router.parse(key, true) == "rebind_candidate" and router.confirm_rebind() == "heavy"
		and router.parse(key, false) == "heavy",
		"keyboard rebind can swap with the journal")
	key.physical_keycode = KEY_Q
	check(router.parse(key, false) == "journal", "swapping keyboard controls keeps the journal reachable")
	router.pending_rebind = "interact"
	button.button_index = JOY_BUTTON_DPAD_UP
	check(router.parse(button, true) == "rebind_candidate" and router.confirm_rebind() == "interact"
		and router.parse(button, false) == "interact",
		"controller rebind can swap with the lantern")
	button.button_index = JOY_BUTTON_A
	check(router.parse(button, false) == "lantern" and router.hint("lantern") == "A",
		"swapping controller controls keeps the lantern reachable")

func write_fixture(path: String, payload: Dictionary) -> void:
	var encoded = JSON.stringify(payload)
	var file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"payload": encoded, "sha256": encoded.sha256_text()}))
	file.close()

func check_quest_lead(session: RefCounted, expected: String, stage: String) -> void:
	var objective: Dictionary = session.main_quest_objective()
	check(objective.get("id", "") == expected and objective.get("space") == session.data.space
		and not str(objective.get("action", "")).is_empty(),
		"main quest lead for %s points to %s (found %s)" % [stage, expected, objective.get("id", "")])

func check_main_receipt_leads(store: RefCounted) -> void:
	var repaired := Session.new("00000000")
	check_quest_lead(repaired, "carter", "undiscovered carter")
	repaired.command("accept")
	repaired.track_quest("")
	check_quest_lead(repaired, "cart", "wagon with journal tracking off")
	repaired.advance(1800)
	check_quest_lead(repaired, "miller", "damaged crossing")
	repaired.command("materials")
	check_quest_lead(repaired, "bridge", "repair supplies collected")
	repaired.command("repair")
	repaired.advance(1)
	check_quest_lead(repaired, "recipient", "freight crossing open")

	var carried := Session.new("00000001")
	carried.command("accept")
	carried.advance(1800)
	check_quest_lead(carried, "officer", "guarded crossing")
	carried.unlock_quest("side/ferry")
	carried.track_quest("side/ferry")
	carried.command("take_cargo")
	check_quest_lead(carried, "footbridge", "grain carried on the west bank with side quest tracked")
	var slot: String = store.new_slot()
	check(store.save_session(carried, slot), "save the cargo stage while an optional quest is tracked")
	var restored: RefCounted = store.load_session(slot)
	check(restored != null, "restore the cargo checkpoint with its optional quest selection")
	if restored != null:
		check_quest_lead(restored, "footbridge", "cargo checkpoint restored with side quest tracked")
	var landing := Generator.position(carried.manifest, "footbridge") + Vector3.RIGHT * 24.0
	carried.data.position = [landing.x, landing.y, landing.z]
	check_quest_lead(carried, "recipient", "grain carried on the east bank")
	carried.command("deliver")
	check_quest_lead(carried, "innkeeper", "receipt signature missing")
	carried.add_evidence("signature")
	check_quest_lead(carried, "miller", "first delivery unconfirmed")
	carried.add_evidence("tally")
	check_quest_lead(carried, "keeper", "earlier charter needed")
	carried.add_evidence("fane_lead")
	check_quest_lead(carried, "fane", "Fane entrance")
	carried.data.space = "dungeon"
	check_quest_lead(carried, "room/lantern", "undiscovered lantern chamber")
	carried.command("lantern")
	check_quest_lead(carried, "room/mechanism", "charter gate closed")
	carried.command("mechanism")
	check_quest_lead(carried, "room/archive", "charter gate open")
	carried.command("register")
	check_quest_lead(carried, "fane_exit", "charter read underground")
	carried.data.space = "surface"
	check_quest_lead(carried, "stone", "waystone rule unproven")
	carried.command("stone")
	check_quest_lead(carried, "reeve", "receipt evidence complete")
	carried.command("restitution")
	check_quest_lead(carried, "innkeeper", "verdict recorded")
	carried.command("finish")
	check(carried.main_quest_objective().is_empty(), "standalone receipt has no main objective after reporting")

func check_written_pendant_leads() -> void:
	var session := Session.new()
	session.enable_hush()
	session.data.completed = true
	for action in ["visit", "take_village", "boundary"]: session.hush_action(action)
	check_quest_lead(session, "lysa", "pendant provenance missing")
	session.hush_action("mending_box")
	check_quest_lead(session, "miri_note", "pendant recovered")
	session.hush_action("miri_note")
	check_quest_lead(session, "handover", "Miri’s note recovered")
	session.hush_action("handover")
	check_quest_lead(session, "fane", "written pendant provenance complete")

# These fixtures deliberately omit any route-version field: they represent
# checkpoints written before settlement routing was introduced.
func check_legacy_wagon_saves(store: RefCounted) -> void:
	for status in ["approaching", "travelling", "returning"]:
		for elapsed in [90, 450, 810]:
			var original = Session.new("00000000")
			original.data.authority = "local" if status != "approaching" else "unsettled"
			original.data.tick = 100000 + elapsed
			original.data.cart = {"status": status, "start": 100000, "end": 100900, "trip": 0}
			if status == "returning":
				original.data.delivered = true
				original.data.cargo = "recipient"
			var event_kind = "approach" if status == "approaching" else ("arrive" if status == "travelling" else "restage")
			original.data.events = [{"id": "cart/%s/0" % event_kind, "tick": 100900, "kind": event_kind, "priority": 20}]
			var fixture = original.snapshot()
			fixture.revision = "1"
			fixture.state.cart.erase("route_version")
			var slot = store.new_slot()
			DirAccess.make_dir_recursive_absolute(store.directory.path_join(slot))
			write_fixture(store.directory.path_join(slot + "/a.json"), fixture)
			var label = "%s at %d/900" % [status, elapsed]
			var restored = store.load_session(slot)
			check(restored != null, "legacy wagon checkpoint loads: %s (%s)" % [label, store.error])
			if restored == null: continue
			check(restored.cart_position().distance_to(legacy_wagon_position(restored, status, float(elapsed) / 900.0)) < 0.001, "legacy wagon retains saved position: " + label)
			restored.advance(50)
			check(restored.cart_position().distance_to(legacy_wagon_position(restored, status, float(elapsed + 50) / 900.0)) < 0.001, "legacy wagon follows prior in-flight route: " + label)
			check(store.save_session(restored, slot), "legacy wagon can be saved mid-leg: " + label)
			var again = store.load_session(slot)
			check(again != null and again.cart_position().distance_to(restored.cart_position()) < 0.001, "legacy wagon reloads without jumping: " + label)
			if again == null: continue
			again.advance(100900 - int(again.data.tick) - 1)
			var before_transition: Vector3 = again.cart_position()
			again.advance(1)
			check(before_transition.distance_to(again.cart_position()) < 0.5, "legacy wagon reaches next state without a jump: " + label)

func legacy_wagon_position(session: RefCounted, status: String, fraction: float) -> Vector3:
	var staging: Vector3 = Generator.position(session.manifest, "cart_staging")
	var approach: Vector3 = Generator.position(session.manifest, "cart_approach")
	if status == "approaching": return staging.lerp(approach, fraction)
	var crossing: Vector3 = Generator.position(session.manifest, "bridge")
	var end: Vector3 = Generator.position(session.manifest, "recipient") + Vector3(-6, 0, 3)
	var points: Array[Vector3] = [approach, Vector3(-19, 0, crossing.z), Vector3(19, 0, crossing.z), end]
	var distance = 0.0
	for i in range(1, points.size()): distance += points[i - 1].distance_to(points[i])
	var remaining = distance * (1.0 - fraction if status == "returning" else fraction)
	for i in range(1, points.size()):
		var segment = points[i - 1].distance_to(points[i])
		if remaining <= segment: return points[i - 1].lerp(points[i], remaining / maxf(segment, 0.001))
		remaining -= segment
	return points[-1]

func check_quest_tracking(store: RefCounted) -> void:
	var session = Session.new("00000000")
	var entries: Array = session.quest_entries()
	check(entries.any(func(q): return q.id == "main/receipt" and q.kind == "main" and q.tracked), "main quest starts tracked")
	check(not entries.any(func(q): return q.id == "side/ferry"), "undiscovered ferry quest is not listed")
	check(session.marker_target().is_empty(), "undiscovered opening target is not revealed")
	session.discover("carter")
	check(session.marker_target() == "carter", "discovered opening target can be marked")
	var previous_objective: String = session.status()
	session.command("accept")
	check(session.status() != previous_objective, "tracked main objective advances on accepting the quest")
	check(not session.track_quest("side/ferry"), "undiscovered side quest cannot be tracked")
	check(not session.track_quest("side/not-a-quest"), "unknown quest cannot be tracked")
	check(session.track_quest("") and session.tracked_quest_id().is_empty() and session.marker_target().is_empty(), "player can stop tracking without a residual marker")
	check(session.track_quest("main/receipt"), "player can resume tracking the main quest")
	session.unlock_quest("side/ferry")
	entries = session.quest_entries()
	check(entries.any(func(q): return q.id == "side/ferry" and q.kind == "side"), "unlocked ferry quest is listed as a side quest")
	check(session.track_quest("side/ferry") and session.tracked_quest_id() == "side/ferry", "player can track an unlocked side quest")
	check(session.marker_target().is_empty(), "undiscovered side quest target has no marker")
	var slot = store.new_slot()
	check(store.save_session(session, slot), "save tracked quest")
	var loaded = store.load_session(slot)
	check(loaded != null and loaded.tracked_quest_id() == "side/ferry" and loaded.quest_entries().any(func(q): return q.id == "side/ferry"), "tracked side quest and unlock survive save/load")
	if loaded != null:
		loaded.command("ferry")
		check(loaded.quest_entries().any(func(q): return q.id == "side/ferry" and q.state == "completed"), "side quest completes from the actual ferry event")
		check(loaded.tracked_quest_id() != "side/ferry", "completed side quest is no longer tracked")
		check(store.save_session(loaded, slot), "save completed side quest")
		var resumed = store.load_session(slot)
		check(resumed != null and resumed.data.ferry_done and resumed.tracked_quest_id() != "side/ferry", "quest completion and tracking survive reload")
	# Older checkpoints have no journal tracking fields. Preserve their actual
	# case state, select a valid main quest and never invent side progress.
	var legacy = Session.new("00000001")
	legacy.command("accept")
	var payload = legacy.snapshot()
	payload.revision = "1"
	payload.state.erase("tracked_quest")
	payload.state.erase("quest_unlocks")
	payload.state.erase("quest_tracking_version")
	payload.state.erase("quest_catalog_version")
	payload.state.erase("quest_progress")
	var legacy_slot = store.new_slot()
	DirAccess.make_dir_recursive_absolute(store.directory.path_join(legacy_slot))
	write_fixture(store.directory.path_join(legacy_slot + "/a.json"), payload)
	var restored = store.load_session(legacy_slot)
	check(restored != null and restored.data.accepted and restored.data.evidence.has("receipt"), "legacy quest progress survives migration")
	if restored != null:
		check(restored.tracked_quest_id() == "main/receipt", "legacy save defaults to the main quest")
		check(not restored.quest_entries().any(func(q): return q.id == "side/ferry"), "legacy migration does not invent side quest unlocks")
		check_quest_lead(restored, "cart", "legacy quest tracking migration")
	# Explicit untracking persists and does not spontaneously select a quest
	# when progress changes or the save is loaded again.
	var none = Session.new("00000000")
	check(none.track_quest(""), "explicit untracking is accepted")
	none.command("accept")
	var none_slot = store.new_slot()
	check(store.save_session(none, none_slot), "save an untracked journal")
	var no_tracking = store.load_session(none_slot)
	check(no_tracking != null and no_tracking.tracked_quest_id().is_empty() and no_tracking.marker_target().is_empty(), "explicit untracking survives progress and load")
	var dungeon = Session.new("00000000")
	dungeon.data.space = "dungeon"
	check(dungeon.marker_target().is_empty(), "dungeon quest marker does not expose an undiscovered room")
	dungeon.discover("room/entry")
	check(dungeon.marker_target() == "room/entry", "discovered dungeon exit room can be marked")
	# Completion of both case and delivery should point back to the inn until
	# the player reports in, then have no active marker.
	var ending = Session.new("00000000")
	ending.command("accept")
	ending.command("take_cargo")
	ending.command("deliver")
	for id in ["tally", "ledger", "order", "keeper"]: ending.add_evidence(id)
	ending.command("publish")
	ending.discover("innkeeper")
	check(ending.can_finish() and not ending.data.get("completed", false) and ending.marker_target() == "innkeeper", "resolved case and delivery point to the final report")
	ending.command("finish")
	check(ending.data.completed and ending.marker_target().is_empty(), "completed main quest has no active objective marker")
	# Unknown quest IDs are retained for later catalogs rather than silently
	# erasing future data when a compatible schema is loaded and saved.
	var future = Session.new("00000000")
	future.data.quest_unlocks.append("future/unknown")
	future.data.quest_progress["future/unknown"] = {"stage": "future_stage", "evidence": ["future_clue"]}
	future.data.tracked_quest = "future/unknown"
	var future_slot = store.new_slot()
	check(store.save_session(future, future_slot), "save compatible unknown quest unlock")
	var future_loaded = store.load_session(future_slot)
	check(future_loaded != null and "future/unknown" in future_loaded.data.quest_unlocks and future_loaded.data.tracked_quest == "future/unknown" and future_loaded.data.quest_progress.has("future/unknown"), "unknown quest state and selection are preserved for future catalogs")
	if future_loaded != null:
		check(future_loaded.tracked_quest_id().is_empty() and future_loaded.marker_target().is_empty(), "unknown quest has no fabricated marker")
	var incompatible = Session.new("00000000")
	var future_payload = incompatible.snapshot()
	future_payload.revision = "1"
	future_payload.state.quest_tracking_version = 999
	var unsupported_slot = store.new_slot()
	DirAccess.make_dir_recursive_absolute(store.directory.path_join(unsupported_slot))
	write_fixture(store.directory.path_join(unsupported_slot + "/a.json"), future_payload)
	check(store.load_session(unsupported_slot) == null and not store.error.is_empty(), "unsupported quest tracking version is rejected rather than overwritten")
	check(not store.save_session(incompatible, unsupported_slot), "unsupported quest tracking data is protected against overwrite")
	# An old save that already completed the ferry retains that outcome and
	# makes its completed journal entry available after migration.
	var old_ferry = Session.new("00000000")
	old_ferry.command("ferry")
	var ferry_payload = old_ferry.snapshot()
	ferry_payload.revision = "1"
	for key in ["tracked_quest", "quest_unlocks", "quest_tracking_version", "quest_catalog_version", "quest_progress"]: ferry_payload.state.erase(key)
	var ferry_slot = store.new_slot()
	DirAccess.make_dir_recursive_absolute(store.directory.path_join(ferry_slot))
	write_fixture(store.directory.path_join(ferry_slot + "/a.json"), ferry_payload)
	var ferry_loaded = store.load_session(ferry_slot)
	check(ferry_loaded != null and ferry_loaded.data.ferry_done and ferry_loaded.quest_entries().any(func(q): return q.id == "side/ferry" and q.state == "completed"), "legacy completed ferry remains a completed side quest")
	# A data-driven quest added to the catalog should work without adding new
	# branches to journal and marker UI; stages remain persistent, gated facts.
	var expansion = Session.new("00000000")
	var definition = {"id": "side/test_catalog", "title": "Catalog fixture", "kind": "side", "resolver": "catalog", "stages": {
		"first": {"objective": "Investigate a known place.", "target": "fane", "space": "surface"},
		"second": {"objective": "Return to the inn.", "target": "inn", "space": "surface"}}}
	expansion.quest_catalog.quests.append(definition)
	expansion.quest_definitions[definition.id] = definition
	check(expansion.unlock_quest(definition.id), "catalog side quest can be unlocked without a code branch")
	check(expansion.set_quest_stage(definition.id, "first") and expansion.track_quest(definition.id), "catalog quest stage can be selected")
	check(expansion.status() == "Investigate a known place." and expansion.marker_target().is_empty(), "catalog stage presents its objective without revealing its unknown target")
	expansion.discover("fane")
	check(expansion.marker_target() == "fane", "catalog target appears after discovery")
	check(expansion.set_quest_stage(definition.id, "second") and expansion.status() == "Return to the inn." and expansion.marker_target() == "inn", "catalog stage change updates objective and marker")
	check(not expansion.set_quest_stage(definition.id, "missing"), "unknown catalog stage is rejected")
	check(expansion.complete_quest(definition.id) and expansion.tracked_quest_id() != definition.id, "catalog quest completion stops tracking it")

func check_heart_health(store: RefCounted) -> void:
	for calling in ["Fighter", "Mage"]:
		var session = Session.new("00000000", calling)
		check(session.data.max_hearts == 3 and session.data.hp == 12 and session.max_hp() == 12, calling + " begins with three full hearts")
		session.data.hp = 1
		var potions = session.data.potions
		session.command("potion")
		check(session.data.hp == 7 and session.data.potions == potions - 1, "potion restores six quarter hearts: " + calling)
		session.data.hp = 11
		session.command("potion")
		check(session.data.hp == 12, "potion does not exceed maximum hearts: " + calling)
		potions = session.data.potions
		session.command("potion")
		check(session.data.hp == 12 and session.data.potions == potions, "full health does not consume potion: " + calling)
		session.data.hp = 10
		check(session.grant_hearts(2) == 2 and session.data.max_hearts == 5 and session.max_hp() == 20 and session.data.hp == 18, "new hearts fill while existing damage remains: " + calling)
		check(session.grant_hearts(0) == 0 and session.data.hp == 18, "zero heart reward changes nothing: " + calling)
		var slot = store.new_slot()
		check(store.save_session(session, slot), "save increased heart capacity: " + calling)
		var loaded = store.load_session(slot)
		check(loaded != null and loaded.data.max_hearts == 5 and loaded.data.hp == 18, "increased heart capacity survives reload: " + calling)
	for fixture in [
		{"calling": "Fighter", "old_hp": 100, "expected": 12},
		{"calling": "Fighter", "old_hp": 50, "expected": 6},
		{"calling": "Fighter", "old_hp": 1, "expected": 1},
		{"calling": "Fighter", "old_hp": 0, "expected": 0},
		{"calling": "Mage", "old_hp": 75, "expected": 12},
		{"calling": "Mage", "old_hp": 30, "expected": 5},
	]:
		var session = Session.new("00000001", fixture.calling)
		var payload = session.snapshot()
		payload.revision = "1"
		payload.state.erase("max_hearts")
		payload.state.hp = fixture.old_hp
		var slot = store.new_slot()
		DirAccess.make_dir_recursive_absolute(store.directory.path_join(slot))
		write_fixture(store.directory.path_join(slot + "/a.json"), payload)
		var loaded = store.load_session(slot)
		var label = "%s %d" % [fixture.calling, fixture.old_hp]
		check(loaded != null and loaded.data.max_hearts == 3 and loaded.data.hp == fixture.expected, "legacy health keeps proportional hearts: " + label)
		if loaded != null:
			check(store.save_session(loaded, slot), "save migrated hearts: " + label)
			var again = store.load_session(slot)
			check(again != null and again.data.hp == fixture.expected, "heart conversion is idempotent: " + label)

func check_legacy_inn_saves(store: RefCounted) -> void:
	var original = Session.new("00000001", "Mage")
	var inn: Vector3 = Generator.position(original.manifest, "inn")
	var old_center = inn + Vector3(0, 0, -8)
	var old_pose = [old_center.x + 5.2, 0.1, old_center.z - 4.0]
	var outside_pose = [inn.x + 25.0, 0.1, inn.z + 12.0]
	var safe = [inn.x, 0.15, inn.z + 6]
	for mode in ["inside", "outside", "dungeon"]:
		var payload = original.snapshot()
		payload.revision = "1"
		payload.state.erase("building_layout_version")
		payload.state.position = outside_pose.duplicate() if mode == "outside" else old_pose.duplicate()
		payload.state.last_safe_position = old_pose.duplicate()
		payload.state.death_cache = {"id": "inn-test", "coin": 11, "space": "surface", "position": old_pose.duplicate()}
		if mode == "dungeon":
			payload.state.space = "dungeon"
			payload.state.last_safe_space = "dungeon"
			payload.state.death_cache.space = "dungeon"
		var slot: String = store.new_slot()
		DirAccess.make_dir_recursive_absolute(store.directory.path_join(slot))
		write_fixture(store.directory.path_join(slot + "/a.json"), payload)
		var restored = store.load_session(slot)
		check(restored != null, "load legacy inn pose: " + mode + " (" + store.error + ")")
		if restored == null: continue
		check(restored.manifest == original.manifest and restored.data.calling == "Mage" and restored.data.coin == original.data.coin, "migration preserves world and possessions: " + mode)
		check(restored.data.position == (safe if mode == "inside" else (outside_pose if mode == "outside" else old_pose)), "legacy player pose handled by space: " + mode)
		check(restored.data.last_safe_position == (old_pose if mode == "dungeon" else safe), "legacy last-safe pose handled by space: " + mode)
		check(restored.data.death_cache.position == (old_pose if mode == "dungeon" else safe) and restored.data.death_cache.coin == 11, "legacy death cache handled by space: " + mode)
		# New checkpoints may legitimately contain a location inside the inn;
		# the one-time upgrade must not move them on the next load.
		restored.data.position = old_pose.duplicate()
		check(store.save_session(restored, slot), "save upgraded inn checkpoint: " + mode + " (" + store.error + ")")
		var again = store.load_session(slot)
		check(again != null and again.data.position == old_pose, "inn migration runs only once: " + mode)

func check_legacy_castle_saves(store: RefCounted) -> void:
	# Fixtures represent both the original saves without a layout marker and
	# version 1 town saves. New construction must not trap their player, return
	# point or dropped coins; unrelated data and underground poses stay intact.
	var cases = [
		{"name": "fort", "pose": [150.0, 0.1, 100.0]},
		{"name": "west tower", "pose": [-165.0, 0.1, 20.0]},
		{"name": "east tower", "pose": [120.0, 0.1, -5.0]},
		{"name": "unaffected", "pose": [-90.0, 0.1, -26.0]},
		{"name": "dungeon", "pose": [150.0, 0.1, 100.0]},
	]
	for version in [0, 1]:
		for entry in cases:
			var original = Session.new("00000001", "Mage")
			var fixture = original.snapshot()
			fixture.revision = "1"
			if version == 0: fixture.state.erase("building_layout_version")
			else: fixture.state.building_layout_version = 1
			fixture.state.position = entry.pose.duplicate()
			fixture.state.last_safe_position = entry.pose.duplicate()
			fixture.state.death_cache = {"id": "castle-test", "coin": 11, "space": "surface", "position": entry.pose.duplicate()}
			if entry.name == "dungeon":
				fixture.state.space = "dungeon"
				fixture.state.last_safe_space = "dungeon"
				fixture.state.death_cache.space = "dungeon"
			var slot: String = store.new_slot()
			DirAccess.make_dir_recursive_absolute(store.directory.path_join(slot))
			write_fixture(store.directory.path_join(slot + "/a.json"), fixture)
			var restored = store.load_session(slot)
			var label: String = "%s layout %d" % [entry.name, version]
			check(restored != null, "load old castle-area checkpoint: " + label + " (" + store.error + ")")
			if restored == null: continue
			check(restored.manifest == original.manifest and restored.data.calling == "Mage" and restored.data.coin == original.data.coin and restored.data.death_cache.coin == 11, "castle migration preserves manifest and possessions: " + label)
			var moved: bool = entry.name not in ["unaffected", "dungeon"]
			var expected = entry.pose
			for key in ["position", "last_safe_position"]:
				var pose: Array = restored.data[key]
				check((pose != expected and not _inside_new_castle(pose)) if moved else pose == expected, "castle migration handles " + key + ": " + label)
			var cache_pose: Array = restored.data.death_cache.position
			check((cache_pose != expected and not _inside_new_castle(cache_pose)) if moved else cache_pose == expected, "castle migration handles coin cache: " + label)
			check(int(restored.data.building_layout_version) == 3, "castle layout marked current: " + label)
			# A deliberate new-layout save inside a fort or tower is legal and must
			# not be moved again merely because of its coordinates.
			restored.data.position = entry.pose.duplicate()
			check(store.save_session(restored, slot), "save upgraded castle checkpoint: " + label)
			var again = store.load_session(slot)
			check(again != null and again.data.position == entry.pose, "castle migration runs once: " + label)

func _inside_new_castle(pose: Array) -> bool:
	var x = float(pose[0])
	var z = float(pose[2])
	return (x >= 122.0 and x <= 178.0 and z >= 72.0 and z <= 128.0) or (absf(x + 165.0) <= 2.1 and absf(z - 20.0) <= 2.1) or (absf(x - 120.0) <= 2.1 and absf(z + 5.0) <= 2.1)

func check_compact_fort_saves(store: RefCounted) -> void:
	# Layout-2 positions anywhere in the original fort may intersect a new
	# wall, decoration or building; migrate surface positions once only.
	for entry in [
		{"name": "new wall", "pose": [129.0, 0.1, 100.0], "space": "surface", "moved": true},
		{"name": "fort interior", "pose": [150.0, 0.1, 100.0], "space": "surface", "moved": true},
		{"name": "unaffected", "pose": [-90.0, 0.1, -26.0], "space": "surface", "moved": false},
		{"name": "dungeon", "pose": [150.0, 0.1, 100.0], "space": "dungeon", "moved": false},
	]:
		var original = Session.new("00000001", "Mage")
		var fixture = original.snapshot()
		fixture.revision = "1"
		fixture.state.building_layout_version = 2
		fixture.state.position = entry.pose.duplicate()
		fixture.state.last_safe_position = entry.pose.duplicate()
		fixture.state.space = entry.space
		fixture.state.last_safe_space = entry.space
		fixture.state.death_cache = {"id": "compact-test", "coin": 11, "space": entry.space, "position": entry.pose.duplicate()}
		var slot: String = store.new_slot()
		DirAccess.make_dir_recursive_absolute(store.directory.path_join(slot))
		write_fixture(store.directory.path_join(slot + "/a.json"), fixture)
		var restored = store.load_session(slot)
		check(restored != null, "load pre-compaction checkpoint: " + entry.name)
		if restored == null: continue
		var expected = [150.0, 0.15, 135.0] if entry.moved else entry.pose
		check(restored.data.position == expected and restored.data.last_safe_position == expected and restored.data.death_cache.position == expected, "pre-compaction positions migrate by space: " + entry.name)
		check(restored.data.death_cache.coin == 11 and restored.data.coin == original.data.coin and restored.manifest == original.manifest, "compaction preserves possessions and manifest: " + entry.name)
		check(int(restored.data.building_layout_version) == 3, "compact layout marked current: " + entry.name)
		restored.data.position = entry.pose.duplicate()
		check(store.save_session(restored, slot), "save upgraded compact checkpoint: " + entry.name)
		var again = store.load_session(slot)
		check(again != null and again.data.position == entry.pose, "compact fort migration runs once: " + entry.name)

func check_new_wagon_transitions() -> void:
	for seed in ["00000000", "00000001"]:
		var session = Session.new(seed)
		session.data.authority = "local"
		for duration in [900, 900, 2400, 3600, 2400]:
			session.advance(duration - 1)
			var before: Vector3 = session.cart_position()
			session.advance(1)
			check(before.distance_to(session.cart_position()) < 0.5, "new wagon changes state without jumping in seed %s" % seed)

func check_wagon_building_clearance() -> void:
	var seen = {}
	# The current district has two crossing profiles and 17 river shifts.
	# Find one real seed for each combination, then check every wagon route.
	for ordinal in 1000:
		var seed = "%08X" % ordinal
		var manifest = Generator.make(seed)
		var key = "%d:%d" % [manifest.profile, manifest.positions.cart_approach[2]]
		if seen.has(key): continue
		seen[key] = true
		var houses: Array[Vector3] = SettlementLayout.house_centers(manifest)
		for which in ["approach", "repair", "hold"]:
			var points: Array[Vector3] = SettlementLayout.approach_path(manifest) if which == "approach" else SettlementLayout.cart_path(manifest, which)
			var safe = points.size() >= 2
			for index in range(1, points.size()):
				var a = points[index - 1]
				var b = points[index]
				var steps = maxi(1, ceili(a.distance_to(b) * 2.0))
				for step in steps + 1:
					var p = a.lerp(b, float(step) / steps)
					for house in houses:
						# Actual house footprint plus the wagon's approximately 1m
						# half-width, sampled independently of the planner.
						if absf(p.x - house.x) < 6.99 and absf(p.z - house.z) < 7.99:
							safe = false
							break
					if not safe: break
				if not safe: break
			check(safe, "wagon %s route avoids all houses in seed %s" % [which, seed])
		if seen.size() == 34: break
	check(seen.size() == 34, "wagon clearance covers both crossing profiles and all 17 river shifts")
