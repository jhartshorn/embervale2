extends RefCounted

var source = "keyboard"
var _controller_first := OS.has_feature("android")
var profile = "south_a"
var emulation = false
var active_device = -1
var emulated_keys: Dictionary = {}
var guard_held = false
var _mouse_guard_held := false
var _keyboard_guard_held := false
var _trigger_guard_held := false
var pending_rebind := ""
var rebind_candidate: InputEvent
var last_switch = 0
var last_system_back_ms := -250
var trigger_state = [false, false]
var triggers_need_neutral = false
var settings: Dictionary = {}
var _menu_stick_action := ""
var _menu_stick_repeat := 0.0

const REBIND_ACTIONS := {"interact": "Interact", "inventory": "Inventory", "jump": "Jump",
	"heavy": "Special attack", "ability": "Equipped ability",
	"primary": "Quick attack key", "guard": "Guard key"}
const KEYBOARD_COMBAT_ACTIONS := {"primary": "LMB", "guard": "RMB"}
const RESERVED_AIM_AND_MOVEMENT := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]

const KEYS = {
	"interact": KEY_E, "inventory": KEY_I, "ready": KEY_R, "jump": KEY_SPACE,
	"sprint": KEY_SHIFT, "crouch": KEY_C, "heavy": KEY_Q, "ability": KEY_F,
	"primary": KEY_X, "guard": KEY_TAB,
	"slot_1": KEY_1, "slot_2": KEY_2, "map": KEY_M, "pause": KEY_ESCAPE,
	"journal": KEY_J, "lantern": KEY_V, "ui_accept": KEY_ENTER, "ui_cancel": KEY_ESCAPE,
	"ui_prev": KEY_BRACKETLEFT, "ui_next": KEY_BRACKETRIGHT,
	"zoom_in": KEY_EQUAL, "zoom_out": KEY_MINUS, "ui_up": KEY_UP, "ui_down": KEY_DOWN, "ui_left": KEY_LEFT, "ui_right": KEY_RIGHT,
}
const BUTTONS = {
	"interact": JOY_BUTTON_A, "inventory": JOY_BUTTON_B, "primary": JOY_BUTTON_X, "heavy": JOY_BUTTON_Y,
	"ready": JOY_BUTTON_DPAD_DOWN, "jump": JOY_BUTTON_RIGHT_SHOULDER, "ability": JOY_BUTTON_LEFT_SHOULDER,
	"sprint": JOY_BUTTON_LEFT_STICK, "crouch": JOY_BUTTON_RIGHT_STICK,
	"slot_1": JOY_BUTTON_DPAD_LEFT, "slot_2": JOY_BUTTON_DPAD_RIGHT,
	"map": JOY_BUTTON_BACK, "pause": JOY_BUTTON_START, "lantern": JOY_BUTTON_DPAD_UP,
}
const PREVIOUS_DEFAULTS = {"ready": JOY_BUTTON_X, "jump": JOY_BUTTON_Y, "heavy": JOY_BUTTON_RIGHT_SHOULDER}
const MENU_ACTIONS = {"interact": "ui_accept", "inventory": "ui_cancel", "ability": "ui_prev",
	"slot_1": "ui_left", "slot_2": "ui_right", "map": "map", "pause": "pause"}
const EMULATED = {
	KEY_K: JOY_BUTTON_A, KEY_L: JOY_BUTTON_B, KEY_J: JOY_BUTTON_X, KEY_I: JOY_BUTTON_Y,
	KEY_Q: JOY_BUTTON_LEFT_SHOULDER, KEY_E: JOY_BUTTON_RIGHT_SHOULDER,
	KEY_1: JOY_BUTTON_LEFT_STICK, KEY_2: JOY_BUTTON_RIGHT_STICK,
	KEY_3: JOY_BUTTON_BACK, KEY_4: JOY_BUTTON_START,
	KEY_T: JOY_BUTTON_DPAD_UP, KEY_G: JOY_BUTTON_DPAD_DOWN,
	KEY_F: JOY_BUTTON_DPAD_LEFT, KEY_H: JOY_BUTTON_DPAD_RIGHT,
}

