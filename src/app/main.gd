extends Node

const Session = preload("res://src/game/session.gd")
const World = preload("res://src/world/world.gd")
const Router = preload("res://src/input/router.gd")
const Store = preload("res://src/save/store.gd")
const Soundscape = preload("res://src/audio/soundscape.gd")
const MapView = preload("res://src/app/map_view.gd")

var session: RefCounted
var world: Node3D
var router: RefCounted
var store: RefCounted
var slot = ""
var settings: Dictionary = {"fov": 78, "sensitivity": 1.0, "bob": 1.0, "text_scale": 1.0, "glyphs": "south_a", "volume": 0.5, "invert_y": false}
var canvas: CanvasLayer
var hud: Control
var modal_root: Control
var modal = "title"
var title_label: Label
var objective_label: Label
var resource_label: Label
var prompt_label: Label
var controls_label: Label
var toast_label: Label
var toast_time = 0.0
var flash: ColorRect
var menu_buttons: Array[Button] = []
var page_hints: Label
var seed_field: LineEdit
var chosen_calling = "Fighter"
var chosen_seed = "00000000"
var system_paused = false
var last_message_seen = ""
var autosave_pending = false
var page_index = 0
var ui_repeat = 0.0
var ui_direction = 0
var modal_subject = ""
var qa_mode = false
var stats: Array[float] = []
var audio: Node
var defeat_pending = false
var recovery_attempt = 0
var ui_theme: Theme
var current_map: Control
var load_from_title = false
const TABS = ["Inventory", "Character", "Journal", "Evidence", "Map", "Settings"]

func _ready() -> void:
	Engine.max_fps = 30 if OS.has_feature("android") else 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	qa_mode = OS.has_feature("qa") or "--qa-local" in OS.get_cmdline_user_args()
	_load_settings()
	router = Router.new(settings)
	store = Store.new("user://qa_saves" if qa_mode else "user://saves")
	slot = str(settings.get("last_slot", ""))
	_theme()
	canvas = CanvasLayer.new()
	add_child(canvas)
	_build_hud()
	_new_world("00000000", "Fighter", false)
	_show_title()
	audio = Soundscape.new()
	audio.app = self
	add_child(audio)
	Input.joy_connection_changed.connect(_joy_changed)
	for arg in OS.get_cmdline_user_args() if OS.is_debug_build() else []:
		if arg == "--emulate-controller": router.emulation = true; router.source = "controller"
		if arg == "--quick-start": _begin()

		if arg.begins_with("--capture="): _capture_later(arg.trim_prefix("--capture="))
	if OS.has_feature("qa") or "--qa-scenario" in OS.get_cmdline_user_args(): call_deferred("_run_qa")

func _theme() -> void:
	var theme = Theme.new()
	theme.default_font = load("res://assets/fonts/Barlow-Regular.ttf")
	theme.default_font_size = int(20 * settings.text_scale)
	for state in ["normal", "hover", "pressed", "focus"]:
		var style = StyleBoxFlat.new()
		style.bg_color = Color("23352f") if state == "normal" else Color("3d5141")
		style.border_color = Color("bd9a5a") if state == "focus" else Color("536352")
		style.set_border_width_all(2 if state == "focus" else 1)
		style.set_corner_radius_all(3)
		style.content_margin_left = 15
		style.content_margin_right = 15
		style.content_margin_top = 9
		style.content_margin_bottom = 9
		theme.set_stylebox(state, "Button", style)
		theme.set_stylebox(state, "OptionButton", style)
	ui_theme = theme
	get_tree().root.theme = theme

func _load_settings() -> void:
	if FileAccess.file_exists(("user://qa_settings.json" if qa_mode else "user://settings.json")):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(("user://qa_settings.json" if qa_mode else "user://settings.json")))
		if saved is Dictionary:
			for key in settings:
				if not saved.has(key): continue
				if typeof(saved[key]) == typeof(settings[key]) or ((saved[key] is float or saved[key] is int) and (settings[key] is float or settings[key] is int)):
					settings[key] = saved[key]
			if saved.get("keys") is Dictionary: settings.keys = saved.keys
			if saved.get("joy") is Dictionary: settings.joy = saved.joy
			if saved.get("last_slot") is String: settings.last_slot = saved.last_slot
	settings.fov = clampf(float(settings.fov), 65, 100)
	settings.text_scale = clampf(float(settings.text_scale), 0.85, 1.4)
	settings.sensitivity = clampf(float(settings.sensitivity), 0.3, 2.0)

func _save_settings() -> void:
	settings.glyphs = router.profile
	settings.last_slot = slot
	var file = FileAccess.open(("user://qa_settings.json" if qa_mode else "user://settings.json"), FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify(settings))

