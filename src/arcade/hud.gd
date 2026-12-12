extends CanvasLayer

signal action_requested(action: String, payload: Variant)

const Glyphs := preload("res://src/input/glyphs.gd")
const Rewards = preload("res://src/arcade/rewards.gd")
const Profile = preload("res://src/arcade/profile.gd")
const BODY_FONT = preload("res://assets/fonts/Barlow-Regular.ttf")
const TITLE_FONT = preload("res://assets/fonts/CrimsonText-Regular.ttf")
const INK := Color("fff3da")
const MUTED := Color("c4bbba")
const GOLD := Color("ffd081")
const GREEN := Color("a6e2ae")
const CORAL := Color("ff877b")
const SAUCE := Color("ffad76")
const EDGE := Color("5d5062")
const CARD := Color("211c29f7")
const WELL := Color("332b3e")
const DIRECTIONS := {"up": Vector2.UP, "down": Vector2.DOWN,
	"left": Vector2.LEFT, "right": Vector2.RIGHT}

const UPGRADE_ACCENTS := {
	"lantern": Color("ffd081"), "cheese": Color("f5d47c"), "bell": Color("98ddec"),
	"turnip": Color("f7a7cd"), "thunder": Color("cfb6ff"), "boots": Color("b6e1ae"),
	"magnet": Color("92e8e1"), "seconds": Color("ff9d91"), "gravy": Color("e4aef5"),
	"wide_sweep": Color("8beb95"), "focused_bolt": Color("ff9db7"),
}

class UpgradeBackdrop extends Control:
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
			PackedColorArray([Color("271c31"), Color("30213b"), Color("171221"), Color("14111b")]))
		draw_rect(Rect2(Vector2(14, 14), size - Vector2(28, 28)), Color("9c749248"), false, 1)
		for radius in [83, 106, 144]:
			draw_arc(Vector2(size.x - 40, 31), radius, 0, TAU, 48, Color("c8a58c25"), 1, true)

class UpgradeMark extends Control:
	var item := ""
	var ink := Color.WHITE

	func set_mark(id: String, tint: Color) -> void:
		item = id
		ink = tint
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		var dark := Color("261a2c")
		draw_set_transform(size * 0.5, 0, Vector2.ONE * minf(size.x, size.y) / 66.0)
		draw_circle(Vector2.ZERO, 30, dark, true, -1, true)
		var border := ink
		border.a = 0.52
		draw_circle(Vector2.ZERO, 30, border, false, 1.4, true)
		match item:
			"lantern":
				draw_arc(Vector2(0, -14), 6, PI, TAU, 12, ink, 2.7, true)
				_shape([Vector2(-10, -11), Vector2(10, -11), Vector2(14, 15), Vector2(-14, 15)], ink)
				draw_rect(Rect2(-6, -6, 12, 16), dark)
				draw_circle(Vector2(0, 3), 4, ink, true, -1, true)
			"cheese":
				_shape([Vector2(-17, -2), Vector2(9, -15), Vector2(18, -4), Vector2(18, 12),
					Vector2(-17, 12)], ink)
				for hole in [Vector2(6, -5), Vector2(-8, 5), Vector2(11, 6)]:
					draw_circle(hole, 2.8, dark, true, -1, true)
			"bell":
				_shape([Vector2(-16, 11), Vector2(-11, 2), Vector2(-10, -10), Vector2(-5, -15),
					Vector2(5, -15), Vector2(10, -10), Vector2(11, 2), Vector2(16, 11)], ink)
				draw_circle(Vector2(0, 14), 3.6, ink, true, -1, true)
			"turnip":
				draw_circle(Vector2(0, 4), 12, ink, true, -1, true)
				_shape([Vector2(-3, 13), Vector2(5, 13), Vector2(1, 19)], ink)
				_shape([Vector2(-2, -7), Vector2(-12, -19), Vector2(-1, -16), Vector2(4, -8),
					Vector2(8, -20), Vector2(13, -13), Vector2(5, -5)], Color("a8e6b2"))
			"thunder":
				_shape([Vector2(1, -20), Vector2(-14, 3), Vector2(-1, 3), Vector2(-6, 20),
					Vector2(15, -7), Vector2(1, -7), Vector2(7, -20)], ink)
			"boots":
				_shape([Vector2(-12, -16), Vector2(1, -16), Vector2(1, -1), Vector2(16, 6),
					Vector2(17, 13), Vector2(-13, 13)], ink)
				draw_line(Vector2(-10, -9), Vector2(-3, -9), dark, 2, true)
			"magnet":
				draw_arc(Vector2.ZERO, 11, 0, PI, 18, ink, 7, true)
				for x in [-11, 11]:
					draw_line(Vector2(x, -14), Vector2(x, 1), ink, 7, true)
			"seconds":
				draw_rect(Rect2(-6, -16, 12, 32), ink)
				draw_rect(Rect2(-16, -6, 32, 12), ink)
			"wide_sweep":
				draw_arc(Vector2.ZERO, 12, 0, TAU, 30, ink, 3, true)
				draw_arc(Vector2.ZERO, 20, 0, TAU, 36, ink, 3, true)
			"focused_bolt":
				draw_line(Vector2(-16, 16), Vector2(14, -14), ink, 5, true)
				draw_circle(Vector2(14, -14), 5, ink, true, -1, true)
			"gravy":
				_shape([Vector2(-6, -15), Vector2(6, -15), Vector2(6, -6), Vector2(14, 9),
					Vector2(10, 15), Vector2(-10, 15), Vector2(-14, 9), Vector2(-6, -6)], ink)
				draw_rect(Rect2(-9, -18, 18, 4), ink)
				draw_line(Vector2(-7, 8), Vector2(7, 8), dark, 2, true)
			_:
				_shape([Vector2(0, -16), Vector2(11, 0), Vector2(0, 16), Vector2(-11, 0)], ink)

	func _shape(points: Array, color: Color) -> void:
		draw_colored_polygon(PackedVector2Array(points), color)

var _text_scale := 1.0
var _root: Control
var _run: Control
var _overlay: Control
var _results_scroll: ScrollContainer
var _buttons: Array[Button] = []
var _focus_targets: Array[Control] = []
var _back: Callable
var _restore_focus := ""
var _stacked_lobby := false
var _ordered_rows: Array[Control] = []
var _pause_button: Button
var _controls_label: Label
var _upgrade_confirm_hint: Label
var _touch_upgrade: Button
var _reroll_button: Button
var _upgrade_scroll: ScrollContainer
var _banishing := false
var _sauce_label: Label
var _health: ProgressBar
var _experience: ProgressBar
var _vitals: VBoxContainer
var _dash: ProgressBar
var _boss: ProgressBar
var _boss_card: PanelContainer
var _boss_label: Label
var _powers_card: PanelContainer
var _health_label: Label
var _experience_label: Label
var _clock_label: Label
var _wave_label: Label
var _lane_label: Label
var _kill_label: Label
var _field_label: Label
var _ward_label: Label
var _deflect_label: Label
var _ability_label: Label
var _notice: Label
var _objective: Label
var _notice_card: PanelContainer
var _notice_center: CenterContainer
var _lower: VBoxContainer
var _lower_left: VBoxContainer
var _narrow_run_hud := false

