extends Node

const Session = preload("res://src/game/session.gd")
const World = preload("res://src/world/world.gd")
const Router = preload("res://src/input/router.gd")
const Store = preload("res://src/save/store.gd")
const Soundscape = preload("res://src/audio/soundscape.gd")
const MapView = preload("res://src/app/map_view.gd")
const MiniMap = preload("res://src/app/minimap.gd")
const HeartMeter = preload("res://src/app/heart_meter.gd")

var session: RefCounted
var world: Node3D
var router: RefCounted
var store: RefCounted
var slot = ""
var settings: Dictionary = {"fov": 78, "sensitivity": 1.0, "bob": 1.0, "text_scale": 1.0, "glyphs": "south_a", "volume": 0.5, "invert_y": false}
var canvas: CanvasLayer
var hud: Control
var hud_location_plate: Panel
var hud_resource_plate: Panel
var hud_objective_plate: Panel
var hud_controls_plate: Panel
var modal_root: Control
var modal = "title"
var title_label: Label
var objective_label: Label
var resource_label: Label
var hearts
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
var minimap: Control
var load_from_title = false
var quest_dialogue: Dictionary
var evidence_return_role = ""
const TABS = ["Inventory", "Character", "Journal", "Evidence", "Map", "Settings"]

func _ready() -> void:
	Engine.max_fps = 30 if OS.has_feature("android") else 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	qa_mode = OS.has_feature("qa") or "--qa-local" in OS.get_cmdline_user_args()
	quest_dialogue = JSON.parse_string(FileAccess.get_file_as_string("res://content/quest_dialogue.json"))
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
	# A restrained, layered travel-journal palette. Each state has a distinct
	# silhouette so focus is readable without relying on colour alone.
	var theme = Theme.new()
	theme.default_font = load("res://assets/fonts/Barlow-Regular.ttf")
	theme.default_font_size = int(20 * settings.text_scale)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style = StyleBoxFlat.new()
		style.bg_color = {"normal": Color("29463b"), "hover": Color("395a49"), "pressed": Color("806b3d"), "disabled": Color("1e302b"), "focus": Color(0,0,0,0)}[state]
		style.border_color = {"normal": Color("617762"), "hover": Color("d7b876"), "pressed": Color("f4dfa2"), "disabled": Color("3e5047"), "focus": Color("f5d990")}[state]
		style.set_border_width_all(2 if state in ["hover", "focus", "pressed"] else 1)
		style.border_width_left = 4 if state in ["hover", "focus", "pressed"] else 2
		style.border_width_bottom = 3 if state in ["normal", "hover"] else 2
		style.set_corner_radius_all(7)
		style.content_margin_left = 15
		style.content_margin_right = 15
		style.content_margin_top = 7
		style.content_margin_bottom = 7
		if state == "focus": style.draw_center = false
		theme.set_stylebox(state, "Button", style)
		theme.set_stylebox(state, "OptionButton", style)
	for kind in ["Button", "OptionButton"]:
		theme.set_color("font_color", kind, Color("f6efd9"))
		theme.set_color("font_hover_color", kind, Color("fff4d6"))
		theme.set_color("font_pressed_color", kind, Color("fff9df"))
		theme.set_color("font_focus_color", kind, Color("fff4d6"))
		theme.set_color("font_disabled_color", kind, Color("85948b"))
	var edit = StyleBoxFlat.new()
	edit.bg_color = Color("0e2420")
	edit.border_color = Color("9d976f")
	edit.set_border_width_all(1)
	edit.set_corner_radius_all(6)
	edit.content_margin_left = 12
	edit.content_margin_right = 12
	theme.set_stylebox("normal", "LineEdit", edit)
	theme.set_color("font_color", "LineEdit", Color("f6efd9"))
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
	settings.volume = clampf(float(settings.volume), 0.0, 1.0)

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
	# Quiet, translucent plaques give the information a handheld-game frame;
	# the heart meter remains its own unaltered, unobstructed control.
	hud_location_plate = _hud_plate(Vector2(24, 16), Vector2(360, 64))
	hud_resource_plate = _hud_plate(Vector2(-280, 70), Vector2(258, 66))
	hud_resource_plate.anchor_left = 1
	hud_resource_plate.anchor_right = 1
	hud_objective_plate = _hud_plate(Vector2(24, -70), Vector2(300, 44))
	hud_objective_plate.anchor_top = 1
	hud_objective_plate.anchor_bottom = 1
	hud_controls_plate = _hud_plate(Vector2(-240, -86), Vector2(218, 66))
	hud_controls_plate.anchor_left = 1
	hud_controls_plate.anchor_right = 1
	hud_controls_plate.anchor_top = 1
	hud_controls_plate.anchor_bottom = 1
	title_label = _hud_label(Vector2(32, 24), Vector2(700, 50), 19)
	objective_label = _hud_label(Vector2(32, -102), Vector2(770, 76), 21)
	objective_label.anchor_top = 1
	objective_label.anchor_bottom = 1
	objective_label.add_theme_color_override("font_color", Color("efcf8c"))
	hearts = HeartMeter.new()
	hearts.name = "HeartMeter"
	hearts.anchor_left = 1
	hearts.anchor_right = 1
	hearts.offset_left = -330
	hearts.offset_right = -24
	hearts.offset_top = 20
	hearts.offset_bottom = 72
	hud.add_child(hearts)
	resource_label = _hud_label(Vector2(-420, 76), Vector2(380, 56), 19)
	resource_label.anchor_left = 1
	resource_label.anchor_right = 1
	resource_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	minimap = MiniMap.new()
	minimap.name = "MiniMap"
	minimap.app = self
	minimap.anchor_left = 1
	minimap.anchor_right = 1
	minimap.offset_left = -216
	minimap.offset_right = -24
	minimap.offset_top = 144
	minimap.offset_bottom = 312
	hud.add_child(minimap)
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

