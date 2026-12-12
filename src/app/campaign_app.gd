extends Node

const MenuBackdrop = preload("res://src/app/menu_backdrop.gd")
const Router = preload("res://src/input/router.gd")
const Preferences = preload("res://src/input/preferences.gd")
const AudioSettings = preload("res://src/app/audio_settings.gd")
const ArcadeRun = preload("res://src/arcade/run.gd")
const CampaignRoute = preload("res://src/world/campaign_route.gd")
const MapView = preload("res://src/app/map_view.gd")
const CourtBreach = preload("res://src/game/court_breach.gd")
const Relief = preload("res://src/game/fort_relief.gd")
const Finale = preload("res://src/game/campaign_finale.gd")
const CampaignStory = preload("res://src/game/campaign_story.gd")
const ValleyActivities = preload("res://src/game/valley_activities.gd")
const ValleyRoutes = preload("res://src/world/valley_routes.gd")
const SplitCrown = preload("res://src/game/split_crown.gd")
const SplitCrownTrial = preload("res://src/game/split_crown_trial.gd")
const SplitCrownWorld = preload("res://src/world/split_crown_world.gd")
const AbandonedMine = preload("res://src/game/abandoned_mine.gd")
const AbandonedMineWorld = preload("res://src/world/abandoned_mine_world.gd")
const RoadMap = preload("res://src/app/road_map.gd")
const WorldAtlas = preload("res://src/app/world_atlas.gd")
const Navigation = preload("res://src/app/navigation_landmarks.gd")
const MainQuestNavigation = preload("res://src/app/main_quest_navigation.gd")
const CampaignSession = preload("res://src/game/campaign_session.gd")
const CampaignStore = preload("res://src/save/campaign_store.gd")
const AuthoredJourney = preload("res://src/app/authored_journey.gd")
const AuthoredSession = preload("res://src/game/authored_session.gd")
const AuthoredStore = preload("res://src/save/authored_store.gd")
const CoastalPlan = preload("res://src/world/coastal_plan.gd")
const CampaignWorld = preload("res://src/world/campaign_world.gd")
const CampaignTowns = preload("res://src/world/campaign_towns.gd")
const CampaignDistrict = preload("res://src/app/campaign_district.gd")
const Music = preload("res://src/audio/music.gd")
const Soundscape = preload("res://src/audio/soundscape.gd")
const HeartMeter = preload("res://src/app/heart_meter.gd")
const CombatHud = preload("res://src/app/combat_hud.gd")
const CharacterDetails = preload("res://src/app/character_details.gd")
const Loot = preload("res://src/game/loot.gd")
const LootDisplay = preload("res://src/app/loot_display.gd")
const CampaignSupplies = preload("res://src/world/campaign_supplies.gd")
const JourneyLoading = preload("res://src/app/journey_loading.gd")
const DeathGoldGuide = preload("res://src/app/death_gold_guide.gd")
const QuestGuide = preload("res://src/app/quest_guide.gd")
const UI := preload("res://src/app/journey_ui.gd")
const Glyphs := preload("res://src/input/glyphs.gd")
const TITLE_FONT = preload("res://assets/fonts/CrimsonText-Regular.ttf")
const INK = UI.IVORY
const MUTED = UI.MUTED
const GOLD = UI.GOLD
const AUTOSAVE_INTERVAL := 7.0 * 60.0
const AUTOSAVE_RETRY := 5.0
const SURFACE_MINIMAP_SPAN := 88.0
const DUNGEON_MINIMAP_SPAN := 34.0
const NOTICE_BOTTOM_INSET := 92.0
const INTERACTION_BOTTOM_INSET := 24.0
const BREACH_NOTICE_BOTTOM_INSET := 52.0

var settings := Preferences.DEFAULTS.duplicate()
var _preferences := Preferences.new()
var settings_from_pause := false
var capture_hint: Label
var rebind_display_controller := false
var router: RefCounted
var arcade: ArcadeRun
var authored: AuthoredJourney
var authored_store: AuthoredStore
var store: RefCounted
var session: RefCounted
var world: Node3D
var district: Node
var main_quest_navigation := MainQuestNavigation.new()
var music: Music
var audio: Node
var canvas: CanvasLayer
var panel: Control
var menu_backdrop := MenuBackdrop.new()
var journey_loading: ColorRect
var checkpoint_loading := false
var checkpoint_interrupted := false
var checkpoint_suspend_requested := false
var checkpoint_quit_requested := false
var checkpoint_source: Array[Node] = []
var menu_theme: Theme
var back_action: Callable
var menu_hints: Label
var menu_back: Button
var menu_scroll: ScrollContainer
var current_map: Control
var hud_root: Control
var hud: Label
var hearts: Control
var combat_hud: Control
var minimap: Control
var vitals_card: PanelContainer
var death_gold_guide: Control
var quest_guide: Control
var interaction_hint: Label
var _interaction_hint_view_width := 0.0
var _interaction_hint_font_size := 0
var opening_tip: Label
var pause_hint: Label
var notification: Label
var _notice_bottom_inset := NOTICE_BOTTOM_INSET
var loot_receipt: VBoxContainer
var modal = "title"
var buttons: Array[Button] = []
var chosen_seed := ""
var chosen_calling = "Fighter"
var journey_seed := ""
var journey_calling := ""
var opening_lesson := 0
var opening_lesson_time := 0.0
var slot = ""
var notice_time = 0.0
var loot_notice_time := 0.0
var system_paused = false
var autosave_pending = false
var autosave_elapsed := 0.0
var autosave_retry := 0.0
var _initial_checkpoint_pending := false
var _periodic_thread: Thread
var _periodic_store: CampaignStore
var _periodic_event := {}
signal periodic_checkpoint_completed(event: Dictionary)
var qa_mode = false
var finale_waypoint := ""
var court_checkpoint_retry := 0
var confirming_exit := false
var respawn_pending := false

func _ready() -> void:
	Engine.max_fps = 30 if OS.has_feature("android") else 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	if "--qa-scenario" in args and OS.is_debug_build():
		_return_to_demo.call_deferred()
		return
	get_tree().auto_accept_quit = false
	var run_android_qa := OS.has_feature("qa") or ("--qa-campaign" in args and OS.is_debug_build())
	qa_mode = run_android_qa or "--qa-local" in args
	_load_settings()
	music = Music.new()
	add_child(music)
	router = Router.new(settings)
	_preferences.remember_live(settings)
	if OS.is_debug_build() and "--emulate-controller" in args:
		router.set_emulation(true)
	store = CampaignStore.new("user://qa_campaign_saves" if qa_mode else "user://campaign_saves")
	authored_store = AuthoredStore.new("user://qa_authored_campaign_saves" if qa_mode else "user://authored_campaign_saves")
	canvas = CanvasLayer.new()
	add_child(canvas)
	menu_theme = _create_theme()
	_build_hud()
	_title()
	Input.joy_connection_changed.connect(_joy_changed)
	if run_android_qa:
		_run_campaign_qa.call_deferred()
		return
	if OS.is_debug_build():
		if "--quick-start" in args: _open_handcrafted("Fighter")
		for arg in args:
			if arg.begins_with("--capture="): _capture_later(arg.trim_prefix("--capture="))

func _run_campaign_qa() -> void:
	var driver_script = load("res://src/qa/android_scenario.gd")
	if driver_script == null:
		return
	var driver = driver_script.new()
	add_child(driver)
	driver.run_campaign(self)

func _capture_later(path: String) -> void:
	await get_tree().create_timer(4, true).timeout
	get_viewport().get_texture().get_image().save_png(path)
	print("CAPTURE " + path)

func _settings_path() -> String:
	return Preferences.path(qa_mode)

func _load_settings() -> void:
	_preferences.load_into(settings, _settings_path())

func _save_settings() -> void:
	settings.glyphs = router.profile
	var saved := _preferences.save(settings, _settings_path())
	var warning: Label
	if is_instance_valid(authored): warning = authored.audio_warning
	if is_instance_valid(arcade): warning = arcade.hud.audio_warning
	if is_instance_valid(warning):
		warning.visible = not saved
	elif not saved:
		toast("Could not save your settings. Changes apply for this session.")

func _create_theme() -> Theme:
	return UI.menu_theme(settings.text_scale)

func _hud_card(parent: Node, preset: Control.LayoutPreset, offset: Vector2) -> PanelContainer:
	var card = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UI.panel(Vector2(14, 7)))
	parent.add_child(card)
	card.set_anchors_and_offsets_preset(preset)
	if card.anchor_left == 0.5:
		card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	elif card.anchor_left == 1.0:
		card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	if card.anchor_top == 1.0:
		card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.position += offset
	return card

func _build_hud() -> void:
	hud_root = Control.new()
	hud_root.theme = menu_theme
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(hud_root)
	quest_guide = QuestGuide.new()
	hud_root.add_child(quest_guide)
	hud = _text(_hud_card(hud_root, Control.PRESET_TOP_LEFT, Vector2(24, 20)), "")
	hud.custom_minimum_size.x = 460.0
	hud.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var vitals = VBoxContainer.new()
	vitals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_card = _hud_card(hud_root, Control.PRESET_TOP_RIGHT, Vector2(-24, 20))
	vitals_card.add_child(vitals)
	hearts = HeartMeter.new()
	vitals.add_child(hearts)
	combat_hud = CombatHud.new()
	combat_hud.framed = false
	combat_hud.size_flags_horizontal = Control.SIZE_SHRINK_END
	vitals.add_child(combat_hud)
	minimap = WorldAtlas.new()
	minimap.text_scale = float(settings.text_scale)
	minimap.name = "MiniMap"
	minimap.world = world
	minimap.follow_player = true
	minimap.span = DUNGEON_MINIMAP_SPAN if session != null and session.in_site_dungeon() else SURFACE_MINIMAP_SPAN
	minimap.custom_minimum_size = Vector2(206, 166)
	minimap.size_flags_horizontal = Control.SIZE_SHRINK_END
	vitals.add_child(minimap)
	death_gold_guide = DeathGoldGuide.new()
	hud_root.add_child(death_gold_guide)
	var interaction_card := _hud_card(hud_root, Control.PRESET_CENTER_BOTTOM, Vector2(0, -INTERACTION_BOTTOM_INSET))
	interaction_hint = _text(interaction_card, "", 28, GOLD)
	interaction_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	interaction_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interaction_hint.minimum_size_changed.connect(interaction_card.reset_size, CONNECT_DEFERRED)
	interaction_card.resized.connect(_position_interaction_card.bind(interaction_card))
	interaction_card.hide()
	opening_tip = _text(_hud_card(hud_root, Control.PRESET_CENTER_BOTTOM, Vector2(0, -NOTICE_BOTTOM_INSET)), "", 24)
	opening_tip.custom_minimum_size.x = 540.0
	opening_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	opening_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	opening_tip.get_parent().hide()
	var pause_card := _hud_card(hud_root, Control.PRESET_BOTTOM_RIGHT, Vector2(-24, -24))
	pause_hint = _text(pause_card, "", 26, MUTED)
	pause_card.resized.connect(_position_interaction_card.bind(interaction_card))
	var notice_card = _hud_card(canvas, Control.PRESET_CENTER_BOTTOM, Vector2(0, -NOTICE_BOTTOM_INSET))
	notice_card.theme = menu_theme
	notice_card.z_index = 1
	notification = _text(notice_card, "", 28)
	notification.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notification.custom_minimum_size.x = 620
	notification.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var loot_card := _hud_card(hud_root, Control.PRESET_TOP_LEFT, Vector2(24, 156))
	loot_card.name = "LootReceipt"
	loot_receipt = VBoxContainer.new()
	loot_receipt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loot_card.add_child(loot_receipt)
	loot_card.hide()

func playing() -> bool:
	return not is_instance_valid(arcade) and not checkpoint_loading and modal.is_empty() and not system_paused and not respawn_pending \
		and is_instance_valid(world) and not _district_handles_input()

func _district_handles_input() -> bool:
	return is_instance_valid(district) and (not district.inline_surface or district.hush_transitioning or not district.modal.is_empty())

func _page(title: String, back: Callable = Callable(), full_screen: bool = false) -> VBoxContainer:
	modal = title
	back_action = back
	current_map = null
	if is_instance_valid(panel):
		panel.hide()
		panel.queue_free()
	panel = Control.new()
	panel.theme = menu_theme
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(panel)
	var home := title == "Embervale 2"
	var display := get_viewport().get_visible_rect().size
	var compact := display.y < 530.0 or display.x < 900.0
	if session == null:
		var story := title in ["Story Mode", "Load Game"]
		menu_backdrop.mount(panel, MenuBackdrop.STORY if story else MenuBackdrop.TITLE)
		UI.backdrop_shade(panel, home or story)
	else:
		var shade := ColorRect.new()
		shade.color = Color("03101199")
		panel.add_child(shade)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if home else UI.panel(
		Vector2(16, 10) if compact else Vector2(28, 18)))
	panel.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if home:
		frame.anchor_left = 0.055
		frame.anchor_right = 0.70 if compact else (0.49 if settings.text_scale > 1.15 else 0.397)
		frame.offset_top = 10 if compact else clampf((display.y - 445) * 0.45, 20, 180)
		frame.offset_bottom = -10 if compact else -24
	elif title == "Story Mode" and not compact and settings.text_scale <= 1.15:
		frame.anchor_left = 0.055
		frame.anchor_right = 0.492
		var inset := clampf((display.y - 600) * 0.5, 10, display.y * 0.16)
		frame.offset_top = inset
		frame.offset_bottom = -inset
	elif title == "Rebind controls" and not router.pending_rebind.is_empty() and not compact:
		frame.anchor_left = 0.24
		frame.anchor_right = 0.76
		frame.anchor_top = 0.27
		frame.anchor_bottom = 0.73
	elif not full_screen:
		var side := 0.04 if compact else 0.17
		frame.anchor_left = side
		frame.anchor_right = 1.0 - side
		frame.offset_top = 10 if compact else 36
		frame.offset_bottom = -frame.offset_top
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6 if compact else 10)
	frame.add_child(body)
	if home:
		UI.rule(body, true)
		var logo := _text(body, "Embervale II", 60, UI.IVORY)
		logo.add_theme_font_override("font", TITLE_FONT)
		logo.add_theme_font_size_override("font_size", 48 if compact else 68)
		logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		var heading := _text(body, title, 32 if compact else (38 if full_screen else 44), GOLD)
		heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		heading.add_theme_font_override("font", TITLE_FONT)
		UI.rule(body)
	var scroll = ScrollContainer.new()
	menu_scroll = scroll
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 3 if home else 8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	var footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	body.add_child(footer)
	menu_hints = _text(footer, "", 21, INK)
	menu_hints.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu_hints.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_hints.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_back = Button.new()
	menu_back.focus_mode = Control.FOCUS_NONE
	menu_back.custom_minimum_size.y = 46
	menu_back.add_theme_font_size_override("font_size", roundi(21 * settings.text_scale))
	menu_back.size_flags_vertical = Control.SIZE_SHRINK_END
	menu_back.visible = back.is_valid()
	if back.is_valid(): menu_back.pressed.connect(back)
	footer.add_child(menu_back)
	buttons.clear()
	_update_menu_hints()
	get_tree().paused = true
	router.clear()
	return column

func _quest_page(title: String, back: Callable) -> VBoxContainer:
	# Leave room for the story and its first choice together at large type.
	notice_time = 0.0
	var column := _page(title, back, true)
	column.set_meta("quest_page", true)
	return column


func _text(parent: Node, value: String, font_size: int = 26, colour: Color = INK) -> Label:
	var label = Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", roundi(font_size * float(settings.text_scale)))
	label.add_theme_color_override("font_color", colour)
	parent.add_child(label)
	return label

func _wrapped_text(parent: Node, value: String) -> Label:
	var label = _text(parent, value, 25 if parent.has_meta("quest_page") else 30)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _button(parent: Container, title: String, action: Callable, disabled: bool = false) -> Button:
	var button = Button.new()
	button.text = title
	UI.option(button, modal == "Embervale 2")
	button.disabled = disabled
	if parent.has_meta("quest_page"): button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if action.is_valid(): button.pressed.connect(action)
	parent.add_child(button)
	if not disabled:
		buttons.append(button)
		if buttons.size() == 1: _initial_focus.call_deferred(menu_scroll, button)
	return button

func _initial_focus(scroll: ScrollContainer, button: Button) -> void:
	if scroll != menu_scroll or not is_instance_valid(button): return
	button.grab_focus()
	# The first layout decides whether scrolling is needed. Its keyboard
	# hint can wrap and shrink the viewport on the following layout.
	if not scroll.follow_focus or not scroll.is_ancestor_of(button): return
	for layout in 2:
		await get_tree().process_frame
		if scroll != menu_scroll or not is_instance_valid(button) or not button.has_focus(): return
		scroll.ensure_control_visible(button)


func _update_menu_hints() -> void:
	if modal == "Rebind controls" and not router.pending_rebind.is_empty():
		var pad: bool = router.uses_controller()
		var twice: bool = pad and not Router.KEYBOARD_COMBAT_ACTIONS.has(router.pending_rebind)
		Glyphs.plain(menu_hints, "")
		Glyphs.button(menu_back, "%s  %s" % [router.hint("ui_cancel").replace("Escape", "Esc"),
			"Cancel (press twice)" if twice else "Cancel"], pad)
		return
	var hints := ""
	var map_open := is_instance_valid(current_map)
	if map_open:
		if get_viewport().get_visible_rect().size.x < 900:
			hints = "Stick  Pan    R2 / L2  Zoom" if router.uses_controller() else "Drag  Pan    = / −  Zoom"
		else:
			hints = "Left stick  Pan    ·    R2 / L2  Zoom" if router.uses_controller() else "Drag or arrows  Pan    ·    Wheel or = / −  Zoom"
		hints += "    ·    %s  Centre" % router.hint("ui_accept")
	elif notice_time > 0.0:
		hints = notification.text
	elif not buttons.is_empty():
		hints = "%s  Select" % router.hint("ui_accept")
	if (map_open or notice_time <= 0.0) and is_instance_valid(menu_scroll) and menu_scroll.get_v_scroll_bar().visible:
		var scroll_hint := "Right stick  Scroll" if router.uses_controller() else "PgUp / PgDn  Scroll"
		hints += ("     " if not hints.is_empty() else "") + scroll_hint
	if not map_open and notice_time > 0.0:
		Glyphs.plain(menu_hints, hints)
	else:
		Glyphs.prompt(menu_hints, hints, router.uses_controller())
	var glyph: String = router.hint("ui_cancel")
	Glyphs.button(menu_back, "%s  %s" % [glyph.replace("Escape", "Esc"), "Resume" if modal == "Paused" else "Back"],
		router.uses_controller())

func _focus_caption(caption: String) -> void:
	if caption.is_empty(): return
	for button: Button in buttons:
		if button.text == caption:
			_initial_focus.call_deferred(menu_scroll, button)
			return


func _title(selected := "") -> void:
	if audio != null: audio.update_pause()
	var column = _page("Embervale 2")
	_button(column, "Story Mode", _handcrafted_menu)
	_button(column, "Survival Mode", _open_arcade)
	UI.rule(column)
	_button(column, "Settings", _settings_menu)
	_button(column, "Quit Game", _finish_exit.bind(true))
	_focus_caption(selected)


func _handcrafted_menu(selected := "") -> void:
	var column := _page("Story Mode", _title.bind("Story Mode"))
	var library := authored_store.story_library()
	var checkpoints: Array = library.entries
	var warning := ""
	if library.incompatible and library.unreadable:
		warning = "Some saves can’t be opened."
	elif library.incompatible:
		warning = "Some saves need another version."
	elif library.unreadable:
		warning = "Some saves could not be read."
	if not warning.is_empty():
		_text(column, warning, 21, GOLD).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not checkpoints.is_empty():
		var recent: Dictionary = checkpoints.front()
		_story_option(column, "Continue", "%s  ·  %s" % [recent.calling, recent.checkpoint],
			_resume_handcrafted.bind(recent.slot))
		if checkpoints.size() > 1:
			_button(column, "Load Game", _handcrafted_checkpoints)
	if not checkpoints.is_empty() or warning.is_empty():
		UI.section(column, "Choose a calling", settings.text_scale)
	_story_option(column, "New journey · Fighter", "Sword  ·  Close range", _open_handcrafted.bind("Fighter"))
	_story_option(column, "New journey · Mage", "Staff  ·  Ranged spells", _open_handcrafted.bind("Mage"))
	if OS.has_feature("android"):
		_wrapped_text(column, "A controller is required in the field.")
	_focus_caption(selected)