func _init(saved: Dictionary = {}) -> void:
	settings = saved
	profile = settings.get("glyphs", "south_a")
	var devices = Input.get_connected_joypads()
	if not devices.is_empty():
		active_device = devices[0]
	source = _preferred_source()
	_migrate_joy_bindings()
	_migrate_key_bindings()
	for action in KEYS:
		if InputMap.has_action(action): InputMap.action_erase_events(action)
		_apply_key_binding(action)
	for entry in [["primary", MOUSE_BUTTON_LEFT], ["guard", MOUSE_BUTTON_RIGHT]]:
		for old in InputMap.action_get_events(entry[0]):
			if old is InputEventMouseButton: InputMap.action_erase_event(entry[0], old)
		var event = InputEventMouseButton.new()
		event.button_index = entry[1]
		InputMap.action_add_event(entry[0], event)
	for entry in [["move_left", KEY_A], ["move_right", KEY_D], ["move_forward", KEY_W], ["move_back", KEY_S]]:
		if not InputMap.has_action(entry[0]): InputMap.add_action(entry[0])
		InputMap.action_erase_events(entry[0])
		var event = InputEventKey.new()
		event.physical_keycode = entry[1]
		InputMap.action_add_event(entry[0], event)
	_apply_joy_bindings()

func _apply_key_binding(action: String) -> void:
	if not InputMap.has_action(action): InputMap.add_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventKey: InputMap.action_erase_event(action, existing)
	var event := InputEventKey.new()
	event.physical_keycode = _key(action)
	InputMap.action_add_event(action, event)
	if action == "guard":
		_keyboard_guard_held = false
		_refresh_guard()


func _key(action: String) -> int:
	return int(settings.get("keys", {}).get(action, KEYS.get(action, 0)))


func reset_bindings() -> void:
	settings.erase("keys")
	settings.erase("joy")
	for action in KEYS: _apply_key_binding(action)
	_apply_joy_bindings()
	clear()


func cancel_rebind() -> String:
	var action := pending_rebind
	pending_rebind = ""
	rebind_candidate = null
	return action


func confirm_rebind() -> String:
	var candidate := rebind_candidate
	var action := cancel_rebind()
	if not REBIND_ACTIONS.has(action) or candidate == null: return ""
	if candidate is InputEventJoypadButton:
		if KEYBOARD_COMBAT_ACTIONS.has(action): return ""
		if not settings.has("joy"): settings.joy = {}
		var old_button := _joy_button(action)
		for other in BUTTONS:
			if other != action and _joy_button(other) == candidate.button_index:
				settings.joy[other] = old_button
		settings.joy[action] = candidate.button_index
		_apply_joy_bindings()
	elif candidate is InputEventKey:
		if not settings.has("keys"): settings.keys = {}
		var old_key := _key(action)
		for other in BUTTONS.keys() + ["journal", "guard"]:
			if other != action and KEYS.has(other) and _key(other) == candidate.physical_keycode:
				settings.keys[other] = old_key
				_apply_key_binding(other)
		settings.keys[action] = candidate.physical_keycode
		_apply_key_binding(action)
	return action


func rebind_hint(action: String) -> String:
	return OS.get_keycode_string(_key(action)) if KEYBOARD_COMBAT_ACTIONS.has(action) else hint(action)


func rebind_capture_hint() -> String:
	var back := _button_hint(_joy_button("inventory"))
	if KEYBOARD_COMBAT_ACTIONS.has(pending_rebind):
		return "Press a keyboard key. Press Escape or controller %s to cancel." % back
	return "Press a key or button. Press Escape to cancel, or press %s twice on a controller." % back


func rebind_candidate_hint() -> String:
	if rebind_candidate is InputEventJoypadButton: return _button_hint(rebind_candidate.button_index)
	if rebind_candidate is InputEventKey: return OS.get_keycode_string(rebind_candidate.physical_keycode)
	return ""