func _hud_plate(pos: Vector2, dimensions: Vector2) -> Panel:
	var plate = Panel.new()
	plate.position = pos
	plate.size = dimensions
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.13, 0.105, 0.67)
	style.border_color = Color(0.70, 0.63, 0.40, 0.78)
	style.set_border_width_all(1)
	style.border_width_left = 3
	style.set_corner_radius_all(6)
	plate.add_theme_stylebox_override("panel", style)
	hud.add_child(plate)
	return plate

func _label_width(label: Label) -> float:
	var font = label.get_theme_font("font")
	var font_size = label.get_theme_font_size("font_size")
	var widest = 0.0
	for line in label.text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	return widest

func _resize_hud_plates() -> void:
	# Fit the plaques to their actual content, retaining space for a wrapped
	# objective and leaving more of the world visible during ordinary play.
	hud_location_plate.offset_right = hud_location_plate.offset_left + clampf(_label_width(title_label) + 18.0, 180.0, 700.0)
	var resource_width = clampf(_label_width(resource_label) + 24.0, 150.0, 400.0)
	hud_resource_plate.offset_left = -22.0 - resource_width
	var controls_width = clampf(_label_width(controls_label) + 24.0, 140.0, 398.0)
	hud_controls_plate.offset_left = -22.0 - controls_width
	var objective_width = clampf(_label_width(objective_label) + 20.0, 150.0, 790.0)
	hud_objective_plate.offset_right = hud_objective_plate.offset_left + objective_width
	var lines = 2 if _label_width(objective_label) > 770.0 or objective_label.text.contains("\n") else 1
	var plate_height = 70.0 if lines > 1 else 38.0
	hud_objective_plate.offset_top = -24.0 - plate_height
	hud_objective_plate.offset_bottom = -24.0
	objective_label.offset_top = hud_objective_plate.offset_top + 5.0
	objective_label.offset_bottom = -24.0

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
	if audio != null: audio.update_pause()
	hud.visible = modal.is_empty()
	if is_instance_valid(world) and is_instance_valid(world.evidence_focus) and not playing():
		world.show_evidence_focus("")
	# Use the narrow strip below the menu for short-lived action feedback,
	# keeping button labels and dialogue legible while a menu is open.
	if is_instance_valid(toast_label):
		toast_label.offset_top = -165 if modal.is_empty() else -44
		toast_label.offset_bottom = -107 if modal.is_empty() else -2
		toast_label.add_theme_font_size_override("font_size", 22 if modal.is_empty() else 18)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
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
	shade.color = Color(0.015, 0.045, 0.035, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal_root.add_child(shade)
	var panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -480
	panel.offset_right = 480
	panel.offset_top = -325
	panel.offset_bottom = 325
	var style = StyleBoxFlat.new()
	style.bg_color = Color("142b26")
	style.border_color = Color("bba773")
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 9
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", style)
	modal_root.add_child(panel)
	var layout = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	panel.add_child(layout)
	# A raised heading inset gives each page a consistent, tactile frame.
	var heading_plate = PanelContainer.new()
	var heading_style = StyleBoxFlat.new()
	heading_style.bg_color = Color("264438")
	heading_style.border_color = Color("8d936f")
	heading_style.set_border_width_all(1)
	heading_style.border_width_bottom = 2
	heading_style.set_corner_radius_all(7)
	heading_style.content_margin_left = 16
	heading_style.content_margin_right = 16
	heading_style.content_margin_top = 4
	heading_style.content_margin_bottom = 5
	heading_plate.add_theme_stylebox_override("panel", heading_style)
	layout.add_child(heading_plate)
	var header_row = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 12)
	heading_plate.add_child(header_row)
	var heading_text = VBoxContainer.new()
	heading_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_text.add_theme_constant_override("separation", 0)
	header_row.add_child(heading_text)
	var header = Label.new()
	header.text = title
	header.add_theme_font_override("font", load("res://assets/fonts/CrimsonText-Regular.ttf"))
	header.add_theme_font_size_override("font_size", 34)
	header.add_theme_color_override("font_color", Color("f4dda6"))
	heading_text.add_child(header)
	if not subtitle.is_empty(): _text(heading_text, subtitle, 16, Color("ced5ba"))
	var emblem = Label.new()
	emblem.text = "E  /  II"
	emblem.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	emblem.add_theme_font_override("font", load("res://assets/fonts/CrimsonText-Regular.ttf"))
	emblem.add_theme_font_size_override("font_size", 20)
	emblem.add_theme_color_override("font_color", Color("d8c28b"))
	header_row.add_child(emblem)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	layout.add_child(scroll)
	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 7)
	scroll.add_child(content)
	var hints = Label.new()
	page_hints = hints
	hints.text = "[%s] Choose     [%s] Back     L1 / R1 · Tabs" % [router.hint("ui_accept"), router.hint("ui_cancel")]
	hints.add_theme_font_size_override("font_size", 16)
	hints.add_theme_color_override("font_color", Color("dfd6b5"))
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
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	var scroll = column.get_parent() as ScrollContainer
	# Start on the story, even when the focused button lies lower on the page.
	scroll.follow_focus = false
	var spread = HBoxContainer.new()
	spread.add_theme_constant_override("separation", 16)
	column.add_child(spread)
	var story_card = PanelContainer.new()
	story_card.custom_minimum_size.x = 330
	story_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var card_style = StyleBoxFlat.new()
	card_style.bg_color = Color("203a31")
	card_style.border_color = Color("768666")
	card_style.set_border_width_all(1)
	card_style.set_corner_radius_all(8)
	card_style.content_margin_left = 18
	card_style.content_margin_right = 18
	card_style.content_margin_top = 16
	card_style.content_margin_bottom = 16
	story_card.add_theme_stylebox_override("panel", card_style)
	spread.add_child(story_card)
	var story = VBoxContainer.new()
	story.add_theme_constant_override("separation", 14)
	story_card.add_child(story)
	_text(story, "THE RIVER MARCH", 16, Color("e3c987"))
	_text(story, "Three days ago, a carter delivered grain to Mere's End.\nToday, the crossing guards say the village isn't on their list.", 23)
	_text(story, "A mystery awaits beyond the crossing.", 17, Color("bbcbb7"))
	var actions = VBoxContainer.new()
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.size_flags_stretch_ratio = 1.3
	actions.add_theme_constant_override("separation", 6)
	spread.add_child(actions)
	_button(actions, "Begin the journey", _begin)
	_button(actions, "Explore the wider world", _open_campaign)
	_button(actions, "Calling · " + chosen_calling, func():
		chosen_calling = "Mage" if chosen_calling == "Fighter" else "Fighter"
		_show_title())
	var seed_row = HBoxContainer.new()
	actions.add_child(seed_row)
	_text(seed_row, "World seed", 19)
	seed_field = LineEdit.new()
	seed_field.text = chosen_seed
	seed_field.max_length = 8
	seed_field.custom_minimum_size = Vector2(180, 43)
	seed_field.text_changed.connect(func(value): chosen_seed = value)
	seed_row.add_child(seed_field)
	_button(actions, "Enter seed with controller", _seed_editor)
	_button(actions, "Roll a new world", func():
		chosen_seed = Crypto.new().generate_random_bytes(4).hex_encode().to_upper()
		_show_title())
	_button(actions, "Continue a saved journey", _load_menu, slot.is_empty() and store.slots().is_empty())
	_button(actions, "Settings & controls", func(): _settings_menu(true))
	_button(actions, "Credits & licenses", _credits)
	call_deferred("_initialise_journal_scroll", scroll)