func _build_hud() -> void:
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.theme = ui_theme
	canvas.add_child(hud)
	title_label = _hud_label(Vector2(32, 24), Vector2(700, 50), 19)
	objective_label = _hud_label(Vector2(32, -102), Vector2(770, 76), 21)
	objective_label.anchor_top = 1
	objective_label.anchor_bottom = 1
	objective_label.add_theme_color_override("font_color", Color("efcf8c"))
	resource_label = _hud_label(Vector2(-420, 24), Vector2(380, 62), 19)
	resource_label.anchor_left = 1
	resource_label.anchor_right = 1
	resource_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	controls_label = _hud_label(Vector2(-410, -78), Vector2(375, 55), 17)
	controls_label.anchor_left = 1
	controls_label.anchor_right = 1
	controls_label.anchor_top = 1
	controls_label.anchor_bottom = 1
	controls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	prompt_label = _hud_label(Vector2(-330, 42), Vector2(660, 45), 23)
	prompt_label.anchor_left = 0.5
	prompt_label.anchor_top = 0.5
	prompt_label.anchor_right = 0.5
	prompt_label.anchor_bottom = 0.5
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var crosshair = _hud_label(Vector2(-15, -17), Vector2(30, 30), 24)
	crosshair.anchor_left = 0.5
	crosshair.anchor_right = 0.5
	crosshair.anchor_top = 0.5
	crosshair.anchor_bottom = 0.5
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.text = "·"
	toast_label = _hud_label(Vector2(-470, -165), Vector2(940, 58), 22)
	hud.remove_child(toast_label)
	canvas.add_child(toast_label)
	toast_label.z_index = 20
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_label.anchor_left = 0.5
	toast_label.anchor_right = 0.5
	toast_label.anchor_top = 1
	toast_label.anchor_bottom = 1
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flash = ColorRect.new()
	flash.color = Color(0.6, 0.08, 0.03, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(flash)

func _hud_label(pos: Vector2, size: Vector2, font_size: int) -> Label:
	var label = Label.new()
	label.position = pos
	label.size = size
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("f1e7ce"))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	hud.add_child(label)
	return label

func _new_world(seed_text: String, calling: String, new_session: bool = true) -> void:
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
	if new_session or session == null:
		session = Session.new(seed_text, calling)
		recovery_attempt = 0
	world = World.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.app = self
	world.session = session
	world.router = router
	add_child(world)

func playing() -> bool:
	return modal.is_empty() and not system_paused and not defeat_pending and session != null

func _pause_state() -> void:
	get_tree().paused = not playing()
	hud.visible = modal.is_empty()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if playing() else Input.MOUSE_MODE_VISIBLE
	router.clear()

func _page(title: String, subtitle: String = "") -> VBoxContainer:
	if is_instance_valid(modal_root):
		modal_root.hide()
		if modal_root.get_parent() == canvas: canvas.remove_child(modal_root)
		modal_root.queue_free()
	menu_buttons.clear()
	modal_root = Control.new()
	modal_root.theme = ui_theme
	modal_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(modal_root)
	var shade = ColorRect.new()
	shade.color = Color(0.025, 0.055, 0.045, 0.83)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_root.add_child(shade)
	var panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -480
	panel.offset_right = 480
	panel.offset_top = -325
	panel.offset_bottom = 325
	var style = StyleBoxFlat.new()
	style.bg_color = Color("152720")
	style.border_color = Color("8d8059")
	style.set_border_width_all(1)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", style)
	modal_root.add_child(panel)
	var layout = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	panel.add_child(layout)
	var header = Label.new()
	header.text = title
	header.add_theme_font_override("font", load("res://assets/fonts/CrimsonText-Regular.ttf"))
	header.add_theme_font_size_override("font_size", 36)
	header.add_theme_color_override("font_color", Color("e6cc94"))
	layout.add_child(header)
	if not subtitle.is_empty(): _text(layout, subtitle, 17, Color("b1baa7"))
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	layout.add_child(scroll)
	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)
	var hints = Label.new()
	page_hints = hints
	hints.text = "[%s] Choose     [%s] Back     L1 / R1 · Tabs" % [router.hint("ui_accept"), router.hint("ui_cancel")]
	hints.add_theme_font_size_override("font_size", 16)
	hints.add_theme_color_override("font_color", Color("b8b599"))
	layout.add_child(hints)
	_pause_state()
	return content

func _text(parent: Node, text: String, size: int = 21, colour: Color = Color("e2dfcb")) -> Label:
	var label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if parent is HBoxContainer:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.custom_minimum_size.x = 180
	label.add_theme_font_size_override("font_size", int(size * settings.text_scale))
	label.add_theme_color_override("font_color", colour)
	parent.add_child(label)
	return label

