extends Node

const Session = preload("res://src/game/session.gd")
const World = preload("res://src/world/world.gd")
const Glyphs := preload("res://src/input/glyphs.gd")
const Router = preload("res://src/input/router.gd")
const Preferences = preload("res://src/input/preferences.gd")
const AudioSettings = preload("res://src/app/audio_settings.gd")
const Store = preload("res://src/save/store.gd")
const Music = preload("res://src/audio/music.gd")
const Soundscape = preload("res://src/audio/soundscape.gd")
const MapView = preload("res://src/app/map_view.gd")
const MiniMap = preload("res://src/app/minimap.gd")
const Navigation = preload("res://src/app/navigation_landmarks.gd")
const HeartMeter = preload("res://src/app/heart_meter.gd")
const Loot = preload("res://src/game/loot.gd")
const CombatHud = preload("res://src/app/combat_hud.gd")
const CharacterDetails = preload("res://src/app/character_details.gd")
const JourneyLoading = preload("res://src/app/journey_loading.gd")
const DeathGoldGuide = preload("res://src/app/death_gold_guide.gd")
const QuestGuide = preload("res://src/app/quest_guide.gd")

var session: RefCounted
var world: Node3D
var router: RefCounted
var store: RefCounted
var slot = ""
var settings := Preferences.DEFAULTS.duplicate()
var _preferences := Preferences.new()
var canvas: CanvasLayer
var journey_loading: ColorRect
var hud: Control
var modal_root: Control
var modal = "title"
var location_label: Label
var objective_label: Label
var hearts
var shortcut_label: Label
var combat_hud: Control
var toast_panel: Panel
var toast_label: Label
var toast_time = 0.0
var flash: ColorRect
var menu_buttons: Array[Button] = []
var page_hints: Label
var page_back: Button
var page_scroll: ScrollContainer
var scroll_motion = 0.0
var settings_from_title = false
var controls_source = ""
var capture_hint: Label
var seed_field: LineEdit
var chosen_calling = "Fighter"
var chosen_seed = "00000000"
var seed_draft = ""
var system_paused = false
var last_message_seen = ""
var autosave_pending = false
var page_index = 0
var ui_repeat = 0.0
var ui_direction = 0
var modal_subject = ""
var qa_mode = false
var stats: Array[float] = []
var music: Music
var audio: Node
var defeat_pending = false
var recovery_attempt = 0
var ui_theme: Theme
var current_map: Control
var minimap: Control
var death_gold_guide: Control
var quest_guide: Control
var load_from_title = false
var quest_dialogue: Dictionary
var evidence_return_role = ""
var evidence_from_journal = false
var hint_track = ""
const TABS = ["Inventory", "Character", "Journal", "Evidence", "Map"]

func _ready() -> void:
	Engine.max_fps = 30 if OS.has_feature("android") else 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	qa_mode = OS.has_feature("qa") or "--qa-local" in OS.get_cmdline_user_args()
	quest_dialogue = JSON.parse_string(FileAccess.get_file_as_string("res://content/quest_dialogue.json"))
	if not _hosted():
		_load_settings()
		router = Router.new(settings)
		_preferences.remember_live(settings)
		store = Store.new("user://qa_saves" if qa_mode else "user://saves")
		slot = str(settings.get("last_slot", ""))
	_theme()
	canvas = CanvasLayer.new()
	add_child(canvas)
	_build_hud()
	if _hosted():
		_close()
		return
	_new_world("00000000", "Fighter", false)
	_show_title()
	music = Music.new(true)
	add_child(music)
	audio = Soundscape.new()
	audio.app = self
	add_child(audio)
	Input.joy_connection_changed.connect(_joy_changed)
	for arg in OS.get_cmdline_user_args() if OS.is_debug_build() else []:
		if arg == "--emulate-controller": router.set_emulation(true)
		if arg == "--quick-start": _start_journey()

		if arg.begins_with("--capture="): _capture_later(arg.trim_prefix("--capture="))
	if OS.has_feature("qa") or "--qa-scenario" in OS.get_cmdline_user_args(): call_deferred("_run_qa")

func _hosted() -> bool:
	return false

func _theme() -> void:
	var theme = Theme.new()
	theme.default_font = preload("res://assets/fonts/Barlow-Regular.ttf")
	theme.default_font_size = _font_size(30)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var fill = {"normal": "293c35", "hover": "40534a", "pressed": "55583d", "disabled": "222d29", "focus": "00000000"}
		var edge = {"normal": "52665b", "hover": "b8a773", "pressed": "e6c885", "disabled": "3b4942", "focus": "ffdb86"}
		var style = _surface(Color(fill[state]), Color(edge[state]), 16, 10)
		if state == "focus":
			style.draw_center = false
			style.set_border_width_all(3)
		theme.set_stylebox(state, "Button", style)
	theme.set_color("font_color", "Button", Color("f6efd9"))
	theme.set_color("font_hover_color", "Button", Color("fff4d6"))
	theme.set_color("font_pressed_color", "Button", Color("fff9df"))
	theme.set_color("font_focus_color", "Button", Color("fff4d6"))
	theme.set_color("font_disabled_color", "Button", Color("a1aaa4"))
	theme.set_stylebox("normal", "LineEdit", _surface(Color("101c19"), Color("74867c"), 14, 8))
	theme.set_stylebox("focus", "LineEdit", _surface(Color.TRANSPARENT, Color("ffdb86"), 14, 8))
	theme.set_color("font_color", "LineEdit", Color("f6efd9"))
	ui_theme = theme

func _surface(fill: Color, edge: Color, horizontal: float, vertical: float) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = horizontal
	style.content_margin_right = horizontal
	style.content_margin_top = vertical
	style.content_margin_bottom = vertical
	return style

func _font_size(base: int) -> int:
	return roundi(base * float(settings.text_scale))

func _settings_path() -> String:
	return Preferences.path(qa_mode)

func _load_settings() -> void:
	_preferences.load_into(settings, _settings_path())

func _save_settings() -> void:
	settings.glyphs = router.profile
	if not slot.is_empty(): settings.last_slot = slot
	if not _preferences.save(settings, _settings_path()):
		toast("Could not save your settings. Changes apply for this session.")