func _open_campaign() -> void:
	get_tree().paused = false
	var campaign = load("res://src/app/campaign_app.gd").new()
	var packed = PackedScene.new()
	packed.pack(campaign)
	campaign.free()
	get_tree().change_scene_to_packed(packed)

func _credits() -> void:
	modal = "credits"
	var column = _page("Embervale 2", "Demo %s · Credits & licenses" % ProjectSettings.get_setting("application/config/version"))
	_text(column, "An original Embervale adventure by James.\nCharacters, creatures, nature and animations: KayKit by Kay Lousberg (CC0).\nBuildings: Kenney Fantasy Town Kit and Castle Kit (CC0). Medieval props: Quaternius (CC0).", 22)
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
	toast("The Wayfarer's Rest. The carter is in the inn yard.")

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

func _add_tab_strip(parent: VBoxContainer) -> void:
	# Tabs are a visual index; existing shoulder/keyboard controls and focus
	# order remain unchanged, including journal selection after rebuilding.
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	for i in TABS.size():
		var active = i == page_index
		var tab = PanelContainer.new()
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style = StyleBoxFlat.new()
		style.bg_color = Color("52654a") if active else Color("203a31")
		style.border_color = Color("e3c987") if active else Color("617963")
		style.set_border_width_all(1)
		style.border_width_bottom = 3 if active else 1
		style.set_corner_radius_all(5)
		style.content_margin_left = 5
		style.content_margin_right = 5
		style.content_margin_top = 3
		style.content_margin_bottom = 4
		tab.add_theme_stylebox_override("panel", style)
		row.add_child(tab)
		var label = Label.new()
		label.text = TABS[i]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", int(15 * settings.text_scale))
		label.add_theme_color_override("font_color", Color("fff2ca") if active else Color("c5d2be"))
		tab.add_child(label)