func control_reference(include_lantern: bool, handcrafted := false) -> Array[String]:
	var rows: Array[String] = ["Move  ·  WASD / Left stick", "Aim  ·  Arrow keys / Right stick"]
	var actions := {"interact": "Interact", "inventory": "Inventory", "map": "Map", "pause": "Pause",
		"primary": "Quick attack", "guard": "Guard", "heavy": "Special attack", "ability": "Equipped ability",
		"jump": "Jump", "sprint": "Sprint", "crouch": "Crouch", "ready": "Ready weapon", "journal": "Journal"}
	if handcrafted:
		actions.inventory = "Pause / Back"
		actions.map = "Atlas"
	if include_lantern or handcrafted: actions.lantern = "Raise lantern"
	for action in actions:
		rows.append("%s  ·  %s / %s" % [actions[action], _keyboard_hint(action), _controller_hint(action)])
	rows.append("Choose ability  ·  %s or %s / %s or %s" % [
		_keyboard_hint("slot_1"), _keyboard_hint("slot_2"), _controller_hint("slot_1"), _controller_hint("slot_2")])
	rows.append("Menu select  ·  %s / %s" % [_keyboard_hint("ui_accept"), _controller_hint("ui_accept")])
	rows.append("Menu back  ·  %s / %s" % [_keyboard_hint("ui_cancel"), _controller_hint("ui_cancel")])
	return rows


func survival_controls() -> Array[String]:
	return [
		"Move  ·  WASD / Left stick",
		"Dash  ·  %s / %s" % [_keyboard_hint("jump"), _controller_hint("jump")],
		"Pause  ·  %s / %s" % [_keyboard_hint("pause"), _controller_hint("pause")],
	]


func _migrate_joy_bindings() -> void:
	var layout := int(settings.get("joy_layout", 0))
	if layout < 2: settings.joy_layout = 2
	var bindings: Dictionary = settings.get("joy", {})
	if bindings.is_empty(): return
	_remove_invalid_bindings(bindings, BUTTONS, 0, JOY_BUTTON_MAX - 1)
	# Old swaps could store an explicit value even after reverting to the default.
	if layout < 1:
		for action in PREVIOUS_DEFAULTS:
			if int(bindings.get(action, -1)) == PREVIOUS_DEFAULTS[action]: bindings.erase(action)
	_restore_displaced_bindings(bindings, BUTTONS)

func _migrate_key_bindings() -> void:
	var bindings: Dictionary = settings.get("keys", {})
	if bindings.is_empty(): return
	_remove_invalid_bindings(bindings, KEYS, 1, KEY_UNKNOWN - 1)
	var defaults := {}
	for action in BUTTONS.keys() + ["journal", "guard"]:
		if KEYS.has(action): defaults[action] = KEYS[action]
	_restore_displaced_bindings(bindings, defaults)

func _remove_invalid_bindings(bindings: Dictionary, actions: Dictionary, lower: int, upper: int) -> void:
	for action in actions:
		if not bindings.has(action): continue
		var value: Variant = bindings[action]
		if not (value is int or value is float) or not is_finite(float(value)) \
				or value < lower or value > upper or float(value) != floorf(float(value)):
			bindings.erase(action)


func _restore_displaced_bindings(bindings: Dictionary, defaults: Dictionary) -> void:
	# Keep explicit bindings and give any displaced default an unused position.
	var free_inputs := defaults.values()
	var assigned := {}
	for action in defaults:
		if not bindings.has(action): continue
		var input := int(bindings[action])
		if assigned.has(input): bindings.erase(action)
		else:
			assigned[input] = true
			free_inputs.erase(input)
	var displaced: Array[String] = []
	for action in defaults:
		if bindings.has(action): continue
		if defaults[action] in free_inputs: free_inputs.erase(defaults[action])
		else: displaced.append(action)
	for action in displaced:
		bindings[action] = free_inputs.pop_front()

func _joy_button(action: String) -> int:
	return int(settings.get("joy", {}).get(action, BUTTONS[action]))

func _next_tab_button() -> int:
	for action in MENU_ACTIONS:
		if _joy_button(action) == JOY_BUTTON_RIGHT_SHOULDER:
			return _joy_button("jump")
	return JOY_BUTTON_RIGHT_SHOULDER

func _apply_joy_bindings() -> void:
	for action in BUTTONS:
		if not InputMap.has_action(action): InputMap.add_action(action)
		for existing in InputMap.action_get_events(action):
			if existing is InputEventJoypadButton: InputMap.action_erase_event(action, existing)
		var event := InputEventJoypadButton.new()
		# The router selects the active device, which may change after reconnecting.
		event.device = -1
		event.button_index = _joy_button(action)
		InputMap.action_add_event(action, event)