func configure(text_scale: float) -> void:
	_text_scale = clampf(text_scale, 0.85, 1.4)

func _ready() -> void:
	layer = 12
	_root = Control.new()
	_root.name = "ArcadeHUD"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _create_theme()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_run_hud()
	get_viewport().size_changed.connect(_resize_run_hud)
	_resize_run_hud()
	_run.hide()

func _build_run_hud() -> void:
	_run = Control.new()
	_run.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_run)
	_run.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vitals_card := _hud_card(Control.PRESET_TOP_LEFT, Vector2(22, 18))
	_vitals = _column(vitals_card, 4)
	_health_label = _label(_vitals, "", 21)
	_health = _bar(_vitals, CORAL, 12)
	_experience_label = _label(_vitals, "", 21)
	_experience = _bar(_vitals, GREEN, 9)
	_sauce_label = _label(_vitals, "", 21, SAUCE)
	_sauce_label.name = "HotSauceStatus"
	_sauce_label.hide()

	var top := _column(_run, 5)
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.position.y = 18
	var clock_card := _panel(top, Color("211c29e8"), 8, EDGE)
	clock_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var clock := _centered_box(clock_card)
	var heading := _row(clock, 11)
	heading.alignment = BoxContainer.ALIGNMENT_CENTER
	_clock_label = _label(heading, "00:00", 34, INK, true)
	_wave_label = _label(heading, "", 20, GOLD)
	_wave_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_lane_label = _label(clock, "", 19, CORAL)
	_lane_label.hide()
	_objective = _label(clock, "", 18, GREEN)
	_objective.name = "ArcadeObjective"
	_objective.hide()
	_ward_label = _paragraph(clock, "", 18, GOLD)
	_ward_label.name = "ArcadeWard"
	_ward_label.hide()

	var counters := _column(_hud_card(Control.PRESET_TOP_RIGHT, Vector2(-22, 18)), 5)
	var kill_row := _row(counters, 10)
	kill_row.alignment = BoxContainer.ALIGNMENT_END
	_label(kill_row, "KOs", 21, MUTED)
	_kill_label = _label(kill_row, "0", 28, GOLD)
	_field_label = _paragraph(counters, "", 18, GREEN)
	_field_label.name = "ArcadeField"
	_field_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_field_label.hide()
	_deflect_label = _label(counters, "Shot deflected", 18, GOLD)
	_deflect_label.name = "ArcadeDeflect"
	_deflect_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_deflect_label.hide()

	_boss_card = _panel(top, Color("211c29e8"), 8, EDGE)
	_boss_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var boss_contents := _centered_box(_boss_card)
	boss_contents.custom_minimum_size.x = 290
	_boss_label = _label(boss_contents, "Crowned goose", 20, CORAL)
	_boss = _bar(boss_contents, CORAL, 8)
	_boss_card.hide()

	_lower = _column(_run, 8)
	_lower.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_lower.offset_left = 22
	_lower.offset_right = -22
	_lower.offset_bottom = -18
	_lower.offset_top = -18
	_lower.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_notice_center = CenterContainer.new()
	_notice_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lower.add_child(_notice_center)
	_notice_card = _panel(_notice_center, Color("211c29e8"), 9, EDGE)
	_notice = _paragraph(_notice_card, "", 23, GOLD)
	_center_label(_notice)
	_notice_center.hide()

	var lower_row := _row(_lower, 10)
	_lower_left = _column(lower_row, 6)
	_lower_left.size_flags_vertical = Control.SIZE_SHRINK_END
	_powers_card = _panel(_lower_left, Color("211c29e8"), 9, EDGE)
	var powers := _column(_powers_card, 4)
	_ability_label = _paragraph(powers, "", 21)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lower_row.add_child(spacer)

	var controls_card := _panel(lower_row, Color("211c29e8"), 9, EDGE)
	controls_card.size_flags_vertical = Control.SIZE_SHRINK_END
	var controls := _column(controls_card, 5)
	_controls_label = _paragraph(controls, "", 20, MUTED)
	_controls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_controls_label.hide()
	var actions := _row(controls, 12)
	actions.alignment = BoxContainer.ALIGNMENT_END
	var dash_contents := _column(actions, 3)
	dash_contents.custom_minimum_size.x = 81
	dash_contents.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_label(dash_contents, "Dash", 20, MUTED)
	_dash = _bar(dash_contents, GOLD, 8)
	_pause_button = _button(actions, "Pause", "pause", null, false, false)
	_pause_button.focus_mode = Control.FOCUS_NONE

func _resize_run_hud() -> void:
	var viewport_width := get_viewport().get_visible_rect().size.x
	var compact := viewport_width < 1040
	_narrow_run_hud = viewport_width < 820
	var controls_width := minf(280 + 170 * (_text_scale - 1.0), viewport_width * 0.45)
	_controls_label.custom_minimum_size.x = controls_width
	var powers_width := 356 + 210 * maxf(0.0, _text_scale - 1.0)
	var powers_limit := viewport_width - controls_width - 100
	if _narrow_run_hud:
		powers_limit = minf(powers_limit, viewport_width * 0.39)
	_ability_label.custom_minimum_size.x = maxf(0.0, minf(powers_width, powers_limit))
	_vitals.custom_minimum_size.x = 150 if _narrow_run_hud else 210
	var vitals_size := _font_size(18 if _narrow_run_hud else 21)
	for label in [_health_label, _experience_label, _sauce_label]:
		label.add_theme_font_size_override("font_size", vitals_size)
	var clock_size := 30 if compact else 34
	if _narrow_run_hud:
		clock_size = 24
	_clock_label.add_theme_font_size_override("font_size", _font_size(clock_size))
	_lane_label.add_theme_font_size_override("font_size", _font_size(17 if _narrow_run_hud else 19))
	_objective.add_theme_font_size_override("font_size", _font_size(16 if _narrow_run_hud else 18))
	_ward_label.add_theme_font_size_override("font_size", _font_size(15 if _narrow_run_hud else 18))
	_ability_label.add_theme_font_size_override("font_size", _font_size(19 if compact else 21))
	_field_label.custom_minimum_size.x = minf(210, viewport_width * 0.21)
	_ward_label.custom_minimum_size.x = minf(326.0, viewport_width * 0.38) if compact else 440.0
	var notice_parent := _lower_left if _narrow_run_hud else _lower
	if _notice_center.get_parent() != notice_parent:
		_notice_center.reparent(notice_parent, false)
		notice_parent.move_child(_notice_center, 0)
	_resize_notice(viewport_width)