func _readable_hint(action: String) -> String:
	return router.hint(action).replace("BracketLeft", "[").replace("BracketRight", "]")

func _character_menu(tab: int = 0) -> void:
	modal = "character"
	page_index = posmod(tab, TABS.size())
	var column = _page(TABS[page_index], "%s · Seed %s" % [session.data.calling, session.manifest.seed])
	_add_tab_strip(column)
	var journal_scroll: ScrollContainer
	if TABS[page_index] == "Journal":
		journal_scroll = column.get_parent() as ScrollContainer
		# Focusing the first row during layout must not scroll the section heading
		# off-screen. Follow focus again once the initial page is positioned.
		journal_scroll.follow_focus = false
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
			_text(column, "%s · %.2f / %d hearts" % [session.data.calling, float(session.data.hp) / 4.0, int(session.max_hp() / 4)], 25)
			_text(column, "STR 14 · DEX 12 · CON 14 · INT 10 · WIS 10 · CHA 10" if session.data.calling == "Fighter" else "STR 8 · DEX 12 · CON 10 · INT 15 · WIS 13 · CHA 10")
			_text(column, "Slot 1 · Shove     Slot 2 · Defensive ward\nD-pad selects. L1 uses the selected ability.")
			for index in 2:
				_button(column, "Equip slot %d%s" % [index + 1, " · selected" if session.data.selected_ability == index else ""], func(): session.data.selected_ability = index; _character_menu(1))
		"Journal":
			var entries: Array[Dictionary] = session.quest_entries()
			for section in [["main", "MAIN QUESTS"], ["side", "SIDE QUESTS"]]:
				_text(column, section[1], 22, Color("e8c58d"))
				var found = false
				for quest in entries:
					if quest.kind != section[0]: continue
					found = true
					var quest_id: String = str(quest.id)
					if quest.state == "completed":
						_text(column, str(quest.title) + " · Completed", 20, Color("b1baa7"))
					else:
						var suffix = " · TRACKED" if quest.tracked else " · Select to track"
						var button = _button(column, str(quest.title) + suffix, func(): _select_quest(quest_id))
						button.name = "QuestButton_" + quest_id.replace("/", "_")
						_text(column, str(quest.objective), 18)
				if not found:
					_text(column, "No main quests yet." if section[0] == "main" else "No side quests discovered yet.", 18, Color("b1baa7"))
			if not session.tracked_quest_id().is_empty():
				if session.marker_target().is_empty():
					_text(column, "No marker in this area yet. Follow the objective and hints.", 18, Color("b1baa7"))
				var untrack = _button(column, "Stop tracking", func(): _select_quest(""))
				untrack.name = "QuestUntrack"
				_button(column, "Hint for tracked quest", func(): _hint_menu())
			if session.tracked_quest_id() == "main/receipt":
				var objectives: Dictionary = session.objectives()
				_text(column, "The grain delivery · " + objectives.delivery, 18)
				_text(column, "The missing village · " + objectives.investigation, 18)
				if not session.data.delivered: _button(column, "Hint for the delivery", func(): _hint_menu(0, "delivery"))
				if session.data.case_outcome.is_empty(): _button(column, "Hint for the investigation", func(): _hint_menu(0, "investigation"))
			_button(column, "Review your evidence", func(): _character_menu(3))
			_button(column, "Open the map", func(): _character_menu(4))
		"Evidence":
			var findings: Dictionary = session.supported()
			for id in findings:
				if findings[id]: _text(column, session.case_definition.inferences[id].proven, 20, Color("d9c38d"))
			for id in session.data.evidence:
				var evidence: Dictionary = session.case_definition.evidence[id]
				_button(column, evidence.title + " · " + evidence.source, func(): _evidence(id))
			if session.data.evidence.is_empty(): _text(column, "Inspect records and talk to the people along the road.")
		"Map":
			var map = MapView.new()
			current_map = map
			map.session = session
			map.world = world
			map.custom_minimum_size = Vector2(850, 355)
			column.add_child(map)
			_text(column, "Gold · you     Diamond · tracked objective (when known)     Pale · discovered places", 17)
		"Settings":
			_settings_content(column)
	_button(column, "Return to the road", _close)
	if journal_scroll != null: call_deferred("_initialise_journal_scroll", journal_scroll)