func _build_hud() -> void:
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(hud)
	quest_guide = QuestGuide.new()
	hud.add_child(quest_guide)
	var vitals := VBoxContainer.new()
	vitals.position = Vector2(26, 24)
	vitals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals.add_theme_constant_override("separation", 3)
	hud.add_child(vitals)
	hearts = HeartMeter.new()
	hearts.name = "HeartMeter"
	hearts.left_aligned = true
	vitals.add_child(hearts)
	combat_hud = CombatHud.new()
	combat_hud.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vitals.add_child(combat_hud)
	location_label = _hud_badge(hud, Vector2(1, 0), Vector2(-24, 22), 24)
	minimap = MiniMap.new()
	minimap.name = "MiniMap"
	minimap.app = self
	minimap.anchor_left = 1
	minimap.anchor_right = 1
	minimap.offset_left = -236
	minimap.offset_right = -24
	minimap.offset_top = 82
	minimap.offset_bottom = 254
	hud.add_child(minimap)
	death_gold_guide = DeathGoldGuide.new()
	hud.add_child(death_gold_guide)
	objective_label = _hud_badge(hud, Vector2(0, 1), Vector2(24, -24), 27, 680)
	objective_label.add_theme_color_override("font_color", Color("ffe2a4"))
	shortcut_label = _hud_badge(hud, Vector2(1, 1), Vector2(-24, -24), 22, 460)
	var feedback = Control.new()
	feedback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	feedback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feedback.z_index = 20
	canvas.add_child(feedback)
	toast_label = _hud_badge(feedback, Vector2(0.5, 1), Vector2(0, -106), 25, 720)
	toast_panel = toast_label.get_parent()
	toast_panel.hide()
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flash = ColorRect.new()
	flash.color = Color(0.6, 0.08, 0.03, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(flash)

func _hud_badge(parent: Control, anchor: Vector2, offset: Vector2, font_size: int, wrap_width: float = 0.0) -> Label:
	var panel = Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _surface(Color("101b18ed"), Color("78887b"), 0, 0))
	parent.add_child(panel)
	panel.anchor_left = anchor.x
	panel.anchor_right = anchor.x
	panel.anchor_top = anchor.y
	panel.anchor_bottom = anchor.y
	panel.set_meta("offset", offset)
	panel.set_meta("wrap_width", wrap_width)
	panel.hide()
	var label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.set_position(Vector2(14, 6))
	label.add_theme_font_size_override("font_size", _font_size(font_size))
	label.add_theme_font_override("font", preload("res://assets/fonts/Barlow-Regular.ttf"))
	label.add_theme_color_override("font_color", Color("f6efd9"))
	label.add_theme_constant_override("line_spacing", 0)
	if wrap_width > 0.0: label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(label)
	return label

func _badge_text(label: Label, value: String, wrap_width := 0.0) -> void:
	var panel := label.get_parent()
	if wrap_width > 0.0 and panel.get_meta("wrap_width") != wrap_width:
		panel.set_meta("wrap_width", wrap_width)
	elif label.text == value:
		return
	if label == shortcut_label:
		Glyphs.prompt(label, value, router.uses_controller())
	else:
		label.text = value
	_layout_badge(label)

func _layout_badge(label: Label) -> void:
	var panel := label.get_parent() as Panel
	panel.visible = not label.text.is_empty()
	if not panel.visible: return
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var extent := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var wrap_width: float = panel.get_meta("wrap_width")
	if label == shortcut_label: extent = extent.max(label.custom_minimum_size)
	var width := ceilf(extent.x) + 2.0
	if wrap_width > 0.0 and width > wrap_width:
		width = wrap_width
		extent = font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size,
			-1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
	label.size = Vector2(width, ceilf(extent.y) + 2.0)
	var size := Vector2(width + 28.0, ceilf(extent.y) + 14.0)
	var offset: Vector2 = panel.get_meta("offset")
	var left := offset.x - size.x * panel.anchor_left
	var top := offset.y - size.y if panel.anchor_top == 1.0 else offset.y
	panel.offset_left = left
	panel.offset_right = left + size.x
	panel.offset_top = top
	panel.offset_bottom = top + size.y

func _resize_hud_text() -> void:
	for entry in [[location_label, 24], [objective_label, 27], [shortcut_label, 22], [toast_label, 25]]:
		var label: Label = entry[0]
		label.add_theme_font_size_override("font_size", _font_size(entry[1]))
		_layout_badge(label)

func _new_world(seed_text: String, calling: String, new_session: bool = true) -> void:
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
	if new_session or session == null:
		session = Session.new(seed_text, calling)
		recovery_attempt = 0
	world = _create_district_world(session)
	add_child(world)

func _create_district_world(active_session: RefCounted) -> Node3D:
	var district_world = World.new()
	district_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	district_world.app = self
	district_world.session = active_session
	district_world.router = router
	return district_world

func playing() -> bool:
	return modal.is_empty() and not system_paused and not defeat_pending and session != null

func _pause_state() -> void:
	get_tree().paused = not playing()
	if audio != null: audio.update_pause()
	hud.visible = modal.is_empty()
	if is_instance_valid(world) and not playing():
		world.show_interaction_focus({})
		world.show_evidence_focus("")
	if is_instance_valid(toast_panel): toast_panel.visible = modal.is_empty() and toast_time > 0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	router.clear()

func _page(title: String, subtitle: String = "") -> VBoxContainer:
	if is_instance_valid(modal_root):
		modal_root.hide()
		if modal_root.get_parent() == canvas: canvas.remove_child(modal_root)
		modal_root.queue_free()
	menu_buttons.clear()
	scroll_motion = 0.0
	modal_root = Control.new()
	modal_root.theme = ui_theme
	modal_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(modal_root)
	var shade = ColorRect.new()
	shade.color = Color("101916e8")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_root.add_child(shade)
	var panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var side_margin := 24 if modal == "character" and page_index == 4 else 94
	panel.offset_left = side_margin
	panel.offset_right = -side_margin
	panel.offset_top = 22
	panel.offset_bottom = -22
	panel.add_theme_stylebox_override("panel", _surface(Color("182520"), Color("52685c"), 28, 15))
	modal_root.add_child(panel)
	var layout = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	panel.add_child(layout)
	if modal == "character":
		_add_tab_strip(layout)
	else:
		var header = Label.new()
		header.text = title
		header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		header.add_theme_font_override("font", preload("res://assets/fonts/CrimsonText-Regular.ttf"))
		header.add_theme_font_size_override("font_size", _font_size(54 if modal == "title" else 42))
		header.add_theme_color_override("font_color", Color("ffe1a2"))
		layout.add_child(header)
		if not subtitle.is_empty(): _text(layout, subtitle, 24, Color("cad4ca"))
	page_scroll = ScrollContainer.new()
	page_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page_scroll.follow_focus = true
	layout.add_child(page_scroll)
	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 9)
	page_scroll.add_child(content)
	var footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	layout.add_child(footer)
	page_hints = _text(footer, "", 24, Color("cad4ca"))
	page_back = Button.new()
	page_back.focus_mode = Control.FOCUS_NONE
	page_back.size_flags_vertical = Control.SIZE_SHRINK_END
	page_back.custom_minimum_size.y = 52
	page_back.pressed.connect(_back)
	footer.add_child(page_back)
	page_back.visible = modal != "title"
	_update_page_hints()
	_pause_state()
	return content