func _button(parent: Node, text: String, callback: Callable, disabled: bool = false) -> Button:
	var button = Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 43
	button.disabled = disabled
	parent.add_child(button)
	button.pressed.connect(callback)
	if not disabled:
		menu_buttons.append(button)
		if menu_buttons.size() == 1: call_deferred("_focus_button", button)
	return button

func _show_title() -> void:
	modal = "title"
	var column = _page("EMBERVALE 2", "A chronicle of the forgotten roads")
	_text(column, "A village has vanished from memory.\nThe grain receipt says it was there three days ago.", 25)
	_button(column, "Begin the journey", _begin)
	_button(column, "Calling · " + chosen_calling, func():
		chosen_calling = "Mage" if chosen_calling == "Fighter" else "Fighter"
		_show_title())
	var seed_row = HBoxContainer.new()
	column.add_child(seed_row)
	_text(seed_row, "World seed", 19)
	seed_field = LineEdit.new()
	seed_field.text = chosen_seed
	seed_field.max_length = 8
	seed_field.custom_minimum_size = Vector2(230, 43)
	seed_field.text_changed.connect(func(value): chosen_seed = value)
	seed_row.add_child(seed_field)
	_button(column, "Enter seed with controller", _seed_editor)
	_button(column, "Roll a new world", func():
		chosen_seed = Crypto.new().generate_random_bytes(4).hex_encode().to_upper()
		_show_title())
	_button(column, "Continue a saved journey", _load_menu, slot.is_empty() and store.slots().is_empty())
	_button(column, "Settings & controls", func(): _settings_menu(true))
	_button(column, "Credits & licenses", _credits)
	_text(column, "Begin with the lower face button · WASD + mouse / trackpad on Mac", 16, Color("b4bba5"))

func _credits() -> void:
	modal = "credits"
	var column = _page("Embervale 2", "Demo 0.1.0 · Credits & licenses")
	_text(column, "An original Embervale adventure by James.\nOriginal procedural geometry, textures, sound synthesis, icon and writing.", 22)
	_text(column, "Made with Godot Engine 4.7.2. Fonts: Barlow by Jeremy Tribby and Crimson Text by Sebastian Kosch.", 20)
	for license_name in ["Godot-LICENSE.txt", "Barlow-OFL.txt", "CrimsonText-OFL.txt"]:
		_text(column, license_name, 22, Color("e6cc94"))
		_text(column, FileAccess.get_file_as_string("res://assets/licenses/" + license_name), 16)
	_button(column, "Return to title", _show_title)

func _seed_editor(index: int = 0) -> void:
	modal = "seed"
	var column = _page("Choose a world seed", "Eight hexadecimal digits · the same seed recreates the same valley")
	if chosen_seed.length() != 8: chosen_seed = "00000000"
	_text(column, chosen_seed, 36, Color("e4c28a"))
	_text(column, "Editing digit %d of 8" % (index + 1), 20)
	var grid = GridContainer.new()
	grid.columns = 8
	column.add_child(grid)
	for digit in "0123456789ABCDEF":
		_button(grid, digit, func():
			chosen_seed = chosen_seed.substr(0, index) + digit + chosen_seed.substr(index + 1)
			if index == 7: _show_title()
			else: _seed_editor(index + 1))
	_button(column, "Keep this seed", _show_title)

func _begin() -> void:
	var seed = Session.Generator.canonical_seed(chosen_seed)
	if seed.is_empty():
		toast("Enter exactly eight hexadecimal digits, using 0–9 and A–F.")
		return
	slot = store.new_slot()
	_new_world(seed, chosen_calling)
	_close()
	autosave_pending = true
	_save_settings()
	toast("The wayfarer's rest. Speak to the carter, or follow the road and see for yourself.")

func _close() -> void:
	var old_focus = get_viewport().gui_get_focus_owner()
	if old_focus != null: old_focus.release_focus()
	if OS.has_feature("android"): DisplayServer.virtual_keyboard_hide()
	if is_instance_valid(modal_root):
		modal_root.hide()
		if modal_root.get_parent() == canvas: canvas.remove_child(modal_root)
		modal_root.queue_free()
	modal = ""
	_pause_state()

func _pause_menu() -> void:
	modal = "pause"
	var column = _page("A moment by the road", session.time_text())
	_button(column, "Resume", _close)
	_button(column, "Save checkpoint", func(): _save(true))
	_button(column, "Load a journey", _load_menu)
	_button(column, "Settings & controls", _settings_menu)
	_button(column, "Return to title", func():
		if _save(false): _show_title()
		else: _quit_confirmation())

func _quit_confirmation() -> void:
	modal = "confirm"
	var column = _page("Checkpoint unavailable", store.error)
	_button(column, "Continue playing", _close)
	_button(column, "Return using the previous checkpoint", _show_title)