func _story_option(column: VBoxContainer, caption: String, summary: String, action: Callable) -> void:
	var row := VBoxContainer.new()
	column.add_child(row)
	var button := _button(row, caption, action)
	button.accessibility_description = summary
	_text(row, summary, 22, MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Keep each calling and its description together on compact screens.
	button.focus_entered.connect(menu_scroll.ensure_control_visible.bind(row), CONNECT_DEFERRED)


func _handcrafted_checkpoints() -> void:
	var column := _page("Load Game", _handcrafted_menu.bind("Load Game"))
	for entry in authored_store.story_library().entries:
		var date := Time.get_datetime_string_from_unix_time(int(entry.time), true) + " UTC"
		_button(column, "%s · %s · %s" % [entry.calling, entry.checkpoint, date],
			_resume_handcrafted.bind(entry.slot))


func _resume_handcrafted(selected_slot: String) -> void:
	var saved := authored_store.load_session(selected_slot)
	if saved == null:
		toast("This Story Mode save could not be opened.")
		return
	_launch_handcrafted(saved, selected_slot)
	if authored_store.checkpoint_copy_damaged:
		authored.toast("A checkpoint copy was damaged. Your journey resumed at %s." % saved.checkpoint_name())


func _open_handcrafted(calling: String) -> void:
	if is_instance_valid(authored) or is_instance_valid(journey_loading): return
	var journey := AuthoredSession.new(calling)
	var new_slot := authored_store.new_slot()
	if not authored_store.save_session(journey, new_slot):
		toast("Could not save the new story. Check the available space and try again.")
		return
	router.clear()
	journey_loading = JourneyLoading.new()
	journey_loading.theme = menu_theme
	canvas.add_child(journey_loading)
	_launch_handcrafted(journey, new_slot)


func _launch_handcrafted(journey: RefCounted, journey_slot: String) -> void:
	if is_instance_valid(authored): return
	modal = "Story Mode"
	authored = AuthoredJourney.new()
	if is_instance_valid(journey_loading):
		# Leave the current painting and menu behind the modal until the first
		# playable frame. Continue and load-game retain their normal launch path.
		authored.loading_screen = journey_loading
		authored.first_field_ready.connect(_finish_story_loading, CONNECT_ONE_SHOT)
	else:
		_hide_front_end()
	authored.router = router
	authored.settings = settings
	authored.menu_theme = menu_theme
	authored.store = authored_store
	authored.session = journey
	authored.settings_changed.connect(_save_settings)
	authored.slot = journey_slot
	authored.return_to_title.connect(_close_handcrafted)
	add_child(authored)


func _finish_story_loading() -> void:
	journey_loading.queue_free()
	journey_loading = null
	_hide_front_end()


func _hide_front_end() -> void:
	canvas.hide()
	if is_instance_valid(panel): panel.queue_free()
	panel = null
	buttons.clear()
	menu_scroll = null
	menu_hints = null


func _close_handcrafted() -> void:
	if not is_instance_valid(authored): return
	if is_instance_valid(journey_loading):
		_finish_story_loading()
	remove_child(authored)
	authored.queue_free()
	authored = null
	canvas.show()
	_title()


func _open_arcade() -> void:
	if is_instance_valid(arcade):
		return
	_hide_front_end()
	modal = "Survival Mode"
	arcade = ArcadeRun.new()
	arcade.menu_backdrop = menu_backdrop
	arcade.configure(router, settings, "user://qa_arcade_profile.json" if qa_mode else "user://arcade_profile.json")
	arcade.settings_changed.connect(_save_settings)
	arcade.return_to_title.connect(_close_arcade)
	add_child(arcade)

func _close_arcade() -> void:
	arcade.hud.hide()
	arcade.set_process_input(false)
	arcade.queue_free()
	arcade = null
	canvas.show()
	_title("Survival Mode")

func _settings_menu(from_pause: bool = false, focus_index := -1, scroll_position := 0) -> void:
	settings_from_pause = from_pause
	var column := _page("Settings", _leave_settings)
	column.add_theme_constant_override("separation", 7)
	if audio != null: audio.update_pause()
	AudioSettings.build(column, settings, _save_settings, _button, audio)
	for option in [
		["bob", "Motion effects", 0.0, 1.0, 1.0],
		["text_scale", "Text size", 0.85, 1.4, 0.1],
	]:
		var key: String = option[0]
		var row := HBoxContainer.new()
		column.add_child(row)
		var label := _wrapped_text(row, "%s · %d%%" % [option[1], roundi(100 * settings[key])])
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for direction in [-1, 1]:
			var option_index := buttons.size()
			var button := _button(row, "−" if direction < 0 else "+", func():
				settings[key] = clampf(snappedf(settings[key] + direction * option[4], 0.01), option[2], option[3])
				label.text = "%s · %d%%" % [option[1], roundi(100 * settings[key])]
				if key == "text_scale":
					menu_theme.default_font_size = roundi(UI.BUTTON_SIZE * float(settings.text_scale))
					hud_root.queue_free()
					notification.get_parent().queue_free()
					_build_hud()
					if is_instance_valid(district): district._resize_hud_text()
					_settings_menu(from_pause, option_index, menu_scroll.scroll_vertical)
				_save_settings())
			button.custom_minimum_size.x = 72
			button.size_flags_horizontal = Control.SIZE_SHRINK_END
			button.alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.tooltip_text = ("Decrease " if direction < 0 else "Increase ") + str(option[1]).to_lower()
	var layout := _button(column, "", func():
		router.profile = "south_b" if router.profile == "south_a" else "south_a"
		_save_settings())
	var refresh := func():
		Glyphs.binding(layout, "Lower face button", "A" if router.profile == "south_a" else "B", true)
	refresh.call()
	layout.pressed.connect(refresh)
	_button(column, "Controls", _controls_menu)
	_button(column, "Rebind controls", _rebind_menu)
	if OS.is_debug_build():
		var controller_emulation := _button(column, _emulation_label(), func(): router.set_emulation(not router.emulation))
		controller_emulation.pressed.connect(func(): controller_emulation.text = _emulation_label())
	if focus_index >= 0:
		_restore_menu_focus.call_deferred(menu_scroll, buttons[focus_index], scroll_position)


func _emulation_label() -> String:
	return "Controller emulation  ·  " + ("On" if router.emulation else "Off")


func _restore_menu_focus(scroll: ScrollContainer, button: Button, scroll_position: int) -> void:
	if scroll != menu_scroll or not is_instance_valid(button): return
	scroll.scroll_vertical = scroll_position
	button.grab_focus()


func _leave_settings() -> void:
	if settings_from_pause:
		_pause_menu()
		_focus_caption("Settings")
	else:
		_title("Settings")


func _return_to_settings() -> void:
	var selected := "Controls" if modal == "Controls" else "Rebind controls"
	_settings_menu(settings_from_pause)
	_focus_caption(selected)


func _controls_menu() -> void:
	var column := _page("Controls", _return_to_settings)
	if OS.has_feature("android"):
		_wrapped_text(column, "Touch works in menus. Use a controller in the field.")
	if not settings_from_pause: UI.section(column, "Story Mode", settings.text_scale)
	for row: String in router.control_reference(settings_from_pause, not settings_from_pause):
		var label := _text(column, "", 23)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Glyphs.control_reference(label, row)
	if not settings_from_pause:
		UI.section(column, "Survival Mode", settings.text_scale)
		for row: String in router.survival_controls():
			var label := _text(column, "", 23)
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			Glyphs.control_reference(label, row)


func _binding_name(action: String) -> String:
	if action == "inventory" and not settings_from_pause: return "Pause / Back"
	return Router.REBIND_ACTIONS[action]


func _rebind_menu(focus_action := "") -> void:
	var column := _page("Rebind controls", _return_to_settings)
	rebind_display_controller = router.uses_controller()
	for action: String in Router.REBIND_ACTIONS:
		var button := _button(column, "", _capture_binding.bind(action))
		button.set_meta("binding_action", action)
		_show_binding(button, action)
		if action == focus_action: button.call_deferred("grab_focus")
	_button(column, "Restore default bindings", _confirm_binding_reset)


func _show_binding(target: Control, action: String) -> void:
	Glyphs.binding(target, _binding_name(action), router.rebind_hint(action),
		router.uses_controller() and not Router.KEYBOARD_COMBAT_ACTIONS.has(action))


func _capture_binding(action: String) -> void:
	router.pending_rebind = action
	var column := _page("Rebind controls", _cancel_rebind)
	_show_binding(_wrapped_text(column, ""), action)
	capture_hint = _text(column, _capture_instruction(), 24, MUTED)
	capture_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _capture_instruction() -> String:
	return "Press a keyboard key." if Router.KEYBOARD_COMBAT_ACTIONS.has(router.pending_rebind) else "Press a key or button."


func _confirm_rebind() -> void:
	var column := _page("Confirm binding", _cancel_rebind)
	Glyphs.binding(_wrapped_text(column, ""), _binding_name(router.pending_rebind),
		router.rebind_candidate_hint(), router.rebind_candidate is InputEventJoypadButton)
	_wrapped_text(column, "If that input is assigned to another action, the two bindings swap.")
	_button(column, "Apply binding", func():
		var action: String = router.confirm_rebind()
		_rebind_menu(action)
		_save_settings())
	_button(column, "Cancel", _cancel_rebind)


func _cancel_rebind() -> void:
	_rebind_menu(router.cancel_rebind())


func _confirm_binding_reset() -> void:
	var column := _page("Restore bindings?", _rebind_menu)
	_wrapped_text(column, "Restore the default keyboard and gamepad bindings?")
	_button(column, "Keep my bindings", _rebind_menu)
	_button(column, "Restore defaults", func():
		router.reset_bindings()
		_rebind_menu()
		_save_settings())

func _random_seed() -> String:
	return Crypto.new().generate_random_bytes(4).hex_encode().to_upper()

func _new_journey() -> void:
	journey_calling = chosen_calling
	journey_seed = chosen_seed
	_journey_menu()

func _journey_menu() -> void:
	var column := _page("New journey", _title.bind("New journey"))
	if OS.has_feature("android"): _wrapped_text(column, "A controller is required in the field.")
	var callings := HBoxContainer.new()
	callings.add_theme_constant_override("separation", 10)
	column.add_child(callings)
	var fighter := _button(callings, "Fighter", Callable())
	var mage := _button(callings, "Mage", Callable())
	fighter.toggle_mode = true
	mage.toggle_mode = true
	var description := _wrapped_text(column, "")
	var select_calling := func(calling: String):
		journey_calling = calling
		fighter.set_pressed_no_signal(calling == "Fighter")
		mage.set_pressed_no_signal(calling == "Mage")
		description.text = ("Fight up close with a sword. Spend Focus to cleave or guard."
			if calling == "Fighter" else
			"Strike from a distance with a staff. Spend Mana to charge bolts or guard.")
	fighter.pressed.connect(select_calling.bind("Fighter"))
	mage.pressed.connect(select_calling.bind("Mage"))
	select_calling.call(journey_calling)
	_button(column, "World seed · " + ("Random" if journey_seed.is_empty() else journey_seed),
		_seed_menu.bind(journey_seed, 0, _select_journey_seed, _journey_menu))
	if not journey_seed.is_empty():
		_button(column, "Use a random seed", func():
			journey_seed = ""
			_journey_menu())
	var body := menu_scroll.get_parent() as Container
	var begin := _button(body, "Begin journey", _confirm_new_journey)
	body.move_child(begin, menu_scroll.get_index() + 1)
	if journey_calling == "Mage": mage.call_deferred("grab_focus")

func _select_journey_seed(value: String) -> void:
	journey_seed = value
	_journey_menu()

func _confirm_new_journey() -> void:
	chosen_calling = journey_calling
	chosen_seed = journey_seed
	_start_new_journey()

func _start_new_journey() -> void:
	_start_journey(CampaignSession.PRIMARY_GEOGRAPHY, _random_seed() if chosen_seed.is_empty() else chosen_seed)

func _start_journey(geography: String = "", seed_override: String = "") -> void:
	if is_instance_valid(journey_loading): return
	panel.hide()
	back_action = Callable()
	router.clear()
	journey_loading = JourneyLoading.new()
	journey_loading.theme = menu_theme
	canvas.add_child(journey_loading)
	await journey_loading.wait_for_frame()
	if not is_inside_tree(): return
	_begin(geography, seed_override)
	journey_loading.hide()
	journey_loading.queue_free()
	journey_loading = null

func _seed_menu(seed: String, index: int, select: Callable, back: Callable) -> void:
	if seed.is_empty(): seed = _random_seed()
	var column = _page("World seed", back)
	var seed_display = ""
	for position in seed.length():
		seed_display += "[%s]" % seed[position] if position == index else " %s " % seed[position]
	_text(column, seed_display, 34, GOLD)
	var grid = GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	for digit in "0123456789ABCDEF":
		var button = _button(grid, digit, func():
			var edited := seed.substr(0, index) + digit + seed.substr(index + 1)
			if index == 7: select.call(edited)
			else: _seed_menu(edited, index + 1, select, back))
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(column, "Done", select.bind(seed))
	buttons["0123456789ABCDEF".find(seed[index])].call_deferred("grab_focus")

func _begin(geography: String = "", seed_override: String = "") -> void:
	var seed := seed_override if not seed_override.is_empty() else chosen_seed
	session = _new_campaign_session("00000000" if seed.is_empty() else seed, geography)
	if geography == CampaignSession.COASTAL_GEOGRAPHY:
		var plan := CoastalPlan.create(session.manifest.seed)
		var z: float = plan.road_z(0.0)
		var start := Vector3(0.0, CoastalPlan.ROAD_HEIGHT + 0.15, z)
		session.data.position = [start.x, start.y, start.z]
		session.data.last_safe_position = session.data.position.duplicate()
		session.data.origin_chunk = [0, 0]
	slot = store.new_slot()
	_resume_journey(true)

func _new_campaign_session(seed: String, geography: String) -> RefCounted:
	return CampaignSession.new(seed, chosen_calling, geography)


func _resume_journey(initial: bool = false) -> void:
	_unload_space()
	_reset_journey_timers(initial)
	_mount_journey()
	_close_journey_menu(initial)


func _reset_journey_timers(initial: bool) -> void:
	opening_lesson = 0
	opening_lesson_time = 0.0
	loot_notice_time = 0.0
	loot_receipt.get_parent().hide()
	autosave_elapsed = 0.0
	autosave_retry = 0.0
	autosave_pending = initial
	_initial_checkpoint_pending = initial
	finale_waypoint = ""
	court_checkpoint_retry = 0


func _mount_journey() -> void:
	if session.in_site_dungeon():
		world = AbandonedMineWorld.new() if session.in_abandoned_mine() else SplitCrownWorld.new()
		world.app = self
		world.session = session
		world.router = router
		world.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(world)
		minimap.world = world
		minimap.span = DUNGEON_MINIMAP_SPAN
		canvas.show()
		_start_audio(self)
	elif session.is_primary():
		district = CampaignDistrict.new()
		district.campaign = self
		district.session = store.restore_district(session)
		district.inline_surface = session.data.campaign_space == "overland"
		district.system_paused = system_paused
		add_child(district)
		if district.inline_surface:
			session.bind_surface_district(district.session)
			_mount_surface()
			_start_audio(self)
		else:
			mount_district_space(district.session)
	else:
		_mount_surface()
		_start_audio(self)


func _close_journey_menu(initial: bool) -> void:
	_close()
	if is_instance_valid(district):
		district._close()
		district.autosave_pending = initial

func _mount_surface(existing: Node3D = null, staging: bool = false) -> void:
	if existing == null:
		world = CampaignWorld.new()
		world.app = self
		world.session = session
		world.router = router
		world.process_mode = Node.PROCESS_MODE_PAUSABLE
		world.hush_staging = staging
		if is_instance_valid(district):
			world.opening = district
			world.opening_session = district.session
	else:
		world = existing
	add_child(world)
	if world.terrain.coastal_plan == null:
		CampaignTowns.warm_paving(self, world.environment.environment, world.sunlight)
	if world.player != null: world.player.camera.make_current()
	minimap.world = world
	minimap.span = SURFACE_MINIMAP_SPAN
	canvas.show()

func mount_district_space(current: RefCounted, existing: Node3D = null, staging: bool = false) -> void:
	district.session = current
	district.inline_surface = current.data.space == "surface"
	if district.inline_surface:
		if existing == null: session.place_surface_from_district(current)
		session.bind_surface_district(current)
		_mount_surface(existing, staging)
		district.world = world.district_content
	else:
		session.data.campaign_space = "district"
		canvas.hide()
		district.world = existing if existing != null else district._create_district_world(current)
		district.world.hush_staging = staging
		district.add_child(district.world)
		district.world.player.camera.make_current()
	_start_audio(district if not district.inline_surface else self)

func _start_audio(host: Node) -> void:
	if checkpoint_loading: return
	audio = Soundscape.new()
	audio.app = host
	add_child(audio)
	if is_instance_valid(district): district.audio = audio

func detach_district_space() -> Node3D:
	if is_instance_valid(audio):
		remove_child(audio)
		audio.queue_free()
		audio = null
	district.audio = null
	var source: Node3D = world if district.inline_surface else district.world
	if district.inline_surface:
		session.bind_surface_district(null)
		minimap.world = null
		world = null
	if is_instance_valid(source): source.get_parent().remove_child(source)
	district.world = null
	return source

func _unload_space() -> void:
	_finish_periodic_checkpoint(true, false)
	if is_instance_valid(minimap): minimap.world = null
	for node in [world, audio, district]:
		if is_instance_valid(node):
			remove_child(node)
			node.queue_free()
	district = null
	world = null
	audio = null

func tick_autosave(delta: float, pending: bool, safe: bool) -> bool:
	autosave_elapsed += delta
	autosave_retry = maxf(0.0, autosave_retry - delta)
	if _periodic_thread != null or not safe or autosave_retry > 0.0 or (not pending and autosave_elapsed < AUTOSAVE_INTERVAL):
		return false
	autosave_retry = AUTOSAVE_RETRY
	return true


func _new_periodic_store() -> CampaignStore:
	return CampaignStore.new(store.directory)


func _queue_periodic_checkpoint() -> bool:
	if _periodic_thread != null or checkpoint_loading: return false
	var started := Time.get_ticks_usec()
	if _periodic_store == null or _periodic_store.directory != store.directory:
		_periodic_store = _new_periodic_store()
	# The worker owns this detached snapshot and never reads the live journey.
	var job := Thread.new()
	var snapshot: Dictionary = session.snapshot()
	if job.start(_periodic_store.write_frozen_checkpoint.bind(snapshot, slot)) != OK:
		store.error = "Cannot start the automatic checkpoint."
		return false
	_periodic_thread = job
	_periodic_event = {"tick": int(session.data.tick), "slot": slot, "session_id": session.get_instance_id(),
		"dispatch_started_usec": started, "dispatch_finished_usec": Time.get_ticks_usec()}
	autosave_elapsed = 0.0
	autosave_pending = false
	if is_instance_valid(district): district.autosave_pending = false
	return true


func _finish_periodic_checkpoint(wait := false, notify := true) -> void:
	if _periodic_thread == null or (not wait and _periodic_thread.is_alive()): return
	var event := _periodic_event
	var result: Variant = _periodic_thread.wait_to_finish()
	_periodic_thread = null
	_periodic_event = {}
	var completed: Dictionary = result if result is Dictionary else {
		"saved": false, "error": "The automatic checkpoint stopped. The previous checkpoint is still available.",
		"published_usec": 0, "finished_usec": Time.get_ticks_usec()}
	event.merge(completed)
	if session != null and session.get_instance_id() == event.session_id and slot == event.slot:
		if completed.saved:
			store.last_checkpoint = completed.checkpoint
			autosave_retry = 0.0
		else:
			autosave_pending = true
			if notify: toast(completed.error)
	periodic_checkpoint_completed.emit(event)


func _write_checkpoint(kind: String = "auto") -> bool:
	if checkpoint_loading: return false
	# Publish older automatic work before a newer synchronous transaction.
	_finish_periodic_checkpoint(true, false)
	if not store.save_checkpoint(session, slot, kind): return false
	autosave_elapsed = 0.0
	autosave_retry = 0.0
	autosave_pending = false
	_initial_checkpoint_pending = false
	return true


func sync_opening_pose() -> void:
	if not is_instance_valid(world) or not is_instance_valid(district): return
	var player: Node3D = world.player
	var origin := _map_origin()
	var attachment: RefCounted = world.terrain.district_attachment
	var pose: Vector3 = attachment.district_position(player.position + origin)
	var safe: Array = session.data.last_safe_position
	var safe_pose: Vector3 = attachment.district_position(Vector3(safe[0], safe[1], safe[2]) + origin)
	session.sync_surface_district(pose, safe_pose, player.rotation.y)

func save_district(current: RefCounted, kind: String = "auto") -> bool:
	if not is_instance_valid(district) or district.session != current: return false
	var previous: Dictionary = session.data.duplicate(true)
	session.capture_district(current)
	if _write_checkpoint(kind): return true
	# The live quest session owns its rollback. Keep its state bound so a
	# failed write can be retried from the same interaction.
	if district.inline_surface: previous.district.state = current.data
	session.data = previous
	return false

func return_from_district(source: Node) -> void:
	if not is_instance_valid(district) or source != district: return
	_finish_exit(false)


func _continue_journey() -> void:
	if checkpoint_loading: return
	_finish_periodic_checkpoint(true, false)
	var latest: Dictionary = store.load_latest_journey()
	if latest.is_empty():
		toast(store.error)
		return
	var message := ""
	match latest.recovered:
		"journey": message = "The first listed journey could not be loaded. A different journey was opened."
		"checkpoint": message = "The most recent checkpoint could not be loaded. An earlier checkpoint was opened."
	if latest.unavailable:
		message += (" " if not message.is_empty() else "") + "Some other saved journeys could not be read."
	await _try_journey_landing(latest.session, latest.slot, message)


func load_journey(id: String, source: Node = null, checkpoint: String = "") -> void:
	if checkpoint_loading or (source != null and source != district): return
	_finish_periodic_checkpoint(true, false)
	var loaded: RefCounted = store.load_session(id) if checkpoint.is_empty() else store.load_checkpoint(id, checkpoint)
	if loaded == null:
		if is_instance_valid(district): district.toast(store.error)
		else: toast(store.error)
		return
	if checkpoint.is_empty(): _resume_loaded_journey(loaded, id)
	else: await _try_journey_landing(loaded, id)


func _try_journey_landing(loaded: RefCounted, id: String, recovered := "", site_portal := false) -> void:
	checkpoint_loading = true
	checkpoint_interrupted = false
	checkpoint_suspend_requested = false
	checkpoint_quit_requested = false
	router.clear()
	var loading_layer := CanvasLayer.new()
	loading_layer.layer = 20
	add_child(loading_layer)
	journey_loading = JourneyLoading.new()
	journey_loading.theme = menu_theme
	loading_layer.add_child(journey_loading)
	await journey_loading.wait_for_frame()
	if not is_inside_tree(): return
	_finish_periodic_checkpoint(true, false)

	# The old actors and menus retain their live state without sharing the
	# candidate's collision, camera, or quest groups during validation.
	var original_session := session
	var original_slot: String = slot
	var original_world := world
	var original_district := district
	var source_world := _landing_world()
	var source_grounded: bool = is_instance_valid(source_world) and source_world.player.is_on_floor()
	var original_span: float = minimap.span
	var original_canvas: bool = canvas.visible
	var original_autosave: bool = autosave_pending
	var tracked_relay := finale_waypoint
	var original_focus := get_viewport().gui_get_focus_owner()
	var original_audio := is_instance_valid(audio)
	var landed := false
	if not checkpoint_interrupted:
		minimap.world = null
		checkpoint_source.assign([world, district])
		if is_instance_valid(original_world): original_world.set_landing_source_retained(true)
		for node in checkpoint_source:
			if is_instance_valid(node): remove_child(node)
		if original_audio:
			remove_child(audio)
			audio.queue_free()
		audio = null
		world = null
		district = null
		session = loaded
		slot = id
		autosave_pending = false
		_mount_journey()
		get_tree().paused = false
		for frame in 45:
			await get_tree().physics_frame
			if not is_inside_tree(): return
			if checkpoint_interrupted: break
			var destination := _landing_world()
			if not is_instance_valid(destination): break
			if destination.spawn_failed: break
			if destination.spawn_checked:
				landed = true
				break

	if not landed and session == loaded:
		_unload_space()
		session = original_session
		slot = original_slot
		world = original_world
		district = original_district
		if is_instance_valid(district): add_child(district)
		if is_instance_valid(world):
			world.set_landing_source_retained(false)
			add_child(world)
		checkpoint_source.clear()
		if is_instance_valid(source_world):
			source_world.player.camera.make_current()
			if source_grounded and not source_world.player.is_on_floor():
				# Physics clears the cached floor contact while the body is detached.
				await get_tree().physics_frame
				if not is_inside_tree(): return
				source_world.player.apply_floor_snap()
		minimap.world = world
		minimap.span = original_span
		canvas.visible = original_canvas
		autosave_pending = original_autosave
		if is_instance_valid(district): district.system_paused = system_paused

	checkpoint_loading = false
	loading_layer.queue_free()
	journey_loading = null
	if landed:
		for node in checkpoint_source:
			if is_instance_valid(node): node.queue_free()
		checkpoint_source.clear()
		var recovered_position: bool = autosave_pending
		_reset_journey_timers(site_portal)
		if site_portal: finale_waypoint = tracked_relay
		autosave_pending = site_portal or recovered_position
		_start_audio(_journey_audio_host())
		_close_journey_menu(site_portal)
		if not recovered.is_empty(): _checkpoint_notice(recovered)
	else:
		get_tree().paused = not site_portal or not playing()
		if is_instance_valid(original_focus): original_focus.grab_focus()
		if original_audio and not is_instance_valid(audio): _start_audio(_journey_audio_host())
		if site_portal:
			if audio != null: audio.update_pause()
			var problem := "The crossing was interrupted." if checkpoint_interrupted else "Could not find solid ground beyond the stair."
			if checkpoint_suspend_requested and is_instance_valid(world) and world.spawn_checked and world.player.safe_to_save():
				if not _write_checkpoint(): problem += " " + store.error
			_checkpoint_notice(problem + " You can try the stair again.")
		elif checkpoint_interrupted: _checkpoint_notice("Loading was interrupted. The previous screen is available.")
		else: _checkpoint_notice("Could not find solid ground for this checkpoint. Choose another checkpoint from Load Game.")
	if checkpoint_quit_requested:
		checkpoint_quit_requested = false
		_request_exit(true)


func _landing_world() -> Node3D:
	if is_instance_valid(world): return world
	return district.world if is_instance_valid(district) else null


func _journey_audio_host() -> Node:
	return district if is_instance_valid(district) and not district.inline_surface else self


func _checkpoint_notice(message: String) -> void:
	if _district_handles_input(): district.toast(message)
	else: toast(message)


func _exit_tree() -> void:
	if _periodic_thread != null: _periodic_thread.wait_to_finish()
	for node in checkpoint_source:
		if is_instance_valid(node): node.free()


func _resume_loaded_journey(loaded: RefCounted, id: String) -> void:
	notice_time = 0.0
	session = loaded
	slot = id
	_resume_journey()


func save_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = store.list_checkpoints()
	for entry in entries: entry.label = _checkpoint_label(entry)
	return entries


func _checkpoint_label(entry: Dictionary) -> String:
	var geography := "Exploration"
	match entry.geography:
		CampaignSession.PRIMARY_GEOGRAPHY: geography = "Campaign"
		CampaignSession.COASTAL_GEOGRAPHY: geography = "Coast prototype"
	var kind: String = {"auto": "Autosave", "manual": "Manual save"}.get(entry.kind, "Checkpoint")
	var date := Time.get_datetime_string_from_unix_time(int(entry.timestamp), true) + " UTC"
	return "%s · %s · %s\n%s #%d · %s" % [geography, entry.seed, entry.calling, kind, entry.revision, date]


func _load_menu() -> void:
	var back := _title.bind("Load Game") if session == null else _pause_menu
	var column := _page("Load Game", back)
	populate_save_library(column, _button, _wrapped_text, _load_slot_history)


func _load_slot_history(id: String, show_autosaves := false, focus_id := "") -> void:
	var column := _page("Journey checkpoints", _load_menu)
	populate_save_history(column, _button, _wrapped_text, id, show_autosaves, _load_slot_history,
		func(checkpoint_id: String): _confirm_checkpoint_load(id, checkpoint_id, show_autosaves))
	focus_checkpoint_row(buttons, focus_id)


func _confirm_checkpoint_load(id: String, checkpoint: String, show_autosaves: bool) -> void:
	if session == null:
		load_journey(id, null, checkpoint)
		return
	var back := _load_slot_history.bind(id, show_autosaves, checkpoint)
	var column := _page("Load this checkpoint?", back)
	_wrapped_text(column, "Loading another checkpoint discards unsaved progress in this session.")
	_button(column, "Cancel", back)
	_button(column, "Load checkpoint", load_journey.bind(id, null, checkpoint))


func populate_save_library(column: VBoxContainer, add_button: Callable, add_text: Callable, open_slot: Callable) -> void:
	var library: Dictionary = store.checkpoint_library()
	if library.entries.is_empty() and library.unavailable.is_empty():
		add_text.call(column, "No saved games.")
		return
	var shown := {}
	for entry: Dictionary in library.entries:
		var id: String = entry.slot
		if shown.has(id): continue
		shown[id] = true
		var title := "Journey " + _journey_reference(id)
		if session != null and id == slot: title += " · Current journey"
		var button: Button = add_button.call(column, _checkpoint_label(entry) + "\n" + title, open_slot.bind(id))
		button.set_meta("journey_slot", id)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for id: String in library.unavailable:
		add_text.call(column, "Journey %s · Checkpoints could not be read." % _journey_reference(id))


func populate_save_history(column: VBoxContainer, add_button: Callable, add_text: Callable, id: String,
		show_autosaves: bool, show_history: Callable, select_checkpoint: Callable) -> void:
	var entries: Array[Dictionary] = store.list_checkpoints().filter(func(entry: Dictionary): return entry.slot == id)
	if entries.is_empty():
		add_text.call(column, "This journey has no readable checkpoints.")
		return
	var latest := entries[0]
	add_text.call(column, "Journey " + _journey_reference(id))
	add_text.call(column, _checkpoint_description(latest))
	var earlier_autosaves: Array[Dictionary] = []
	_add_checkpoint_button(column, add_button, latest, select_checkpoint)
	for entry in entries.slice(1):
		if entry.kind == "auto": earlier_autosaves.append(entry)
		else: _add_checkpoint_button(column, add_button, entry, select_checkpoint)
	if not earlier_autosaves.is_empty():
		var title := "Hide earlier autosaves" if show_autosaves else "Show earlier autosaves (%d)" % earlier_autosaves.size()
		var button: Button = add_button.call(column, title, show_history.bind(id, not show_autosaves, "autosaves"))
		button.set_meta("history_filter", "autosaves")
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if show_autosaves:
			for entry in earlier_autosaves: _add_checkpoint_button(column, add_button, entry, select_checkpoint)


func _add_checkpoint_button(column: VBoxContainer, add_button: Callable, entry: Dictionary, select_checkpoint: Callable) -> void:
	var button: Button = add_button.call(column, _checkpoint_label(entry), select_checkpoint.bind(entry.id))
	button.set_meta("checkpoint_id", entry.id)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func focus_checkpoint_row(rows: Array[Button], focus_id: String) -> void:
	if focus_id.is_empty(): return
	for button in rows:
		if focus_id not in [button.get_meta("checkpoint_id", ""), button.get_meta("history_filter", "")]: continue
		button.grab_focus.call_deferred()
		return


func _journey_reference(id: String) -> String:
	return id.right(8)


func _checkpoint_description(entry: Dictionary) -> String:
	var preview: RefCounted = store.load_checkpoint(entry.slot, entry.id)
	if preview == null: return "Latest checkpoint · " + store.error
	if preview.in_abandoned_mine(): return "Saved in " + str(AbandonedMine.active_record(preview.data).name)
	if preview.in_split_crown(): return "Saved in " + SplitCrown.site_name(SplitCrown.active_record(preview.data))
	if preview.data.get("campaign_space") == "district":
		match preview.data.district.state.space:
			"dungeon": return "Saved in the Sunken Fane"
			"hush": return "Saved in Mere’s End · The Hush"
	var objective: Dictionary = preview.main_quest_objective()
	if not objective.is_empty(): return "Latest objective · " + str(objective.action)
	if CampaignStory.finished(preview.data.get("road_story", {})): return "Main journey complete"
	return "Latest checkpoint · " + preview.time_text()


func _close() -> void:
	confirming_exit = false
	if is_instance_valid(panel):
		panel.hide()
		panel.queue_free()
		panel = null
	menu_hints = null
	menu_scroll = null
	current_map = null
	modal = ""
	get_tree().paused = system_paused
	router.clear()
	if audio != null: audio.update_pause()

func _pause_menu(focus_lessons := false) -> void:
	if is_instance_valid(world) and world.spawn_failed:
		var recovery := _page("Recover journey")
		_wrapped_text(recovery, "Could not reach a safe landing. Load a checkpoint or return to the title.")
		_button(recovery, "Load Game", _load_menu)
		_button(recovery, "Return to title", _finish_exit.bind(false))
		if audio != null: audio.update_pause()
		return
	var column = _page("Paused", _close)
	if audio != null: audio.update_pause()
	_button(column, "Resume", _close)
	_button(column, _dungeon_name() + " map" if session.in_site_dungeon() else "World map", _map_menu.bind(true))
	if _has_valley_notes():
		_button(column, "Valley field notes", _valley_notes.bind(_pause_menu))
	_button(column, "Supplies", _inventory_menu.bind(true))
	_button(column, "Character", _character_menu.bind(_pause_menu))
	_button(column, "Journal", _journal_menu.bind(true))
	if has_yard_lessons():
		var lessons := _button(column, "Yard combat lessons", _yard_lessons_menu)
		if focus_lessons: lessons.call_deferred("grab_focus")
	_button(column, "Save Game", _manual_save)
	_button(column, "Load Game", _load_menu)
	_button(column, "Settings", _settings_menu.bind(true))
	_button(column, "Return to title", _request_exit.bind(false))
	_button(column, "Quit Game", _request_exit.bind(true))


func has_yard_lessons() -> bool:
	return session != null and session.is_primary() and session.data.district.state.has("dawn_quest")


func yard_lesson_reference(resource: String) -> Array[String]:
	return [_yard_lesson_text(0, resource, true), _yard_lesson_text(1, resource, true), _yard_lesson_text(2, resource),
		"Practise in the yard if you need to. When the yard is safe, follow the gold guide to continue your journey."]


func _yard_lessons_menu() -> void:
	var column := _page("Yard combat lessons", _pause_menu.bind(true))
	for line: String in yard_lesson_reference(world.player.combat_resource()):
		_text(column, line, 30).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _manual_save() -> bool:
	if not world.spawn_checked or not world.player.safe_to_save():
		toast("Stand on solid ground away from combat before saving.")
		return false
	if not _write_checkpoint("manual"):
		toast(store.error)
		return false
	toast("Game saved.")
	return true


func _request_exit(quit_game: bool) -> void:
	if _district_handles_input():
		district.request_exit(quit_game)
		return
	if session == null:
		_finish_exit(quit_game)
		return
	if confirming_exit: return
	confirming_exit = true
	var cancel := func():
		confirming_exit = false
		_pause_menu()
	var column := _page("Quit Game" if quit_game else "Exit to title", cancel)
	if audio != null: audio.update_pause()
	_wrapped_text(column, "Save your progress before leaving?")
	_button(column, "Save and Exit" if quit_game else "Save and Return", func():
		if _manual_save(): _finish_exit(quit_game))
	_button(column, "Exit Without Saving" if quit_game else "Return Without Saving", _finish_exit.bind(quit_game))
	_button(column, "Cancel", cancel)


func _finish_exit(quit_game: bool) -> void:
	confirming_exit = false
	_finish_periodic_checkpoint(true, false)
	if quit_game:
		get_tree().quit()
		return
	_unload_space()
	session = null
	notice_time = 0.0
	canvas.show()
	_title()


func _map_menu(from_pause: bool = false) -> void:
	var back := _pause_menu if from_pause else _close
	var inside: bool = session.in_site_dungeon()
	var quest := main_quest_marker()
	var column := _page(_dungeon_name() + " map" if inside else "World map", back, true)
	if audio != null: audio.update_pause()
	var body := menu_scroll.get_parent()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	body.move_child(row, menu_scroll.get_index())
	menu_scroll.reparent(row)
	menu_scroll.custom_minimum_size.x = 294.0
	var atlas := WorldAtlas.new()
	atlas.text_scale = float(settings.text_scale)
	atlas.name = "WorldAtlas"
	atlas.world = world
	atlas.span = 75.0 if get_viewport().get_visible_rect().size.y < 500.0 else 150.0
	menu_hints.add_theme_font_size_override("font_size", roundi(20 * atlas.text_scale))
	current_map = atlas
	var map_column := VBoxContainer.new()
	map_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(map_column)
	row.move_child(map_column, 0)
	atlas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_column.add_child(atlas)
	atlas.inspection = WorldAtlas.MapInspection.new()
	map_column.add_child(atlas.inspection)
	atlas.inspection.setup(atlas, atlas.text_scale)
	_update_menu_hints()
	if not quest.is_empty():
		_text(column, quest.name, 27, GOLD)
		_wrapped_text(column, quest.action)
		if quest.has("via"): _wrapped_text(column, "Via " + quest.via)
	_wrapped_text(column, "Black areas are unexplored.")
	if inside:
		var bounds: Rect2 = world.map_bounds().grow(6.0)
		atlas.centre = bounds.get_center()
		atlas.span = maxf(bounds.size.x, bounds.size.y)
		_wrapped_text(column, _mine_route_note() if session.in_abandoned_mine() else _split_crown_route_note())
		atlas.landmarks = _with_death_gold_landmark(
			_with_main_quest_landmark(_site_dungeon_landmarks(), quest), death_gold_waypoint())
		return

	var p: Vector3 = world.player.position
	_text(column, world.terrain.region_at(p.x, p.z), 34, GOLD)
	_text(column, "East %d   North %d" % _world_coordinates(p), 26, MUTED)
	_wrapped_text(column, "Respawn refuge · " + session.surface_refuge().name)
	var waypoint := ""
	var known: Array = []
	if session.is_primary():
		waypoint = _road_waypoint()
		known = _known_road_stops()
		if not waypoint.is_empty():
			var site := CampaignRoute.site(session.manifest.route, waypoint)
			var point := CampaignRoute.position(session.manifest.route, waypoint)
			_wrapped_text(column, "Tracked · %s · East %d, North %d" % [site.title, roundi(point.x), -roundi(point.z)])
		var valley: Dictionary = session.data.get("valley", {})
		for start: String in ValleyActivities.DISPATCHES:
			if valley.get("work", {}).get(start) != "active": continue
			var stop: Dictionary = ValleyRoutes.SITES[ValleyActivities.DISPATCHES[start].destination]
			var dispatch := _text(column, "Dispatch to %s\nEast %d, North %d" %
				[stop.title, roundi(stop.position.x), -roundi(stop.position.y)], 24, WorldAtlas.DISPATCH)
			dispatch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_text(column, "King’s Road overview", 26, GOLD)
		var overview := RoadMap.new()
		overview.route = session.manifest.route
		overview.world = world
		overview.position_world = p + _map_origin()
		overview.passed = known
		overview.waypoint = waypoint
		column.add_child(overview)
		_text(column, "● You   ◆ Known   ◆ Tracked", 21, MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var junction := CampaignRoute.position(session.manifest.route, "district_road")
		_wrapped_text(column, "To Wayfarer’s Rest, follow the northbound road from East %d." % roundi(junction.x))
		_wrapped_text(column, "Follow the coastal road south from the main road at East 384.")
		var bridge: Vector2 = world.terrain.campaign_coast.bridge_coordinates()
		_wrapped_text(column, "Coastal wagon bridge · East %d, North %d" % [roundi(bridge.x), -roundi(bridge.y)])
	else:
		_text(column, "%s · %s" % [session.time_text(), "Indoors" if world.is_indoors() else session.weather()], 24, MUTED)
		var plan: RefCounted = world.terrain.coastal_plan
		if plan != null:
			var bridge: Vector2 = plan.bridge_center
			_text(column, "Wagon bridge", 30, GOLD)
			_text(column, "East %d   North %d" % [roundi(bridge.x), -roundi(bridge.y)])
			_text(column, "Tributary ↑   Sea ↓", 24, MUTED)
		else:
			_text(column, "Main road  ↔", 30, GOLD)
			_wrapped_text(column, "Western Hearths  →  River March  →  Eastern Holds  →  Pale Reach")
	atlas.landmarks = _with_death_gold_landmark(_map_landmarks(known, waypoint, false, quest), death_gold_waypoint())

func _map_origin() -> Vector3:
	return Vector3(world.terrain._global_x(0.0), 0.0, world.terrain._global_z(0.0))

func _known_road_stops() -> Array:
	var known := road_story_record().keys()
	for station in finale_record().get("preparation", {}):
		if Finale.RELAYS.has(station) and station not in known: known.append(station)
	return known

func main_quest_marker() -> Dictionary:
	if session == null: return {}
	if is_instance_valid(district) and not district.inline_surface: return district.main_quest_marker()
	if not is_instance_valid(world) or not is_instance_valid(world.player): return {}
	if session.in_site_dungeon():
		var mine: bool = session.in_abandoned_mine()
		var saved := AbandonedMine.active_record(session.data) if mine else SplitCrown.active_record(session.data)
		var guards := {}
		if mine:
			for room: String in AbandonedMine.GUARD_ROOMS:
				if not saved[room]: guards[room] = world.guards.get(room)
		elif not _split_crown_trial_cleared(saved.get("trial", {})):
			guards.finale = world.trial_guardian
		return main_quest_navigation.site_dungeon(world, _mine_objective() if mine else _split_crown_objective(),
			saved.shortcut_open, guards)
	var current: RefCounted = district.session if is_instance_valid(district) else null
	var objective: Dictionary = district._district_objective() if current != null else session.main_quest_objective()
	if objective.is_empty(): return {}
	if current == null: return {}
	var preparation := _tracked_finale_objective()
	if not preparation.is_empty(): objective = preparation
	return main_quest_navigation.surface(objective, world, current, district.world, _map_origin())

func _relay_tracking_paused() -> bool:
	var state: Dictionary = session.data
	return CourtBreach.active(state.get("court_breach", {})) or state.get("relay_release") == "primed" \
		or (CampaignStory.is_dawn_quest(state.district.state) and not CampaignStory.active_rescue(state).is_empty())


func _tracked_finale_objective() -> Dictionary:
	if finale_waypoint.is_empty() or CampaignStory.finished(road_story_record()): return {}
	var state: Dictionary = session.data
	if _relay_tracking_paused(): return {}
	if not CampaignStory.ready(state.district.state): return {}
	var dawn := CampaignStory.is_dawn_quest(state.district.state)
	var action := ""
	var facts: Dictionary = finale_record().get("preparation", {})
	if finale_waypoint == "pale_court" and road_story_record().has("pale_court") and not facts.has("housing"):
		action = "Check how the Crown held the fire"
	elif Finale.RELAYS.has(finale_waypoint):
		if dawn:
			if facts.get(finale_waypoint) != "ready" and finale_waypoint != "last_relay": action = "Light the stone with the lantern"
		else:
			match facts.get(finale_waypoint, ""):
				"": action = "Turn the relay wheel"
				"aligned": action = "Lock the wheel in place"
	if action.is_empty(): return {}
	var site := CampaignRoute.site(session.manifest.route, finale_waypoint)
	var light := dawn and Finale.RELAYS.has(finale_waypoint)
	return {"id": finale_waypoint, "space": "overland", "name": site.title, "action": action,
		"input": "lantern" if light else "interact", "requires_focus": light}


func _with_main_quest_landmark(landmarks: Array[Dictionary], quest: Dictionary) -> Array[Dictionary]:
	if not quest.is_empty():
		landmarks.append({"id": quest.id, "position": quest.position,
			"destination": quest.destination, "name": quest.get("via", quest.name), "tracked": true, "kind": "main_quest"})
	return landmarks


func _map_landmarks(known: Array, waypoint: String, live_dungeons_only: bool = false, quest: Dictionary = {}) -> Array[Dictionary]:
	var landmarks: Array[Dictionary] = world.refuge_landmarks()
	var origin := _map_origin()
	if quest.is_empty() and not live_dungeons_only: quest = main_quest_marker()
	if session.is_primary():
		var stops := known.duplicate()
		if "district_road" not in stops: stops.append("district_road")
		if not waypoint.is_empty() and waypoint not in stops: stops.append(waypoint)
		for id in stops:
			var site := CampaignRoute.site(session.manifest.route, id)
			if site.get("space") not in ["overland", "surface"]: continue
			var tracked: bool = id == waypoint and id == finale_waypoint and id != quest.get("id")
			var point := CampaignRoute.position(session.manifest.route, id) if tracked \
				else Navigation.route_landmark_position(session.manifest.route, id)
			landmarks.append({"position": point - origin, "name": site.title,
				"known": id in known, "tracked": tracked,
				"kind": "tracked_quest" if tracked else Navigation.route_landmark_kind(id)})
		var valley: Dictionary = session.data.get("valley", {})
		var dispatch_stops: Array[String] = []
		for start: String in ValleyActivities.DISPATCHES:
			if valley.get("work", {}).get(start) == "active": dispatch_stops.append(ValleyActivities.DISPATCHES[start].destination)
		for id: String in ValleyRoutes.SITES:
			var dispatch := id in dispatch_stops
			if not dispatch and not valley.get("known", {}).has(id): continue
			var site: Dictionary = ValleyRoutes.SITES[id]
			var position: Vector2 = site.position
			landmarks.append({"position": Vector3(position.x, 0.0, position.y) - origin,
				"name": site.title, "known": valley.get("known", {}).has(id), "dispatch": dispatch, "kind": site.kind})
		if ValleyActivities.bracken_record(session.data).get("tracked", false):
			var lead := ValleyActivities.bracken_objective(session.data)
			if lead.has("point"):
				var point: Vector2 = lead.point
				landmarks.append({"id": ValleyActivities.BRACKEN_FIELD, "position": Vector3(point.x, 0.0, point.y) - origin,
					"name": lead.title, "known": true, "tracked": true, "kind": "tracked_quest"})
		var circles: Dictionary = session.data.get(SplitCrown.CIRCLES_FIELD, {})
		var ids: Array = world.terrain.stone_circle_sites.keys() if live_dungeons_only else circles.keys()
		for id: String in ids:
			if not circles.has(id): continue
			var circle := SplitCrown.site(circles[id], id)
			var point: Vector2 = world.terrain.circle_local_position(circle)
			landmarks.append({"position": Vector3(point.x, 0.0, point.y), "name": circle.name, "kind": "ruin", "known": true})
		var mines: Dictionary = session.data.get(AbandonedMine.MINES_FIELD, {})
		var mine_ids: Array = world.terrain.abandoned_mine_sites.keys() if live_dungeons_only else mines.keys()
		var mine_lead := ValleyActivities.mine_lead_record(session.data)
		for id: String in mine_ids:
			if not mines.has(id): continue
			var mine := AbandonedMine.site(mines[id], id)
			var point: Vector2 = world.terrain.mine_local_position(mine)
			var tracked: bool = mine_lead.get("site_id") == id and mine_lead.tracked
			var name: String = mine.name
			if tracked: name += " · Shift kit"
			elif mine_lead.get("site_id") == id and mines[id].shortcut_open: name += " · Gallery open"
			landmarks.append({"id": id, "position": Vector3(point.x, 0.0, point.y), "name": name,
				"kind": "tracked_quest" if tracked else "mine", "known": true, "tracked": tracked})
	var bridge := Vector2.INF
	if world.terrain.campaign_coast != null:
		bridge = world.terrain.campaign_coast.bridge_coordinates()
	elif world.terrain.coastal_plan != null:
		bridge = world.terrain.coastal_plan.bridge_center
	if bridge.is_finite():
		landmarks.append({"position": Vector3(bridge.x, 0.0, bridge.y) - origin, "name": "Wagon bridge", "kind": "crossing"})
	if is_instance_valid(district) and district.inline_surface:
		var selected: String = district.session.tracked_quest_id()
		if not selected.is_empty() and selected != "main/receipt":
			var tracked := MapView.resolve_surface_quest_marker(district.session, district.world)
			if not tracked.is_empty() and tracked.id != quest.get("id"):
				landmarks.append({"position": world.terrain.district_attachment.world_position(tracked.position) - origin,
					"name": tracked.name, "tracked": true, "kind": "tracked_quest"})
		for id: String in district.session.data.discovered:
			if not MapView.PLACE_NAMES.has(id) or not district.session.manifest.positions.has(id) or quest.get("id") == id:
				continue
			var point := Navigation.district_landmark_position(district.session.manifest, id)
			landmarks.append({"position": world.terrain.district_attachment.world_position(point) - origin,
				"name": MapView.PLACE_NAMES[id], "kind": Navigation.district_landmark_kind(id), "known": true})
	return _with_main_quest_landmark(landmarks, quest)

func _journal_menu(from_pause: bool = false) -> void:
	if session.in_site_dungeon():
		var column := _quest_page("Journal", _pause_menu if from_pause else _close)
		if audio != null: audio.update_pause()
		_text(column, _dungeon_name(), 34, GOLD)
		if session.in_abandoned_mine():
			_wrapped_text(column, _mine_route_note())
			return
		_wrapped_text(column, _split_crown_route_note())
		var saved := SplitCrown.active_record(session.data)
		if saved.ossuary_read:
			_wrapped_text(column, "The masons cut a second passage so they could leave without crossing the burial rooms.")
		return
	if is_instance_valid(district) and not CampaignStory.ready(district.session.data):
		_open_quest_journal()
		return
	var column := _quest_page("Journal", _pause_menu if from_pause else _close)
	if audio != null: audio.update_pause()
	if session.is_primary():
		var opening: Dictionary = session.data.district.state
		_text(column, "Steal Back the Dawn" if CampaignStory.is_dawn_quest(opening) else "The Hollow Road", 34, GOLD)
		var recap: String = session.dawn_quest_recap(opening)
		if not recap.is_empty(): _wrapped_text(column, recap)
		var record := road_story_record()
		var objective := main_quest_marker()
		if not objective.is_empty(): _wrapped_text(column, objective.action + " · " + objective.name)
		if CampaignStory.is_dawn_quest(opening): _journey_routes(column, record)
		if CampaignStory.finished(record):
			_wrapped_text(column, Finale.summary(finale_record(), record))
			if CampaignStory.market_roll_available(opening, record):
				_wrapped_text(column, CampaignStory.MARKET_ROLL_LEAD)
		elif (CampaignStory.is_dawn_quest(opening) or CampaignStory.has_court_lead(record)) and not CourtBreach.active(session.data.get("court_breach", {})):
			_button(column, "Plan to keep a crossing open", _relay_tasks.bind(from_pause))
		var survivors := CampaignStory.survivor_summary(opening) if CampaignStory.ready(opening) else ""
		if not survivors.is_empty(): _wrapped_text(column, survivors)
		if is_instance_valid(district): _button(column, "Side quests", _open_quest_journal)
		if _has_valley_notes():
			_button(column, "Valley field notes", _valley_notes.bind(_journal_menu.bind(from_pause)))

func _journey_routes(column: VBoxContainer, road: Dictionary) -> void:
	var stops := CampaignStory.available_stops(session.data)
	if stops.size() > 1:
		var active := CampaignStory.current_stop(session.data)
		for id: String in stops:
			if id == active and _tracked_finale_objective().is_empty(): continue
			var site := CampaignRoute.site(session.manifest.route, id)
			_button(column, "Track " + site.title, _follow_lead.bind(id))
	var destination := _scout_destination()
	if not destination.is_empty():
		var refuge := CampaignSession.RespawnRefuges.find(session.surface_refuges(), destination)
		_button(column, "Travel to " + ("the eastern crossroads" if destination == "east_hold_crossing" else refuge.name) + " via Miri’s trail", _take_scout_trail.bind(destination))
	if not CampaignStory.finished(road) and not session.data.get("fort_relief", {}).is_empty():
		var support := _fort_support()
		if not support.is_empty(): _wrapped_text(column, Finale.SURFACE_GROUPS[support] + " can guard the valley side of the arch.")


func _follow_lead(id: String) -> void:
	if id not in CampaignStory.available_stops(session.data): return
	session.data.road_pin = id
	finale_waypoint = ""
	autosave_pending = true
	_close()


func _scout_destination() -> String:
	# Miri leads the long road legs. A rescue or the escape must finish locally.
	if not session.is_primary() or session.in_site_dungeon(): return ""
	var state: Dictionary = session.data
	var opening: Dictionary = state.district.state
	if not CampaignStory.is_dawn_quest(opening) or not CampaignStory.ready(opening) or opening.space != "surface": return ""
	var road := road_story_record()
	var destination := ""
	if road.is_empty() and not state.has("fort_relief") and not state.has("thornrest_work"):
		destination = "east_hold_crossing"
	elif road.has("last_relay") and not road.has("wayfarers_rest"):
		destination = "wayfarers_rest"
	if destination.is_empty(): return ""
	var refuge := CampaignSession.RespawnRefuges.find(session.surface_refuges(), destination)
	var point: Vector3 = world.player.position + _map_origin()
	return destination if Vector2(point.x, point.z).distance_to(refuge.position) > 160.0 else ""


func _take_scout_trail(id: String) -> void:
	if id != _scout_destination() or id.is_empty() or checkpoint_loading: return
	if not world.player.safe_to_save() or world.hostiles_near(world.player.position, 12.0):
		toast("Reach safe ground away from enemies to follow Miri’s trail.")
		return
	var camp := CampaignSession.RespawnRefuges.find(session.surface_refuges(), id)
	var point: Vector2 = camp.position
	var height: float = world.terrain.samples.height_at(point.x, point.y)
	var chunk := Vector2i(floori(point.x / CampaignSession.CHUNK_SIZE), floori(point.y / CampaignSession.CHUNK_SIZE))
	var local := point - Vector2(chunk) * CampaignSession.CHUNK_SIZE
	sync_opening_pose()
	var candidate: RefCounted = store.restore_snapshot(session.snapshot())
	candidate.data.origin_chunk = [chunk.x, chunk.y]
	_place_portal_traveller(candidate.data, "overland", "surface", Vector3(local.x, height + 0.15, local.y), 0.0)
	var note := "Miri’s trail brings you home. The innkeeper is waiting." if id == "wayfarers_rest" else (
		"Follow the road east. Turn north at Nessa’s fort or go straight on to Thornrest.")
	await _try_journey_landing(candidate, slot, note, true)


func _has_valley_notes() -> bool:
	return (not session.data.get("valley", {}).get("known", {}).is_empty()
		or not ValleyActivities.bracken_record(session.data).is_empty())


func _valley_notes(back: Callable) -> void:
	var column := _page("Valley field notes", back)
	var lamp_quest := ValleyActivities.bracken_record(session.data)
	if not lamp_quest.is_empty():
		_text(column, ValleyActivities.BRACKEN_TITLE, 26, GOLD)
		_wrapped_text(column, ValleyActivities.bracken_objective(session.data).text)
		if lamp_quest.stage != "complete":
			var tracked: bool = lamp_quest.tracked
			_button(column, "Stop tracking this lead" if tracked else "Track this lead",
				_track_bracken.bind(not tracked, back))
	var mine_lead := ValleyActivities.mine_lead_record(session.data)
	if not mine_lead.is_empty():
		_text(column, ValleyActivities.MINE_LEAD_TITLE, 26, GOLD)
		_wrapped_text(column, ValleyActivities.mine_lead_text(session.data))
		if not ValleyActivities.mine_lead_complete(session.data):
			_button(column, "Stop tracking the mine" if mine_lead.tracked else "Track the mine",
				_track_mine_lead.bind(not mine_lead.tracked, back))
	var valley: Dictionary = session.data.get("valley", {})
	var work: Dictionary = valley.get("work", {})
	for id: String in ValleyActivities.DISPATCHES:
		if not work.has(id): continue
		var job: Dictionary = ValleyActivities.DISPATCHES[id]
		var start: Dictionary = ValleyRoutes.SITES[id]
		var stop: Dictionary = ValleyRoutes.SITES[job.destination]
		_text(column, "%s → %s" % [start.title, stop.title], 26, GOLD).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if work[id] == "active":
			_wrapped_text(column, "Carry %s for %d gold. East %d, North %d." %
				[job.cargo, job.coin, roundi(stop.position.x), -roundi(stop.position.y)])
		else:
			_wrapped_text(column, "Delivered " + job.cargo + ".")
	for id: String in ValleyRoutes.SITES:
		var site: Dictionary = ValleyRoutes.SITES[id]
		if not valley.get("known", {}).has(id): continue
		_text(column, site.title, 26, GOLD)
		if site.activity == "survey" and work.get(id) == "complete":
			_wrapped_text(column, ValleyActivities.NOTES[id])
		else:
			_wrapped_text(column, "East %d, North %d" % [roundi(site.position.x), -roundi(site.position.y)])

func _track_bracken(tracked: bool, back: Callable) -> void:
	var saved := ValleyActivities.bracken_record(session.data)
	if saved.is_empty() or saved.stage == "complete": return
	saved.tracked = tracked
	autosave_pending = true
	_valley_notes(back)


func _track_mine_lead(tracked: bool, back: Callable) -> void:
	var saved := ValleyActivities.mine_lead_record(session.data)
	if saved.is_empty() or ValleyActivities.mine_lead_complete(session.data): return
	saved.tracked = tracked
	autosave_pending = true
	_valley_notes(back)


func _open_quest_journal() -> void:
	_close()
	sync_opening_pose()
	district._character_menu(2)

func road_story_record() -> Dictionary:
	return session.data.get("road_story", {})

func finale_record() -> Dictionary:
	return session.data.get("finale", {})


func _relay_tasks(from_pause: bool) -> void:
	var column := _quest_page("The relay stones", _journal_menu.bind(from_pause))
	var dawn := CampaignStory.is_dawn_quest(session.data.district.state)
	var facts: Dictionary = finale_record().get("preparation", {})
	var suspended := _relay_tracking_paused()
	var road := road_story_record()
	if dawn:
		var opening: Dictionary = session.data.district.state
		if suspended:
			_wrapped_text(column, "The gold guide stays with your current task. Relay tracking resumes when it’s over.")
		if facts.get("last_relay") != "ready":
			_wrapped_text(column, "Catch the Dawnfire and turn the wheel to light the Last Road relay.")
		if not facts.has("housing"):
			_wrapped_text(column, "Study the Crown housing at the Pale Court." if road.has("pale_court") else
				"At the Court, get Varek’s help or record either diagram to learn how to make the arch safe.")
		if facts.get("forest_relay") != "ready" and not road.has("thornrest") and not road.has("pale_court"):
			_wrapped_text(column, "Finish helping Thornrest and the crew will light the Forest relay.")
		_wrapped_text(column, "Three lit stones keep the arch safe. Use your lantern at any dark roadside stone.")
		var supporters := Finale.surface_group(road, opening, _fort_support())
		if not Finale.hush_available(opening):
			_wrapped_text(column, "The far watch needs both Tavin and Elin in the Hush. They can’t guard it from home.")
		elif not supporters.is_empty():
			var group := Finale.watch_name(supporters)
			if facts.has("surface_watch") and facts.has("hush_watch"):
				_wrapped_text(column, "Tavin, Elin and %s are ready to guard the arch." % group)
			else:
				_wrapped_text(column, "Or call Tavin, Elin and %s from the Last Road relay. They can guard the arch without the other stones." % group)
		else:
			var options: Array[String] = []
			var fort: Dictionary = session.data.get("fort_relief", {})
			var crew: Dictionary = session.data.get("thornrest_work", {})
			if not road.has("pale_court"):
				if not road.has(Relief.GATE) and not Relief.finished(fort): options.append("help Nessa")
				if not road.has("thornrest") and (crew.is_empty() or (crew.plan == "refuge" and crew.outcome == "")):
					options.append("shelter Thornrest’s families")
			_wrapped_text(column, "Nobody is free to guard this side of the arch." if options.is_empty() else
				"Tavin and Elin can watch the far side. For guards here, %s." % " or ".join(options))
	else:
		_wrapped_text(column, "Wake all three relay stones to keep the crossing open. Turn each wheel, then lock it in place.")
	for id: String in Finale.RELAYS:
		var title: String = Finale.RELAYS[id]
		var state: String = facts.get(id, "")
		if state == "ready":
			_wrapped_text(column, title + " · Ready")
		elif not suspended and (not dawn or id != "last_relay"):
			_button(column, ("Stop tracking " if finale_waypoint == id else "Track ") + title, func():
				finale_waypoint = "" if finale_waypoint == id else id
				_map_menu(from_pause))
	if not suspended and road.has("pale_court") and not facts.has("housing"):
		_button(column, "Stop tracking the Crown" if finale_waypoint == "pale_court" else "Track the Crown housing", func():
			finale_waypoint = "" if finale_waypoint == "pale_court" else "pale_court"
			_map_menu(from_pause))
	_button(column, "Back to the journal", _journal_menu.bind(from_pause))


func _road_waypoint() -> String:
	var objective: Dictionary = world.story_objective()
	var id: String = objective.get("id", "")
	if id == "last_relay" and not _court_complete(): return "pale_court"
	if not _tracked_finale_objective().is_empty(): return finale_waypoint
	var relief: Dictionary = session.data.get("fort_relief", {})
	if id == Relief.GATE and not relief.is_empty(): return Relief.objective(relief).station
	return id

func _road_direction(waypoint: String) -> String:
	var breach: Dictionary = session.data.get("court_breach", {})
	if CourtBreach.active(breach):
		return "Escape south through the gate · %d s" % CourtBreach.seconds_left(breach, int(session.data.tick))
	if waypoint.is_empty(): return ""
	var anchor := CampaignRoute.position(session.manifest.route, waypoint)
	var east := roundi(world.terrain._global_x(world.player.position.x))
	var north := roundi(-world.terrain._global_z(world.player.position.z))
	var dx := roundi(anchor.x) - east
	var dz := -roundi(anchor.z) - north
	var site := CampaignRoute.site(session.manifest.route, waypoint)
	if waypoint == "wayfarers_rest":
		var branch: float = world.terrain.district_attachment.branch_distance(east, -north)
		if absi(dx) < 12 and absi(dz) <= 12:
			return "Nearby · Wayfarer’s Rest"
		if branch <= 18.0: return "Wayfarer’s Rest · Follow the inn road north"
		if north < 35:
			var junction := CampaignRoute.position(session.manifest.route, "district_road")
			return "Wayfarer’s Rest · Northbound turn at East %d" % roundi(junction.x)
		return "Wayfarer’s Rest · %d m away" % roundi(Vector2(dx, dz).length())
	if not _court_complete() and road_story_record().has("pale_court") and abs(dx) <= 7 and north >= 48:
		return "Enter the courtyard · Confront Varek"
	if abs(dx) <= 5 and abs(dz) <= 6: return "Nearby · " + site.title
	# A fort lies at the end of a spur. Reach its highway junction first.
	var same_spur := absi(dx) <= 5
	if absi(dz) <= 6:
		return "%s · %d m %s" % [site.title, absi(dx), "east" if dx > 0 else "west"]
	if not same_spur and absi(north) > 12:
		return "%s · Return to the main road" % site.title
	if not same_spur:
		return "%s · %d m %s along the road" % [site.title, abs(dx), "east" if dx > 0 else "west"]
	return "%s · %d m %s" % [site.title, abs(dz), "north" if dz > 0 else "south"]

func _story_stop_menu(id: String) -> void:
	if id not in CampaignStory.available_stops(session.data): return
	var objective := CampaignStory.objective(road_story_record(), id)
	if id == "last_relay":
		_finale_station_menu(id)
		return
	if id == Relief.GATE:
		_fort_relief_menu(id)
		return
	if id == "thornrest" and CampaignStory.is_dawn_quest(session.data.district.state):
		_thornrest_menu(false)
		return
	var site := CampaignRoute.site(session.manifest.route, id)
	var column := _page("Thornrest’s road crew" if id == "thornrest" else site.title, _close)
	audio.update_pause()
	_wrapped_text(column, objective.brief)
	for action in objective.actions:
		_button(column, objective.actions[action], _commit_story_stop.bind(id, action))
	_button(column, "Back to the road", _close)

func _thornrest_menu(at_finish: bool, message: String = "") -> void:
	var work: Dictionary = session.data.get("thornrest_work", {})
	var column := _quest_page("Thornrest shelter" if at_finish else "Thornrest’s road crew", _close)
	if audio != null: audio.update_pause()
	if not message.is_empty(): _wrapped_text(column, message)
	if work.is_empty():
		_wrapped_text(column, CampaignStory.BRIEFS[1])
		for action in CampaignStory.ACTIONS[1]:
			_button(column, CampaignStory.ACTIONS[1][action], _begin_thornrest.bind(action))
	elif work.outcome == "failed":
		_wrapped_text(column, "The crew fell back when the road split. They left directions to the Pale Court.")
		_button(column, "Read the Court orders", _commit_story_stop.bind("thornrest", "anchor", "failed"))
	elif at_finish:
		if is_instance_valid(world.thornrest_relief_site) and world.thornrest_relief_site.ready_to_finish():
			var label := "Bring the families inside" if work.plan == "refuge" else "Confirm the crew made it across"
			_button(column, label, _commit_story_stop.bind("thornrest", work.plan, "completed"))
		else:
			_wrapped_text(column, "Stay with the families until they reach this marker." if work.plan == "refuge"
				else "Light each crack, or catch both where they meet. Then let the crew cross.")
	else:
		var lead := "Lead the families east to the marked shelter. Stay close so they can follow." if work.plan == "refuge" \
			else "Raise your lantern near each crack. Look for a place where the light will reach both."
		_wrapped_text(column, lead)
		_button(column, "Withdraw and read the Court orders", _commit_story_stop.bind("thornrest", "anchor", "withdrawn"))
	_button(column, "Back to the road", _close)


func _begin_thornrest(plan: String) -> void:
	if not world.player.safe_to_save():
		_thornrest_menu(false, "Reach solid ground away from a fight before committing.")
		return
	if session.data.has("thornrest_work") or not CampaignStory.ACTIONS[1].has(plan): return
	session.data.thornrest_work = {"plan": plan, "outcome": ""}
	if not _write_checkpoint():
		session.data.erase("thornrest_work")
		_thornrest_menu(false, store.error)
		return
	world.update_story_post()
	_close()
	toast("Lead the families to the shelter. Stay close." if plan == "refuge" else "Light the cracks. Where they meet, one flash can reach both.", true)


func _commit_story_stop(id: String, action: String, thornrest_result: String = "") -> void:
	if not world.player.safe_to_save():
		_close()
		toast("Reach solid ground away from a fight before committing.")
		return
	var previous: Dictionary = session.data
	var candidate := previous.duplicate(true)
	var road: Dictionary = candidate.get("road_story", {})
	if not CampaignStory.commit(road, id, action, CampaignStory.is_dawn_quest(candidate.district.state)): return
	candidate.road_story = road
	if not thornrest_result.is_empty():
		if not candidate.has("thornrest_work"): return
		if thornrest_result == "completed" and (not is_instance_valid(world.thornrest_relief_site)
				or not world.thornrest_relief_site.ready_to_finish()): return
		candidate.thornrest_work.outcome = thornrest_result
		Finale.connect_allies(candidate)
	var gained := CampaignSession.DistrictSession.grant_heart_capacity(candidate, 1) if id == "thornrest" and thornrest_result not in ["failed", "withdrawn"] else 0
	var training := CampaignSession.DistrictSession.milestone_note(candidate, id)
	session.data = candidate
	if not _write_checkpoint():
		session.data = previous
		var column := _page("Checkpoint unavailable", _close)
		_wrapped_text(column, store.error)
		if thornrest_result.is_empty():
			_button(column, "Try again", _story_stop_menu.bind(id))
		else:
			_button(column, "Try again", _thornrest_menu.bind(thornrest_result == "completed"))
		return
	world.update_story_post()
	if id == "thornrest" and is_instance_valid(world.thornrest_relief_site): world.thornrest_relief_site.refresh()
	_close()
	var note: String = CampaignStory.RESULTS[action]
	if thornrest_result in ["failed", "withdrawn"]:
		note = "The crew fell back. The written orders lead to the Pale Court."
	if thornrest_result == "completed": note += " The Forest relay shines."
	if gained > 0: note += " Your maximum health grows by one heart."
	toast(note + training)

func fort_relief_summary() -> String:
	var record: Dictionary = session.data.get("fort_relief", {})
	return "" if record.is_empty() else Relief.summary(record)


func _fort_support() -> String:
	return Relief.effects(session.data.get("fort_relief", {})).support


func _fort_relief_menu(station: String, message: String = "") -> void:
	var relief: Dictionary = session.data.get("fort_relief", {})
	var continue_story := Relief.GATE in CampaignStory.available_stops(session.data)
	var dawn := CampaignStory.is_dawn_quest(session.data.district.state)
	var column := _quest_page("Captain Nessa" if station == Relief.GATE else "Watchtower refuge", _close)
	audio.update_pause()
	if not message.is_empty(): _wrapped_text(column, message)
	if dawn and relief.get("resolution") == "failed" and station == Relief.WATCHTOWER:
		var setback := "“We pulled you clear. The watch is staying here.”" if relief.plan == "defend" else (
			"“The crew found cover. We’re staying to get them out.”")
		_wrapped_text(column, setback + " Varek went toward Thornrest. Go warn them.")
	elif not relief.is_empty():
		_wrapped_text(column, Relief.summary(relief))
	elif continue_story:
		_wrapped_text(column, CampaignStory.BRIEFS[0])
		if station == Relief.GATE:
			_wrapped_text(column, "Check the supply chest beside the gate. If you defend, step outside the ogre’s slam ring and strike as it recovers.")
	var local_site: Node3D = world.fort_relief_site
	var prepared: bool = is_instance_valid(local_site) and local_site.task_ready(relief)
	var actions := Relief.actions(relief, station, prepared)
	if continue_story and dawn and Relief.finished(relief) and station == Relief.WATCHTOWER:
		_button(column, CampaignStory.ACTIONS[0].orders, _commit_story_stop.bind(Relief.GATE, "orders"))
	elif continue_story and not dawn and (relief.is_empty() or (Relief.finished(relief) and station == Relief.WATCHTOWER)):
		for action in CampaignStory.ACTIONS[0]:
			_button(column, CampaignStory.ACTIONS[0][action], _commit_story_stop.bind(Relief.GATE, action))
	if continue_story:
		for action in actions:
			if dawn and action == Relief.BYPASS: continue
			_button(column, actions[action], _commit_relief_action.bind(station, action))
	_button(column, "Return to the fort", _close)


func _commit_relief_action(station: String, action: String) -> void:
	if not world.player.safe_to_save():
		_fort_relief_menu(station, "Reach solid ground away from the fighting first.")
		return
	var previous: Dictionary = session.data
	var candidate := previous.duplicate(true)
	var record: Dictionary = candidate.get("fort_relief", {})
	var local_site: Node3D = world.fort_relief_site
	var prepared: bool = is_instance_valid(local_site) and local_site.task_ready(record)
	if Relief.GATE not in CampaignStory.available_stops(candidate): return
	var result := Relief.act(record, station, action, prepared)
	if not result.accepted:
		_fort_relief_menu(station, result.message)
		return
	candidate.fort_relief = record
	var story_advanced := false
	if CampaignStory.is_dawn_quest(candidate.district.state) and record.task and record.resolution in ["", "resolved"]:
		if not Relief.finished(record): Relief.act(record, station, Relief.RESOLVE, prepared)
		var road: Dictionary = candidate.get("road_story", {})
		story_advanced = CampaignStory.commit(road, Relief.GATE, "nessa", true)
		if story_advanced:
			candidate.road_story = road
			result.message += " " + CampaignStory.RESULTS.nessa
			result.message += CampaignSession.DistrictSession.milestone_note(candidate, Relief.GATE)
	var support: String = Relief.effects(record).support
	if support == "fort_watch":
		candidate.coin += 18
		result.message += " Nessa’s watch shares 18 gold."
	elif support == "relief_crews":
		candidate.potions += 2
		result.message += " The crew shares two healing draughts."
	session.data = candidate
	if not _write_checkpoint():
		session.data = previous
		_fort_relief_menu(station, store.error)
		return
	if is_instance_valid(local_site): local_site.refresh()
	world.update_story_post()
	_close()
	toast(result.message, true)


func court_breach_summary() -> String:
	return CourtBreach.summary(session.data.get("court_breach", {}))


func court_choice_summary() -> String:
	return CourtBreach.choice_summary(session.data.get("court_breach", {}))


func _court_complete() -> bool:
	var record: Dictionary = session.data.get("court_breach", {})
	return record.is_empty() or CourtBreach.finished(record)


func _court_menu(message: String = "") -> void:
	var record: Dictionary = session.data.get("court_breach", {})
	var dawn := CampaignStory.is_dawn_quest(session.data.district.state)
	var column := _quest_page("Varek and the Dawnfire" if dawn else "Varek and the Crown", _close)
	audio.update_pause()
	if not message.is_empty(): _wrapped_text(column, message)
	if CourtBreach.active(record):
		_wrapped_text(column, "Run down the middle to the south gate. There’s also an emergency passage here.")
	elif CourtBreach.finished(record):
		_wrapped_text(column, CourtBreach.summary(record))
	elif dawn:
		_wrapped_text(column, "“Every night I hear Miri calling from the Hush,” Varek says. “I took the Dawnfire to light her way home.”")
		_wrapped_text(column, "The Crown shudders. Another road cracks under your feet.")
		_court_last_chance(column)
		_button(column, "Read the Crown diagram", _court_evidence_menu.bind(CourtBreach.MAIN_DIAGRAM))
		if record.get("service") == "read" or record.get("main_read", false):
			_wrapped_text(column, "Your notes show how to make the arch safe without Varek.")
		_wrapped_text(column, "Varek can hold the south gate for you. Pull the lever alone and he’ll run. Follow the gold guide out.")
	else:
		_wrapped_text(column, "‘I only meant to find Ila,’ Varek says. His hand stays on the draw lever.")
		_wrapped_text(column, "The Crown is tearing up the roads. Varek can hold the gate longer if he helps you stop it.")
	var choices := CourtBreach.actions(record, _court_road(record))
	for action in choices:
		var label: String = CourtBreach.RESCUED_MIRI if dawn and action == "persuade" else choices[action]
		_button(column, label, _commit_court_action.bind(action))
	_button(column, "Back to the courtyard", _close)


func _court_last_chance(column: VBoxContainer) -> void:
	var road := road_story_record()
	if road.has("thornrest") and road.has(Relief.GATE): return
	var missed := "Thornrest" if not road.has("thornrest") else "Nessa’s fort"
	_wrapped_text(column, "Stopping the Crown ends your chance to help %s." % missed)
	_button(column, "Track " + missed, _follow_lead.bind("thornrest" if not road.has("thornrest") else Relief.GATE))


func _court_evidence_menu(target: String, feedback: String = "") -> void:
	var record: Dictionary = session.data.get("court_breach", {})
	var main := target == CourtBreach.MAIN_DIAGRAM
	var recorded: bool = record.get("main_read", false) if main else record.get("service") == "read"
	var back: Callable = _court_menu if main else _close
	var column := _quest_page("Crown diagram" if main else "Backup controls", back)
	audio.update_pause()
	_wrapped_text(column, CourtBreach.MAIN_ACCOUNT if main else CourtBreach.BACKUP_ACCOUNT)
	if not feedback.is_empty(): _wrapped_text(column, feedback)
	if not recorded:
		_button(column, "Record the diagram" if main else "Record the backup instructions", _record_court_evidence.bind(target))
	if not main and CampaignStory.is_dawn_quest(session.data.district.state):
		_court_last_chance(column)
		_button(column, "Stop the Crown from here", _commit_court_action.bind("interrupt", true))
	_button(column, "Back to Varek" if main else "Back to the service walk", back)


func _commit_court_action(action: String, backup := false) -> void:
	if not world.player.safe_to_save():
		if backup: _court_evidence_menu(CourtBreach.SERVICE_PANEL, "Stand on solid ground before acting.")
		else: _court_menu("Stand on solid ground before acting.")
		return
	var record: Dictionary = session.data.get("court_breach", {}).duplicate()
	if backup:
		if action != "interrupt" or not CampaignStory.is_dawn_quest(session.data.district.state): return
		CourtBreach.use_service_walk(record, CourtBreach.SERVICE_PANEL)
		if record.get("service") != "read": return
	var road := _court_road(record, action)
	var result := CourtBreach.act(record, action, road, int(session.data.tick))
	if not result.accepted: return
	if _save_court_result(record, result, false, road):
		if CampaignStory.is_dawn_quest(session.data.district.state): finale_waypoint = ""
		_close()
		var inset := BREACH_NOTICE_BOTTOM_INSET if CourtBreach.active(record) else NOTICE_BOTTOM_INSET
		toast(result.message, true, inset)
	else:
		if backup: _court_evidence_menu(CourtBreach.SERVICE_PANEL, store.error)
		else: _court_menu(store.error)


func _court_road(record: Dictionary, action: String = "persuade") -> Dictionary:
	var road := road_story_record().duplicate()
	if CampaignStory.is_dawn_quest(session.data.district.state):
		CampaignStory.commit(road, "pale_court", CourtBreach.procedure(record, action), true)
	return road


func _tick_court_escape(defeated: bool = false, death_notice: String = "") -> bool:
	if session.in_site_dungeon(): return false
	var record: Dictionary = session.data.get("court_breach", {})
	if not CourtBreach.active(record): return false
	var tick := int(session.data.tick)
	if tick < court_checkpoint_retry and not defeated: return false
	var site: Node3D = world.court_breach_site
	var at_exit: bool = is_instance_valid(site) and world.player.is_on_floor() and world.player.global_position.z >= site.global_position.z + 15.0
	# While the escape stays within its time window, only the marked red
	# bands can harm a grounded traveller who leaves the central lane.
	if not defeated and not at_exit and CourtBreach.seconds_left(record, tick) > 0:
		if is_instance_valid(site) and tick % 30 == 0 and CourtBreach.phase(record, tick) == "breach":
			if world.player.is_on_floor() and site.hazard_at(site.to_local(world.player.global_position)):
				world.player.receive_damage(2, site.global_position)
		return false
	var candidate := record.duplicate()
	var result := CourtBreach.fail(candidate, tick) if defeated else CourtBreach.advance(candidate, tick, at_exit)
	if not result.accepted: return false
	if _save_court_result(candidate, result, defeated):
		toast(result.message + (" " + death_notice if not death_notice.is_empty() else ""), true)
		return true
	court_checkpoint_retry = tick + 60
	toast(store.error, false)
	return false


func _save_court_result(record: Dictionary, result: Dictionary, keep_defeat: bool = false, road: Dictionary = {}) -> bool:
	var previous: Dictionary = session.data
	var candidate := previous.duplicate(true)
	candidate.court_breach = record
	if not road.is_empty() and road != candidate.get("road_story", {}):
		candidate.road_story = road
		result.message += CampaignSession.DistrictSession.milestone_note(candidate, "pale_court")
	var helped := CourtBreach.varek(record) == "cooperating"
	var studied: bool = CampaignStory.is_dawn_quest(candidate.district.state) and (record.get("main_read", false) or record.get("service") == "read")
	if not CourtBreach.finished(record) and (helped or studied):
		var preparation: Dictionary = candidate.get("finale", {})
		if Finale.prepare(preparation, "pale_court", "study_housing", candidate.road_story, candidate.district.state, _fort_support()).accepted:
			candidate.finale = preparation
			result.message += " Varek shows you how to steady the relay." if helped else " Your notes show how to steady the relay."
	var landing := Vector3.ZERO
	if result.recover:
		landing = world.court_recovery_position()
		candidate.position = [landing.x, landing.y, landing.z]
		candidate.last_safe_position = candidate.position.duplicate()
		candidate.hp = maxi(4, int(candidate.hp))
	session.data = candidate
	if not _write_checkpoint():
		if not keep_defeat:
			session.data = previous
			return false
		autosave_pending = true
		result.message += " " + store.error
	if result.recover:
		world.terrain.update_chunks(landing)
		world.player.restore_pose()
	world.update_story_post()
	if CourtBreach.finished(record) and CampaignStory.is_dawn_quest(candidate.district.state):
		var lead := "Follow the Dawnfire’s glow to the Last Road relay."
		var escape := "You made it out. The fire streaks from the broken Crown." if record.outcome == "exit" else (
			"The side passage brought you clear. The fire has escaped too.")
		result.message = escape + " " + lead
	return true


func _finale_station_menu(id: String, message: String = "", show_preparations: bool = false) -> void:
	var road := road_story_record()
	var opening: Dictionary = session.data.district.state
	var site := CampaignRoute.site(session.manifest.route, id)
	var column := _quest_page(site.title, _close)
	audio.update_pause()
	if CampaignStory.finished(road):
		_wrapped_text(column, Finale.summary(finale_record(), road))
		_button(column, "Back to the road", _close)
		return
	if not message.is_empty(): _wrapped_text(column, message)
	if id == "last_relay" and road.has("pale_court") and _court_complete() and CampaignStory.is_dawn_quest(opening):
		_dawn_finale_choices(column, road, opening, show_preparations)
		return
	var preparations := Finale.preparation(finale_record(), id, road, opening, _fort_support())
	for action in preparations:
		_button(column, preparations[action], _prepare_finale_station.bind(id, action))
	if id == "last_relay" and road.has("pale_court") and not _court_complete():
		_wrapped_text(column, "Resolve the breach at the Pale Court before using the relay.")
	elif id == "last_relay" and road.has("pale_court"):
		_wrapped_text(column, CampaignStory.survivor_summary(opening))
		var choices := Finale.endings(finale_record(), road, opening, _fort_support())
		for ending_id: String in choices:
			var choice: Dictionary = choices[ending_id]
			_text(column, choice.title, 27, GOLD)
			_wrapped_text(column, choice.detail)
			if choice.available:
				_button(column, CampaignStory.ACTIONS[3][ending_id], _confirm_finale.bind(ending_id, choice))
	elif message.is_empty() and preparations.is_empty():
		_wrapped_text(column, "The local preparation is complete.")
	_button(column, "Back to the road", _close)


func _dawn_finale_choices(column: VBoxContainer, road: Dictionary, opening: Dictionary, show_preparations: bool) -> void:
	var choices := Finale.endings(finale_record(), road, opening, _fort_support())
	if show_preparations:
		var preparations := Finale.preparation(finale_record(), "last_relay", road, opening, _fort_support())
		for action: String in preparations:
			_button(column, preparations[action], _prepare_finale_station.bind("last_relay", action))
		for id: String in choices:
			if choices[id].available: continue
			_text(column, choices[id].title, 27, GOLD)
			_wrapped_text(column, choices[id].detail)
		if not choices.restore.available:
			_button(column, "Find the other relay stones", _relay_tasks.bind(false))
		_button(column, "Back to the choice", _finale_station_menu.bind("last_relay"))
		return
	_wrapped_text(column, CampaignStory.survivor_summary(opening))
	match session.data.get("relay_release", ""):
		"":
			_wrapped_text(column, "“Dad?” Miri’s voice comes from the flame. But Miri is safe. The Listener has been calling to Varek in her voice.")
			_wrapped_text(column, "Catch the flame with your lantern before you decide what to do with the arch.")
			_button(column, "Stand against the Listener", _advance_relay_release.bind("primed"))
		"primed":
			_wrapped_text(column, "Catch the stolen flame with your lantern. Carry it to the wheel west of here and turn it. Your choice comes after that.")
		"ready":
			_wrapped_text(column, "The fire is yours. Shut the arch for good or leave a way back to Mere’s End.")
			for id: String in choices:
				if choices[id].available:
					_button(column, CampaignStory.ACTIONS[3][id], _confirm_finale.bind(id, choices[id]))
	if session.data.get("relay_release") == "ready":
		_button(column, "Allies, other paths and bargains", _finale_station_menu.bind("last_relay", "", true))
	_button(column, "Back to the road", _close)


func _advance_relay_release(next: String) -> void:
	if not _court_complete() or CampaignStory.finished(road_story_record()): return
	if not CampaignStory.is_dawn_quest(session.data.district.state): return
	if next == "ready":
		var relay: Node3D = world.finale_stations.get("last_relay")
		if not is_instance_valid(relay) or not relay.wheel_ready(): return
	var previous: String = session.data.get("relay_release", "")
	if next == "primed" and not previous.is_empty() or next == "ready" and previous != "primed": return
	if not world.player.safe_to_save():
		toast("Reach solid ground before working the relay.")
		return
	var source: Dictionary = session.data
	session.data = source.duplicate(true)
	session.data.relay_release = next
	Finale.connect_allies(session.data)
	if not _write_checkpoint():
		session.data = source
		toast(store.error)
		return
	finale_waypoint = ""
	world.update_story_post()
	_close()
	toast("The Listener is taking the fire! Step close to the flame and raise your lantern." if next == "primed"
		else "The wheel is set. Return to the relay to choose what to do with the crossing.", true)


func _prepare_finale_station(id: String, action: String) -> void:
	if not world.player.safe_to_save(): return
	var previous: Dictionary = session.data
	var candidate := previous.duplicate(true)
	var record: Dictionary = candidate.get("finale", {})
	var result := Finale.prepare(record, id, action, road_story_record(), candidate.district.state, _fort_support())
	if result.accepted:
		candidate.finale = record
		session.data = candidate
		if not _write_checkpoint():
			session.data = previous
			result.message = store.error
		else:
			world.update_story_post()
			if action in ["light", "couple", "study_housing"] and finale_waypoint == id:
				finale_waypoint = ""
	_finale_station_menu(id, result.message, id == "last_relay" and CampaignStory.is_dawn_quest(candidate.district.state))


func _confirm_finale(id: String, choice: Dictionary) -> void:
	var column := _quest_page(choice.title, _finale_station_menu.bind("last_relay"))
	_wrapped_text(column, choice.detail)
	# Repeated confirm input must never choose a permanent ending.
	_button(column, "Back to the choice", _finale_station_menu.bind("last_relay"))
	_button(column, "Commit to " + choice.title, _commit_finale.bind(id))


func _commit_finale(id: String) -> void:
	if not _court_complete(): return
	if CampaignStory.is_dawn_quest(session.data.district.state) and session.data.get("relay_release") != "ready": return
	if not world.player.safe_to_save():
		_finale_station_menu("last_relay", "Reach solid ground away from a fight before committing.")
		return
	var previous: Dictionary = session.data
	var candidate := previous.duplicate(true)
	var record: Dictionary = candidate.get("finale", {})
	var opening: Dictionary = candidate.district.state
	var old_draughts := int(opening.potions)
	var group_rewarded: bool = opening.hush.reward_claimed
	var result := Finale.commit(record, id, candidate.road_story, opening, _fort_support())
	if not result.accepted:
		_finale_station_menu("last_relay", result.message)
		return
	if CampaignStory.is_dawn_quest(opening):
		result.message = "The Dawnfire is free. Open the Journal for Miri’s trail home. " + result.message
	candidate.road_story.last_relay = id
	candidate.finale = record
	candidate.potions += int(opening.potions) - old_draughts
	result.message += CampaignSession.DistrictSession.milestone_note(candidate, "last_road")
	if opening.hush.reward_claimed and not group_rewarded:
		result.message += CampaignSession.DistrictSession.milestone_note(candidate, "hush_rescue")
	session.data = candidate
	if not _write_checkpoint():
		session.data = previous
		var column := _page("Checkpoint unavailable", _finale_station_menu.bind("last_relay"))
		_wrapped_text(column, store.error)
		_button(column, "Try again", _finale_station_menu.bind("last_relay"))
		return
	finale_waypoint = ""
	world.update_story_post()
	if is_instance_valid(district) and is_instance_valid(district.world): district.world.refresh_hush()
	_close()
	toast(result.message, true)


func prepare_hush_finale(current: RefCounted, action: String) -> Dictionary:
	var previous := finale_record()
	var candidate := previous.duplicate(true)
	var result := Finale.prepare(candidate, "hush_notice", action, road_story_record(), current.data, _fort_support())
	if not result.accepted: return result
	session.data.finale = candidate
	if save_district(current): return result
	if previous.is_empty(): session.data.erase("finale")
	else: session.data.finale = previous
	return {"accepted": false, "message": store.error}


func complete_road_story(current: RefCounted) -> bool:
	var previous := road_story_record()
	var candidate := previous.duplicate()
	if not CampaignStory.commit(candidate, "wayfarers_rest", "report", CampaignStory.is_dawn_quest(current.data)): return false
	var previous_progress: Dictionary = current.data.progression.duplicate(true)
	var training := CampaignSession.DistrictSession.milestone_note(current.data, "road_home")
	session.data.road_story = candidate
	if save_district(current):
		if not training.is_empty(): current.last_message = CampaignStory.RESULTS.report + training
		return true
	current.data.progression = previous_progress
	if district.inline_surface: session.commit_surface_district()
	session.data.road_story = previous
	return false

func _world_coordinates(position: Vector3) -> Array:
	var origin: Array = session.data.get("origin_chunk", [0, 0])
	return [int(origin[0]) * 128 + roundi(position.x), -(int(origin[1]) * 128 + roundi(position.z))]

func _return_to_demo() -> void:
	get_tree().auto_accept_quit = true
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func toast(message: String, _accepted: Variant = null, bottom_inset := NOTICE_BOTTOM_INSET) -> void:
	if message.is_empty(): return
	_notice_bottom_inset = bottom_inset
	_position_field_notice()
	notification.text = message
	notice_time = 4.0

func hurt_flash() -> void:
	pass

func death_gold_position() -> Vector3:
	return session.death_gold_position()

func death_gold_waypoint() -> Dictionary:
	var point := death_gold_position()
	if point.is_finite(): return {"position": point}
	if session.death_gold_amount() == 0: return {}
	if session.in_site_dungeon():
		var entrance: Dictionary = world.map_landmarks()[0]
		return {"position": entrance.position, "via": entrance.name}
	var passage := "Dungeon entrance"
	match session.death_gold_space():
		"dungeon": passage = "Fane entrance"
		"hush": passage = "Fane threshold"
	return {"position": session.death_gold_surface_position(), "via": passage}

func _with_death_gold_landmark(landmarks: Array[Dictionary], marker: Dictionary) -> Array[Dictionary]:
	var point: Vector3 = marker.get("position", Vector3.INF)
	if point.is_finite():
		var title := "Fallen gold"
		if marker.has("via"): title += " via " + str(marker.via)
		landmarks.append({"position": point, "name": title, "kind": "death_gold"})
	return landmarks

func _collect_death_gold() -> void:
	var message: String = session.recover_death_gold(world.player.position)
	if message.is_empty(): return
	autosave_pending = true
	sync_opening_pose()
	if not slot.is_empty() and world.player.safe_to_save(): _write_checkpoint()
	toast(message, true)
	if audio != null: audio.feedback(true)

func defeat(point: Vector3 = Vector3.INF) -> void:
	if not is_instance_valid(world) or respawn_pending: return
	var fallen: Vector3 = point if point.is_finite() else world.player.position
	var gold: String = session.drop_death_gold(fallen)
	session.data.hp = session.max_hp()
	session.data.stamina = 100
	session.data.magicka = 100
	sync_opening_pose()
	if _tick_court_escape(true, gold): return
	if is_instance_valid(world.fort_relief_site):
		var relief: Dictionary = session.data.get("fort_relief", {})
		if Relief.fail(relief): world.fort_relief_site.refresh()
	var thornrest: Dictionary = session.data.get("thornrest_work", {})
	if not thornrest.is_empty() and thornrest.outcome.is_empty():
		thornrest.outcome = "failed"
	if session.in_site_dungeon():
		var entry := _site_dungeon_entry()
		session.data.position = [entry.x, entry.y, entry.z]
		session.data.last_safe_position = session.data.position.duplicate()
		world.player.restore_pose()
		_checkpoint_respawn("You recover at the dungeon entrance.", gold)
		return
	respawn_pending = true
	_respawn_at_surface_refuge.call_deferred(gold)

func _respawn_at_surface_refuge(gold: String) -> void:
	var refuge: Dictionary = session.surface_refuge()
	var point: Vector2 = refuge.position
	var height: float = world.terrain.samples.height_at(point.x, point.y)
	var chunk := Vector2i(floori(point.x / CampaignSession.CHUNK_SIZE), floori(point.y / CampaignSession.CHUNK_SIZE))
	var local := point - Vector2(chunk) * CampaignSession.CHUNK_SIZE
	session.data.origin_chunk = [chunk.x, chunk.y]
	session.data.position = [local.x, height + 0.15, local.y]
	session.data.last_safe_position = session.data.position.duplicate()
	session.data.hp = session.max_hp()
	router.clear()
	if is_instance_valid(district) and district.inline_surface:
		var defeated_world := detach_district_space()
		district.hush_was_in_village = false
		session.bind_surface_district(district.session)
		_mount_surface()
		_start_audio(self)
		if is_instance_valid(defeated_world): defeated_world.queue_free()
	else:
		_resume_journey()
	var landing_world := world
	# The remounted terrain checks its colliders after two physics frames.
	for frame in 3:
		if landing_world.spawn_checked or landing_world.spawn_failed: break
		await get_tree().physics_frame
		if not is_instance_valid(landing_world) or landing_world != world:
			respawn_pending = false
			return
	respawn_pending = false
	if not landing_world.spawn_checked:
		landing_world.spawn_failed = true
		autosave_pending = false
		_pause_menu()
		return
	sync_opening_pose()
	_checkpoint_respawn("You recover at %s." % refuge.name, gold)

func _checkpoint_respawn(message: String, gold: String) -> void:
	if not gold.is_empty(): message += " " + gold
	autosave_pending = true
	if not slot.is_empty() and not _write_checkpoint(): message += " " + store.error
	toast(message)

func _inventory_menu(from_pause: bool = false) -> void:
	var back := _pause_menu if from_pause else _close
	var column = _page("Supplies", back)
	if audio != null: audio.update_pause()
	_text(column, "%d gold  ·  Healing draughts ×%d" % [session.data.coin, session.data.potions])
	_text(column, "Maximum health · %d hearts" % int(session.data.max_hearts), 24, MUTED)
	_button(column, "Drink a healing draught", func():
		if int(session.data.potions) <= 0: toast("No healing draughts remain.")
		elif int(session.data.hp) >= session.max_hp(): toast("Your health is already full.")
		else:
			session.data.potions -= 1
			session.data.hp = mini(session.max_hp(), int(session.data.hp) + 6)
			autosave_pending = true
			toast("You drink a healing draught.")
		back.call())
	if not Loot.owned_gear(session.data).is_empty():
		_button(column, "Weapons · " + LootDisplay.weapon_name(session.data), _loot_weapons.bind(from_pause))
	_button(column, "Character", _character_menu.bind(_inventory_menu.bind(from_pause)))
	LootDisplay.add_draught_actions(column, session.data, _text, _button, _use_loot_draught.bind(from_pause))
	if is_instance_valid(district) and session.data.lantern:
		_button(column, "Raise surveyor’s lantern · " + router.hint("lantern"), func():
			_close()
			_raise_lantern())


func _raise_lantern() -> void:
	if session.data.lantern and session.is_primary() and not session.in_site_dungeon():
		var focus: String = world.focused().get("id", "")
		if focus in ["forest_relay", "western_relay"] and CampaignStory.is_dawn_quest(session.data.district.state) \
				and finale_record().get("preparation", {}).get(focus) != "ready":
			_prepare_finale_station(focus, "light")
			return
		var relay: Node3D = world.finale_stations.get("last_relay")
		if is_instance_valid(relay) and relay.raise_lantern(): return
		if is_instance_valid(world.thornrest_relief_site) and world.thornrest_relief_site.raise_lantern(): return
	if is_instance_valid(district.world):
		sync_opening_pose()
		district._use_lantern(district.world.focused())
	else:
		toast("Raise the lantern near a crack or a flame.")


func _use_loot_draught(id: String, from_pause: bool) -> void:
	if not Loot.drink(session.data, id): return
	autosave_pending = true
	if from_pause: _pause_menu()
	else: _close()
	toast("%s takes effect." % Loot.item(id).name)


func _equip_loot_weapon(id: String, from_pause: bool) -> void:
	if not Loot.equip(session.data, id): return
	autosave_pending = true
	_loot_weapons(from_pause)


func _loot_weapons(from_pause: bool) -> void:
	var column := _page("Weapons", _inventory_menu.bind(from_pause))
	LootDisplay.add_weapon_options(column, session.data, _text, _button, _equip_loot_weapon.bind(from_pause))


func _character_menu(back: Callable, focus_ability: int = -1, feedback: String = "") -> void:
	var column := _page("Character", back)
	if audio != null: audio.update_pause()
	CharacterDetails.summary(column, session, world.player, router, _text)
	if not feedback.is_empty(): _wrapped_text(column, feedback)
	for index in 2:
		var selected: bool = session.data.selected_ability == index
		var ability: String = CharacterDetails.Combat.ability_name(session.data, index) + ("  ·  Equipped" if selected else "")
		var button := _button(column, ability, func():
			session.data.selected_ability = index
			autosave_pending = true
			_character_menu(back, index))
		if selected: button.add_theme_color_override("font_color", GOLD)
		if index == focus_ability: button.call_deferred("grab_focus")
	var training := CharacterDetails.guided_training(session)
	if not training.is_empty():
		_button(column, CharacterDetails.TRAINING_ACTIONS[training], _allocate_attribute.bind(training, back, true))
		_wrapped_text(column, CharacterDetails.training_preview(session.data, training))
	CharacterDetails.add_technique(column, session.data, _text, _button, _equip_technique.bind(back))
	_button(column, "Character details", _character_details.bind(back))

func _equip_technique(alternate: bool, back: Callable) -> void:
	var feedback := "Reach safe, solid ground away from a fight before changing technique."
	var focus_slot := -1
	if world.player.safe_to_save():
		if CharacterDetails.equip_technique(session.data, alternate, _write_checkpoint):
			feedback = CharacterDetails.technique_equipped_feedback(session.data, router)
			focus_slot = session.data.selected_ability
		else:
			feedback = store.error
	_character_menu(back, focus_slot, feedback)

func _character_details(back: Callable, focus_id: String = "", feedback: String = "") -> void:
	var column := _page("Character details", _character_menu.bind(back))
	menu_scroll.follow_focus = not focus_id.is_empty()
	CharacterDetails.populate(column, session, world.player, _text, _button, _allocate_attribute.bind(back), focus_id, feedback)
	if focus_id.is_empty():
		menu_scroll.set_deferred("scroll_vertical", 0)
		menu_scroll.set_deferred("follow_focus", true)

func _allocate_attribute(id: String, back: Callable, guided: bool = false) -> void:
	var feedback: String
	if not world.player.safe_to_save():
		feedback = "Reach safe, solid ground away from a fight before saving."
	else:
		var previous: Dictionary = session.data.duplicate(true)
		if not session.level_attribute(id):
			feedback = "There is no point available for this attribute."
		elif not _write_checkpoint():
			session.data = previous
			feedback = store.error
		else:
			feedback = "%s increased." % CharacterDetails.Progression.ATTRIBUTES[id]
	if guided: _character_menu(back, -1, feedback)
	else: _character_details(back, id, feedback)

func _open_supply_cache(id: String) -> void:
	if session.data.get("opened_caches", {}).has(id):
		toast("The supply chest is empty.")
		return
	if not world.supply_caches.has(id): return
	if _claim_container_loot(id, CampaignSupplies.SITES[id].loot_profile, func(candidate: Dictionary):
		if not candidate.has("opened_caches"): candidate.opened_caches = {}
		candidate.opened_caches[id] = true):
		world.supply_caches[id].set_opened(true)


func _claim_container_loot(id: String, profile: String, mark_opened: Callable) -> bool:
	if not world.player.safe_to_save():
		toast("Reach solid ground away from a fight before opening the chest.")
		audio.feedback(false)
		return false
	var roll := Loot.roll(session.manifest.seed, id, profile)
	if roll.is_empty(): return false
	var previous: Dictionary = session.data
	var candidate := previous.duplicate(true)
	mark_opened.call(candidate)
	var rewards := Loot.grant(candidate, roll)
	session.data = candidate
	if not _write_checkpoint():
		session.data = previous
		toast(store.error)
		audio.feedback(false)
		return false
	if not rewards.is_empty():
		_show_loot_receipt(rewards)
	else:
		toast("Your purse is full.")
	audio.feedback(true)
	return true


func _show_loot_receipt(rewards: Array[Dictionary]) -> void:
	LootDisplay.show_receipt(loot_receipt, rewards, _text)
	loot_notice_time = 4.5
	loot_receipt.get_parent().show()


func _open_valley_cache(id: String, profile: String) -> void:
	if not ValleyActivities.can_act(ValleyActivities.action(session.data, id)):
		toast("The supply cache is empty.")
		return
	if _claim_container_loot(id, profile, ValleyActivities.open_cache.bind(id)):
		for chest in get_tree().get_nodes_in_group("valley_cache"):
			if chest.cache_id == id: chest.set_opened(true)


func _valley_activity_menu(id: String, feedback: String = "") -> void:
	var option := ValleyActivities.action(session.data, id)
	if not session.is_primary() or option.is_empty(): return
	var column := _page(ValleyRoutes.SITES[id].title, _close)
	if audio != null: audio.update_pause()
	var hearth_ready := ValleyActivities.millfield_hearth_ready(session.data)
	var note: String = ValleyActivities.NOTES[id]
	if hearth_ready:
		match id:
			"millfield": note = "“The firebricks are in and the hearth’s going. Rest here to recover your hearts and combat resources.”"
			"kilnward": note = "“The miller sent word. The hearth’s lit, and they’re drying grain again.”"
	_wrapped_text(column, note)
	match option.status:
		"complete":
			match option.verb:
				"survey": _wrapped_text(column, "You’ve recorded this site in your field notes.")
				_: _wrapped_text(column, "The dispatch has been delivered.")
		"active":
			if option.verb == "take": _wrapped_text(column, "You’re carrying this dispatch. " + option.details)
		_:
			if not option.details.is_empty(): _wrapped_text(column, option.details)
	if not feedback.is_empty(): _wrapped_text(column, feedback)
	if ValleyActivities.can_act(option): _button(column, option.label, _act_at_valley_site.bind(id))
	if id == "millfield" and hearth_ready: _button(column, "Rest at the mill hearth", _rest_at_millfield)
	if id in ["alderbrook", "bracken_stones"]:
		_add_bracken_option(column, id)
	if id == "alderbrook": _add_mine_lead_option(column)
	_button(column, "Leave", _close)


func _rest_at_millfield() -> void:
	if world.focused().get("id") != "millfield" or not ValleyActivities.millfield_hearth_ready(session.data):
		_close()
		return
	if not world.player.safe_to_save():
		_valley_activity_menu("millfield", "Reach solid ground away from a fight before resting.")
		return
	var previous: Dictionary = session.data
	if previous.hp == session.max_hp() and previous.stamina == 100 and previous.magicka == 100:
		_valley_activity_menu("millfield", "You’re already rested.")
		return
	var candidate := previous.duplicate(true)
	candidate.hp = session.max_hp()
	candidate.stamina = 100
	candidate.magicka = 100
	session.data = candidate
	if not _write_checkpoint():
		session.data = previous
		_valley_activity_menu("millfield", store.error)
		return
	_close()
	toast("You rest by the mill hearth and recover your strength.")


func _add_mine_lead_option(column: VBoxContainer) -> void:
	if ValleyActivities.bracken_record(session.data).get("stage") != "complete": return
	var detail := ValleyActivities.mine_lead_text(session.data)
	if not detail.is_empty():
		_wrapped_text(column, detail)
		return
	var site_id := ValleyActivities.mine_lead_offer(session.data)
	if site_id.is_empty():
		_wrapped_text(column, "“We left a shift kit down the old mines. If you find a hoist with a shut gallery, tell me its name.”")
		return
	var mine: Dictionary = session.data[AbandonedMine.MINES_FIELD][site_id]
	var task := "Defeat the guards and open the gallery." if AbandonedMine.pumps_started(mine) < 2 else "Open the gallery."
	_wrapped_text(column, "“Our shift kit’s under the service lever at %s. %s The kit’s yours.”" % [mine.name, task])
	_button(column, "Take the lead to " + mine.name, _take_mine_lead.bind(site_id))


func _take_mine_lead(site_id: String) -> void:
	var target: Dictionary = world.focused()
	if target.get("kind") != "valley_activity" or target.get("id") != "alderbrook":
		_close()
		return
	if not world.player.safe_to_save():
		_valley_activity_menu("alderbrook", "Reach solid ground away from a fight before continuing.")
		return
	if not ValleyActivities.take_mine_lead(session.data, site_id): return
	if not _write_checkpoint():
		session.data.erase(ValleyActivities.MINE_LEAD_FIELD)
		_valley_activity_menu("alderbrook", store.error)
		return
	_close()
	toast("Mine lead added to your valley field notes and map.")
	audio.feedback(true)


func _act_at_valley_site(id: String) -> void:
	var target: Dictionary = world.focused()
	if target.get("kind") != "valley_activity" or target.get("id") != id:
		_close()
		return
	if not world.player.safe_to_save():
		_valley_activity_menu(id, "Reach solid ground away from a fight before continuing.")
		return
	var previous: Dictionary = session.data
	var candidate := previous.duplicate(true)
	var result := ValleyActivities.advance(candidate, id)
	if result.is_empty(): return
	session.data = candidate
	if not _write_checkpoint():
		session.data = previous
		_valley_activity_menu(id, store.error)
		return
	if id == "millfield" and ValleyActivities.millfield_hearth_ready(session.data):
		for embers: Node3D in get_tree().get_nodes_in_group(ValleyActivities.MILLFIELD_EMBERS):
			if world.terrain.is_ancestor_of(embers): embers.show()
		result += " The miller lights the repaired hearth."
	_close()
	toast(result)
	audio.feedback(true)


func _use_court_service(target: String) -> void:
	if target == CourtBreach.SERVICE_PANEL:
		_court_evidence_menu(target)
	else:
		_record_court_evidence(target)


func _record_court_evidence(target: String) -> void:
	var latch := target == CourtBreach.SERVICE_LATCH
	if not world.player.safe_to_save():
		var note := "Reach solid ground away from a fight before working the controls."
		if latch: toast(note)
		else: _court_evidence_menu(target, note)
		return
	var previous: Dictionary = session.data.court_breach
	var candidate := previous.duplicate()
	var message := ""
	if target == CourtBreach.MAIN_DIAGRAM:
		if CourtBreach.read_main_diagram(candidate): message = "Crown diagram recorded."
	else:
		message = CourtBreach.use_service_walk(candidate, target)
	if message.is_empty(): return
	# Opening the walk or reading a diagram is an explicit choice to follow
	# this lead. Publish it with the evidence so a failed save keeps both pins.
	var old_pin: String = session.data.get("road_pin", "")
	var dawn := CampaignStory.is_dawn_quest(session.data.district.state)
	session.data.court_breach = candidate
	if dawn: session.data.road_pin = "pale_court"
	if not _write_checkpoint():
		session.data.court_breach = previous
		if old_pin.is_empty(): session.data.erase("road_pin")
		else: session.data.road_pin = old_pin
		if latch: toast(store.error)
		else: _court_evidence_menu(target, store.error)
		return
	if dawn: finale_waypoint = ""
	world.update_story_post()
	if target == CourtBreach.MAIN_DIAGRAM:
		_court_menu(message)
		return
	if target == CourtBreach.SERVICE_PANEL: _close()
	toast(message, true)


func _bracken_approach() -> String:
	var saved := ValleyActivities.bracken_record(session.data)
	return world.terrain.bracken_approach() if saved.is_empty() else saved.approach


func _bracken_marker_menu(id: String, feedback: String = "") -> void:
	var title := str(ValleyRoutes.BRACKEN_CLUES.get(id, {}).get("title", "Keeper’s spare"))
	var column := _page(title, _close)
	if audio != null: audio.update_pause()
	if not feedback.is_empty(): _wrapped_text(column, feedback)
	_add_bracken_option(column, id)
	_button(column, "Leave", _close)


func _add_bracken_option(column: VBoxContainer, id: String) -> void:
	var option := ValleyActivities.bracken_option(session.data, id, _bracken_approach())
	if option.is_empty(): return
	_wrapped_text(column, option.detail)
	if option.has("step"): _button(column, option.label, _act_at_bracken_marker.bind(id))


func _act_at_bracken_marker(id: String) -> void:
	var target: Dictionary = world.focused()
	if target.get("id") != id or target.get("kind") not in ["valley_activity", ValleyActivities.BRACKEN_FIELD]:
		_close()
		return
	var menu := _valley_activity_menu if ValleyRoutes.SITES.has(id) else _bracken_marker_menu
	if not world.player.safe_to_save():
		menu.call(id, "Reach solid ground away from a fight before continuing.")
		return
	var previous: Dictionary = session.data
	var candidate := previous.duplicate(true)
	var result := ValleyActivities.advance_bracken(candidate, id, _bracken_approach())
	if result.is_empty(): return
	session.data = candidate
	if not _write_checkpoint():
		session.data = previous
		menu.call(id, store.error)
		return
	if ValleyActivities.bracken_record(session.data).stage == "complete":
		for lamp: Node3D in get_tree().get_nodes_in_group(ValleyActivities.BRACKEN_BEACONS):
			if world.terrain.is_ancestor_of(lamp): lamp.show()
		if not result.rewards.is_empty(): _show_loot_receipt(result.rewards)
	_close()
	toast(result.message)
	audio.feedback(true)


func _interact() -> void:
	var target: Dictionary = world.focused()
	if target.get("kind") == "death_gold": _collect_death_gold()
	elif target.get("opening_site", false) and is_instance_valid(district):
		sync_opening_pose()
		district._interact(target)
	elif target.get("kind") == "road_story": _story_stop_menu(target.id)
	elif target.get("kind") == "finale_station": _finale_station_menu(target.id)
	elif target.get("kind") == "relay_release": _advance_relay_release("ready")
	elif target.get("kind") == "fort_relief": _fort_relief_menu(target.id)
	elif target.get("kind") == "thornrest_finish": _thornrest_menu(true)
	elif target.get("kind") == "court_breach": _court_menu()
	elif target.get("kind") == "court_service": _use_court_service(target.id)
	elif target.get("kind") == "supply_cache": _open_supply_cache(target.id)
	elif target.get("kind") == "valley_activity":
		var site: Dictionary = ValleyRoutes.SITES[target.id]
		if site.has("loot_profile"): _open_valley_cache(target.id, site.loot_profile)
		else: _valley_activity_menu(target.id)
	elif target.get("kind") == ValleyActivities.BRACKEN_FIELD: _bracken_marker_menu(target.id)
	elif target.get("kind") == "split_crown": _interact_split_crown(target)
	elif target.get("kind") == AbandonedMine.ID: _interact_abandoned_mine(target)
	elif not target.is_empty(): toast("%s: %s" % [target.get("title", "Traveller"), target.get("message", "")])

func _dungeon_name() -> String:
	if session.in_abandoned_mine(): return AbandonedMine.active_record(session.data).name
	return SplitCrown.site_name(SplitCrown.active_record(session.data))

func _site_dungeon_entry() -> Vector3:
	return AbandonedMineWorld.Interior.ENTRY_POSE if session.in_abandoned_mine() else SplitCrownWorld.Interior.ENTRY_POSE

func _site_dungeon_landmarks() -> Array[Dictionary]:
	var marks: Array[Dictionary] = world.map_landmarks()
	marks.append({"position": _site_dungeon_entry(), "name": "Entrance checkpoint", "kind": "active_respawn_refuge"})
	return marks


func _split_crown_route_note() -> String:
	var saved := SplitCrown.active_record(session.data)
	var trial: Dictionary = saved.get("trial", {})
	var note := "Follow the lit return passage to the surface stair."
	if not saved.shortcut_open:
		if trial.is_empty():
			note = "Open the return passage from the burial chamber."
		elif _split_crown_trial_cleared(trial):
			note = "Take the masons’ offering in the burial chamber to open the return passage."
		else:
			note = "Follow the pairs of lamps to the burial chamber. Defeat the guardian and take the masons’ offering."
		note += " You can always turn back to the surface stair."
	if not trial.is_empty() and not trial.cache_taken:
		note += " A side passage leads to a cache in the ossuary."
	return note


func _split_crown_trial_cleared(trial: Dictionary) -> bool:
	return SplitCrownTrial.cleared(trial,
		SplitCrownTrial.guardian_defeated(session.data, session.data.get(SplitCrown.ACTIVE_FIELD, "")))


func _split_crown_objective() -> String:
	var saved := SplitCrown.active_record(session.data)
	if saved.shortcut_open: return "Return passage open"
	var trial: Dictionary = saved.get("trial", {})
	if trial.is_empty(): return "Open the return passage"
	if _split_crown_trial_cleared(trial): return "Claim the masons’ offering"
	return "Defeat the burial guardian"


func _interact_split_crown(target: Dictionary) -> void:
	var saved := SplitCrown.active_record(session.data)
	var trial: Dictionary = saved.get("trial", {})
	if target.id == "split_crown/complete" and not _split_crown_trial_cleared(trial):
		toast("Defeat the burial guardian first.")
		audio.feedback(false)
		return
	if not world.spawn_checked or not world.player.safe_to_save():
		toast("Stand on solid ground away from combat before continuing.")
		return
	match target.id:
		"split_crown/descend":
			var site_id: String = target.site_id
			saved = world.discover_split_crown(site_id)
			if saved.is_empty(): return
			_enter_site_dungeon(SplitCrown.ID, SplitCrown.ACTIVE_FIELD, site_id,
				SplitCrownWorld.Interior.ENTRY_POSE, SplitCrownWorld.Interior.ENTRY_YAW)
		"split_crown/ascend":
			_leave_site_dungeon(saved, SplitCrown.ACTIVE_FIELD)
		"split_crown/complete":
			_complete_split_crown(saved)
		"split_crown/ossuary":
			_save_dungeon_progress(saved, "ossuary_read", true, "The carving shows a short passage built for the masons.")
		"split_crown/cache":
			if not trial.is_empty(): _open_split_crown_cache(trial)


func _save_dungeon_progress(record: Dictionary, field: String, value: bool, message: String) -> bool:
	var previous: Variant = record[field]
	if previous == value:
		toast(message)
		return true
	record[field] = value
	if not _write_checkpoint():
		record[field] = previous
		toast(store.error)
		audio.feedback(false)
		return false
	world.refresh_dungeon()
	toast(message)
	audio.feedback(true)
	return true


func _complete_split_crown(saved: Dictionary) -> void:
	if saved.shortcut_open: return
	var previous_coin: int = session.data.coin
	var offering := 0 if not saved.has("trial") else mini(5, Loot.MAX_GOLD - previous_coin)
	session.data.coin = previous_coin + offering
	var message := "The return passage opens to the surface stair."
	if offering > 0: message = "Passage open · Masons’ offering +%d gold" % offering
	if not _save_dungeon_progress(saved, "shortcut_open", true, message):
		session.data.coin = previous_coin


func _open_split_crown_cache(trial: Dictionary) -> void:
	if trial.cache_taken: return
	var id: String = session.data[SplitCrown.ACTIVE_FIELD]
	if _claim_container_loot(id + "/cache", "dungeon", func(candidate: Dictionary):
		SplitCrown.active_record(candidate).trial.cache_taken = true):
		world.refresh_dungeon()


func _mine_route_note() -> String:
	var saved := AbandonedMine.active_record(session.data)
	if saved.shortcut_open: return "The service gallery is open. Take the lit passage back to the surface hoist."
	if AbandonedMine.pumps_started(saved) == 2:
		var route := "The lower tracks are open. Take a side lane around the steam to the service gallery lever."
		if ValleyActivities.mine_lead_record(session.data).get("site_id") == session.data.get(AbandonedMine.ACTIVE_FIELD):
			route += " Alderbrook’s shift kit is beneath it."
		return route
	if AbandonedMine.pumps_started(saved) == 1:
		return "Keep following the loop. Defeat the last guard to drain the lower tracks. You can retreat through the entrance tunnel."
	return "Follow the loop from the junction in either direction. Defeat both guards to drain the lower tracks. You can retreat through the entrance tunnel."


func _mine_objective() -> String:
	var saved := AbandonedMine.active_record(session.data)
	if saved.shortcut_open: return "Service gallery open"
	var pumps := AbandonedMine.pumps_started(saved)
	if pumps == 2: return "Open the service gallery"
	return "Defeat the mine guards · %d of 2" % pumps


func _interact_abandoned_mine(target: Dictionary) -> void:
	if not world.spawn_checked or not world.player.safe_to_save():
		toast("Stand on solid ground away from combat before continuing.")
		return
	if target.id == "abandoned_mine/descend":
		var site_id: String = target.site_id
		if world.discover_abandoned_mine(site_id).is_empty(): return
		_enter_site_dungeon(AbandonedMine.ID, AbandonedMine.ACTIVE_FIELD, site_id,
			AbandonedMineWorld.Interior.ENTRY_POSE, AbandonedMineWorld.Interior.ENTRY_YAW)
		return
	var saved := AbandonedMine.active_record(session.data)
	if saved.is_empty(): return
	match target.id:
		"abandoned_mine/ascend":
			_leave_site_dungeon(saved, AbandonedMine.ACTIVE_FIELD)
		"abandoned_mine/complete":
			if AbandonedMine.pumps_started(saved) == 2:
				if ValleyActivities.mine_lead_record(session.data).get("site_id") == session.data[AbandonedMine.ACTIVE_FIELD]:
					_complete_mine_lead()
				else:
					_save_dungeon_progress(saved, "shortcut_open", true, "The service gallery opens a short way back to the surface hoist.")
		"abandoned_mine/cache":
			if AbandonedMine.pumps_started(saved) == 2: _open_mine_cache(saved)


func _complete_mine_lead() -> void:
	var previous: Dictionary = session.data
	var candidate := previous.duplicate(true)
	var result := ValleyActivities.complete_mine_lead(candidate)
	if result.is_empty(): return
	session.data = candidate
	if not _write_checkpoint():
		session.data = previous
		toast(store.error)
		audio.feedback(false)
		return
	world.refresh_dungeon()
	if not result.rewards.is_empty(): _show_loot_receipt(result.rewards)
	toast(result.message)
	audio.feedback(true)


func _open_mine_cache(saved: Dictionary) -> void:
	if saved.cache_taken: return
	var id: String = session.data[AbandonedMine.ACTIVE_FIELD]
	if _claim_container_loot(id + "/pay-chest", "dungeon", func(candidate: Dictionary):
		AbandonedMine.active_record(candidate).cache_taken = true):
		world.refresh_dungeon()


func _enter_site_dungeon(campaign_space: String, active_field: String, site_id: String,
		point: Vector3, yaw: float) -> void:
	sync_opening_pose()
	var candidate: RefCounted = store.restore_snapshot(session.snapshot())
	candidate.data[active_field] = site_id
	if campaign_space == SplitCrown.ID:
		var circle := SplitCrown.active_record(candidate.data)
		if not circle.shortcut_open and not circle.has("trial"):
			circle.trial = SplitCrownTrial.new_record()
	_place_portal_traveller(candidate.data, campaign_space, "dungeon", point, yaw)
	await _try_journey_landing(candidate, slot, "", true)


func _leave_site_dungeon(saved: Dictionary, active_field: String) -> void:
	var point: Array = saved.return_position
	var candidate: RefCounted = store.restore_snapshot(session.snapshot())
	candidate.data.origin_chunk = saved.chunk.duplicate()
	candidate.data.erase(active_field)
	_place_portal_traveller(candidate.data, "overland", "surface",
		Vector3(point[0], point[1], point[2]), float(saved.yaw) + PI)
	await _try_journey_landing(candidate, slot, "", true)


func _place_portal_traveller(state: Dictionary, campaign_space: String, space: String, point: Vector3, yaw: float) -> void:
	state.campaign_space = campaign_space
	state.space = space
	state.last_safe_space = space
	state.position = [point.x, point.y, point.z]
	state.last_safe_position = state.position.duplicate()
	state.yaw = yaw
	state.pitch = 0.0

func _input(event: InputEvent) -> void:
	if is_instance_valid(journey_loading):
		get_viewport().set_input_as_handled()
		return
	if router == null or is_instance_valid(arcade) or is_instance_valid(authored) or respawn_pending or _district_handles_input(): return
	if is_instance_valid(menu_scroll) and router.pending_rebind.is_empty() and event is InputEventKey and event.pressed:
		if event.physical_keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
			var direction := -1 if event.physical_keycode == KEY_PAGEUP else 1
			menu_scroll.scroll_vertical += roundi(direction * menu_scroll.size.y * 0.8)
			get_viewport().set_input_as_handled()
			return
	var action: String = router.parse(event, not modal.is_empty())
	match action:
		"rebind_candidate": _confirm_rebind()
		"rebind_cancelled": _cancel_rebind()
		"rebind_reserved": capture_hint.text = "Movement and aim inputs are reserved. " + _capture_instruction()
		"rebind_keyboard_only": capture_hint.text = _capture_instruction()
	if action in ["rebind_candidate", "rebind_cancelled", "rebind_reserved", "rebind_keyboard_only"]:
		get_viewport().set_input_as_handled()
		return
	if action.is_empty(): return
	if not modal.is_empty() and event is InputEventMouseButton: return
	if is_instance_valid(current_map) and _map_action(action):
		get_viewport().set_input_as_handled()
		return
	if playing():
		if action == "pause": _pause_menu()
		elif action == "map": _map_menu()
		elif action == "interact": _interact()
		elif action == "inventory": _inventory_menu()
		elif action == "journal": _journal_menu()
		elif action == "lantern" and is_instance_valid(district):
			_raise_lantern()
		else: world.player.action(action)
	else:
		match action:
			"ui_accept":
				var focus = get_viewport().gui_get_focus_owner()
				if focus is Button: UI.activate(focus)
			"ui_cancel":
				if back_action.is_valid(): back_action.call()
			"pause":
				if modal in ["Settings", "Controls", "Rebind controls", "Confirm binding", "Restore bindings?"]:
					back_action.call()
				elif confirming_exit: back_action.call()
				elif session != null and not (is_instance_valid(world) and world.spawn_failed): _close()
				elif back_action.is_valid(): back_action.call()
			"ui_up", "ui_left", "ui_down", "ui_right":
				_move_focus(action)
	get_viewport().set_input_as_handled()

func _map_action(action: String) -> bool:
	match action:
		"ui_accept": current_map.centre_player()
		"ui_left": current_map.pan_by(Vector2.RIGHT * WorldAtlas.MapInspection.PAN_STEP)
		"ui_right": current_map.pan_by(Vector2.LEFT * WorldAtlas.MapInspection.PAN_STEP)
		"ui_up": current_map.pan_by(Vector2.DOWN * WorldAtlas.MapInspection.PAN_STEP)
		"ui_down": current_map.pan_by(Vector2.UP * WorldAtlas.MapInspection.PAN_STEP)
		"zoom_in": current_map.zoom_by(1.18, current_map.size / 2.0)
		"zoom_out": current_map.zoom_by(1.0 / 1.18, current_map.size / 2.0)
		"map": back_action.call()
		_: return false
	return true

func _move_focus(action: String) -> void:
	if buttons.is_empty():
		if is_instance_valid(menu_scroll) and action in ["ui_up", "ui_down"]:
			menu_scroll.scroll_vertical += -72 if action == "ui_up" else 72
		return
	var selected = buttons.find(get_viewport().gui_get_focus_owner())
	if selected < 0:
		buttons[0].grab_focus()
		return
	var step = -1 if action in ["ui_up", "ui_left"] else 1
	if action in ["ui_left", "ui_right"] and AudioSettings.adjust(buttons[selected], step): return
	if action in ["ui_up", "ui_down"]: selected = buttons.find(AudioSettings.row_edge(buttons[selected], step))
	var next := posmod(selected + step, buttons.size())
	if modal == "World seed" and selected < 16 and action in ["ui_up", "ui_down"]:
		next = posmod(selected + step * 8, buttons.size())
		if selected >= 8 and action == "ui_down": next = 16
		elif selected < 8 and action == "ui_up": next = 16
	buttons[next].grab_focus()

func _physics_process(delta: float) -> void:
	if not playing() or not world.spawn_checked: return
	session.advance()
	_tick_court_escape()
	sync_opening_pose()
	if is_instance_valid(district) and district.autosave_pending: autosave_pending = true
	if tick_autosave(delta, autosave_pending, world.player.safe_to_save()):
		if _initial_checkpoint_pending:
			if _write_checkpoint():
				if is_instance_valid(district): district.autosave_pending = false
			else: toast(store.error)
		elif not _queue_periodic_checkpoint(): toast(store.error)
	for action in router.triggers(): world.player.action(action)

func _process(delta: float) -> void:
	_finish_periodic_checkpoint()
	if router == null or is_instance_valid(arcade) or is_instance_valid(authored) or is_instance_valid(journey_loading): return
	if loot_notice_time > 0.0 and playing():
		loot_notice_time = maxf(0.0, loot_notice_time - delta)
		loot_receipt.get_parent().visible = loot_notice_time > 0.0
	if _district_handles_input():
		hud_root.hide()
		if is_instance_valid(world):
			world.show_interaction_focus({})
			world.show_evidence_focus("")
		return
	if not system_paused: notice_time = maxf(0.0, notice_time - delta)
	notification.get_parent().visible = modal.is_empty() and notice_time > 0.0
	if is_instance_valid(panel):
		_update_menu_hints()
		if modal == "Rebind controls" and rebind_display_controller != router.uses_controller():
			rebind_display_controller = router.uses_controller()
			for button in buttons:
				if not button.has_meta("binding_action"): continue
				var action: String = button.get_meta("binding_action")
				_show_binding(button, action)
		if router.pending_rebind.is_empty() or router.rebind_candidate != null: _navigate_with_stick(delta)
	hud_root.visible = session != null and modal.is_empty()
	if not is_instance_valid(world):
		quest_guide.hide()
		return
	if not hud_root.visible or system_paused:
		quest_guide.hide()
		world.show_interaction_focus({})
		world.show_evidence_focus("")
		return
	var p: Vector3 = world.player.position
	var indoors: bool = world.is_indoors()
	var primary: bool = session.is_primary()
	var conditions: String = "Indoors" if indoors else session.weather()
	if primary and not indoors and CampaignSession.DistrictSession.NightEncounters.is_night(int(session.data.tick)):
		conditions = "Night · " + conditions
	var inside: bool = session.in_site_dungeon()
	var location := _dungeon_name() if inside else Navigation.settlement_name(world.terrain, session.manifest.get("route", {}), p)
	if location.is_empty(): location = world.terrain.region_at(p.x, p.z)
	var status := "%s · %s" % [location, conditions]
	if primary and not indoors and CampaignSession.DistrictSession.NightEncounters.dusk_approaching(int(session.data.tick)):
		status += "\nDusk soon. Look for a marked refuge."
	var quest := main_quest_marker()
	var input: String = quest.get("input", "")
	var target: Dictionary = world.focused()
	quest_guide.controller = router.uses_controller()
	quest_guide.update_target(world.player.global_position, world.player.camera, quest, float(settings.text_scale),
		router.hint(input) if not input.is_empty() else "", target.get("id", ""),
		hud.get_parent_control().get_rect(), vitals_card.get_rect())
	var waypoint := ""
	if primary and not inside:
		waypoint = _road_waypoint()
		if quest.is_empty():
			var direction := _road_direction(waypoint)
			if not direction.is_empty(): status += "\n" + direction
			elif is_instance_valid(district):
				var objective: String = district._objective_text()
				if not objective.is_empty(): status += "\n" + objective
	var draught := Loot.active_draught(session.data)
	if not draught.is_empty(): status += "\n" + Loot.item(draught).name + " · Active"
	hud.text = status
	var gold := death_gold_waypoint()
	var landmarks := _with_main_quest_landmark(_site_dungeon_landmarks(), quest) if inside \
		else _map_landmarks(_known_road_stops(), waypoint, true, quest)
	minimap.landmarks = _with_death_gold_landmark(landmarks, gold)
	var gold_point: Vector3 = gold.get("position", Vector3.INF)
	if not inside and is_instance_valid(district) and gold_point.is_finite():
		var attachment: RefCounted = world.terrain.district_attachment
		var origin := _map_origin()
		var crossing := Navigation.district_river_waypoint(district.session,
			attachment.district_position(p + origin), attachment.district_position(gold_point + origin))
		if not crossing.is_empty():
			gold = {"position": attachment.world_position(crossing.position) - origin, "via": crossing.via}
	death_gold_guide.update_target(world.player.global_position, world.player.camera, gold.get("position", Vector3.INF),
		session.death_gold_amount(), gold.get("via", ""), float(settings.text_scale))
	var resource: int = session.data.magicka if session.data.calling == "Mage" else session.data.stamina
	combat_hud.controller = router.uses_controller()
	combat_hud.update_status(session.data.calling, resource, 100, router.hint("primary"), router.hint("heavy"),
		world.player.combat_cost("heavy"), float(settings.text_scale))
	world.show_interaction_focus(target)
	world.show_evidence_focus(target.get("id", ""))
	_update_interaction_hint(target)
	_update_opening_lesson(quest, delta)
	Glyphs.prompt(pause_hint, "%s  Pause" % router.hint("pause"), router.uses_controller())
	var max_hp: int = session.max_hp()
	hearts.set_health(int(session.data.hp), max_hp)
	var count := ceili(max_hp / 4.0)
	hearts.custom_minimum_size = Vector2(mini(count, HeartMeter.PER_ROW) * HeartMeter.STEP, ceili(float(count) / HeartMeter.PER_ROW) * HeartMeter.ROW_HEIGHT)

func _interaction_label(target: Dictionary) -> String:
	var action: String = target.get("prompt", "")
	if target.get("kind") == "valley_activity":
		var site: Dictionary = ValleyRoutes.SITES.get(target.get("id"), {})
		match site.get("activity"):
			"survey": return "Examine " + site.title
			"dispatch": return "%s · %s" % [action, site.title]
	if not action.is_empty(): return action
	var title: String = target.get("title", "")
	if title.is_empty(): return "Interact"
	return "Speak to " + title if target.get("kind") == "npc" else title


func _update_interaction_hint(target: Dictionary) -> void:
	var card := interaction_hint.get_parent() as Control
	var text := "%s  %s" % [router.hint("interact"), _interaction_label(target)] if not target.is_empty() else ""
	card.visible = not text.is_empty() and not quest_guide.shows_prompt(target.get("id", ""), text)
	if card.visible:
		var viewport_width := get_viewport().get_visible_rect().size.x
		var font_size := interaction_hint.get_theme_font_size("font_size")
		if text != interaction_hint.text or viewport_width != _interaction_hint_view_width \
				or font_size != _interaction_hint_font_size:
			_interaction_hint_view_width = viewport_width
			_interaction_hint_font_size = font_size
			Glyphs.prompt(interaction_hint, text, router.uses_controller())
			var font := interaction_hint.get_theme_font("font")
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			interaction_hint.custom_minimum_size.x = minf(ceilf(width), viewport_width * 0.50)
			card.reset_size()
			_position_interaction_card(card)
	_position_field_notice()


func _position_interaction_card(card: Control) -> void:
	var center_shift := -0.5 * (card.offset_left + card.offset_right)
	var bottom := -INTERACTION_BOTTOM_INSET
	if is_instance_valid(pause_hint):
		var pause_card := pause_hint.get_parent() as Control
		var gutter := 8.0
		if card.position.x + center_shift + card.size.x + gutter > pause_card.position.x:
			bottom = minf(bottom, pause_card.offset_bottom - pause_card.size.y - gutter)
	card.position += Vector2(center_shift, bottom - card.offset_bottom)


func _above_interaction_hint() -> float:
	var card := interaction_hint.get_parent() as Control
	if not card.is_visible_in_tree(): return INF
	return card.offset_bottom - maxf(card.size.y, card.get_combined_minimum_size().y) - 8.0


func _position_field_notice() -> void:
	var card := notification.get_parent() as Control
	var bottom := minf(-_notice_bottom_inset, _above_interaction_hint())
	card.position.y += bottom - card.offset_bottom


func _yard_lesson_text(lesson: int, resource: String, reference := false) -> String:
	var action: String
	var instruction: String
	match lesson:
		0:
			action = "primary"
			instruction = "Quick attack. Face the raider and strike."
		1:
			action = "guard"
			instruction = "Guard while facing the raider, or step away from its swing."
		2: return "%s refills when you stop spending it. Back away to recover." % resource
		_: return ""
	if reference:
		return "%s\n%s" % [instruction, router.binding_reference(action)]
	return "%s  %s" % [router.hint(action), instruction]


func _update_opening_lesson(quest: Dictionary, delta: float) -> void:
	var card := opening_tip.get_parent() as Control
	if (quest.get("id") != "dawn/raider" or opening_lesson >= 3
			or world.player.global_position.distance_to(quest.position) > 15.0):
		card.hide()
		return
	var acted: bool = opening_lesson == 0 and world.player.attack_tick >= 0
	acted = acted or (opening_lesson == 1 and router.guard_held)
	if acted or opening_lesson_time >= 4.0:
		opening_lesson += 1
		opening_lesson_time = 0.0
	card.visible = opening_lesson < 3
	if not card.visible: return
	var lesson := _yard_lesson_text(opening_lesson, world.player.combat_resource())
	if opening_lesson < 2: Glyphs.prompt(opening_tip, lesson, router.uses_controller())
	else: Glyphs.plain(opening_tip, lesson)
	var bottom := minf(-NOTICE_BOTTOM_INSET, _above_interaction_hint())
	var notice := notification.get_parent() as Control
	if notice.visible:
		# Leave room for a newly wrapped toast before its card has resized.
		var height := maxf(notice.size.y, notice.get_combined_minimum_size().y)
		bottom = notice.offset_bottom - height - 8.0
	var height := maxf(card.size.y, card.get_combined_minimum_size().y)
	var top := get_viewport().get_visible_rect().end.y + bottom - height
	if top < quest_guide.card_bounds().end.y + 8.0:
		card.hide()
		return
	card.position.y += bottom - card.offset_bottom
	opening_lesson_time += delta

func _navigate_with_stick(delta: float) -> void:
	if not system_paused and router.active_device >= 0:
		if is_instance_valid(menu_scroll) and menu_scroll.get_v_scroll_bar().visible:
			var scroll := Input.get_joy_axis(router.active_device, JOY_AXIS_RIGHT_Y)
			if absf(scroll) > 0.2: menu_scroll.scroll_vertical += roundi(delta * 500.0 * scroll)
	if is_instance_valid(current_map):
		if not system_paused:
			var movement: Vector2 = router.movement()
			if movement != Vector2.ZERO: current_map.pan_by(-movement * delta * 260.0)
			for map_action in router.triggers(true): _map_action(map_action)
		router.menu_stick(delta, false, false)
		return
	var action: String = router.menu_stick(delta, modal in ["World seed", "Settings"], not system_paused)
	if not action.is_empty(): _move_focus(action)

func _notification(what: int) -> void:
	_handle_lifecycle_notification(what)

func _handle_lifecycle_notification(what: int) -> void:
	if router == null: return
	if is_instance_valid(authored):
		authored.lifecycle(what)
		return
	if checkpoint_loading:
		if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
			system_paused = true
			checkpoint_interrupted = true
			if what == NOTIFICATION_APPLICATION_PAUSED: checkpoint_suspend_requested = true
		elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
			system_paused = false
		elif what == NOTIFICATION_WM_CLOSE_REQUEST:
			checkpoint_interrupted = true
			checkpoint_quit_requested = true
		return
	if is_instance_valid(arcade):
		if what == NOTIFICATION_WM_CLOSE_REQUEST:
			arcade.quit()
		else:
			arcade.lifecycle(what)
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_request_exit(true)
		return
	if _district_handles_input():
		if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]: system_paused = true
		elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]: system_paused = false
		return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		system_paused = true
		if not router.pending_rebind.is_empty(): _cancel_rebind()
		if what == NOTIFICATION_APPLICATION_PAUSED and not confirming_exit:
			if is_instance_valid(world) and world.spawn_checked and world.player.safe_to_save(): _write_checkpoint()
		get_tree().paused = true
		router.clear()
		if audio != null: audio.update_pause()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
		system_paused = false
		get_tree().paused = not modal.is_empty()
		if audio != null: audio.update_pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and router.accept_system_back(Time.get_ticks_msec()):
		if playing(): _pause_menu()
		elif back_action.is_valid(): back_action.call()

func _joy_changed(device: int, connected: bool) -> void:
	if is_instance_valid(authored):
		if router.joy_connection_changed(device, connected) and authored.playing():
			authored._pause(router.disconnect_hint())
		return
	if is_instance_valid(arcade):
		if router.joy_connection_changed(device, connected):
			arcade.controller_disconnected()
		return
	if _district_handles_input():
		district._joy_changed(device, connected)
		return
	if router.joy_connection_changed(device, connected):
		if not router.pending_rebind.is_empty(): _cancel_rebind()
		if playing(): _pause_menu()
		toast(router.disconnect_hint())