func _text(parent: Node, text: String, size: int = 28, colour: Color = Color("e2dfcb")) -> Label:
	var label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if parent is HBoxContainer:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.custom_minimum_size.x = 180
	label.add_theme_font_size_override("font_size", _font_size(size))
	label.add_theme_color_override("font_color", colour)
	parent.add_child(label)
	return label

func _button(parent: Node, text: String, callback: Callable, disabled: bool = false) -> Button:
	var button = Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 62
	button.disabled = disabled
	parent.add_child(button)
	button.pressed.connect(callback)
	if not disabled:
		menu_buttons.append(button)
		if menu_buttons.size() == 1: call_deferred("_focus_button", button)
	return button

func _show_title() -> void:
	modal = "title"
	var column = _page("Embervale 2")
	var spread = HBoxContainer.new()
	spread.add_theme_constant_override("separation", 48)
	column.add_child(spread)
	var actions = VBoxContainer.new()
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_theme_constant_override("separation", 10)
	spread.add_child(actions)
	var slots: Array[String] = store.slots()
	if not slots.is_empty(): _button(actions, "Continue", _load_menu).name = "ContinueJourney"
	_button(actions, "New journey", _start_journey)
	_button(actions, "Campaign title", _open_campaign)
	_button(actions, "Settings", func(): _settings_menu(true))
	_button(actions, "Advanced", _journey_options)
	var story = VBoxContainer.new()
	story.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story.add_theme_constant_override("separation", 12)
	spread.add_child(story)
	_text(story, "The River March", 32, Color("ffe1a2"))
	_text(story, "Three days ago, a carter delivered grain to Mere’s End. Today, the guards say the village isn’t on their list.", 28, Color("cad4ca"))

func _journey_options() -> void:
	modal = "journey_options"
	var column = _page("Advanced")
	_button(column, "Calling  ·  " + chosen_calling, func():
		chosen_calling = "Mage" if chosen_calling == "Fighter" else "Fighter"
		_journey_options())
	_button(column, "Edit seed  ·  " + chosen_seed, _seed_editor)
	_button(column, "Randomise seed", func():
		chosen_seed = Crypto.new().generate_random_bytes(4).hex_encode().to_upper()
		_journey_options()
		call_deferred("_focus_button", menu_buttons[2]))
	_button(column, "Credits & licences", _credits)

func _open_campaign() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/campaign.tscn")

func _credits() -> void:
	modal = "credits"
	var column = _page("Credits & licences", "Embervale 2  ·  %s" % ProjectSettings.get_setting("application/config/version"))
	_text(column, "An original Embervale adventure by James.")
	_text(column, "Characters, skeletons and scenery by Kay Lousberg (KayKit). Goblin, ogre, troll and wraith models and animations by Quaternius. Buildings by Kenney. These assets are CC0.")
	_text(column, "Bell Warden base by Q2DENJINDREW. Goose champions based on Plewr’s goose. Bell, burial guardian, gate ogre and cauldron bases by Quaternius. These source models are CC0.")
	_text(column, "Made with Godot. Barlow by Jeremy Tribby and Crimson Text by Sebastian Kosch.")
	for entry in [["Godot", "Godot-LICENSE.txt"], ["Barlow", "Barlow-OFL.txt"], ["Crimson Text", "CrimsonText-OFL.txt"]]:
		_button(column, entry[0] + " licence", func(): _licence(entry[0], entry[1]))

func _licence(title: String, file: String) -> void:
	modal = "licence"
	var column = _page(title)
	_text(column, FileAccess.get_file_as_string("res://assets/licenses/" + file), 25)

func _seed_editor(index: int = 0) -> void:
	if modal != "seed": seed_draft = chosen_seed
	modal = "seed"
	var column = _page("World seed")
	var seed_row = HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 14)
	column.add_child(seed_row)
	seed_field = LineEdit.new()
	seed_field.text = seed_draft
	seed_field.max_length = 8
	seed_field.custom_minimum_size = Vector2(200, 58)
	seed_field.text_changed.connect(func(value): seed_draft = value)
	seed_row.add_child(seed_field)
	_text(seed_row, "Digit %d / 8" % (index + 1), 26)
	var grid = GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	for digit in "0123456789ABCDEF":
		var button = _button(grid, digit, func():
			var padded = seed_draft.rpad(8, "0")
			seed_draft = padded.substr(0, index) + digit + padded.substr(index + 1)
			if index == 7: _keep_seed()
			else: _seed_editor(index + 1))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(column, "Use seed", _keep_seed)
	seed_field.text_submitted.connect(func(_value): _keep_seed())

func _keep_seed() -> void:
	var seed = Session.Generator.canonical_seed(seed_draft)
	if seed.is_empty():
		toast("Use eight digits from 0–9 or A–F.")
		return
	chosen_seed = seed
	_journey_options()

func _start_journey() -> void:
	if is_instance_valid(journey_loading): return
	if Session.Generator.canonical_seed(chosen_seed).is_empty():
		_begin()
		return
	journey_loading = JourneyLoading.new()
	journey_loading.theme = ui_theme
	canvas.add_child(journey_loading)
	router.clear()
	await journey_loading.wait_for_frame()
	if not is_inside_tree(): return
	_begin()
	journey_loading.hide()
	journey_loading.queue_free()
	journey_loading = null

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
	var column = _page("Paused", "%s  ·  %s" % [_location_name(), session.time_text()])
	_button(column, "Resume", _close)
	_button(column, "Save checkpoint", func(): _save(true))
	_button(column, "Load checkpoint", _load_menu)
	_button(column, "Settings", _settings_menu)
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
	var column = _page("Saved journeys")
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
			toast("Checkpoint loaded"))
	if slots.is_empty(): _text(column, "No saved journeys")

func _add_tab_strip(parent: VBoxContainer) -> void:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	for i in TABS.size():
		var tab = Button.new()
		tab.text = TABS[i]
		tab.focus_mode = Control.FOCUS_NONE
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = 53
		if i == page_index:
			var active = _surface(Color("47543b"), Color("e7c782"), 12, 6)
			active.border_width_bottom = 4
			for state in ["normal", "hover", "pressed"]: tab.add_theme_stylebox_override(state, active)
		row.add_child(tab)
		tab.pressed.connect(func(): _character_menu(i))

func _readable_hint(action: String) -> String:
	return router.hint(action).replace("BracketLeft", "[").replace("BracketRight", "]").replace("Escape", "Esc")

func _menu_player() -> CharacterBody3D:
	return world.player