func _save(manual: bool) -> bool:
	if not is_instance_valid(world.player) or not world.player.safe_to_save():
		store.error = "Reach safe, solid ground away from a fight before saving."
		if manual: toast(store.error)
		return false
	var ok = store.save_session(session, slot)
	if ok:
		autosave_pending = false
		_save_settings()
		if manual: toast("Checkpoint saved · " + session.time_text())
	elif manual: toast(store.error)
	return ok

func _load_menu() -> void:
	load_from_title = modal == "title"
	modal = "load"
	var column = _page("Saved journeys", "Each world retains its own roads and decisions.")
	var slots: Array[String] = store.slots()
	for id in slots:
		var preview = store.load_session(id)
		if preview == null:
			_text(column, "Unavailable journey · " + store.error, 18)
			continue
		_button(column, "%s · %s · %s" % [preview.manifest.seed, preview.data.calling, preview.time_text()], func():
			var restored = store.load_session(id)
			if restored == null:
				toast(store.error)
				return
			session = restored
			slot = id
			_new_world(session.manifest.seed, session.data.calling, false)
			_close()
			_save_settings()
			toast("Your journey resumes. " + session.status()))
	if slots.is_empty(): _text(column, "A checkpoint will appear after your first safe arrival.")
	_button(column, "Back", _show_title if load_from_title else _pause_menu)

func _character_menu(tab: int = 0) -> void:
	modal = "character"
	page_index = posmod(tab, TABS.size())
	var column = _page(TABS[page_index], "[%s] / [%s] Tabs · %s · Seed %s" % ["[", "]", session.data.calling, session.manifest.seed])
	match TABS[page_index]:
		"Inventory":
			_text(column, "%d gold · %d healing draughts" % [session.data.coin, session.data.potions], 24)
			_text(column, "Iron sword & shield" if session.data.calling == "Fighter" else "Ash staff & traveller's robe")
			_text(column, "Armour reduction · %d" % session.data.armour)
			if session.data.lantern: _text(column, "Surveyor's lantern · quest-bound exploration tool")
			if session.data.cargo == "player": _text(column, "Three sacks of grain · entrusted to Mere's End")
			if session.data.materials: _text(column, "Bridge timber and iron pins")
			_button(column, "Drink a healing draught", func(): _execute("potion"); _character_menu(0))
		"Character":
			_text(column, "%s · %d / %d health" % [session.data.calling, session.data.hp, session.max_hp()], 25)
			_text(column, "STR 14 · DEX 12 · CON 14 · INT 10 · WIS 10 · CHA 10" if session.data.calling == "Fighter" else "STR 8 · DEX 12 · CON 10 · INT 15 · WIS 13 · CHA 10")
			_text(column, "Slot 1 · Shove     Slot 2 · Defensive ward\nD-pad selects. L1 uses the selected ability.")
			for index in 2:
				_button(column, "Equip slot %d%s" % [index + 1, " · selected" if session.data.selected_ability == index else ""], func(): session.data.selected_ability = index; _character_menu(1))
		"Journal":
			_text(column, "THE RECEIPT FROM MERE'S END", 25, Color("e8c58d"))
			_text(column, session.status())
			_text(column, "Directions · Follow the river east of the inn. The Fane stands across the southern foot crossing. The reeve keeps his desk north of the mill. Mere's End lies on the eastern bank.")
			_text(column, "Delivery · " + ("arrived" if session.data.delivered else session.data.cargo + " custody"))
			_text(column, "Crossing · " + session.data.authority + " authority")
			_text(column, "Investigation · " + ("open" if session.data.case_outcome.is_empty() else session.data.case_outcome))
			_button(column, "Ask for a hint", _hint_menu)
			_button(column, "Review your evidence", func(): _character_menu(3))
		"Evidence":
			var inferences = session.supported()
			for id in inferences:
				_text(column, ("✓ " if inferences[id] else "? ") + id.capitalize(), 22, Color("d9c38d"))
			for id in session.data.evidence:
				var evidence: Dictionary = session.case_definition.evidence[id]
				_button(column, evidence.title + " · " + evidence.source, func(): _evidence(id))
			if session.data.evidence.is_empty(): _text(column, "Inspect records and talk to the people along the road.")
		"Map":
			var map = MapView.new()
			current_map = map
			map.session = session
			map.custom_minimum_size = Vector2(850, 355)
			column.add_child(map)
			_text(column, "Gold · you     Pale · discovered places     Blue · river     Amber · crossing", 17)
		"Settings":
			_settings_content(column)
	_button(column, "Return to the road", _close)

func _settings_menu(from_title: bool = false) -> void:
	modal = "settings_title" if from_title else "settings"
	var column = _page("Settings & controls", "ABXY handheld controls · Keyboard and mouse on the MacBook")
	_settings_content(column)
	_button(column, "Back", _show_title if from_title else _pause_menu)