func _initialise_journal_scroll(scroll: ScrollContainer) -> void:
	if not is_instance_valid(scroll) or not scroll.is_inside_tree(): return
	scroll.scroll_vertical = 0
	scroll.follow_focus = true

func _select_quest(id: String) -> void:
	var previous: String = str(session.data.tracked_quest)
	if not session.track_quest(id): return
	if previous != str(session.data.tracked_quest): autosave_pending = true
	_character_menu(2)
	# Preserve a controller/keyboard player's position in the list after it is
	# rebuilt, including when selecting a side quest below the main quest.
	if not id.is_empty():
		var selected = modal_root.find_child("QuestButton_" + id.replace("/", "_"), true, false)
		if selected is Button: call_deferred("_focus_button", selected)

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
	for entry in [["text_scale", "Text size", 0.85, 1.4, 0.1], ["volume", "Sound level", 0.0, 1.0, 0.1]]:
		var row = HBoxContainer.new()
		column.add_child(row)
		_text(row, "%s · %.2f" % [entry[1], settings[entry[0]]], 19)
		for direction in [-1, 1]:
			_button(row, "−" if direction == -1 else "+", func():
				var value = snappedf(float(settings[entry[0]]) + direction * entry[4], 0.01)
				settings[entry[0]] = clampf(value, entry[2], entry[3])
				if entry[0] == "volume" and audio != null: audio.set_volume(settings.volume)
				_save_settings()
				_refresh_settings())
	if OS.is_debug_build():
		_button(column, "Controller emulation · " + ("ON" if router.emulation else "OFF") + " [F8]", func():
			router.emulation = not router.emulation
			router.clear()
			router.source = "controller" if router.emulation else "keyboard"
			_refresh_settings())
	_text(column, "Move · WASD / left stick     Aim · arrows / right stick\nE / lower face · interact     I / right face · inventory\nLMB / R2 · attack     RMB / L2 · guard\nQ / R1 · heavy     F / L1 · selected ability\n1, 2 / D-pad · ability slot     C / R3 · crouch\nShift / L3 · sprint     Space / upper face · jump", 17)
	if OS.is_debug_build(): _text(column, "Emulation · WASD move, K/L/J/I face buttons, Q/E shoulders, Z/X triggers, 1/2 stick clicks, 3/4 Select/Start, T/G/F/H D-pad.", 17)
	for action in ["interact", "inventory", "jump", "heavy", "ability"]:
		_button(column, "Rebind " + action + " · " + router.hint(action), func():
			router.pending_rebind = action
			toast("Press a key or controller button for " + action + "."))