func _character_menu(tab: int = 0, feedback: String = "") -> void:
	modal = "character"
	page_index = posmod(tab, TABS.size())
	var column = _page(TABS[page_index])
	match TABS[page_index]:
		"Inventory":
			_text(column, "%d gold  ·  %d healing draughts" % [session.data.coin, session.data.potions], 30, Color("ffe1a2"))
			_button(column, "Drink a healing draught", func(): _execute("potion"); _character_menu(0))
			if Loot.equipped_gear(session.data).is_empty():
				_text(column, "Iron sword & shield" if session.data.calling == "Fighter" else "Ash staff & traveller’s robe")
			if session.data.lantern: _text(column, "Surveyor’s lantern")
			if session.data.cargo == "player": _text(column, "Grain for Mere’s End")
			if session.data.materials: _text(column, "Bridge timber and iron pins")
			_add_inventory_actions(column)
		"Character":
			CharacterDetails.summary(column, session, _menu_player(), router, _text)
			if not feedback.is_empty(): _text(column, feedback, 24, Color("ffe1a2"))
			for index in 2:
				var ability: String = CharacterDetails.Combat.ability_name(session.data, index)
				if session.data.selected_ability == index: ability += "  ·  Equipped"
				var button = _button(column, ability, func():
					session.data.selected_ability = index
					_character_menu(1)
					call_deferred("_focus_button", menu_buttons[index]))
				if session.data.selected_ability == index:
					button.add_theme_color_override("font_color", Color("ffe1a2"))
			var training := CharacterDetails.guided_training(session)
			if not training.is_empty():
				_button(column, CharacterDetails.TRAINING_ACTIONS[training], _allocate_attribute.bind(training, true))
				var preview := _text(column, CharacterDetails.training_preview(session.data, training), 23)
				preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			CharacterDetails.add_technique(column, session.data, _text, _button, _equip_technique)
			_button(column, "Character details", _character_details)
		"Journal":
			page_scroll.follow_focus = false
			_journal_content(column)
			call_deferred("_initialise_journal_scroll", page_scroll)
		"Evidence":
			for id in session.data.evidence:
				var evidence: Dictionary = session.case_definition.evidence[id]
				_button(column, evidence.title, func(): _evidence(id, "", "", true))
			if session.data.evidence.is_empty(): _text(column, "No evidence collected")
			else:
				var findings: Dictionary = session.supported()
				for id in findings:
					if findings[id]: _text(column, session.case_definition.inferences[id].proven, 26, Color("ffe1a2"))
		"Map":
			var map = MapView.new()
			map.text_scale = float(settings.text_scale)
			current_map = map
			map.session = session
			map.world = world
			map.death_gold_position = death_gold_waypoint().get("position", Vector3.INF)
			map.refuge_landmarks = _local_respawn_landmarks()
			map.size_flags_vertical = Control.SIZE_EXPAND_FILL
			# A map is interactive, so it fills the space unsuited to menu scrolling.
			var map_area = page_scroll.get_parent()
			page_scroll.hide()
			map_area.add_child(map)
			map_area.move_child(map, page_scroll.get_index() + 1)
			map.inspection = MapView.WorldAtlas.MapInspection.new()
			map_area.add_child(map.inspection)
			map.inspection.setup(map, map.text_scale)
			map_area.move_child(map.inspection, map.get_index() + 1)

func _add_inventory_actions(_column: VBoxContainer) -> void:
	pass

func _character_details(focus_id: String = "", feedback: String = "") -> void:
	modal = "character_details"
	var column := _page("Character details")
	page_scroll.follow_focus = not focus_id.is_empty()
	CharacterDetails.populate(column, session, _menu_player(), _text, _button, _allocate_attribute, focus_id, feedback)
	if focus_id.is_empty(): call_deferred("_initialise_journal_scroll", page_scroll)

func _allocate_attribute(id: String, guided: bool = false) -> void:
	var previous: Dictionary = session.data.duplicate(true)
	var feedback: String
	if not session.level_attribute(id):
		feedback = "There is no point available for this attribute."
	elif not _save(false):
		session.data.assign(previous)
		feedback = store.error
	else:
		feedback = "%s increased." % CharacterDetails.Progression.ATTRIBUTES[id]
	if guided: _character_menu(1, feedback)
	else: _character_details(id, feedback)

func _equip_technique(alternate: bool) -> void:
	var equipped := CharacterDetails.equip_technique(session.data, alternate, _save.bind(false))
	var feedback: String = CharacterDetails.technique_equipped_feedback(session.data, router) if equipped else store.error
	_character_menu(1, feedback)
	if equipped: call_deferred("_focus_button", menu_buttons[session.data.selected_ability])

func _journal_content(column: VBoxContainer) -> void:
	var entries: Array[Dictionary] = session.quest_entries()
	for section in [["main", "Main quests"], ["side", "Side quests"]]:
		var showed_heading = false
		for quest in entries:
			if quest.kind != section[0]: continue
			if not showed_heading:
				_text(column, section[1], 26, Color("ffe1a2"))
				showed_heading = true
			var quest_id: String = str(quest.id)
			if quest.state == "completed":
				_text(column, str(quest.title) + "  ·  Completed", 26, Color("bdcbbf"))
			else:
				var suffix = "  ·  Tracked" if quest.tracked else ""
				var button = _button(column, str(quest.title) + suffix, func(): _select_quest(quest_id))
				button.name = "QuestButton_" + quest_id.replace("/", "_")
				if quest.tracked: _text(column, str(quest.objective), 28)
	if entries.is_empty(): _text(column, "No quests yet")
	if not session.tracked_quest_id().is_empty():
		_button(column, "Hint", func(): _hint_menu())
		if session.tracked_quest_id() == "main/receipt":
			_button(column, "Quest leads", _quest_leads).name = "QuestLeads"
		var untrack = _button(column, "Stop tracking", func(): _select_quest(""))
		untrack.name = "QuestUntrack"

func _quest_leads() -> void:
	modal = "quest_leads"
	var column = _page("Quest leads")
	var objectives: Dictionary = session.objectives()
	_text(column, "The grain delivery", 28, Color("ffe1a2"))
	_text(column, objectives.delivery)
	if not session.data.delivered: _button(column, "Delivery hint", func(): _hint_menu(0, "delivery"))
	_text(column, "The missing village", 28, Color("ffe1a2"))
	_text(column, objectives.investigation)
	if session.data.case_outcome.is_empty(): _button(column, "Investigation hint", func(): _hint_menu(0, "investigation"))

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
	settings_from_title = from_title
	modal = "settings"
	var column = _page("Settings")
	AudioSettings.build(column, settings, _save_settings, _button, audio)
	_setting_stepper(column, "text_scale", "Text size", 0.85, 1.4)
	_setting_stepper(column, "bob", "Motion effects", 0.0, 1.0, 1.0)
	_button(column, "Controls", _controls_menu)
	_button(column, "Advanced", _advanced_settings)

func _setting_stepper(column: VBoxContainer, key: String, title: String, minimum: float, maximum: float, step: float = 0.1) -> void:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	var value = float(settings[key])
	_text(row, "%s  ·  %d%%" % [title, roundi(value * 100.0)])
	for direction in [-1, 1]:
		var button = _button(row, "−" if direction == -1 else "+", func():
			settings[key] = clampf(snappedf(float(settings[key]) + direction * step, 0.01), minimum, maximum)
			_save_settings()
			_refresh_settings())
		button.custom_minimum_size.x = 72
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.tooltip_text = ("Decrease " if direction == -1 else "Increase ") + title.to_lower()