func _settings_content(column: VBoxContainer) -> void:
	_button(column, "ABXY layout · lower button " + ("A" if router.profile == "south_a" else "B"), func():
		router.profile = "south_b" if router.profile == "south_a" else "south_a"
		_save_settings()
		_refresh_settings())
	for entry in [["fov", "Field of view", 65.0, 100.0, 5.0], ["sensitivity", "Look sensitivity", 0.3, 2.0, 0.1], ["text_scale", "Text size", 0.85, 1.4, 0.1], ["bob", "Head motion", 0.0, 1.0, 0.25], ["volume", "Sound level", 0.0, 1.0, 0.1]]:
		var row = HBoxContainer.new()
		column.add_child(row)
		_text(row, "%s · %.2f" % [entry[1], settings[entry[0]]], 19)
		for direction in [-1, 1]:
			_button(row, "−" if direction == -1 else "+", func():
				settings[entry[0]] = clampf(float(settings[entry[0]]) + direction * entry[4], entry[2], entry[3])
				if is_instance_valid(world.player): world.player.camera.fov = settings.fov
				_save_settings()
				_refresh_settings())
	_button(column, "Invert vertical look · " + ("ON" if settings.invert_y else "OFF"), func():
		settings.invert_y = not settings.invert_y
		_save_settings()
		_refresh_settings())
	if OS.is_debug_build():
		_button(column, "Controller emulation · " + ("ON" if router.emulation else "OFF") + " [F8]", func():
			router.emulation = not router.emulation
			router.clear()
			router.source = "controller" if router.emulation else "keyboard"
			_refresh_settings())
	_text(column, "Move · WASD / left stick     Look · mouse / right stick\nE / lower face · interact     I / right face · inventory\nLMB / R2 · attack     RMB / L2 · guard\nQ / R1 · heavy     F / L1 · selected ability\n1, 2 / D-pad · ability slot     C / R3 · crouch\nShift / L3 · sprint     Space / upper face · jump", 17)
	if OS.is_debug_build(): _text(column, "Emulation · WASD move, arrows look, K/L/J/I face buttons, Q/E shoulders, Z/X triggers, 1/2 stick clicks, 3/4 Select/Start, T/G/F/H D-pad.", 17)
	for action in ["interact", "inventory", "jump", "heavy", "ability"]:
		_button(column, "Rebind " + action + " · " + router.hint(action), func():
			router.pending_rebind = action
			toast("Press a key or controller button for " + action + "."))

func _refresh_settings() -> void:
	_theme()
	if modal == "character": _character_menu(5)
	else: _settings_menu(modal == "settings_title")

func _evidence(id: String) -> void:
	modal = "evidence"
	var record: Dictionary = session.case_definition.evidence[id]
	var column = _page(record.title, "Source · " + str(record.source))
	_text(column, record.text, 24)
	_button(column, "Back to evidence", func(): _character_menu(3))

func _hint_menu() -> void:
	modal = "hint"
	var column = _page("A nudge along the road")
	var hints = ["Compare what survived: ordinary ink, a shipment, and the official sign.", "The mill has a tally. The inn has a private account. The reeve keeps a sealed order.", "A lantern in the Fane can expose the altered register. The keeper can explain its limits."]
	var level = mini(int(session.data.hints), 2)
	_text(column, hints[level])
	session.data.hints = level + 1
	_button(column, "Back to the journal", func(): _character_menu(2))
	if level == 2: _button(column, "Show the explicit solution…", func():
		modal = "solution_confirm"
		var confirm = _page("Reveal the solution?", "This names the responsible person and their bargain.")
		_button(confirm, "Keep investigating", func(): _character_menu(2))
		_button(confirm, "Reveal it", func():
			modal = "solution"
			var page = _page("The bargain")
			_text(page, session.case_definition.truth)
			_button(page, "Return to the journal", func(): _character_menu(2))))