func menu_stick(delta: float, horizontal: bool, enabled: bool = true) -> String:
	var action := ""
	if enabled and active_device >= 0:
		var x := Input.get_joy_axis(active_device, JOY_AXIS_LEFT_X)
		var y := Input.get_joy_axis(active_device, JOY_AXIS_LEFT_Y)
		if horizontal and absf(x) > absf(y) and absf(x) > 0.45:
			action = "ui_left" if x < 0 else "ui_right"
		elif absf(y) > 0.45:
			action = "ui_up" if y < 0 else "ui_down"
	if action.is_empty():
		_menu_stick_action = ""
		return ""
	if action != _menu_stick_action:
		_menu_stick_action = action
		_menu_stick_repeat = 0.32
		return action
	_menu_stick_repeat -= delta
	if _menu_stick_repeat > 0.0: return ""
	_menu_stick_repeat = 0.12
	return action


func clear() -> void:
	_menu_stick_action = ""
	emulated_keys.clear()
	guard_held = false
	_mouse_guard_held = false
	_keyboard_guard_held = false
	_trigger_guard_held = false
	trigger_state = [false, false]
	triggers_need_neutral = true

func _refresh_guard() -> void:
	guard_held = _mouse_guard_held or _keyboard_guard_held or _trigger_guard_held \
		or (emulation and emulated_keys.get(KEY_Z, false))

func uses_controller() -> bool:
	return source == "controller" or emulation

func _preferred_source() -> String:
	return "controller" if emulation or active_device >= 0 or _controller_first else "keyboard"

func set_emulation(enabled: bool) -> void:
	emulation = enabled
	clear()
	_source(_preferred_source(), true)

func joy_connection_changed(device: int, connected: bool) -> bool:
	if connected:
		if active_device < 0:
			active_device = device
			_source("controller", true)
		return false
	if active_device != device: return false
	active_device = -1
	for other in Input.get_connected_joypads():
		if other != device:
			active_device = other
			break
	clear()
	_source(_preferred_source(), true)
	return true

func disconnect_hint() -> String:
	if active_device >= 0: return "Controller disconnected. Use the connected controller to resume."
	return "Controller disconnected. Reconnect a controller to resume." if OS.has_feature("android") \
		else "Controller disconnected. Keyboard controls are available."

func accept_system_back(now_ms: int) -> bool:
	# Android can deliver one Back press through both the key and OS callbacks.
	if now_ms - last_system_back_ms < 250: return false
	last_system_back_ms = now_ms
	return true

func _source(kind: String, intentional: bool = false) -> void:
	# Android Back and the handheld's mouse mode can send ordinary key or
	# pointer events. Handle those inputs without replacing the gamepad cues.
	if _controller_first and kind == "keyboard": return
	var now = Time.get_ticks_msec()
	if intentional or source == kind or now - last_switch > 250:
		source = kind
		last_switch = now