func _refresh_settings() -> void:
	_theme()
	if modal == "character": _character_menu(5)
	else: _settings_menu(modal == "settings_title")

func _evidence(id: String, role: String = "", reply: String = "") -> void:
	modal = "evidence"
	evidence_return_role = role
	var record: Dictionary = session.case_definition.evidence[id]
	var column = _page(record.title, str(record.source))
	if not reply.is_empty(): _text(column, _format_quest_text(reply), 21, Color("d9c38d"))
	_text(column, record.text, 24)
	if role.is_empty():
		_button(column, "Back to evidence", func(): _character_menu(3))
	else:
		_button(column, "Continue talking", func(): _dialogue(role))
		_button(column, "Return to the road", _close)

func _hint_menu(level: int = 0, track: String = "") -> void:
	modal = "hint"
	var titles = {"delivery": "The grain delivery", "investigation": "The missing village"}
	var column = _page("A lead to follow", titles.get(track, "Current objective"))
	_text(column, session.current_hint(level, track), 24)
	if level < 2:
		_button(column, "Give me a more direct hint", func(): _hint_menu(level + 1, track))
	elif track != "delivery" and session.tracked_quest_id() == "main/receipt" and session.data.case_outcome.is_empty() and session.data.accepted:
		_button(column, "Show the mystery's solution…", _confirm_solution)
	_button(column, "Back to the journal", func(): _character_menu(2))

func _confirm_solution() -> void:
	modal = "solution_confirm"
	var column = _page("Reveal the solution?", "This reveals who changed the records and why.")
	_button(column, "Keep investigating", func(): _hint_menu(2))
	_button(column, "Reveal it", func():
		modal = "solution"
		var page = _page("What happened at Mere's End")
		_text(page, session.case_definition.truth)
		_button(page, "Return to the journal", func(): _character_menu(2)))

func _dialogue(role: String, reply: String = "", confronting: bool = false) -> void:
	if role == "ferryman" and session.unlock_quest("side/ferry"):
		autosave_pending = true
		toast("New side quest: The Ferryman’s Passenger. Open the journal to track it.")
	modal = "dialogue"
	modal_subject = role
	var script: Dictionary = quest_dialogue.roles[role]
	var name = session.manifest.names.get(role, role.capitalize())
	var column = _page(name, script.get("title", role.capitalize()))
	if confronting:
		_text(column, "You lay out the evidence", 18, Color("e8c58d"))
		var citations: Array[String] = []
		for inference in ["shipment", "signature", "authority", "rule"]:
			for id in session.manifest.clue_sources[inference]:
				if session.data.evidence.has(id):
					citations.append(session.case_definition.evidence[id].title)
					break
		_text(column, " · ".join(citations), 18)
	var line = reply if not reply.is_empty() else _dialogue_intro(script.intro, confronting)
	_text(column, _format_quest_text(line), 24)
	for id in script.choices:
		if not _choice_available(role, id, confronting): continue
		var choice: Dictionary = script.choices[id]
		var label = str(choice.label)
		if id == "buy_potion": label += " · %d gold" % (8 if session.data.delivered else 12)
		if id == "armour": label += " · 18 gold"
		var button = _button(column, _format_quest_text(label), func(): _choose_dialogue(role, id, choice))
		button.name = id
	if role == "reeve" and not confronting and session.data.case_outcome.is_empty() and session.can_conclude():
		var present = _button(column, "Show the reeve what you found", func(): _dialogue(role, "", true))
		present.name = "present_case"
	_button(column, "Leave", _close)

func _format_quest_text(line: String) -> String:
	for role in session.manifest.names:
		line = line.replace("{" + role + "}", session.manifest.names[role])
	return line

func _dialogue_intro(intro: Dictionary, confronting: bool) -> String:
	var state: Dictionary = session.data
	if state.get("completed", false) and intro.has("finished"): return intro.finished
	if state.ferry_done and intro.has("ferry_done"): return intro.ferry_done
	if not state.case_outcome.is_empty() and intro.has(state.case_outcome): return intro[state.case_outcome]
	if confronting and intro.has("ready"): return intro.ready
	if state.delivered and intro.has("delivered"): return intro.delivered
	if state.cargo == "player" and intro.has("cargo_player"): return intro.cargo_player
	if state.authority != "unsettled" and intro.has(state.authority): return intro[state.authority]
	if state.cart.status == "travelling" and intro.has("moving"): return intro.moving
	if state.accepted and intro.has("accepted"): return intro.accepted
	return intro.default