func _controls_menu() -> void:
	modal = "controls"
	var column = _page("Controls")
	for row: String in router.control_reference(_hosted()):
		Glyphs.control_reference(_text(column, "", 27), row)

func _advanced_settings() -> void:
	modal = "settings_advanced"
	var column = _page("Advanced settings")
	_button(column, "Lower face button  ·  " + ("A" if router.profile == "south_a" else "B"), func():
		router.profile = "south_b" if router.profile == "south_a" else "south_a"
		_save_settings()
		_refresh_settings())
	_button(column, "Rebind controls", _rebind_menu)
	if OS.is_debug_build():
		_button(column, "Controller emulation  ·  " + ("On" if router.emulation else "Off"), func():
			router.set_emulation(not router.emulation)
			_refresh_settings())
		if router.emulation:
			_text(column, "Face K/L/J/I  ·  Shoulders Q/E  ·  Triggers Z/X
Stick clicks 1/2  ·  Select/Start 3/4  ·  D-pad T/G/F/H", 26)

func _rebind_menu(focus_action := "") -> void:
	modal = "rebind"
	var column = _page("Rebind controls")
	controls_source = router.source
	capture_hint = _text(column, "Choose an action to change its binding.")
	for action: String in Router.REBIND_ACTIONS:
		var button := _button(column, "%s  ·  %s" % [Router.REBIND_ACTIONS[action], router.rebind_hint(action)], func():
			router.pending_rebind = action
			capture_hint.text = router.rebind_capture_hint())
		Glyphs.button(button, button.text, router.uses_controller() and not Router.KEYBOARD_COMBAT_ACTIONS.has(action))
		if action == focus_action: call_deferred("_focus_button", button)
	_button(column, "Restore default bindings", _confirm_binding_reset)


func _confirm_rebind() -> void:
	modal = "rebind_confirm"
	var column := _page("Confirm binding")
	Glyphs.prompt(_text(column, ""), "%s  ·  %s" % [Router.REBIND_ACTIONS[router.pending_rebind],
		router.rebind_candidate_hint()], router.rebind_candidate is InputEventJoypadButton)
	_text(column, "If that input is assigned to another action, the two bindings swap.")
	_button(column, "Apply binding", func():
		var action: String = router.confirm_rebind()
		_rebind_menu(action)
		_save_settings())
	_button(column, "Cancel", _cancel_rebind)


func _cancel_rebind() -> void:
	_rebind_menu(router.cancel_rebind())


func _confirm_binding_reset() -> void:
	modal = "rebind_reset"
	var column := _page("Restore bindings?")
	_text(column, "Restore the default keyboard and gamepad bindings?")
	_button(column, "Keep my bindings", _rebind_menu)
	_button(column, "Restore defaults", func():
		router.reset_bindings()
		_rebind_menu()
		_save_settings())


func _refresh_settings() -> void:
	var focus = get_viewport().gui_get_focus_owner()
	var index = menu_buttons.find(focus)
	var scroll_position := page_scroll.scroll_vertical
	_theme()
	_resize_hud_text()
	match modal:
		"settings": _settings_menu(settings_from_title)
		"settings_advanced": _advanced_settings()
		"rebind": _rebind_menu()
	if index >= 0 and index < menu_buttons.size():
		_restore_settings_focus.call_deferred(page_scroll, menu_buttons[index], scroll_position)


func _restore_settings_focus(scroll: ScrollContainer, button: Button, scroll_position: int) -> void:
	if scroll != page_scroll or not is_instance_valid(button): return
	scroll.scroll_vertical = scroll_position
	_focus_button(button)

func _evidence(id: String, role: String = "", reply: String = "", from_journal: bool = false) -> void:
	modal = "evidence"
	evidence_return_role = role
	evidence_from_journal = from_journal
	var record: Dictionary = session.case_definition.evidence[id]
	var column = _page(record.title, str(record.source))
	page_scroll.follow_focus = false
	if not reply.is_empty(): _text(column, _format_quest_text(reply), 21, Color("d9c38d"))
	_text(column, record.text)
	if not role.is_empty(): _button(column, "Leave", _close)

func _hint_menu(level: int = 0, track: String = "") -> void:
	modal = "hint"
	hint_track = track
	var titles = {"delivery": "The grain delivery", "investigation": "The missing village"}
	var column = _page("Hint", titles.get(track, ""))
	_text(column, session.current_hint(level, track), 24)
	if level < 2:
		_button(column, "More detail", func(): _hint_menu(level + 1, track))
	elif track != "delivery" and session.tracked_quest_id() == "main/receipt" and session.data.case_outcome.is_empty() and session.data.accepted:
		_button(column, "Show the mystery's solution…", _confirm_solution)

func _confirm_solution() -> void:
	modal = "solution_confirm"
	var column = _page("Reveal the solution?", "This reveals who changed the records and why.")
	_button(column, "Keep investigating", func(): _hint_menu(2, hint_track))
	_button(column, "Reveal it", func():
		modal = "solution"
		var page = _page("What happened at Mere's End")
		_text(page, session.case_definition.truth))

func _dialogue(role: String, reply: String = "", confronting: bool = false) -> void:
	if role == "ferryman" and session.unlock_quest("side/ferry"):
		autosave_pending = true
		toast("New side quest: The Ferryman’s Passenger. Open the journal to track it.")
	modal = "dialogue"
	modal_subject = role
	var script: Dictionary = quest_dialogue.roles[role]
	var name = session.manifest.names.get(role, role.capitalize())
	var column = _page(name, script.get("title", role.capitalize()))
	page_scroll.follow_focus = false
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
	_text(column, _format_quest_text(line), 28)
	for id in script.choices:
		if not _choice_available(role, id, confronting): continue
		var choice: Dictionary = script.choices[id]
		var label = str(choice.label)
		if id == "buy_potion": label += " · %d gold" % session.potion_price()
		if id == "armour": label += " · 18 gold"
		var button = _button(column, _format_quest_text(label), func(): _choose_dialogue(role, id, choice))
		button.name = id
	if role == "innkeeper" and session.has_hush():
		if session.data.has("dawn_quest"):
			var offer := _text(column, Loot.item("stone_draught").description, 22)
			offer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_button(column, "Buy a stone draught · %d gold" % Session.STONE_DRAUGHT_PRICE,
				_choose_dialogue.bind(role, "buy_stone_draught", {}))
		var wait := _button(column, "Rest until dusk", func(): _choose_dialogue(role, "rest_until_dusk", {}))
		wait.name = "rest_until_dusk"
	if role == "reeve" and not confronting and session.data.case_outcome.is_empty() and session.can_conclude():
		var present = _button(column, "Show the reeve what you found", func(): _dialogue(role, "", true))
		present.name = "present_case"
	_button(column, "Leave", _close)
	call_deferred("_initialise_journal_scroll", page_scroll)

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
		"rest", "rest_until_dusk":
			if not world.player.safe_to_save():
				_interaction_feedback("Reach safe ground before resting.", false)
				return
			_execute(id)
			_close()
		"ferry":
			_execute("ferry")
			if session.data.ferry_done: _evidence("ferry", role)
			else: _dialogue(role)
		"materials", "agreement", "deliver", "reward", "publish", "restitution", "persuade", "buy_potion", "buy_stone_draught", "armour":
			_execute(id)
			_dialogue(role, reply)

func _chronicle_end() -> void:
	modal = "chronicle"
	var ending: Dictionary = quest_dialogue.ending
	var column = _page("A road remembered", "The receipt from Mere's End · Complete")
	for key in ["opening", session.data.case_outcome, session.data.authority, "hook"]:
		if ending.has(key): _text(column, _format_quest_text(ending[key]), 23)
	_add_chronicle_actions(column)

func _add_chronicle_actions(column: VBoxContainer) -> void:
	_button(column, "Return to the valley", _close)

func _record(id: String, role: String = "", reply: String = "") -> void:
	if session.add_evidence(id):
		last_message_seen = session.last_message
		_interaction_feedback(last_message_seen, true)
		autosave_pending = true
	if session.data.evidence.has(id): _evidence(id, role, reply)

func _execute(command: String) -> void:
	var first_check: bool = command == "persuade" and not session.data.checks.has("reeve")
	var checkpoint: bool = first_check or command == "buy_stone_draught" or (command == "ferry" and session.data.has("dawn_quest"))
	var previous: Dictionary = session.data.duplicate(true) if checkpoint else {}
	var previous_message: String = session.last_message
	var result: Dictionary = session.command_result(command)
	if checkpoint and (first_check or result.accepted) and not _save(false):
		session.data.assign(previous)
		session.last_message = previous_message
		_interaction_feedback(store.error, false)
		return
	last_message_seen = session.last_message
	_interaction_feedback(result.message, result.accepted)
	if not checkpoint: autosave_pending = true

func _interaction_feedback(message: String, accepted: bool) -> void:
	toast(message, accepted)
	if audio != null: audio.feedback(accepted)

func _interact(focus: Dictionary = {}) -> void:
	if focus.is_empty(): focus = world.focused()
	if focus.is_empty(): return
	var id = str(focus.id)
	if focus.kind == "npc":
		_dialogue(id)
		return
	match id:
		"dawn_alarm", "dawn_ward": _act_on_dawn_opening(id)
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
		"cache", "death_gold": _collect_death_gold()
		"descend":
			var dawn: bool = session.data.has("dawn_quest")
			if not dawn: session.add_evidence("fane_lead")
			_portal("dungeon", Session.FANE_ENTRY)
			if not session.data.lantern:
				toast("The lantern is in the next chamber." if dawn else "Look for the surveyor’s lantern in the second chamber.")
		"ascend", "archive_stair": _portal("surface", Session.Generator.position(session.manifest, "fane") + Vector3(0, 0.15, -6))
		"shortcut":
			if session.data.mechanism: _portal("surface", Session.Generator.position(session.manifest, "stone") + Vector3(0, 0.15, 3))
			else: toast("The sealed way responds to the chamber's mechanism.")

func _act_on_dawn_opening(id: String) -> void:
	if not world.player.safe_to_save():
		_interaction_feedback("Reach solid ground before using the signal.", false)
		return
	var previous: Dictionary = session.data.duplicate(true)
	var result: Dictionary = session.dawn_opening_action(id)
	if not result.accepted:
		_interaction_feedback(result.message, false)
		return
	if id == "dawn_ward":
		result.message += Session.milestone_note(session.data, "inn_defence") + " An alternate technique is available in Character."
	if not _save(false):
		session.data.assign(previous)
		_interaction_feedback(store.error, false)
		return
	if id == "dawn_ward": world.take_surface_village()
	world.refresh_dawn_opening()
	_interaction_feedback(result.message, true)

func _portal(space: String, position: Vector3) -> void:
	session.data.space = space
	session.data.position = [position.x, position.y, position.z]
	session.data.yaw = 0.0
	session.data.pitch = 0.0
	_new_world(session.manifest.seed, session.data.calling, false)
	autosave_pending = true

func death_gold_position() -> Vector3:
	return session.death_gold_position()

func _local_respawn_landmarks() -> Array[Dictionary]:
	return [{"position": session.local_respawn_position(), "name": session.local_respawn_name().capitalize(),
		"kind": "active_respawn_refuge"}]

func death_gold_amount() -> int:
	return int(session.data.death_cache.get("coin", 0))

func death_gold_waypoint() -> Dictionary:
	var point := death_gold_position()
	if point.is_finite(): return {"position": point}
	if death_gold_amount() == 0: return {}
	if session.data.space == "dungeon":
		return {"position": Vector3(0, 0, 5), "via": "Surface stair"}
	return {"position": Session.Generator.position(session.manifest, "fane") + Vector3(0, 0, -3),
		"via": "Fane entrance"}

func _collect_death_gold() -> void:
	if world.player.death_gold_focus("cache").is_empty(): return
	var message: String = session.collect_cache(world.player.position)
	if message.is_empty(): return
	autosave_pending = true
	if world.player.safe_to_save(): _save(false)
	_interaction_feedback(message, true)

func defeat(point: Vector3 = Vector3.INF) -> void:
	if defeat_pending: return
	defeat_pending = true
	session.defeat(point if point.is_finite() else world.player.position)
	call_deferred("_restore_after_defeat")

func _restore_after_defeat() -> void:
	defeat_pending = false
	_new_world(session.manifest.seed, session.data.calling, false)
	_close()
	autosave_pending = true
	last_message_seen = session.last_message
	var message: String = session.last_message
	if not slot.is_empty() and not _save_defeat_checkpoint(): message += " " + store.error
	toast(message)

func _save_defeat_checkpoint() -> bool:
	if not store.save_session(session, slot): return false
	autosave_pending = false
	return true

func toast(message: String, accepted: Variant = null) -> void:
	if message.is_empty(): return
	var prefix = "" if accepted == null else ("✓  " if accepted else "×  ")
	var colour = Color("f6efd9") if accepted == null else (Color("e3edc5") if accepted else Color("ffd5a3"))
	toast_label.add_theme_color_override("font_color", colour)
	_badge_text(toast_label, prefix + message)
	toast_panel.visible = modal.is_empty()
	toast_time = 6.0
	print("EMBERVALE · " + message)

func hurt_flash() -> void:
	flash.color.a = 0.35

func _input(event: InputEvent) -> void:
	if router == null: return
	if is_instance_valid(journey_loading):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not modal.is_empty() and event.physical_keycode in [KEY_PAGEUP, KEY_PAGEDOWN] and router.pending_rebind.is_empty():
		_scroll_page(roundi(page_scroll.size.y * (-0.85 if event.physical_keycode == KEY_PAGEUP else 0.85)))
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and get_viewport().gui_get_focus_owner() is LineEdit and event.physical_keycode != KEY_ESCAPE:
		return
	var action = router.parse(event, not modal.is_empty())
	if not modal.is_empty() and event is InputEventMouseButton: return
	if not action.is_empty():
		_route(action)
		get_viewport().set_input_as_handled()

func _route(action: String) -> void:
	match action:
		"rebind_candidate": _confirm_rebind()
		"rebind_cancelled": _cancel_rebind()
		"rebind_reserved": capture_hint.text = "Movement and aim inputs are reserved. " + router.rebind_capture_hint()
		"rebind_keyboard_only": capture_hint.text = router.rebind_capture_hint()
	if action in ["rebind_candidate", "rebind_cancelled", "rebind_reserved", "rebind_keyboard_only"]: return
	if action == "emulation":
		toast("Controller emulation enabled." if router.emulation else "Controller emulation disabled.")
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
				"ui_left": current_map.pan_by(Vector2.RIGHT * MapView.WorldAtlas.MapInspection.PAN_STEP); return
				"ui_right": current_map.pan_by(Vector2.LEFT * MapView.WorldAtlas.MapInspection.PAN_STEP); return
				"ui_up": current_map.pan_by(Vector2.DOWN * MapView.WorldAtlas.MapInspection.PAN_STEP); return
				"ui_down": current_map.pan_by(Vector2.UP * MapView.WorldAtlas.MapInspection.PAN_STEP); return
				"zoom_in": current_map.zoom_by(MapView.ZOOM_STEP, current_map.size / 2.0); return
				"zoom_out": current_map.zoom_by(1.0 / MapView.ZOOM_STEP, current_map.size / 2.0); return
		match action:
			"ui_accept":
				var focus = get_viewport().gui_get_focus_owner()
				if focus is Button: focus.pressed.emit()
			"ui_cancel", "pause": _back()
			"ui_up": _move_focus(-1, true)
			"ui_down": _move_focus(1, true)
			"ui_left": _move_focus(-1)
			"ui_right": _move_focus(1)
			"ui_prev":
				if modal == "character": _character_menu(page_index - 1)
			"ui_next":
				if modal == "character": _character_menu(page_index + 1)
			"map":
				if modal == "character" and page_index == 4: _close()

func _back() -> void:
	if system_paused: return
	match modal:
		"title": pass
		"journey_options": _show_title()
		"seed", "credits": _journey_options()
		"licence": _credits()
		"settings":
			if settings_from_title: _show_title()
			else: _pause_menu()
		"controls", "settings_advanced": _settings_menu(settings_from_title)
		"rebind":
			if router.pending_rebind.is_empty(): _advanced_settings()
			else: _cancel_rebind()
		"rebind_confirm": _cancel_rebind()
		"rebind_reset": _rebind_menu()
		"load":
			if load_from_title: _show_title()
			else: _pause_menu()
		"quest_leads": _character_menu(2)
		"hint", "solution":
			if hint_track.is_empty(): _character_menu(2)
			else: _quest_leads()
		"solution_confirm": _hint_menu(2, hint_track)
		"character_details": _character_menu(1)
		"evidence":
			if evidence_from_journal: _character_menu(3)
			elif not evidence_return_role.is_empty(): _dialogue(evidence_return_role)
			else: _close()
		_: _close()

func _move_focus(direction: int, vertical: bool = false) -> void:
	if menu_buttons.is_empty():
		_scroll_page(direction * 60)
		return
	var focus = get_viewport().gui_get_focus_owner()
	var index = menu_buttons.find(focus)
	if index < 0:
		menu_buttons[0].grab_focus()
		return
	if not vertical and AudioSettings.adjust(focus, direction): return
	if vertical: index = menu_buttons.find(AudioSettings.row_edge(focus, direction))
	var next = posmod(index + direction, menu_buttons.size())
	if modal == "seed" and vertical:
		if index == 16: next = 8 if direction < 0 else 0
		elif index < 8 and direction > 0: next = index + 8
		elif index >= 8 and direction < 0: next = index - 8
		else: next = 16
	menu_buttons[next].grab_focus()

func _scroll_page(pixels: int) -> void:
	if is_instance_valid(page_scroll) and page_scroll.visible:
		page_scroll.scroll_vertical += pixels

func _update_page_hints() -> void:
	Glyphs.button(page_back, "%s  %s" % [_readable_hint("ui_cancel"), "Resume" if modal in ["pause", "character"] else "Back"],
		router.uses_controller())
	var showing_toast = toast_time > 0.0
	var colour = toast_label.get_theme_color("font_color") if showing_toast else Color("cad4ca")
	if page_hints.get_theme_color("font_color") != colour:
		page_hints.add_theme_color_override("font_color", colour)
	if showing_toast:
		Glyphs.plain(page_hints, toast_label.text)
		return
	var hints = PackedStringArray()
	var map_open = modal == "character" and page_index == 4
	if map_open:
		hints.append("Stick  Pan   ·   L2 / R2  Zoom" if router.uses_controller() else "Drag / Arrows  Pan   ·   Wheel / = / −  Zoom")
		hints.append("%s  Centre" % router.hint("ui_accept"))
	elif not menu_buttons.is_empty():
		hints.append("%s  Select" % router.hint("ui_accept"))
	if modal == "character":
		hints.append("%s / %s  Tabs" % [_readable_hint("ui_prev"), _readable_hint("ui_next")])
	if not map_open and page_scroll.get_v_scroll_bar().visible:
		hints.append("Right stick  Scroll" if router.uses_controller() else "PgUp / PgDn  Scroll")
	Glyphs.prompt(page_hints, "    ".join(hints), router.uses_controller())

func _physics_process(delta: float) -> void:
	if not playing() or not world.spawn_checked: return
	session.advance()
	if int(session.data.tick) % 5400 == 0 and session.data.space == "surface" and audio != null:
		audio.tone(523.3, 1.5, 0.8, Session.Generator.position(session.manifest, "ferryman") + Vector3.UP * 3)
	for action in router.triggers(): _route(action)
	_autosave(delta)

func _autosave(_delta: float) -> void:
	if autosave_pending and int(session.data.tick) % 60 == 0: _save(false)

func _process(delta: float) -> void:
	if router == null or (world == null and modal.is_empty()): return
	if is_instance_valid(journey_loading): return
	if modal == "rebind" and controls_source != router.source and router.pending_rebind.is_empty(): _refresh_settings()
	if is_instance_valid(page_hints): _update_page_hints()
	if stats.size() < 72000: stats.append(delta * 1000)
	if toast_time > 0: toast_time -= delta
	toast_panel.visible = modal.is_empty() and toast_time > 0
	flash.color.a = maxf(0, flash.color.a - delta * 0.7)
	if not modal.is_empty():
		if modal == "character" and page_index == 4 and is_instance_valid(current_map):
			current_map.pan_by(-router.movement() * delta * 230.0)
			for action in router.triggers(true): _route(action)
			return
		if router.uses_controller() and page_scroll.get_v_scroll_bar().visible:
			scroll_motion += router.look().y * delta * 520.0
			var pixels = int(scroll_motion)
			if pixels != 0:
				_scroll_page(pixels)
				scroll_motion -= pixels
		var movement: Vector2 = router.movement()
		var vertical = modal not in ["seed", "settings"] or absf(movement.y) >= absf(movement.x)
		var axis = movement.y if vertical else movement.x
		var direction = 1 if axis > 0.55 else (-1 if axis < -0.55 else 0)
		if direction == 0:
			ui_repeat = 0
			ui_direction = 0
		elif direction != ui_direction:
			_move_focus(direction, vertical)
			ui_direction = direction
			ui_repeat = 0.3
		else:
			ui_repeat -= delta
			if ui_repeat <= 0:
				_move_focus(direction, vertical)
				ui_repeat = 0.1
		return
	var location = _location_name()
	if session.data.space == "surface" and session.has_hush() and not world.is_indoors() and Session.NightEncounters.is_night(int(session.data.tick)):
		location += "  ·  Night"
	if session.data.space != "hush":
		location += "  ·  " + ("Indoors" if world.is_indoors() else session.weather())
	_badge_text(location_label, location)
	hearts.set_health(int(session.data.hp), session.max_hp())
	var count := ceili(session.max_hp() / 4.0)
	hearts.custom_minimum_size = Vector2(mini(count, HeartMeter.PER_ROW) * HeartMeter.STEP, ceili(float(count) / HeartMeter.PER_ROW) * HeartMeter.ROW_HEIGHT)
	var resource: int = session.data.magicka if session.data.calling == "Mage" else session.data.stamina
	combat_hud.controller = router.uses_controller()
	combat_hud.update_status(session.data.calling, resource, 100, router.hint("primary"), router.hint("heavy"),
		world.player.combat_cost("heavy"), float(settings.text_scale))
	var active := playing()
	var quest := main_quest_marker() if active else {}
	var input: String = quest.get("input", "")
	quest_guide.controller = router.uses_controller()
	var focus: Dictionary = world.focused() if active else {}
	quest_guide.update_target(world.player.global_position, world.player.camera, quest, float(settings.text_scale),
		router.hint(input) if not input.is_empty() else "", focus.get("id", ""))
	# Reserve the right side for the focused action even at large text sizes.
	_badge_text(objective_label, _objective_text() if quest.is_empty() else "", minf(680.0, hud.size.x * 0.50))
	_update_shortcut(focus)
	var gold := death_gold_waypoint()
	var gold_point: Vector3 = gold.get("position", Vector3.INF)
	minimap.death_gold_position = gold_point
	minimap.refuge_landmarks = _local_respawn_landmarks()
	if session.data.space == "surface" and gold_point.is_finite():
		var crossing := Navigation.district_river_waypoint(session, world.player.position, gold_point)
		if not crossing.is_empty(): gold = crossing
	death_gold_guide.update_target(world.player.global_position, world.player.camera,
		gold.get("position", Vector3.INF), death_gold_amount(), gold.get("via", ""), float(settings.text_scale))
	world.show_interaction_focus(focus)
	world.show_evidence_focus(focus.get("id", ""))
	if session.last_message != last_message_seen:
		last_message_seen = session.last_message
		toast(last_message_seen)

func _update_shortcut(focus: Dictionary) -> void:
	var shortcut := "%s  Pack     %s  Map" % [router.hint("inventory"), router.hint("map")]
	if not focus.is_empty():
		var action: String = focus.get("title", "Interact")
		if focus.get("kind") == "death_gold": action = "Recover gold"
		elif focus.get("kind") == "npc" or str(focus.get("id", "")).begins_with("hush_person/"):
			action = "Speak to " + action
		var prompt := "%s  %s" % [router.hint("interact"), action]
		if not quest_guide.shows_prompt(focus.get("id", ""), prompt): shortcut = prompt
	var available := hud.size.x - 76.0
	var objective := objective_label.get_parent() as Panel
	if objective.visible: available -= objective.size.x + 12.0
	_badge_text(shortcut_label, shortcut, clampf(available, 180.0, 460.0))
	if toast_panel.visible:
		_badge_text(toast_label, toast_label.text, minf(720.0, hud.size.x - 76.0))
		var bottom := minf(-106.0, (shortcut_label.get_parent() as Panel).offset_top - 8.0)
		if objective.visible: bottom = minf(bottom, objective.offset_top - 8.0)
		toast_panel.position.y += bottom - toast_panel.offset_bottom

func main_quest_marker() -> Dictionary:
	return {}

func _objective_text() -> String:
	return session.status() if not session.tracked_quest_id().is_empty() else ""

func _location_name() -> String:
	if session.data.space == "dungeon": return "The Sunken Fane"
	var position: Vector3 = world.player.position
	var settlement := Navigation.district_settlement_name(session.manifest, position)
	if not settlement.is_empty(): return settlement
	if position.distance_to(Session.Generator.position(session.manifest, "fane")) < 25: return "The Sunken Fane"
	var banks: Vector2 = session.river_edges(position.z)
	if position.x > banks.y: return "East bank"
	if position.x >= banks.x: return "River crossing"
	return "West bank"

func _notification(what: int) -> void:
	_handle_lifecycle_notification(what)

func _handle_lifecycle_notification(what: int) -> void:
	if router == null: return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		if not router.pending_rebind.is_empty() and modal in ["rebind", "rebind_confirm"]: _cancel_rebind()
		if session != null and not slot.is_empty(): _save(false)
		system_paused = true
		_pause_state()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
		system_paused = false
		_pause_state()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and router.accept_system_back(Time.get_ticks_msec()):
		if modal.is_empty(): _pause_menu()
		else: _route("ui_cancel")

func _joy_changed(device: int, connected: bool) -> void:
	if router.joy_connection_changed(device, connected):
		if not router.pending_rebind.is_empty() and modal in ["rebind", "rebind_confirm"]: _cancel_rebind()
		if modal.is_empty(): _pause_menu()
		toast(router.disconnect_hint())

func _capture_later(path: String) -> void:
	await get_tree().create_timer(4, true).timeout
	get_viewport().get_texture().get_image().save_png(path)
	print("CAPTURE " + path)

func _run_qa() -> void:
	if not qa_mode: return
	var driver_script = load("res://src/qa/android_scenario.gd")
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