func parse(event: InputEvent, in_menu: bool) -> String:
	if _controller_first and event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if code in [KEY_ESCAPE, KEY_BACK]:
			if not accept_system_back(Time.get_ticks_msec()): return ""
			if not pending_rebind.is_empty() and rebind_candidate == null: return "rebind_cancelled"
			return "ui_cancel" if in_menu else "pause"
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F8:
		set_emulation(not emulation)
		return "emulation"
	if not pending_rebind.is_empty() and rebind_candidate == null:
		var keyboard_only := KEYBOARD_COMBAT_ACTIONS.has(pending_rebind)
		if event is InputEventJoypadButton and event.pressed:
			if active_device >= 0 and active_device != event.device: return ""
			if event.button_index < 0 or event.button_index >= JOY_BUTTON_MAX: return ""
			active_device = event.device
			_source("controller", true)
			if keyboard_only:
				return "rebind_cancelled" if event.button_index == _joy_button("inventory") else "rebind_keyboard_only"
			rebind_candidate = event.duplicate()
			return "rebind_candidate"
		if event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode == KEY_ESCAPE: return "rebind_cancelled"
			if emulation and EMULATED.has(event.physical_keycode):
				var button := InputEventJoypadButton.new()
				button.button_index = EMULATED[event.physical_keycode]
				if keyboard_only:
					return "rebind_cancelled" if button.button_index == _joy_button("inventory") else "rebind_keyboard_only"
				rebind_candidate = button
				return "rebind_candidate"
			if event.physical_keycode in RESERVED_AIM_AND_MOVEMENT: return "rebind_reserved"
			_source("keyboard", true)
			rebind_candidate = event.duplicate()
			return "rebind_candidate"
	if emulation and event is InputEventKey:
		if event.echo: return ""
		emulated_keys[event.physical_keycode] = event.pressed
		_refresh_guard()
		if not event.pressed: return ""
		source = "controller"
		if event.physical_keycode == KEY_X: return "zoom_in" if in_menu else ""
		if event.physical_keycode == KEY_Z: return "guard" if not in_menu else "zoom_out"
		if event.physical_keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT] and in_menu:
			return {KEY_UP: "ui_up", KEY_DOWN: "ui_down", KEY_LEFT: "ui_left", KEY_RIGHT: "ui_right"}[event.physical_keycode]
		if not EMULATED.has(event.physical_keycode): return ""
		var button := InputEventJoypadButton.new()
		button.button_index = EMULATED[event.physical_keycode]
		button.pressed = true
		return _joy_button_action(button, in_menu)
	# Godot forwards touches as virtual mouse events for menus. Leave them to
	# the GUI instead of switching the hints or starting a mouse attack.
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION: return ""
	if event is InputEventMouseMotion:
		if event.relative.length() >= 4.0: _source("keyboard")
		return ""
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		var moved_stick: bool = event is InputEventJoypadMotion and absf(event.axis_value) > 0.2
		var pressed_button: bool = event is InputEventJoypadButton and event.pressed
		if active_device != event.device:
			if active_device >= 0 or not (moved_stick or pressed_button): return ""
			active_device = event.device
		if event is InputEventJoypadMotion:
			if moved_stick: _source("controller")
			return ""
		if not pressed_button: return ""
		_source("controller", true)
		return _joy_button_action(event, in_menu)
	if event is InputEventKey:
		if event.echo: return ""
		if event.physical_keycode == _key("guard"):
			_keyboard_guard_held = event.pressed and not in_menu
			_refresh_guard()
		if event.pressed: _source("keyboard", true)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_mouse_guard_held = event.pressed
			_refresh_guard()
		if event.pressed: _source("keyboard", true)
	if not event.is_pressed(): return ""
	if in_menu and event is InputEventKey:
		for action in ["ui_accept", "ui_cancel", "ui_up", "ui_down", "ui_left", "ui_right", "ui_prev", "ui_next", "zoom_in", "zoom_out"]:
			if event.is_action_pressed(action): return action
	for action in BUTTONS:
		if event.is_action_pressed(action):
			if not in_menu: return action
			if action == "primary" and event is InputEventKey: return ""
			if action == "heavy": return "ui_next"
			return MENU_ACTIONS.get(action, action)
	for action in ["journal", "guard"]:
		if action == "guard" and in_menu and event is InputEventKey: continue
		if event.is_action_pressed(action): return action
	return ""

func _joy_button_action(event: InputEventJoypadButton, in_menu: bool) -> String:
	for action in BUTTONS:
		if not event.is_action_pressed(action): continue
		if not in_menu: return action
		if MENU_ACTIONS.has(action): return MENU_ACTIONS[action]
		break
	if in_menu and event.button_index == _next_tab_button(): return "ui_next"
	if in_menu and event.button_index == JOY_BUTTON_DPAD_UP: return "ui_up"
	if in_menu and event.button_index == JOY_BUTTON_DPAD_DOWN: return "ui_down"
	return ""

func movement() -> Vector2:
	if emulation:
		return Vector2(int(emulated_keys.get(KEY_D, false)) - int(emulated_keys.get(KEY_A, false)),
			int(emulated_keys.get(KEY_S, false)) - int(emulated_keys.get(KEY_W, false))).limit_length()
	var result = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if active_device >= 0:
		var stick = _deadzone(Vector2(Input.get_joy_axis(active_device, JOY_AXIS_LEFT_X), Input.get_joy_axis(active_device, JOY_AXIS_LEFT_Y)), float(settings.get("deadzone", 0.18)))
		if stick.length() > result.length(): result = stick
	return result