func _choice_available(role: String, id: String, confronting: bool) -> bool:
	var state: Dictionary = session.data
	match id:
		"accept": return role == "carter" and not state.accepted
		"route": return not state.delivered and state.cargo == "wagon" and state.authority == "unsettled"
		"signature": return state.accepted or state.evidence.has("receipt")
		"fane":
			return state.evidence.has("ledger") or state.evidence.has("signature") or state.evidence.has("blank_sign") or state.evidence.has("testimony")
		"materials": return session.manifest.profile == 0 and state.authority == "unsettled" and not state.materials_collected
		"agreement": return state.authority == "unsettled"
		"deliver": return state.cargo == "player" and not state.delivered
		"reward": return state.delivered and not state.reward_claimed
		"finish": return session.can_finish()
		"ferry": return not state.ferry_done
		"publish", "restitution": return confronting and state.case_outcome.is_empty() and session.can_conclude()
		"persuade": return state.case_outcome.is_empty() and not state.evidence.has("order") and not confronting
		"order": return not confronting
		"armour": return state.armour < 5
		_: return role != "reeve" or not confronting

func _choose_dialogue(role: String, id: String, choice: Dictionary) -> void:
	var reply = str(choice.get("guarded_reply", choice.get("reply", "")) if session.manifest.profile == 1 else choice.get("reply", ""))
	match id:
		"accept":
			_execute("accept")
			_evidence("receipt", role)
		"signature", "ledger", "tally", "testimony", "keeper", "order":
			_record(id, role, reply)
		"route":
			_dialogue(role, reply)
		"fane", "lantern_help":
			if session.add_evidence("fane_lead"): autosave_pending = true
			_dialogue(role, reply)
		"finish":
			if not session.can_finish(): return
			_execute("finish")
			_chronicle_end()
		"rest":
			if not world.player.safe_to_save():
				_interaction_feedback("Reach safe ground before resting.", false)
				return
			_execute("rest")
			_close()
		"ferry":
			_execute("ferry")
			_evidence("ferry", role)
		"materials", "agreement", "deliver", "reward", "publish", "restitution", "persuade", "buy_potion", "armour":
			_execute(id)
			_dialogue(role, reply)

func _chronicle_end() -> void:
	modal = "chronicle"
	var ending: Dictionary = quest_dialogue.ending
	var column = _page("A road remembered", "The receipt from Mere's End · Complete")
	for key in ["opening", session.data.case_outcome, session.data.authority, "hook"]:
		if ending.has(key): _text(column, _format_quest_text(ending[key]), 23)
	_button(column, "Return to the valley", _close)

func _record(id: String, role: String = "", reply: String = "") -> void:
	if session.add_evidence(id):
		last_message_seen = session.last_message
		_interaction_feedback(last_message_seen, true)
		autosave_pending = true
	if session.data.evidence.has(id): _evidence(id, role, reply)

func _execute(command: String) -> void:
	var result: Dictionary = session.command_result(command)
	last_message_seen = session.last_message
	_interaction_feedback(result.message, result.accepted)
	autosave_pending = true

func _interaction_feedback(message: String, accepted: bool) -> void:
	toast(message, accepted)
	if audio != null: audio.feedback(accepted)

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
			var column = _page("The grain wagon")
			if session.data.delivered:
				_text(column, "The sacks have been unloaded at Mere's End.")
			elif session.data.cargo == "player":
				_text(column, "You have the sacks. Take them to the storehouse on the east bank.")
			elif not session.data.cart.status in ["staging", "waiting"]:
				_text(column, "The wagon is moving. Wait for it to stop before unloading the grain.")
			else:
				_text(column, "These three sacks are today's delivery. Carry them south along the west bank to the footbridge, then north up the east bank to the storehouse at Mere's End.")
				_button(column, "Carry the grain to Mere's End", func(): _execute("take_cargo"); _close())
			_button(column, "Back to the road", _close)
		"repair": _execute("repair")
		"gate", "gate_east": _interaction_feedback(world.hold_gate_directions(id == "gate_east"), false)
		"blank_sign": _record("blank_sign")
		"stone":
			if session.data.lantern:
				_execute("stone")
				_evidence("stone")
			else:
				modal = "inspect"
				var column = _page("The old waystone")
				_text(column, "A border and arrow frame a blank space. Under them, smaller letters have been scratched by hand. ‘Past the river. Follow the chimneys.’", 24)
				_button(column, "Return to the road", _close)
		"lantern": _execute("lantern")
		"mechanism": _execute("mechanism")
		"register":
			_execute("register")
			if session.data.evidence.has("register"): _evidence("register")
		"cache": toast(session.collect_cache()); autosave_pending = true
		"descend":
			session.add_evidence("fane_lead")
			_portal("dungeon", Vector3(0, 0.15, 3))
			if not session.data.lantern: toast("The entry plaque points to the surveyor's lantern in the second chamber.")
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