func _dialogue(role: String) -> void:
	modal = "dialogue"
	modal_subject = role
	var name = session.manifest.names.get(role, role.capitalize())
	var column = _page(name, role.capitalize() + " · " + session.time_text())
	match role:
		"innkeeper":
			_text(column, "My hand, certainly. My figures. But that name… I have poured ale here for twenty years, and I cannot place it. A name should bring a road with it.", 24)
			if session.data.delivered: _text(column, "The grain arrived. Carters have begun asking after that road again. " + ("They speak of your free crossing." if session.data.authority == "local" else "They count the hold's toll before they travel."))
			if not session.data.case_outcome.is_empty(): _text(column, "So the charter did it. Sit, traveller. Tell the parts that frighten you, too. A messenger for the Pale Court takes the east road tomorrow.")
			if session.data.reward_claimed and not session.data.case_outcome.is_empty() and session.data.lantern:
				_button(column, "Ask where the forgotten road leads", _chronicle_end)
			_button(column, "Examine his private account", func(): _record("ledger"))
			_button(column, "Rest eight hours", func():
				if world.player.safe_to_save(): _execute("rest"); _close(); autosave_pending = true
				else: toast("Reach safe ground before resting."))
			_button(column, "Buy a healing draught", func(): _execute("buy_potion"); _dialogue(role))
		"carter":
			_text(column, "Three sacks. Three children helping me lift them. I did not invent a village between two market days. If nobody remembers the way, come and walk it with me.", 24)
			_button(column, "Take the receipt and follow the delivery", func(): _execute("accept"); _dialogue(role))
			_button(column, "Ask who signed it", func(): _record("signature"))
		"miller":
			_text(column, "A full wagon out, an empty wagon home. I keep my weights more faithfully than my promises. There is a debt I should have settled. It did not erase a village.", 24)
			_button(column, "Read the weighhouse tally", func(): _record("tally"))
			if session.manifest.profile == 0: _button(column, "Collect bridge timber and iron pins", func(): _execute("materials"); _dialogue(role))
			_button(column, "Buy a healing draught · %d gold" % (8 if session.data.delivered else 12), func(): _execute("buy_potion"); _dialogue(role))
			_button(column, "Reinforce armour · 18 gold", func(): _execute("armour"); _dialogue(role), session.data.armour >= 5)
		"reeve":
			_text(column, "You see an empty name on a sign. I see winter stores and a hundred mouths. There are bargains a village must make to see spring. You might ask what the alternative was.", 24)
			_button(column, "Ask for work on the crossing", func(): _execute("accept"); _dialogue(role))
			_button(column, "Persuade him to show the order · d20 vs 13", func(): _execute("persuade"); _dialogue(role))
			_button(column, "Read the order on his desk", func(): _record("order"))
			if session.can_conclude():
				_button(column, "Present the evidence and publish the bargain", func(): _execute("publish"); _dialogue(role))
				_button(column, "Demand a confession and restitution", func(): _execute("restitution"); _dialogue(role))
			else: _text(column, "Establish shipment, signature, authority and the rule before presenting a supported charge.", 18)
		"officer":
			_text(column, "An open crossing needs repairs, men and grain. Our hold will provide them. Your wagon passes freely. After that, traders contribute. That is the agreement.", 24)
			_button(column, "Accept the hold's crossing agreement", func(): _execute("agreement"); _dialogue(role))
		"keeper":
			_text(column, "These stones govern names on a road. They cannot eat a sack of grain or rewrite a private hand. Learn that difference before you ask what else they remember.", 24)
			_button(column, "Record the limits of the oath", func(): _record("keeper"))
			_button(column, "Ask about the old lantern", func(): toast("Enter the arch behind the keeper. The lantern rests in the second chamber."))
		"ferryman":
			_text(column, "I said I was home. I wasn't. A private debt, a widow waiting by the water… I wanted my money without the whole market knowing. My bell rang before that new seal was pressed.", 24)
			_button(column, "Hear the truth and settle his private errand", func(): _execute("ferry"); session.discover("footbridge"); _dialogue(role))
		"recipient":
			_text(column, "We are still here. Whatever the signs say, the children are still hungry. I remember that carter. She brought three suppers when we needed them.", 24)
			_button(column, "Record her account of the first delivery", func(): _record("testimony"))
			if session.data.cargo == "player": _button(column, "Hand over the grain", func(): _execute("deliver"); _dialogue(role))
			if session.data.delivered: _button(column, "Collect the delivery payment", func(): _execute("reward"); _dialogue(role))
	_button(column, "Farewell", _close)

func _chronicle_end() -> void:
	modal = "chronicle"
	var column = _page("A road remembered", "The receipt from Mere's End · Demo completed")
	_text(column, "You brought grain to a village the charter had forgotten. The lantern proved that its stones could conceal a name, but could not unmake the people who lived beneath it.", 24)
	_text(column, "The exclusion order is public. A copy is travelling to the Pale Court with your name beside it." if session.data.case_outcome == "publish" else "The reeve has confessed. His promised restitution will travel east, and the village has asked you to witness it.", 22)
	_text(column, "Beyond the River March, four old roads bear the same scraped mark. The innkeeper places a folded map beside your supper. ‘If they can forget a village,’ he says, ‘what have they taught us to forget about the Court?’", 23)
	_text(column, "Your journey remains playable. Explore, revisit the waystone, or save your checkpoint from the pause menu.", 18)
	_button(column, "Return to the valley", _close)

func _record(id: String) -> void:
	session.add_evidence(id)
	autosave_pending = true
	_evidence(id)

func _execute(command: String) -> void:
	toast(session.command(command))
	if audio != null: audio.tone(392, 0.3, 0.3)
	autosave_pending = true