func look() -> Vector2:
	if emulation:
		return Vector2(int(emulated_keys.get(KEY_RIGHT, false)) - int(emulated_keys.get(KEY_LEFT, false)),
			int(emulated_keys.get(KEY_DOWN, false)) - int(emulated_keys.get(KEY_UP, false)))
	var keys = Vector2(
		int(Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_LEFT)),
		int(Input.is_physical_key_pressed(KEY_DOWN)) - int(Input.is_physical_key_pressed(KEY_UP))
	).limit_length()
	if active_device < 0: return keys
	var stick = _deadzone(Vector2(Input.get_joy_axis(active_device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(active_device, JOY_AXIS_RIGHT_Y)), 0.15)
	return stick if stick.length() > keys.length() else keys

func _deadzone(value: Vector2, threshold: float) -> Vector2:
	var magnitude = value.length()
	if magnitude <= threshold: return Vector2.ZERO
	return value.normalized() * minf(1.0, (magnitude - threshold) / (1.0 - threshold))

func triggers(in_map: bool = false) -> Array[String]:
	var result: Array[String] = []
	if emulation or active_device < 0: return result
	if triggers_need_neutral:
		if Input.get_joy_axis(active_device, JOY_AXIS_TRIGGER_LEFT) > 0.4 or (in_map and Input.get_joy_axis(active_device, JOY_AXIS_TRIGGER_RIGHT) > 0.4):
			_trigger_guard_held = false
			_refresh_guard()
			return result
		triggers_need_neutral = false
	for index in 2:
		var axis = JOY_AXIS_TRIGGER_LEFT if index == 0 else JOY_AXIS_TRIGGER_RIGHT
		var strength = Input.get_joy_axis(active_device, axis)
		var old: bool = trigger_state[index]
		trigger_state[index] = strength >= (0.4 if old else 0.55)
		if index == 0 and not in_map:
			_trigger_guard_held = trigger_state[index]
			_refresh_guard()
		if trigger_state[index] and not old:
			if in_map: result.append("zoom_out" if index == 0 else "zoom_in")
			elif index == 0: result.append("guard")
	return result

func hint(action: String) -> String:
	return _controller_hint(action) if uses_controller() else _keyboard_hint(action)


func binding_reference(action: String) -> String:
	return "Keyboard/mouse  ·  %s\nController  ·  %s" % [_keyboard_hint(action), _controller_hint(action)]


func _keyboard_hint(action: String) -> String:
	var key := _key(action)
	var name := OS.get_keycode_string(key) if key else action.capitalize()
	return "%s / %s" % [name, KEYBOARD_COMBAT_ACTIONS[action]] if KEYBOARD_COMBAT_ACTIONS.has(action) else name


func _controller_hint(action: String) -> String:
	action = {"ui_accept": "interact", "ui_cancel": "inventory", "ui_prev": "ability",
		"ui_left": "slot_1", "ui_right": "slot_2"}.get(action, action)
	if BUTTONS.has(action) or action == "ui_next":
		return _button_hint(_next_tab_button() if action == "ui_next" else _joy_button(action))
	if action == "journal": return _button_hint(_joy_button("pause")) + " → Journal"
	return {"guard": "L2", "zoom_out": "L2", "zoom_in": "R2", "ui_up": "▲", "ui_down": "▼"}.get(action, action.capitalize())


func _button_hint(button: int) -> String:
	var faces := ["A", "B", "X", "Y"] if profile == "south_a" else ["B", "A", "Y", "X"]
	var glyphs := {JOY_BUTTON_A: faces[0], JOY_BUTTON_B: faces[1], JOY_BUTTON_X: faces[2], JOY_BUTTON_Y: faces[3],
		JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
		JOY_BUTTON_BACK: "Select", JOY_BUTTON_START: "Start", JOY_BUTTON_DPAD_LEFT: "◀", JOY_BUTTON_DPAD_RIGHT: "▶",
		JOY_BUTTON_DPAD_UP: "▲", JOY_BUTTON_DPAD_DOWN: "▼"}
	return str(glyphs.get(button, "Button " + str(button)))