func toast(message: String, accepted: Variant = null) -> void:
	if message.is_empty(): return
	var prefix = "" if accepted == null else ("✓  " if accepted else "×  ")
	var colour = Color("f6efd9") if accepted == null else (Color("e3edc5") if accepted else Color("ffd5a3"))
	toast_label.add_theme_color_override("font_color", colour)
	toast_label.text = prefix + message
	toast_time = 6.0
	print("EMBERVALE · " + message)

func hurt_flash() -> void:
	flash.color.a = 0.35

func _input(event: InputEvent) -> void:
	if router == null: return
	if event is InputEventMouseButton and event.pressed and modal == "character" and page_index == 4 and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_route("zoom_in" if event.button_index == MOUSE_BUTTON_WHEEL_UP else "zoom_out")
		get_viewport().set_input_as_handled()
		return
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
				elif modal in ["hint", "solution", "solution_confirm"]: _character_menu(2)
				elif modal == "evidence" and not evidence_return_role.is_empty(): _dialogue(evidence_return_role)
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
	var next = menu_buttons[posmod(index + direction, menu_buttons.size())]
	next.grab_focus()
	# The title begins at the top so its introduction stays visible. Once the
	# player navigates, reveal the focused action even at large text sizes.
	if modal == "title":
		var ancestor: Node = next.get_parent()
		while ancestor != null and not ancestor is ScrollContainer: ancestor = ancestor.get_parent()
		if ancestor is ScrollContainer: ancestor.call_deferred("ensure_control_visible", next)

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
		page_hints.text = "[%s] %s     [%s] Back" % [router.hint("ui_accept"), "Centre map" if modal == "character" and page_index == 4 else "Choose", router.hint("ui_cancel")]
		if modal == "character": page_hints.text += "     %s / %s · Tabs" % [_readable_hint("ui_prev"), _readable_hint("ui_next")]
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
	var bearing = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][posmod(roundi(-world.player.rotation.y / (PI / 4)), 8)]
	var conditions: String = "Indoors" if world.is_indoors() else session.weather()
	title_label.text = "%s  /  THE RIVER MARCH\n%s · %s · Facing %s" % [_location_name(), session.time_text(), conditions, bearing]
	hearts.set_health(int(session.data.hp), session.max_hp())
	resource_label.text = "Gold %d\nStamina %d    Magicka %d" % [session.data.coin, session.data.stamina, session.data.magicka]
	objective_label.text = session.status()
	controls_label.text = "[%s] Pack     [%s] Map\n[%s] %s" % [router.hint("inventory"), router.hint("map"), router.hint("ability"), "Shove" if session.data.selected_ability == 0 else "Ward"]
	_resize_hud_plates()
	var focus: Dictionary = world.focused()
	prompt_label.text = "[%s] %s" % [router.hint("interact"), focus.title] if not focus.is_empty() else ""
	world.show_evidence_focus(focus.get("id", ""))
	if session.last_message != last_message_seen:
		last_message_seen = session.last_message
		toast(last_message_seen)

func _location_name() -> String:
	if session.data.space == "dungeon": return "The Sunken Fane"
	var position: Vector3 = world.player.position
	if position.distance_to(Session.Generator.position(session.manifest, "recipient")) < 28: return "Mere's End"
	if position.distance_to(Session.Generator.position(session.manifest, "fane")) < 25: return "The Sunken Fane"
	var banks: Vector2 = session.river_edges(position.z)
	if position.x > banks.y: return "East bank"
	if position.x >= banks.x: return "River crossing"
	return session.manifest.home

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