func _interact() -> void:
	var focus: Dictionary = world.focused()
	if focus.is_empty(): return
	var id = str(focus.id)
	if focus.kind == "npc":
		_dialogue(id)
		return
	match id:
		"ledger", "tally", "order": _record(id)
		"cart":
			modal = "cart"
			var column = _page("The grain wagon", "Status · " + str(session.data.cart.status))
			_text(column, "The wagon carries three sacks entrusted to Mere's End. You can open a cart route or carry the grain over the old foot crossing.")
			_button(column, "Carry the grain yourself", func(): _execute("take_cargo"); _close())
			_button(column, "Leave it with the carter", _close)
		"repair": _execute("repair")
		"gate": toast("The hold officer west of the northern crossing can grant passage.")
		"stone":
			_execute("stone")
			if session.data.evidence.has("stone"): _evidence("stone")
		"lantern": _execute("lantern")
		"mechanism": _execute("mechanism")
		"register":
			_execute("register")
			if session.data.evidence.has("register"): _evidence("register")
		"cache": toast(session.collect_cache()); autosave_pending = true
		"descend": _portal("dungeon", Vector3(0, 0.15, 3))
		"ascend": _portal("surface", Session.Generator.position(session.manifest, "fane") + Vector3(0, 0.15, -6))
		"shortcut":
			if session.data.mechanism: _portal("surface", Session.Generator.position(session.manifest, "stone") + Vector3(0, 0.15, 3))
			else: toast("The sealed way responds to the chamber's mechanism.")

func _portal(space: String, position: Vector3) -> void:
	session.data.space = space
	session.data.position = [position.x, position.y, position.z]
	session.data.yaw = 0.0
	session.data.pitch = 0.0
	_new_world(session.manifest.seed, session.data.calling, false)
	autosave_pending = true

func defeat() -> void:
	if defeat_pending: return
	defeat_pending = true
	session.defeat()
	call_deferred("_restore_after_defeat")

func _restore_after_defeat() -> void:
	defeat_pending = false
	_new_world(session.manifest.seed, session.data.calling, false)
	_close()
	autosave_pending = true
	toast(session.last_message)

func toast(message: String) -> void:
	if message.is_empty(): return
	toast_label.text = message
	toast_time = 6.0
	print("EMBERVALE · " + message)

func hurt_flash() -> void:
	flash.color.a = 0.35
	if audio != null: audio.tone(73, 0.2, 0.6)

func _input(event: InputEvent) -> void:
	if router == null: return
	if event is InputEventMouseButton and event.pressed and modal == "character" and page_index == 4 and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_route("zoom_in" if event.button_index == MOUSE_BUTTON_WHEEL_UP else "zoom_out")
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and playing() and not router.emulation:
		world.player.mouse_look(event.relative)
	if event is InputEventKey and get_viewport().gui_get_focus_owner() is LineEdit and event.physical_keycode != KEY_ESCAPE:
		return
	var action = router.parse(event, not modal.is_empty())
	if not action.is_empty():
		_route(action)
		get_viewport().set_input_as_handled()

func _route(action: String) -> void:
	if action == "rebind_reserved":
		toast("WASD is reserved for movement. Choose another key, or Escape to cancel.")
		return
	if action == "emulation":
		toast("Controller emulation " + ("enabled. K confirms; L goes back." if router.emulation else "disabled."))
		return
	if action == "rebound":
		_save_settings()
		_refresh_settings()
		return
	if system_paused: return
	if modal.is_empty():
		match action:
			"inventory": _character_menu(0)
			"journal": _character_menu(2)
			"map": _character_menu(4)
			"pause": _pause_menu()
			"interact": _interact()
			_: world.player.action(action)
	else:
		if modal == "character" and page_index == 4 and is_instance_valid(current_map):
			match action:
				"ui_accept": current_map.centre_player(); return
				"ui_left": current_map.pan.x += 25; current_map.queue_redraw(); return
				"ui_right": current_map.pan.x -= 25; current_map.queue_redraw(); return
				"ui_up": current_map.pan.y += 25; current_map.queue_redraw(); return
				"ui_down": current_map.pan.y -= 25; current_map.queue_redraw(); return
				"zoom_in": current_map.zoom = minf(2.5, current_map.zoom + 0.15); current_map.queue_redraw(); return
				"zoom_out": current_map.zoom = maxf(0.6, current_map.zoom - 0.15); current_map.queue_redraw(); return
		match action:
			"ui_accept":
				var focus = get_viewport().gui_get_focus_owner()
				if focus is Button: focus.pressed.emit()
			"ui_cancel", "pause":
				if modal in ["title", "seed", "settings_title", "credits"] or (modal == "load" and load_from_title): _show_title()
				else: _close()
			"ui_up", "ui_left": _move_focus(-1)
			"ui_down", "ui_right": _move_focus(1)
			"ui_prev":
				if modal == "character": _character_menu(page_index - 1)
			"ui_next":
				if modal == "character": _character_menu(page_index + 1)
			"map":
				if modal == "character" and page_index == 4: _close()