func _resize_notice(viewport_width: float) -> void:
	var font := _notice.get_theme_font("font")
	var width := font.get_string_size(_notice.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _notice.get_theme_font_size("font_size")).x
	var maximum := _ability_label.custom_minimum_size.x if _narrow_run_hud else maxf(0.0, viewport_width - 62)
	_notice.custom_minimum_size.x = minf(ceilf(width) + 2.0, maximum)

func show_lobby(profile: Dictionary, offers: Array, daily: Dictionary = {}) -> void:
	_run.hide()
	var shell := _page(1060, _emit_action.bind("return_to_title", null))
	_stacked_lobby = get_viewport().get_visible_rect().size.x < 1040
	var layout: BoxContainer = _column(shell, 24) if _stacked_lobby else _row(shell, 31)
	var hero := _column(layout, 9)
	if not _stacked_lobby:
		hero.custom_minimum_size.x = 405
	hero.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_label(hero, "Survival Mode", 21, GOLD)
	_paragraph(hero, "Horde Happy Hour", 56, INK, true)
	var message := _save_message(profile)
	if message.is_empty():
		_paragraph(hero, "Spells cast automatically. Collect XP crystals.", 25)
		_paragraph(hero, "Bank tickets from Pause. The five-minute champion drops a bonus cache.", 22, MUTED)
	else:
		var warning := _paragraph(hero, message, 22, CORAL)
		warning.name = "ArcadeProfileNotice"
	_paragraph(hero, "Play with a controller or keyboard. Touch works in menus.", 20, MUTED)
	_button(hero, "Start run", "start", null, true)
	_paragraph(hero, Profile.preset_help(Profile.CROSSFIRE), 18, MUTED)
	_button(hero, "Crossfire challenge", "start_challenge")
	var daily_notice := str(profile.get("daily_notice", ""))
	var daily_button: Button
	if Profile.can_retry(daily) and daily.challenge == Profile.DAILY:
		var daily_entry := _column(hero, 4)
		if not daily_notice.is_empty():
			_paragraph(daily_entry, daily_notice, 18, GOLD).name = "ArcadeDailyNotice"
		var briefing := "Shared setup for %s UTC · Start with %s" % [daily.day, Rewards.display_name(daily.starter)]
		_paragraph(daily_entry, briefing, 18, MUTED).name = "ArcadeDailySetup"
		daily_button = _button(daily_entry, "Daily Trial", "start_daily", daily)
		daily_button.accessibility_description = briefing if daily_notice.is_empty() else "%s %s" % [daily_notice, briefing]
		daily_button.focus_entered.connect(_reveal_daily_entry.bind(_results_scroll, daily_entry))
	var last_record: Dictionary = profile.get("last_seed_record", {})
	if Profile.can_retry(last_record.get("setup", {})):
		_button(hero, "Retry last seed · %08X" % int(last_record.setup.seed), "retry_seed")
	if not last_record.is_empty():
		_button(hero, "Run history", "run_history")
	_button(hero, "More ways to play", "more_modes")
	_button(hero, "Enter setup code", "enter_setup_code")
	_button(hero, "Medals", "medals")
	_button(hero, "Back to title", "return_to_title")

	var counter_card := _panel(layout, WELL, 17)
	counter_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var counter := _column(counter_card, 10)
	var record_header := _row(counter, 12)
	var heading := _label(record_header, "Run records", 27, INK, true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(record_header, "%s tickets" % int(profile.get("currency", 0)), 22, GOLD)
	_metrics(counter, [["Best time", _time(float(profile.get("best_time", 0)))],
		["Most KOs", int(profile.get("best_kills", 0))], ["Runs", int(profile.get("runs", 0))]])
	if not last_record.is_empty():
		var setup: Dictionary = last_record.setup
		var text := "%s · %08X · %s · Best %s and %d KOs" % [Profile.setup_label(setup),
			int(setup.seed), Rewards.display_name(setup.starter),
			_time(float(last_record.best_time)), int(last_record.best_kills)]
		if not Profile.can_retry(setup):
			text += " · Earlier rules"
		_paragraph(counter, text, 18, MUTED)
	_spacer(counter, 5)
	_label(counter, "Starter spells", 25, INK, true)
	_paragraph(counter, "Trade tickets to start with a different spell.", 18, MUTED)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size.y = 250
	counter.add_child(scroll)
	var shop := _column(scroll, 6)
	shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for offer: Dictionary in offers:
		_shop_item(shop, offer)
	_focus_first()
	if daily_button != null and not daily_notice.is_empty():
		daily_button.grab_focus()

func _reveal_daily_entry(scroll: ScrollContainer, entry: Control) -> void:
	# A rollover can focus the replacement button before its containers lay out.
	await get_tree().process_frame
	if is_instance_valid(scroll) and is_instance_valid(entry) and scroll.is_inside_tree():
		scroll.ensure_control_visible(entry)

func show_history(records: Array) -> void:
	_run.hide()
	var back := _emit_action.bind("history_back", null)
	var actions := VBoxContainer.new()
	var shell := _page(720, back, actions)
	_heading(shell, "Run history", "Personal bests for recent seeds and starting setups")
	for record: Dictionary in records:
		var setup: Dictionary = record.setup
		var card := _panel(shell, WELL, 12)
		var content := _row(card, 14)
		var details := _column(content, 3)
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title := "%s · %08X" % [Profile.setup_label(setup), int(setup.seed)]
		_paragraph(details, title, 23, GOLD, true)
		var mode := "%s · %d %s" % [Rewards.display_name(setup.starter), int(record.runs),
			"attempt" if int(record.runs) == 1 else "attempts"]
		_paragraph(details, mode, 20)
		var best := "Best %s · %d KOs" % [_time(float(record.best_time)), int(record.best_kills)]
		_paragraph(details, best, 18, MUTED)
		if Profile.can_retry(setup):
			var retry := _button(content, "Retry seed", "history_retry", setup)
			retry.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			retry.accessibility_name = "Retry %s" % title
			retry.accessibility_description = "%s. %s." % [mode, best]
			_ordered_rows.append(retry)
			var copy := _setup_copy_button(content, setup, "Copy code")
			copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			copy.set_meta("ordered_row", retry)
		else:
			_paragraph(details, "Earlier rules", 18, MUTED)
			_focusable_card(card, title, "%s. %s. Earlier rules." % [mode, best])
			_ordered_rows.append(card)
	_ordered_rows.append(_button(actions, "Back to lobby", "history_back", null, true))
	_focus_first()

func show_modes() -> void:
	var shell := _page(640, _emit_action.bind("lobby_back", null))
	_heading(shell, "More ways to play")
	_paragraph(shell, Profile.preset_help(Profile.SPECIALIST), 22, MUTED)
	_button(shell, "Three-spell challenge", "start_specialist", null, true)
	_paragraph(shell, Profile.preset_help(Profile.RELAXED), 22, MUTED)
	_button(shell, "Relaxed", "start_relaxed")
	_button(shell, "Back to lobby", "lobby_back")
	_focus_first()

func show_medals(rows: Array) -> void:
	var actions := VBoxContainer.new()
	var shell := _page(660, _emit_action.bind("lobby_back", null), actions)
	_heading(shell, "Survival Mode medals")
	for medal: Dictionary in rows:
		var card := _panel(shell, WELL, 12)
		var description := _column(card, 2)
		_paragraph(description, medal.name, 24, GOLD, true)
		_paragraph(description, medal.description, 20)
		var status := "Earned" if medal.earned else "Open"
		if not str(medal.progress).is_empty():
			status += " · %s" % medal.progress
		_paragraph(description, status, 18, GREEN if medal.earned else MUTED)
		_focusable_card(card, medal.name, "%s %s" % [medal.description, status])
		_ordered_rows.append(card)
	_ordered_rows.append(_button(actions, "Back to lobby", "lobby_back", null, true))
	_focus_first()

func show_setup_code(code: String = "", error: String = "") -> void:
	var shell := _page(650, _emit_action.bind("lobby_back", null))
	_heading(shell, "Enter setup code", "Preview a shared run before you start it.")
	if not error.is_empty():
		_center_label(_paragraph(shell, error, 20, CORAL))
	var entry := LineEdit.new()
	entry.name = "ArcadeSetupCodeEntry"
	entry.placeholder_text = "Setup code"
	entry.accessibility_name = "Setup code"
	entry.max_length = 44
	entry.add_theme_font_size_override("font_size", _font_size(23))
	entry.text = code.left(entry.max_length)
	entry.text_submitted.connect(func(value: String) -> void: _emit_action("preview_setup_code", value))
	shell.add_child(entry)
	var paste := _button(shell, "Paste setup code", "", null, true)
	paste.pressed.connect(func() -> void: _emit_action("preview_setup_code", DisplayServer.clipboard_get()))
	_focus_targets.append(entry)
	var preview := _button(shell, "Preview setup", "")
	preview.pressed.connect(func() -> void: _emit_action("preview_setup_code", entry.text))
	_button(shell, "Back to lobby", "lobby_back")
	_focus_first()

func show_setup_preview(setup: Dictionary) -> void:
	var actions := VBoxContainer.new()
	var shell := _page(650, _emit_action.bind("enter_setup_code", null), actions)
	var compact := get_viewport().get_visible_rect().size.y < 500
	_heading(shell, "Shared setup", "%s · %08X · Rules %d" % [Profile.setup_label(setup), int(setup.seed), int(setup.rules)], compact)
	var help := Profile.preset_help(setup.challenge)
	if not help.is_empty():
		_paragraph(shell, help, 20, MUTED).name = "ArcadeSharePresetTerms"
	_paragraph(shell, "Starter · %s" % Rewards.display_name(setup.starter), 22, GOLD)
	var spell_names: PackedStringArray = []
	for id: String in setup.pool:
		spell_names.append(Rewards.display_name(id))
	_paragraph(shell, "Draft pool · %s" % ", ".join(spell_names), 20, MUTED).name = "ArcadeSharedDraftPool"
	var row := _row(actions, 8)
	_button(row, "Play shared setup", "start_shared_setup", setup, true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(row, "Enter another code", "enter_setup_code").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_focus_first()

func _setup_copy_button(parent: Control, setup: Dictionary, caption: String) -> Button:
	var code := Profile.setup_code(setup)
	var button := _button(parent, caption, "")
	button.accessibility_name = "Copy setup %08X" % int(setup.seed)
	button.accessibility_description = "Copies the complete setup code to the clipboard."
	button.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(code)
		button.text = "Copied")
	return button

func _shop_item(parent: Control, offer: Dictionary) -> void:
	var id := str(offer.id)
	var weapon_name := str(offer.name)
	var description := str(offer.description)
	var owned := bool(offer.get("owned", false))
	var equipped := bool(offer.get("equipped", false))
	var price := int(offer.get("cost", 0))
	var card := _panel(parent, CARD, 10)
	var entry := _row(card, 8)
	var details := _column(entry, 1)
	details.custom_minimum_size.x = 223
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(details, weapon_name, 21, GOLD if equipped else INK)
	_paragraph(details, description, 17, MUTED)
	var price_text := "%s tickets" % price
	if equipped or not bool(offer.get("available", true)):
		var badge := _panel(entry, WELL, 8)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_label(badge, "Equipped" if equipped else price_text, 19, MUTED)
		var status := "equipped" if equipped else "locked, costs %s" % price_text
		card.set_meta("focus_id", id)
		_focusable_card(card, "%s, %s" % [weapon_name, status], description)
		return
	var button := _button(entry, "Equip" if owned else price_text, "equip" if owned else "buy", id)
	button.accessibility_name = "Equip %s" % weapon_name if owned else "Buy %s for %s" % [weapon_name, price_text]
	button.accessibility_description = description
	button.set_meta("focus_id", id)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER

func _focusable_card(card: PanelContainer, title: String, description: String) -> void:
	card.accessibility_name = title
	card.accessibility_description = description
	card.focus_mode = Control.FOCUS_ALL
	var normal := card.get_theme_stylebox("panel") as StyleBoxFlat
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = GOLD
	focus.set_border_width_all(2)
	card.focus_entered.connect(card.add_theme_stylebox_override.bind("panel", focus))
	card.focus_exited.connect(card.add_theme_stylebox_override.bind("panel", normal))
	_focus_targets.append(card)

func show_run() -> void:
	_clear_page()
	_run.show()

func update_run(data: Dictionary) -> void:
	var hp := float(data.get("health", 0))
	var max_hp := float(data.get("max_health", 1))
	var hp_format := "HP %d/%d" if _narrow_run_hud else "%d / %d health"
	_health_label.text = hp_format % [ceili(hp), ceili(max_hp)]
	_health.value = hp / maxf(1, max_hp)
	var level := int(data.get("level", 1))
	var xp := int(data.get("xp", 0))
	var xp_goal := int(data.get("xp_goal", 1))
	var xp_format := "Lv %d · %d/%d XP" if _narrow_run_hud else "Level %d  ·  %d / %d XP"
	_experience_label.text = xp_format % [level, xp, xp_goal]
	_experience.value = float(xp) / maxi(1, xp_goal)
	var sauce_seconds := int(data.get("sauce_seconds", 0))
	_sauce_label.visible = sauce_seconds > 0
	if _sauce_label.visible:
		_sauce_label.text = "Hot Sauce · %d s" % sauce_seconds
	var elapsed := float(data.get("elapsed", 0))
	_clock_label.text = _time(elapsed)
	_wave_label.text = str(data.arena) if elapsed < 2.6 else "Wave %d" % int(data.get("wave", 1))
	_lane_label.text = str(data.get("lane_prompt", ""))
	_lane_label.visible = not _lane_label.text.is_empty()
	_objective.text = str(data.get("objective", ""))
	_objective.visible = not _objective.text.is_empty()
	_ward_label.text = str(data.get("ward", ""))
	_ward_label.visible = not _ward_label.text.is_empty()
	_field_label.text = str(data.get("field", ""))
	_field_label.visible = not _field_label.text.is_empty()
	_deflect_label.visible = bool(data.get("deflect", false))
	_kill_label.text = str(int(data.get("kills", 0)))
	var boss_max := float(data.get("boss_max_health", 0))
	_boss_card.visible = boss_max > 0
	if _boss_card.visible:
		_boss.value = float(data.get("boss_health", 0)) / boss_max
		var count := int(data.get("boss_count", 1))
		_boss_label.text = "Crowned goose" if count == 1 else "%d crowned geese · combined health" % count
		if count > 1 and get_viewport().get_visible_rect().size.x < 1040:
			_boss_label.text = "%d Crowns · combined HP" % count
		if bool(data.get("boss_enraged", false)):
			_boss_label.text += " · Enraged"
	var notice := str(data.get("notice", ""))
	if _notice.text != notice:
		_notice.text = notice
		_resize_notice(get_viewport().get_visible_rect().size.x)
	_notice_card.visible = not notice.is_empty()
	_notice_center.visible = _notice_card.visible
	var abilities: Array = data.get("abilities", [])
	if _narrow_run_hud and abilities.size() > 1:
		_ability_label.text = "%d spells · See Pause" % abilities.size()
	else:
		_ability_label.text = "  ·  ".join(abilities)
	_powers_card.visible = not abilities.is_empty()
	_dash.value = float(data.get("dash", 1.0))

func update_controls(movement: String, dash: String, pause: String) -> void:
	_controls_label.show()
	var pad := movement == "Left stick"
	Glyphs.prompt(_controls_label, "%s Move  ·  %s Dash" % [movement, dash], pad)
	Glyphs.button(_pause_button, "%s Pause" % pause, pad)

func show_upgrades(offers: Array, confirm_hint: String = "Enter", rerolls: int = -1,
		banish_ids: Array = [], banishing: bool = false) -> void:
	_clear_page()
	_banishing = banishing
	if banishing:
		_back = show_upgrades.bind(offers, confirm_hint, rerolls, banish_ids)
	_run.hide()
	_overlay = UpgradeBackdrop.new()
	_overlay.name = "ArcadeUpgradePicker"
	_root.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var viewport_size := get_viewport().get_visible_rect().size
	var compact := viewport_size.x < 1040.0 or viewport_size.y < 620.0
	var padding := MarginContainer.new()
	padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padding.add_theme_constant_override("margin_left", 24 if compact else 46)
	padding.add_theme_constant_override("margin_right", 24 if compact else 46)
	padding.add_theme_constant_override("margin_top", 18 if compact else 29)
	padding.add_theme_constant_override("margin_bottom", 18 if compact else 28)
	_overlay.add_child(padding)
	padding.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var screen := _column(padding, 10 if compact else 16)
	var evolution_offer: bool = not offers.is_empty() and offers[0].has("evolves")
	var title := "Choose an evolution" if evolution_offer else "Choose an upgrade"
	_label(screen, "Banish one upgrade" if banishing else title, 42 if compact else 59, INK, true)
	_upgrade_scroll = ScrollContainer.new()
	_upgrade_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_upgrade_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_upgrade_scroll.follow_focus = true
	screen.add_child(_upgrade_scroll)
	_results_scroll = _upgrade_scroll
	var layout := _row(_upgrade_scroll, 14 if compact else 22)
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var choices := _column(layout, 12)
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if compact:
		choices.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	var detail_card := _panel(layout, Color("241c30"), 12 if compact else 22, Color("766075"))
	detail_card.custom_minimum_size.x = minf(440.0, viewport_size.x * 0.46) if compact else 500.0
	var detail := _column(detail_card, 6 if compact else 8)
	detail.alignment = BoxContainer.ALIGNMENT_CENTER
	var mark := UpgradeMark.new()
	mark.custom_minimum_size = Vector2.ONE * 106.0
	mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.visible = not compact
	detail.add_child(mark)
	var rank_label := _paragraph(detail, "", 19 if compact else 22, GOLD)
	rank_label.name = "UpgradeDetailRank"
	_center_label(rank_label)
	var name_label := _paragraph(detail, "", 28 if compact else 34, INK, true)
	name_label.name = "UpgradeDetailName"
	_center_label(name_label)
	var rule := ColorRect.new()
	rule.color = Color("826d8b")
	rule.custom_minimum_size = Vector2(54, 1)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_child(rule)
	var description := _paragraph(detail, "", 19 if compact else 26, MUTED)
	description.name = "UpgradeDetailDescription"
	_center_label(description)

	for offer: Dictionary in offers:
		var id := str(offer.id)
		if banishing and id not in banish_ids:
			continue
		var button := _upgrade_row(choices, offer, compact)
		var preview := _preview_upgrade.bind(offer, mark, name_label, rank_label, description)
		button.focus_entered.connect(preview)
		button.mouse_entered.connect(button.grab_focus)
		button.set_meta("upgrade_id", id)
	var footer := _row(screen, 12)
	_upgrade_confirm_hint = _paragraph(footer, "", 20 if compact else 23, MUTED)
	_upgrade_confirm_hint.name = "UpgradeConfirmHint"
	_upgrade_confirm_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_upgrade_confirm_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if banishing:
		var cancel := _button(footer, "Cancel", "")
		cancel.set_meta("touch_confirmation", "Tap again to cancel")
		cancel.pressed.connect(_back)
	elif not banish_ids.is_empty():
		var banish := _button(footer, "Banish · 1 left", "")
		banish.name = "ArcadeBanishMenu"
		banish.accessibility_description = "Choose an unowned upgrade to remove from this run."
		banish.set_meta("touch_confirmation", "Tap again to choose what to banish")
		banish.pressed.connect(show_upgrades.bind(offers, confirm_hint, rerolls, banish_ids, true))
	if rerolls > 0 and not banishing:
		_reroll_button = _button(footer, "Reroll · %d left" % rerolls, "upgrade_reroll")
		_reroll_button.accessibility_description = "Spend one reroll to replace the offered upgrades."
		_reroll_button.set_meta("touch_confirmation", "Tap again to reroll")
	set_upgrade_confirm_hint(confirm_hint)
	_focus_first()

func set_upgrade_confirm_hint(confirm_hint: String) -> void:
	if is_instance_valid(_upgrade_confirm_hint):
		_touch_upgrade = null
		var pad := confirm_hint != "Enter"
		var preview := "Left stick" if pad else "Arrow keys"
		var action := "Banish for this run" if _banishing else "Take"
		Glyphs.prompt(_upgrade_confirm_hint, "%s Preview  ·  %s %s" % [preview, confirm_hint, action], pad)

func touch_upgrade_at(point: Vector2) -> void:
	if not is_instance_valid(_upgrade_confirm_hint):
		return
	for button in _buttons:
		if _upgrade_scroll.is_ancestor_of(button) and upgrade_scroll_at(point) < 0:
			continue
		if not button.get_global_rect().has_point(point):
			continue
		if _touch_upgrade == button and get_viewport().gui_get_focus_owner() == button:
			_touch_upgrade = null
			button.pressed.emit()
		else:
			_touch_upgrade = button
			button.grab_focus()
			var hint := "Tap again to banish for this run" if _banishing else "Tap again to take"
			Glyphs.plain(_upgrade_confirm_hint, str(button.get_meta("touch_confirmation", hint)))
		return
	_touch_upgrade = null
	Glyphs.plain(_upgrade_confirm_hint, "Tap a row to preview")

func upgrade_scroll_at(point: Vector2) -> int:
	if is_instance_valid(_upgrade_scroll) and _upgrade_scroll.get_global_rect().has_point(point):
		return _upgrade_scroll.scroll_vertical
	return -1

func scroll_upgrade_to(offset: int) -> void:
	if not is_instance_valid(_upgrade_scroll):
		return
	_upgrade_scroll.scroll_vertical = offset
	_touch_upgrade = null
	Glyphs.plain(_upgrade_confirm_hint, "Tap a row to preview")

func _upgrade_row(parent: Control, offer: Dictionary, compact: bool) -> Button:
	var id := str(offer.id)
	var title := str(offer.name)
	var accent: Color = UPGRADE_ACCENTS.get(id, GOLD)
	var rank := _upgrade_rank(offer)
	var button := _button(parent, "", "upgrade_banish" if _banishing else "upgrade", id)
	button.accessibility_name = "%s, %s" % [title, rank]
	button.accessibility_description = str(offer.description)
	button.custom_minimum_size.y = 87 if compact else 111
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var normal := _style(Color("241d30"), Color("52435c"), 0, 12)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("pressed", _style(Color("694657"), accent, 0, 12))
	var focus := _style(Color("493652"), GOLD, 0, 12)
	focus.set_border_width_all(2)
	focus.border_width_left = 7
	button.add_theme_stylebox_override("focus", focus)

	var inset := MarginContainer.new()
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inset.add_theme_constant_override("margin_left", 22)
	inset.add_theme_constant_override("margin_right", 16)
	button.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var entry := _row(inset, 16)
	var mark := UpgradeMark.new()
	mark.custom_minimum_size = Vector2.ONE * (51.0 if compact else 66.0)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.set_mark(id, accent)
	entry.add_child(mark)
	var text := _column(entry, 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_paragraph(text, title, 27 if compact else 34, INK, true)
	_paragraph(text, rank, 19 if compact else 22, accent)
	return button

func _upgrade_rank(offer: Dictionary) -> String:
	if offer.has("evolves"):
		return "Spell evolution"
	var rank := int(offer.get("rank", 1))
	var gain := int(offer.get("gain", 1))
	if gain > 1:
		return "Rank %d  ·  +%d ranks" % [rank, gain]
	if rank == 1:
		return "New spell" if str(offer.id) in Rewards.WEAPONS else "New perk"
	return "Rank %d" % rank

func _preview_upgrade(offer: Dictionary, mark: UpgradeMark, title: Label, rank: Label, description: Label) -> void:
	var id := str(offer.id)
	var accent: Color = UPGRADE_ACCENTS.get(id, GOLD)
	mark.set_mark(id, accent)
	title.text = str(offer.name)
	rank.text = _upgrade_rank(offer)
	rank.add_theme_color_override("font_color", accent)
	description.text = str(offer.description)

func show_pause(build: Array[Dictionary] = [], sauce_seconds: int = 0, tickets: int = 0, message: String = "") -> void:
	var width := 426 if build.is_empty() else 840
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	var shell := _page(width, _emit_action.bind("resume", null), actions)
	_heading(shell, "Paused", message)
	if not build.is_empty():
		_build_columns(shell, build)
	if sauce_seconds > 0:
		_center_label(_label(shell, "Hot Sauce · %d s remaining" % sauce_seconds, 22, SAUCE))
	_button(actions, "Resume run", "resume", null, true)
	var end_button := _button(actions, "End run", "")
	end_button.pressed.connect(_confirm_end_run.bind(show_pause.bind(build, sauce_seconds, tickets, message), tickets))
	_focus_first()

func _build_columns(parent: Control, build: Array) -> void:
	var content := _row(parent, 12)
	content.name = "ArcadeBuild"
	_build_column(content, build, "spell", "Spells", "BuildSpells")
	_build_column(content, build, "perk", "Perks", "BuildPerks")

func _build_column(parent: Control, build: Array, kind: String, title: String, node_name: String) -> void:
	var panel := _panel(parent, WELL, 12)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := _column(panel, 3)
	column.name = node_name
	_label(column, title, 25, INK, true)
	for item: Dictionary in build:
		if str(item.kind) != kind:
			continue
		var item_block := _column(column, 0)
		var entry := _row(item_block, 10)
		var name_label := _paragraph(entry, str(item.name), 20)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label(entry, "Rank %d" % int(item.rank), 19, GOLD)
		var pairing := str(item.get("pairing", ""))
		if not pairing.is_empty():
			_paragraph(item_block, pairing, 17, MUTED)
		if item.has("damage"):
			_paragraph(item_block, "%d damage · %d KOs" % [int(item.damage), int(item.kills)], 17, MUTED)
	if column.get_child_count() == 1:
		_label(column, "None yet", 20, MUTED)

func _confirm_end_run(back: Callable, tickets: int) -> void:
	var shell := _page(426, back)
	_heading(shell, "End this run?")
	var unit := "ticket" if tickets == 1 else "tickets"
	var payout := "Bank %d %s and end the run." % [tickets, unit] if tickets > 0 else "No tickets earned yet."
	var label := _paragraph(shell, payout, 22, GOLD)
	label.name = "EndRunPayout"
	_center_label(label)
	_button(shell, "Keep fighting", "resume", null, true)
	_button(shell, "End run", "end_run")
	_focus_first()

func show_cashout(tickets: int, bounty: String = "") -> void:
	var shell := _page(534, _emit_action.bind("continue_run", null))
	_heading(shell, "The champion is toast", "Bank %d tickets now or stay and earn more. You keep your tickets if the horde gets you." % tickets)
	if not bounty.is_empty():
		_center_label(_paragraph(shell, bounty, 21, GOLD))
	_button(shell, "Keep fighting", "continue_run", null, true)
	_button(shell, "Cash out", "end_run")
	_focus_first()

func show_cache_choice(drafts: int, healing: int) -> void:
	var shell := _page(550)
	_heading(shell, "Champion cache", "Tickets collected. Choose a draft or heal with a field meal.")
	var draft := "Take a bonus draft" if drafts == 1 else "Take %d bonus drafts" % drafts
	_button(shell, draft, "cache_draft", null, true)
	var meal := "Field meal · Restore %d HP" % healing if healing > 0 else "Field meal · Health is full"
	_button(shell, meal, "cache_meal")
	_focus_first()

func show_results(data: Dictionary) -> void:
	_run.hide()
	var pending_save := bool(data.get("pending", false))
	var back := _confirm_discard_rewards.bind(data) if pending_save else _emit_action.bind("lobby", null)
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	var shell := _page(620, back, actions)
	var reason := str(data.get("reason", "Run complete"))
	var arena := str(data.get("arena", ""))
	var seed := str(data.get("seed", ""))
	var setup: Dictionary = data.get("setup", {})
	var mode := Profile.setup_label(setup)
	var location := " · ".join([arena, mode, seed].filter(func(part: String) -> bool: return not part.is_empty()))
	_heading(shell, reason, location)
	var share_row: HBoxContainer
	if not pending_save and Profile.can_retry(setup):
		share_row = _row(shell, 10)
		share_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var final_hit := str(data.get("final_hit", "")).strip_edges()
	if not final_hit.is_empty():
		var hit := _paragraph(shell, "Final hit · %s" % final_hit, 21, CORAL)
		hit.name = "FinalHit"
		_center_label(hit)
	if bool(data.get("milestone", false)):
		var milestone := _label(shell, "Crowned goose defeated", 21, GREEN)
		milestone.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not pending_save:
		for medal: Dictionary in data.get("medals", []):
			_center_label(_paragraph(shell, "Medal earned · %s" % medal.name, 21, GOLD))
	var tickets := int(data.get("currency", 0))
	var ticket_text := "+%d tickets   ·   %d in your pocket" % [int(data.get("earned", 0)), tickets]
	if pending_save:
		ticket_text = "Run tickets pending   ·   %d in your pocket" % tickets
	var ticket_label := _label(shell, ticket_text, 25, GOLD)
	ticket_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_metrics(shell, [["Survived", _time(float(data.get("elapsed", 0)))],
		["KOs", int(data.get("kills", 0))], ["Level", int(data.get("level", 1))]])
	var record: Dictionary = data.get("seed_record", {})
	if not record.is_empty():
		var same_setup := _paragraph(shell, "Same setup best · %s · %d KOs" % [
			_time(float(record.best_time)), int(record.best_kills)], 19, MUTED)
		_center_label(same_setup)
	var previous: Dictionary = data.get("previous_record", {})
	if not previous.is_empty():
		var records: Array[String] = []
		if float(data.elapsed) > float(previous.best_time):
			records.append("survival time")
		if int(data.kills) > int(previous.best_kills):
			records.append("KOs")
		if not records.is_empty():
			_center_label(_paragraph(shell, "New setup best · %s" % " and ".join(records), 20, GREEN))
	var best := _paragraph(shell, "All runs best · %s · %d KOs" % [_time(float(data.get("best_time", 0))),
		int(data.get("best_kills", 0))], 19, MUTED)
	_center_label(best)
	var ticket_breakdown: Dictionary = data.get("ticket_breakdown", {})
	_show_ticket_breakdown(shell, ticket_breakdown)
	var bonus_detail := str(data.get("bonus_detail", ""))
	if not bonus_detail.is_empty():
		_center_label(_paragraph(shell, bonus_detail, 19, GREEN if int(ticket_breakdown.get("bonus", 0)) > 0 else MUTED))
	var build: Array = data.get("build", [])
	if not build.is_empty():
		_build_columns(shell, build)
	var message := _save_message(data)
	if not message.is_empty():
		var status := _paragraph(actions if pending_save else shell, message, 19, CORAL if pending_save else GREEN)
		_center_label(status)
		if pending_save: status.name = "ArcadePendingSaveReason"
	if pending_save:
		_button(actions, "Retry saving rewards", "save_rewards", null, true)
		var discard := _button(actions, "Discard unsaved rewards", "")
		discard.pressed.connect(_confirm_discard_rewards.bind(data))
		_focus_first()
		return
	var run_actions := _row(actions, 10)
	_button(run_actions, str(data.get("new_run_label", "New run")), "retry", null, true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if Profile.can_retry(setup):
		_button(run_actions, "Retry seed", "retry_seed").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var exit_actions := _row(actions, 10)
	_button(exit_actions, "Back to lobby", "lobby").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(exit_actions, "Quit game", "quit").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if share_row != null:
		_setup_copy_button(share_row, setup, "Copy setup code")
	_focus_first()

func _show_ticket_breakdown(shell: Control, values: Dictionary) -> void:
	var parts: Array[String] = []
	for item: Array in [["time", "Survival"], ["kills", "KOs"], ["champions", "Champions"],
			["pickups", "Pickups, caches and ward"], ["milestones", "Time milestones"], ["bonus", "Overtime bounty"]]:
		var amount := int(values.get(item[0], 0))
		if amount > 0:
			parts.append("%s +%d" % [item[1], amount])
	if int(values.get("capped", 0)) > 0:
		parts.append("Wallet limit −%d" % int(values.capped))
	if not parts.is_empty():
		var text := _paragraph(shell, " · ".join(parts), 19, MUTED)
		text.name = "ArcadeTicketBreakdown"
		_center_label(text)

func _confirm_discard_rewards(data: Dictionary) -> void:
	var keep := show_results.bind(data)
	var shell := _page(550, keep)
	_heading(shell, "Discard unsaved rewards?", "This run’s tickets, records and medal progress will be lost.")
	var back := _button(shell, "Keep pending rewards", "", null, true)
	back.pressed.connect(keep)
	_button(shell, "Discard and return to lobby", "discard_rewards")
	_focus_first()

func navigate(direction: String) -> void:
	if not is_instance_valid(_overlay):
		return
	match direction.trim_prefix("ui_"):
		"back", "cancel":
			if _back.is_valid():
				_back.call()
		"confirm", "accept":
			var button := get_viewport().gui_get_focus_owner() as Button
			if button in _buttons and not button.disabled:
				button.pressed.emit()
		"up", "down", "left", "right":
			_move_focus(DIRECTIONS[direction.trim_prefix("ui_")])

func _move_focus(heading: Vector2) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var focused_index := _focus_targets.find(focused)
	if focused_index < 0:
		_focus_first()
		return
	if not _ordered_rows.is_empty() and heading.y != 0.0:
		var row: Control = focused.get_meta("ordered_row", focused)
		var next_index := _ordered_rows.find(row) + roundi(heading.y)
		if next_index >= 0 and next_index < _ordered_rows.size():
			_ordered_rows[next_index].grab_focus()
		return
	var origin := focused.get_global_rect().get_center()
	var closest: Control
	var best_score := INF
	for control in _focus_targets:
		if control == focused:
			continue
		if not _stacked_lobby and heading.y != 0.0 and control.has_meta("focus_id") != focused.has_meta("focus_id"):
			continue
		var offset := control.get_global_rect().get_center() - origin
		var ahead := offset.dot(heading)
		if ahead <= 4.0:
			continue
		var score := ahead + absf(offset.cross(heading)) * 2.8
		if score < best_score:
			closest = control
			best_score = score
	if closest != null:
		closest.grab_focus()
	elif is_instance_valid(_results_scroll) and heading.y != 0.0:
		_results_scroll.scroll_vertical += roundi(heading.y * _results_scroll.size.y * 0.75)

func _focus_first() -> void:
	if not _restore_focus.is_empty():
		for control in _focus_targets:
			if control.get_meta("focus_id", "") == _restore_focus:
				control.grab_focus()
				_restore_focus = ""
				return
	if not _focus_targets.is_empty():
		_focus_targets[0].grab_focus()
	_restore_focus = ""

func _emit_action(action: String, payload: Variant) -> void:
	if action in ["equip", "buy"]:
		_restore_focus = str(payload)
	action_requested.emit(action, payload)

func _page(width: float, back: Callable = Callable(), results_actions: VBoxContainer = null) -> VBoxContainer:
	_clear_page()
	_back = back
	var backdrop := ColorRect.new()
	backdrop.color = Color("100d17b8")
	_overlay = backdrop
	_root.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var page := _column(_overlay, 8)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_top = 18
	page.offset_bottom = -18
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	_results_scroll = scroll
	var card_width := minf(width, get_viewport().get_visible_rect().size.x - 32.0)
	if results_actions != null:
		var action_centre := CenterContainer.new()
		action_centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(action_centre)
		var footer := _panel(action_centre, CARD, 10, EDGE)
		footer.custom_minimum_size.x = card_width
		footer.add_child(results_actions)
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(centre)
	var surface := _panel(centre, CARD, 26, EDGE)
	surface.custom_minimum_size.x = card_width
	return _column(surface, 13)

func _clear_page() -> void:
	if is_instance_valid(_overlay):
		_root.remove_child(_overlay)
		_overlay.queue_free()
	_overlay = null
	_results_scroll = null
	_stacked_lobby = false
	_ordered_rows.clear()
	_upgrade_confirm_hint = null
	_touch_upgrade = null
	_reroll_button = null
	_upgrade_scroll = null
	_banishing = false
	_buttons.clear()
	_focus_targets.clear()
	_back = Callable()

func _heading(parent: Control, title: String, subtitle: String = "", compact: bool = false) -> void:
	var header := _column(parent, 0)
	_center_label(_paragraph(header, title, 37 if compact else 53, GOLD, true))
	if not subtitle.is_empty():
		_center_label(_paragraph(header, subtitle, 19 if compact else 22, MUTED))
	_spacer(parent, 5)

func _metrics(parent: Control, entries: Array) -> void:
	var row := _row(parent, 8)
	for item: Array in entries:
		var card := _panel(row, Color("171420"), 7)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var contents := _centered_box(card)
		_label(contents, str(item[1]), 25)
		_label(contents, str(item[0]), 16, MUTED)

func _centered_box(parent: Control) -> VBoxContainer:
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(center)
	var box := _column(center, 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.child_entered_tree.connect(_center_label)
	return box

func _center_label(child: Node) -> void:
	if child is Label:
		child.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _hud_card(preset: Control.LayoutPreset, offset: Vector2) -> PanelContainer:
	var panel := _panel(_run, Color("211c29e8"), 9, EDGE)
	panel.set_anchors_and_offsets_preset(preset)
	if panel.anchor_left == 0.5:
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	elif panel.anchor_left == 1.0:
		panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	if panel.anchor_top == 1.0:
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.position += offset
	return panel

func _panel(parent: Control, color: Color, padding: int, border: Color = Color.TRANSPARENT) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style(color, border, padding))
	parent.add_child(panel)
	return panel

func _button(parent: Control, text: String, action: String, payload: Variant = null,
		primary: bool = false, navigable: bool = true) -> Button:
	var button := Button.new()
	button.text = text
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", _font_size(22))
	if primary:
		button.add_theme_stylebox_override("normal", _style(Color("8c4c48"), CORAL, 10))
		button.add_theme_stylebox_override("hover", _style(Color("a75d55"), GOLD, 10))
	if not action.is_empty():
		button.pressed.connect(_emit_action.bind(action, payload))
	if navigable:
		_buttons.append(button)
		_focus_targets.append(button)
	parent.add_child(button)
	return button

func _bar(parent: Control, fill: Color, height: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size.y = height
	bar.add_theme_stylebox_override("background", _style(Color("403646"), Color.TRANSPARENT, 0, 3))
	bar.add_theme_stylebox_override("fill", _style(fill, Color.TRANSPARENT, 0, 3))
	parent.add_child(bar)
	return bar

func _row(parent: Control, spacing: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", spacing)
	parent.add_child(row)
	return row

func _column(parent: Control, spacing: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", spacing)
	parent.add_child(column)
	return column

func _label(parent: Control, text: String, size: int, color: Color = INK, serif: bool = false) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", _font_size(size))
	if serif:
		label.add_theme_font_override("font", TITLE_FONT)
	parent.add_child(label)
	return label

func _paragraph(parent: Control, text: String, size: int, color: Color = INK, serif: bool = false) -> Label:
	var label := _label(parent, text, size, color, serif)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _spacer(parent: Control, height: int) -> void:
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.custom_minimum_size.y = height
	parent.add_child(spacer)

func _font_size(base: int) -> int:
	return roundi(base * _text_scale)

func _time(seconds: float) -> String:
	var whole := floori(maxf(0.0, seconds))
	return "%02d:%02d" % [floori(whole / 60.0), whole % 60]

func _save_message(data: Dictionary) -> String:
	var error: Variant = data.get("save_error", false)
	if error is String and not error.is_empty():
		return error
	if error is bool and error:
		return "The Survival Mode profile could not be saved."
	return str(data.get("message", ""))

func _create_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = BODY_FONT
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", GOLD)
	theme.set_color("font_pressed_color", "Button", INK)
	theme.set_color("font_focus_color", "Button", INK)
	theme.set_color("font_disabled_color", "Button", MUTED)
	theme.set_stylebox("normal", "Button", _style(Color("382f44"), EDGE, 10))
	theme.set_stylebox("hover", "Button", _style(Color("4b3b51"), GOLD, 10))
	theme.set_stylebox("pressed", "Button", _style(Color("654854"), CORAL, 10))
	theme.set_stylebox("disabled", "Button", _style(Color("2c2533"), Color.TRANSPARENT, 10))
	var focus := _style(Color.TRANSPARENT, GOLD, 10)
	focus.set_border_width_all(2)
	focus.draw_center = false
	theme.set_stylebox("focus", "Button", focus)
	return theme

func _style(background: Color, border: Color, padding: int, radius: int = 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	for side in [SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM, SIDE_LEFT]:
		style.set_content_margin(side, padding)
	return style