func _move_focus(direction: int) -> void:
	if menu_buttons.is_empty(): return
	var focus = get_viewport().gui_get_focus_owner()
	var index = menu_buttons.find(focus)
	menu_buttons[posmod(index + direction, menu_buttons.size())].grab_focus()

func _physics_process(_delta: float) -> void:
	if not playing() or not world.spawn_checked: return
	session.advance()
	if int(session.data.tick) % 5400 == 0 and session.data.space == "surface" and audio != null:
		audio.tone(523.3, 1.5, 0.8, Session.Generator.position(session.manifest, "ferryman") + Vector3.UP * 3)
	for action in router.triggers(): _route(action)
	if autosave_pending and int(session.data.tick) % 60 == 0: _save(false)

func _process(delta: float) -> void:
	if router == null or world == null: return
	if is_instance_valid(page_hints):
		page_hints.text = "[%s] Choose     [%s] Back     %s" % [router.hint("ui_accept"), router.hint("ui_cancel"), "%s / %s · Tabs" % [router.hint("ui_prev"), router.hint("ui_next")]]
	if stats.size() < 72000: stats.append(delta * 1000)
	if toast_time > 0: toast_time -= delta
	toast_label.visible = toast_time > 0
	flash.color.a = maxf(0, flash.color.a - delta * 0.7)
	if not modal.is_empty():
		if modal == "character" and page_index == 4 and is_instance_valid(current_map):
			current_map.pan -= router.movement() * delta * 150
			current_map.queue_redraw()
			for trigger in router.triggers(): _route("zoom_in" if trigger == "primary" else "zoom_out")
			return
		var axis = router.movement().y
		var direction = 1 if axis > 0.55 else (-1 if axis < -0.55 else 0)
		if direction == 0:
			ui_repeat = 0
			ui_direction = 0
		elif direction != ui_direction:
			_move_focus(direction)
			ui_direction = direction
			ui_repeat = 0.3
		else:
			ui_repeat -= delta
			if ui_repeat <= 0:
				_move_focus(direction)
				ui_repeat = 0.1
		return
	title_label.text = "%s  /  %s\n%s · %s" % [session.manifest.home if session.data.space == "surface" else "The Sunken Fane", "THE RIVER MARCH", session.time_text(), session.weather()]
	resource_label.text = "HP %d / %d    Gold %d\nStamina %d    Magicka %d" % [session.data.hp, session.max_hp(), session.data.coin, session.data.stamina, session.data.magicka]
	objective_label.text = session.status()
	controls_label.text = "[%s] Pack     [%s] Map\n[%s] %s" % [router.hint("inventory"), router.hint("map"), router.hint("ability"), "Shove" if session.data.selected_ability == 0 else "Ward"]
	var focus: Dictionary = world.focused()
	prompt_label.text = "[%s] %s" % [router.hint("interact"), focus.title] if not focus.is_empty() else ""
	if session.last_message != last_message_seen:
		last_message_seen = session.last_message
		toast(last_message_seen)

func _notification(what: int) -> void:
	if router == null: return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		if session != null and not slot.is_empty(): _save(false)
		system_paused = true
		_pause_state()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
		system_paused = false
		_pause_state()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if modal.is_empty(): _pause_menu()
		else: _route("ui_cancel")

func _joy_changed(device: int, connected: bool) -> void:
	if connected and router.active_device < 0: router.active_device = device
	elif not connected and router.active_device == device:
		router.active_device = -1
		router.clear()
		if modal.is_empty(): _pause_menu()
		toast("Controller disconnected. Keyboard controls are available on this Mac.")

func _capture_later(path: String) -> void:
	await get_tree().create_timer(4, true).timeout
	get_viewport().get_texture().get_image().save_png(path)
	print("CAPTURE " + path)

func _run_qa() -> void:
	if not qa_mode: return
	var driver_script = load("res://tests/android_scenario.gd")
	if driver_script == null: return
	var driver = driver_script.new()
	add_child(driver)
	driver.run(self)

func recover_saved_pose() -> void:
	recovery_attempt += 1
	if recovery_attempt == 1:
		var p: Array = session.data.last_safe_position
		_portal(session.data.last_safe_space, Vector3(p[0], p[1] + 0.1, p[2]))
	else:
		var inn = Session.Generator.position(session.manifest, "inn") + Vector3(0, 0.15, 6)
		_portal("surface", inn)
	toast("Your journey resumes at a safe approach. Your possessions and decisions are preserved.")

func _focus_button(button: Button) -> void:
	if is_instance_valid(button) and button.is_inside_tree(): button.grab_focus()
