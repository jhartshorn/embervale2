extends CanvasLayer

signal action_requested(action: String, payload: Variant)

const AudioSettings = preload("res://src/app/audio_settings.gd")
const MenuBackdrop = preload("res://src/app/menu_backdrop.gd")
const Glyphs := preload("res://src/input/glyphs.gd")
const CompanionVisual = preload("res://src/arcade/companion_visual.gd")
const Rewards = preload("res://src/arcade/rewards.gd")
const Profile = preload("res://src/arcade/profile.gd")
const UI = preload("res://src/app/journey_ui.gd")
const TITLE_FONT = UI.DISPLAY
const INK := UI.IVORY
const MUTED := UI.MUTED
const GOLD := UI.GOLD
const GREEN := Color("a6e2ae")
const CORAL := Color("ff877b")
const SAUCE := Color("ffad76")
const EDGE := Color("b79b64bc")
const CARD := Color("0b1c1bf5")
const WELL := Color("1c332ff2")
const GLASS := Color("061715c4")
const DIRECTIONS := {"up": Vector2.UP, "down": Vector2.DOWN,
	"left": Vector2.LEFT, "right": Vector2.RIGHT}

const UPGRADE_ACCENTS := {
	"lantern": Color("ffd081"), "cheese": Color("f5d47c"), "bell": Color("98ddec"),
	"turnip": Color("f7a7cd"), "thunder": Color("cfb6ff"), "boots": Color("b6e1ae"),
	"magnet": Color("92e8e1"), "seconds": Color("ff9d91"), "gravy": Color("e4aef5"),
	"wide_sweep": Color("8beb95"), "focused_bolt": Color("ff9db7"),
}

class UpgradeMark extends Control:
	var item := ""
	var ink := Color.WHITE

	var branch := ""

	func set_mark(id: String, tint: Color, evolution := "") -> void:
		item = id
		branch = evolution
		ink = tint
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		var dark := Color("071c1c")
		draw_set_transform(size * 0.5, 0, Vector2.ONE * minf(size.x, size.y) / 66.0)
		draw_circle(Vector2.ZERO, 30, dark, true, -1, true)
		var border := ink
		border.a = 0.52
		draw_circle(Vector2.ZERO, 30, border, false, 1.4, true)
		if not branch.is_empty():
			var accent: Color = UPGRADE_ACCENTS[branch]
			draw_circle(Vector2.ZERO, 27, accent, false, 3.0, true)
			draw_circle(Vector2(20, -20), 9, dark, true, -1, true)
			if branch == "wide_sweep":
				draw_circle(Vector2(20, -20), 6, accent, false, 3.0, true)
			else:
				_shape([Vector2(20, -29), Vector2(27, -20), Vector2(20, -11), Vector2(13, -20)], accent)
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
var audio_settings_open := false
var audio_warning: Label
var _overlay: Control
var _results_scroll: ScrollContainer
var _share_button: Button
var _buttons: Array[Button] = []
var _focus_targets: Array[Control] = []
var _back: Callable
var _restore_focus := ""
var _profile: Dictionary
var _starters: Array
var _daily: Dictionary
var menu_backdrop := MenuBackdrop.new()
var _branch := ""
var _refresh_branch := ""
var _arena := ""
var _hunt := ""
var _goal := ""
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
var _curse: Label
var _progress: Label
var _kill_label: Label
var _ward_label: Label
var _deflect_label: Label
var _ability_label: Label
var _spell_strip: HBoxContainer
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
	_root.theme = UI.menu_theme(_text_scale)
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

	var vitals_card := _hud_card(Control.PRESET_TOP_LEFT, Vector2(18, 14))
	_vitals = _column(vitals_card, 4)
	_health_label = _label(_vitals, "", 21)
	_health = _bar(_vitals, CORAL, 9)
	_experience_label = _label(_vitals, "", 21)
	_experience = _bar(_vitals, GREEN, 6)
	_sauce_label = _label(_vitals, "", 21, SAUCE)
	_sauce_label.name = "HotSauceStatus"
	_sauce_label.hide()
	_curse = _label(_vitals, "", 16, CORAL)
	_curse.hide()

	var top := _column(_run, 5)
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.position.y = 18
	var clock_card := _panel(top, GLASS, 5)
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
	var kill_row := _row(counters, 7)
	kill_row.alignment = BoxContainer.ALIGNMENT_END
	_label(kill_row, "KOs", 18, MUTED)
	_kill_label = _label(kill_row, "0", 23, GOLD)
	_progress = _label(counters, "", 16, GOLD)
	_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_progress.hide()
	_deflect_label = _label(counters, "Deflected", 17, GOLD)
	_deflect_label.name = "ArcadeDeflect"
	_deflect_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_deflect_label.hide()

	_boss_card = _panel(top, GLASS, 5)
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
	_notice_card = _panel(_notice_center, GLASS, 6)
	_notice = _paragraph(_notice_card, "", 20, GOLD)
	_center_label(_notice)
	_notice_center.hide()

	var lower_row := _row(_lower, 10)
	_lower_left = _column(lower_row, 6)
	_lower_left.size_flags_vertical = Control.SIZE_SHRINK_END
	_powers_card = _panel(_lower_left, GLASS, 6)
	var powers := _column(_powers_card, 4)
	_ability_label = _paragraph(powers, "", 21)
	_spell_strip = _row(powers, 9)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lower_row.add_child(spacer)

	var controls_card := _panel(lower_row, GLASS, 6)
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
	var powers_width := 249 + 176 * maxf(0.0, _text_scale - 1.0)
	var powers_limit := viewport_width - controls_width - 100
	if _narrow_run_hud:
		powers_limit = minf(powers_limit, viewport_width * 0.39)
	_ability_label.custom_minimum_size.x = maxf(0.0, minf(powers_width, powers_limit))
	_vitals.custom_minimum_size.x = 140 if _narrow_run_hud else 175
	var vitals_size := _font_size(16 if _narrow_run_hud else 18)
	for label in [_health_label, _experience_label, _sauce_label]:
		label.add_theme_font_size_override("font_size", vitals_size)
	var clock_size := 26 if compact else 31
	if _narrow_run_hud:
		clock_size = 24
	_clock_label.add_theme_font_size_override("font_size", _font_size(clock_size))
	_boss_label.add_theme_font_size_override("font_size", _font_size(15 if _narrow_run_hud else 20))
	_lane_label.add_theme_font_size_override("font_size", _font_size(17 if _narrow_run_hud else 19))
	_objective.add_theme_font_size_override("font_size", _font_size(16 if _narrow_run_hud else 18))
	_ward_label.add_theme_font_size_override("font_size", _font_size(15 if _narrow_run_hud else 18))
	_ability_label.add_theme_font_size_override("font_size", _font_size(16 if compact else 18))
	_notice.add_theme_font_size_override("font_size", _font_size(16 if compact else 20))
	_controls_label.add_theme_font_size_override("font_size", _font_size(16 if compact else 19))
	_wave_label.add_theme_font_size_override("font_size", _font_size(16 if compact else 19))
	_ward_label.custom_minimum_size.x = minf(315.0, viewport_width * 0.4) if compact else 360.0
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
	_profile = profile
	_starters = offers
	_daily = daily
	# Only a purchase, stage selection or date rollover needs to reopen a branch.
	var branch := _refresh_branch
	_refresh_branch = ""
	_open_branch(branch)


func _open_branch(branch := "") -> void:
	_clear_page()
	_branch = branch
	var home := branch.is_empty()
	_back = _emit_action.bind("return_to_title", null) if home else _back_to_lobby
	_overlay = Control.new()
	_root.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_backdrop.mount(_overlay, MenuBackdrop.SURVIVAL)
	UI.backdrop_shade(_overlay, home)
	var viewport_size := get_viewport().get_visible_rect().size
	var compact := viewport_size.x < 1040 or viewport_size.y < 600
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if home else UI.panel(
		Vector2(15, 10) if compact else Vector2(26, 18)))
	_overlay.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.anchor_left = 0.055 if home or not compact else 0.025
	frame.anchor_right = 0.75 if compact else (0.49 if _text_scale > 1.15 else 0.42)
	if not home:
		frame.anchor_right = 0.975 if compact else clampf(0.055 + 710 * _text_scale / viewport_size.x, 0.56, 0.94)
	var inset := clampf((viewport_size.y - 600) * 0.5, 12, 160) if home else 38.0
	frame.offset_top = 10.0 if compact else inset
	frame.offset_bottom = -frame.offset_top
	var body := _column(frame, 6 if compact else 10)
	var message := _save_message(_profile)
	if home:
		if not compact:
			UI.rule(body, true)
		var title := _paragraph(body, "Survival Mode", 32 if compact else 56, INK, true)
		title.add_theme_font_size_override("font_size", mini(_font_size(32 if compact else 56), 62))
		_center_label(title)
		var place := _paragraph(body, "%s   ·   %s" % [
			_profile.stages[_profile.stage].name, _tickets(_profile.currency)], 19 if compact else 22, GOLD)
		_center_label(place)
	else:
		var heading := _row(body, 12)
		var title := _paragraph(heading, branch, 30 if compact else 42, GOLD, true)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if branch in ["Talents", "Starter spells"]:
			var wallet := _label(heading, _tickets(_profile.currency), 22, GOLD)
			wallet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UI.rule(body)
	if not message.is_empty():
		_paragraph(body, message, 19, CORAL).name = "ArcadeProfileNotice"
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	_results_scroll = scroll
	var list := _column(scroll, 3 if home else 9)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	match branch:
		"Stages":
			for stage: Dictionary in _profile.stages:
				_stage_entry(list, stage)
		"Talents":
			_paragraph(list, "Permanent bonuses for new runs. Daily Trials start unboosted.", 19, MUTED)
			for talent: Dictionary in _profile.talents:
				_talent_entry(list, talent)
		"Starter spells":
			_paragraph(list, "Unlock a spell to start with it.", 19, MUTED)
			for offer: Dictionary in _starters:
				_shop_item(list, offer)
		"Challenges":
			_challenges(list)
		"Companions":
			_back = _back_to_records
			_paragraph(list, "Hatch an egg, visit eight more shrines and choose one goose for the run.", 19, MUTED)
			for id: String in CompanionVisual.Power.FORMS:
				var info: Dictionary = CompanionVisual.Power.FORMS[id]
				var found: bool = id in _profile.forms
				var card := _panel(list, WELL, 9, info.color if found else EDGE)
				var row := _row(card, 12)
				var portrait := CompanionVisual.portrait(id, 92 if compact else 112)
				portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				row.add_child(portrait)
				var details := _column(row, 3)
				details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				_paragraph(details, info.name, 25, info.color, true)
				_paragraph(details, info.description, 18, INK)
				var status: String = info.bearing + " shrine · " + ("Discovered" if found else "Undiscovered")
				_paragraph(details, status, 17, GREEN if found else MUTED)
				_focusable_card(card, info.name, info.description + " " + status)
		"Records":
			_metrics(list, [["Best time", _time(_profile.best_time)], ["Most KOs", _profile.best_kills], ["Runs", _profile.runs]])
			var record: Dictionary = _profile.last_seed_record
			if not record.is_empty():
				_button(list, "Run history", "run_history")
				if Profile.can_retry(record.setup):
					_button(list, "Retry last seed · %08X" % int(record.setup.seed), "retry_seed")
			_button(list, "Medals", "medals")
			var birds := _button(list, "Companions · %d/4" % _profile.forms.size(), "")
			birds.set_meta("focus_id", "Companions")
			birds.pressed.connect(_open_branch.bind("Companions"))
			_button(list, "Enter setup code", "enter_setup_code")
		_:
			var launch := _button(list, "Start run", "start")
			launch.accessibility_description = "%s. %s. Spells fire automatically." % [
				_profile.stages[_profile.stage].name, Rewards.display_name(_profile.starter)]
			for page in ["Stages", "Talents", "Starter spells", "Challenges", "Records"]:
				if page == "Challenges":
					UI.rule(list)
				var option := _button(list, page, "")
				option.set_meta("focus_id", page)
				option.pressed.connect(_open_branch.bind(page))
			_button(list, "Back to title", "return_to_title")
			for button in _buttons:
				button.add_theme_font_size_override("font_size", _font_size(22 if compact else 26))
				UI.option(button, true)
			if not compact:
				_paragraph(body, "Starter · %s" % Rewards.display_name(_profile.starter), 20, MUTED)
			_paragraph(body, _profile.next_goal, 18 if compact else 21, GOLD).name = "ArcadeNextGoal"
	if not home:
		var back := _button(body, "Back to records" if branch == "Companions" else "Back to lobby", "")
		back.pressed.connect(_back)
	_ordered_rows.assign(_focus_targets)
	_focus_first()


func _back_to_records() -> void:
	_restore_focus = "Companions"
	_open_branch("Records")


func _back_to_lobby() -> void:
	_restore_focus = _branch
	_open_branch()


func _stage_entry(parent: Control, stage: Dictionary) -> void:
	var card := _panel(parent, WELL, 11)
	var row := _row(card, 13)
	var details := _column(row, 2)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := "%d   %s" % [stage.id + 1, stage.name]
	_paragraph(details, title, 26, GOLD if stage.selected else INK, true)
	var hint: String = stage.description if stage.unlocked else stage.requirement
	if stage.completed:
		hint = "Cleared   ·   " + hint
	if not stage.secret.is_empty():
		hint += "   ·   Secret found · " + stage.secret
	elif stage.unlocked:
		hint += "   ·   Secret undiscovered"
	_paragraph(details, hint, 18, MUTED)
	var target: Control
	if not stage.unlocked or stage.selected:
		var state := "Selected" if stage.selected else "Locked"
		_label(row, state, 19, GREEN if stage.selected else MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_focusable_card(card, "%s, %s" % [stage.name, state], hint)
		target = card
	else:
		target = _button(row, "Select", "select_stage", stage.id)
		target.accessibility_name = "Select %s" % stage.name
		target.accessibility_description = hint
		target.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	target.set_meta("focus_id", str(stage.id))


func _talent_entry(parent: Control, talent: Dictionary) -> void:
	var card := _panel(parent, WELL, 12)
	var row := _row(card, 14)
	var mark := UpgradeMark.new()
	mark.custom_minimum_size = Vector2.ONE * 54.0
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var symbol: String = {"heart": "seconds", "might": "thunder", "reach": "magnet"}[talent.id]
	mark.set_mark(symbol, UPGRADE_ACCENTS[symbol])
	row.add_child(mark)
	var details := _column(row, 2)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := "%s  ·  %d/%d" % [talent.name, talent.rank, talent.max_rank]
	_paragraph(details, title, 25, INK, true)
	_paragraph(details, talent.description, 19, MUTED)
	var price := _tickets(talent.cost)
	var target: Control
	if talent.available:
		target = _button(row, price, "buy_talent", talent.id)
		target.accessibility_name = "Buy %s for %s" % [title, price]
		target.accessibility_description = talent.description
		target.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		var state := "Max rank" if talent.rank == talent.max_rank else price
		_label(row, state, 19, MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_focusable_card(card, "%s, %s" % [title, state], talent.description)
		target = card
	target.set_meta("focus_id", talent.id)


func _challenges(list: Control) -> void:
	_button(list, "Crossfire challenge", "start_challenge")
	_paragraph(list, Profile.preset_help(Profile.CROSSFIRE), 19, MUTED)
	if Profile.can_retry(_daily) and _daily.challenge == Profile.DAILY:
		var entry := _column(list, 4)
		var notice := str(_profile.get("daily_notice", ""))
		if not notice.is_empty():
			_paragraph(entry, notice, 18, GOLD).name = "ArcadeDailyNotice"
			_restore_focus = "daily"
		var daily_button := _button(entry, "Daily Trial", "start_daily", _daily)
		daily_button.set_meta("focus_id", "daily")
		var briefing := "%s UTC · %s · %s · No talents" % [_daily.day, Profile.Progression.STAGES[_daily.stage].name,
			Rewards.display_name(_daily.starter)]
		_paragraph(entry, briefing, 18, MUTED).name = "ArcadeDailySetup"
		daily_button.accessibility_description = (notice + " " + briefing).strip_edges()
		daily_button.focus_entered.connect(_reveal_entry.bind(_results_scroll, entry, daily_button))
	_button(list, "Three-spell challenge", "start_specialist")
	_paragraph(list, Profile.preset_help(Profile.SPECIALIST), 19, MUTED)
	_button(list, "Relaxed", "start_relaxed")
	_paragraph(list, Profile.preset_help(Profile.RELAXED), 19, MUTED)


func _reveal_entry(scroll: ScrollContainer, entry: Control, focused: Control) -> void:
	# Container size and scroll limits settle after the new page has taken focus.
	for layout in 2:
		await get_tree().process_frame
		if scroll != _results_scroll or not is_instance_valid(focused) or not focused.has_focus():
			return
		scroll.ensure_control_visible(entry if entry.size.y <= scroll.size.y else focused)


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
		if Profile.can_retry(setup):
			_paragraph(details, Profile.Progression.STAGES[setup.stage].name, 19, MUTED)
			var bonuses := Profile.Progression.talent_summary(setup.talents)
			if not bonuses.is_empty():
				_paragraph(details, bonuses, 18, GREEN)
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
	_paragraph(shell, Profile.Progression.STAGES[setup.stage].name, 22, GOLD)
	_paragraph(shell, "Starter · %s" % Rewards.display_name(setup.starter), 22, GOLD)
	var bonuses := Profile.Progression.talent_summary(setup.talents)
	_paragraph(shell, bonuses if not bonuses.is_empty() else "No talents", 19, GREEN)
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
	var card := _panel(parent, WELL, 12)
	var entry := _row(card, 12)
	var mark := UpgradeMark.new()
	mark.custom_minimum_size = Vector2.ONE * 54.0
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.set_mark(id, UPGRADE_ACCENTS[id])
	entry.add_child(mark)
	var details := _column(entry, 1)
	details.custom_minimum_size.x = 223
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paragraph(details, weapon_name, 24, GOLD if equipped else INK, true)
	_paragraph(details, description, 17, MUTED)
	var price_text := _tickets(price)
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
	_branch = ""
	_clear_page()
	_run.show()

func set_spells(ranks: Dictionary, evolved: Dictionary) -> void:
	# Rebuild only on a draft or a new run. Icons match the chooser and starter shop.
	for child in _spell_strip.get_children():
		_spell_strip.remove_child(child)
		child.queue_free()
	for id: String in Rewards.WEAPONS:
		if id not in ranks:
			continue
		var slot := _row(_spell_strip, 3)
		var mark := UpgradeMark.new()
		mark.custom_minimum_size = Vector2.ONE * 34
		var branch: String = evolved.get(id, "")
		mark.set_mark(id, UPGRADE_ACCENTS[id], branch)
		slot.add_child(mark)
		var title := Rewards.evolution_name(id, branch)
		slot.accessibility_name = "%s, rank %d" % [title, int(ranks[id])]
		_label(slot, str(ranks[id]), 18, INK).size_flags_vertical = Control.SIZE_SHRINK_CENTER


func update_run(data: Dictionary) -> void:
	var hp := float(data.get("health", 0))
	var max_hp := float(data.get("max_health", 1))
	_health_label.text = "HP %d/%d" % [ceili(hp), ceili(max_hp)]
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
	_curse.text = str(data.get("curse", ""))
	_curse.visible = not _curse.text.is_empty()
	var elapsed := float(data.get("elapsed", 0))
	_clock_label.text = _time(elapsed)
	_arena = str(data.get("arena", ""))
	_hunt = str(data.get("hunt", ""))
	_goal = str(data.get("goal", ""))
	_controls_label.visible = elapsed < (5.0 if _narrow_run_hud else 10.0)
	_wave_label.text = "Wave %d" % int(data.get("wave", 1))
	_lane_label.text = str(data.get("lane_prompt", ""))
	_lane_label.visible = not _lane_label.text.is_empty()
	_objective.text = str(data.get("objective", ""))
	_objective.visible = not _objective.text.is_empty()
	_ward_label.text = str(data.get("ward", ""))
	_ward_label.visible = not _ward_label.text.is_empty()
	_deflect_label.visible = bool(data.get("deflect", false))
	_kill_label.text = str(int(data.get("kills", 0)))
	_progress.text = str(data.get("progress", ""))
	if _narrow_run_hud:
		_progress.text = _progress.text.trim_suffix(" shrines")
	_progress.visible = not _progress.text.is_empty()
	var boss_max := float(data.get("boss_max_health", 0))
	_boss_card.visible = boss_max > 0
	if _boss_card.visible:
		_boss.value = float(data.get("boss_health", 0)) / boss_max
		var count := int(data.get("boss_count", 1))
		_boss_label.text = str(data.get("boss_name", "Crowned goose")) if count == 1 else "%d Crowns · combined health" % count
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
	_spell_strip.visible = not _narrow_run_hud and abilities.size() > 1 and _spell_strip.get_child_count() == abilities.size()
	_ability_label.visible = not _spell_strip.visible
	if abilities.size() > 1:
		_ability_label.text = "%d spells · See Pause" % abilities.size()
	else:
		_ability_label.text = "  ·  ".join(abilities)
	_powers_card.visible = not abilities.is_empty() and not (_narrow_run_hud and not notice.is_empty())
	_dash.value = float(data.get("dash", 1.0))

func update_controls(movement: String, dash: String, pause: String) -> void:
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
	var shade := ColorRect.new()
	shade.color = Color("041413d9")
	_overlay = shade
	_overlay.name = "ArcadeUpgradePicker"
	_root.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var viewport_size := get_viewport().get_visible_rect().size
	var evolution_offer: bool = not offers.is_empty() and offers[0].has("evolves")
	var compact := viewport_size.x < 1040.0 or viewport_size.y < 620.0 * _text_scale
	var padding := MarginContainer.new()
	padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padding.add_theme_constant_override("margin_left", 24 if compact else 46)
	padding.add_theme_constant_override("margin_right", 24 if compact else 46)
	padding.add_theme_constant_override("margin_top", 18 if compact else 29)
	padding.add_theme_constant_override("margin_bottom", 18 if compact else 28)
	_overlay.add_child(padding)
	padding.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var screen := _column(padding, 10 if compact else 16)
	var title := "Choose an evolution" if evolution_offer else "Choose an upgrade"
	_label(screen, "Banish one upgrade" if banishing else title, 32 if compact else 51, INK, true)
	if not compact:
		UI.rule(screen)
	# Scroll only the choices. Changing focus must never move the comparison,
	# pairing, or curse warning off screen.
	var layout := _row(screen, 14 if compact else 22)
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_upgrade_scroll = ScrollContainer.new()
	_upgrade_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_upgrade_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_upgrade_scroll.follow_focus = true
	layout.add_child(_upgrade_scroll)
	_results_scroll = _upgrade_scroll
	var choices := _column(_upgrade_scroll, 12)
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not compact:
		choices.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var detail_card := _panel(layout, CARD, 12 if compact else 22, EDGE)
	detail_card.custom_minimum_size.x = minf(540.0, viewport_size.x * 0.51) if compact else 500.0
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
	rule.color = UI.BRASS
	rule.custom_minimum_size = Vector2(54, 1)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_child(rule)
	# On a short display the focused button already carries the name and rank.
	# Keep the full comparison in view without requiring a pointer to scroll.
	rank_label.visible = not compact
	name_label.visible = not compact
	rule.visible = not compact
	var detail_size := 16 if viewport_size.x < 820 else 19
	var description := _paragraph(detail, "", detail_size if compact else 26, MUTED)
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
	button.custom_minimum_size.y = 82 if compact else 111
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var normal := _style(WELL, Color("4a6358"), 0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("pressed", _style(Color("605138"), accent, 0))
	var focus := _style(Color("385044"), GOLD, 0)
	focus.set_border_width_all(2)
	focus.border_width_left = 7
	button.add_theme_stylebox_override("focus", focus)

	var inset := MarginContainer.new()
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inset.add_theme_constant_override("margin_left", 12 if compact else 22)
	inset.add_theme_constant_override("margin_top", 6)
	inset.add_theme_constant_override("margin_bottom", 6)
	inset.minimum_size_changed.connect(func(): button.custom_minimum_size.y = maxf(82 if compact else 111, inset.get_combined_minimum_size().y))
	inset.add_theme_constant_override("margin_right", 16)
	button.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var entry := _row(inset, 9 if compact else 16)
	var mark := UpgradeMark.new()
	mark.custom_minimum_size = Vector2.ONE * (51.0 if compact else 66.0)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var spell: String = offer.get("evolves", id)
	mark.set_mark(spell, UPGRADE_ACCENTS.get(spell, accent), id if offer.has("evolves") else "")
	entry.add_child(mark)
	var text := _column(entry, 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_paragraph(text, title, 22 if compact else 32, INK, true)
	_paragraph(text, rank, 17 if compact else 21, accent)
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
	var spell: String = offer.get("evolves", id)
	mark.set_mark(spell, UPGRADE_ACCENTS.get(spell, accent), id if offer.has("evolves") else "")
	title.text = str(offer.name)
	rank.text = _upgrade_rank(offer)
	rank.add_theme_color_override("font_color", accent)
	description.text = str(offer.description)

func show_pause(build: Array[Dictionary] = [], sauce_seconds: int = 0, tickets: int = 0, message: String = "", events := "") -> void:
	var width := 426 if build.is_empty() else 840
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	var shell := _page(width, _emit_action.bind("resume", null), actions)
	_heading(shell, "Paused", message, true)
	var payout := "%s to bank" % _tickets(tickets)
	_center_label(_paragraph(shell, payout if _arena.is_empty() else "%s   ·   %s" % [_arena, payout], 22, GOLD))
	if not _goal.is_empty():
		_center_label(_paragraph(shell, _goal, 19, MUTED))
	if not events.is_empty():
		_center_label(_paragraph(shell, events, 19, GOLD))
	if not _hunt.is_empty():
		_center_label(_paragraph(shell, _hunt, 20, GREEN))
	if not build.is_empty():
		_build_columns(shell, build)
	if sauce_seconds > 0:
		_center_label(_label(shell, "Hot Sauce · %d s remaining" % sauce_seconds, 22, SAUCE))
	_button(actions, "Resume run", "resume", null, true)
	var back := show_pause.bind(build, sauce_seconds, tickets, message, events)
	var audio := _button(actions, "Audio settings", "audio_settings", back)
	audio.set_meta("focus_id", "audio_settings")
	var end_button := _button(actions, "End run", "")
	end_button.pressed.connect(_confirm_end_run.bind(back, tickets))
	_focus_first()


func show_audio_settings(settings: Dictionary, save: Callable, stage: Node, back: Callable) -> void:
	var leave := func():
		_restore_focus = "audio_settings"
		back.call()
	var shell := _page(840, leave)
	_heading(shell, "Audio settings", "", true)
	audio_settings_open = true
	audio_warning = AudioSettings.save_warning(shell)
	AudioSettings.build(shell, settings, save, _audio_button, stage)
	_audio_button(shell, "Back to pause", leave)
	_focus_first()


func _audio_button(parent: Control, title: String, callback: Callable) -> Button:
	var button := _button(parent, title, "")
	button.pressed.connect(callback)
	return button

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
	var payout := "Bank %s and end the run." % _tickets(tickets) if tickets > 0 else "No tickets earned yet."
	var label := _paragraph(shell, payout, 22, GOLD)
	label.name = "EndRunPayout"
	_center_label(label)
	_button(shell, "Keep fighting", "resume", null, true)
	_button(shell, "End run", "end_run")
	_focus_first()

func show_cashout(tickets: int, bounty: String = "") -> void:
	var shell := _page(534, _emit_action.bind("continue_run", null))
	_heading(shell, "The champion is toast", "Bank %s now or keep fighting. You keep your tickets even in defeat." % _tickets(tickets))
	if not bounty.is_empty():
		_center_label(_paragraph(shell, bounty, 21, GOLD))
	_button(shell, "Keep fighting", "continue_run", null, true)
	_button(shell, "Cash out", "end_run")
	_focus_first()

func show_event(offer: Dictionary) -> void:
	var shell := _page(610, _emit_action.bind("event_decline", null))
	var compact := get_viewport().get_visible_rect().size.y < 520
	_heading(shell, offer.title, "", true)
	if not offer.name.is_empty():
		_center_label(_paragraph(shell, offer.name, 20 if compact else 25, INK, true))
	if not offer.gain.is_empty():
		_center_label(_paragraph(shell, offer.gain, 18 if compact else 22, GREEN))
	_center_label(_paragraph(shell, offer.risk, 18 if compact else 21, CORAL))
	var buttons := _row(shell, 12)
	var leave := _button(buttons, "Walk away", "event_decline")
	leave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not offer.accept.is_empty():
		var take := _button(buttons, offer.accept, "event_accept", null, true)
		take.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		take.accessibility_description = offer.gain + " " + offer.risk
	_focus_first()


func show_cache_choice(drafts: int, healing: int) -> void:
	var shell := _page(550)
	_heading(shell, "Champion cache", "Tickets collected")
	var draft := "Take a bonus upgrade" if drafts == 1 else "Take %d bonus upgrades" % drafts
	_button(shell, draft, "cache_draft", null, true)
	if healing > 0:
		_button(shell, "Field meal · Restore %d HP" % healing, "cache_meal")
	_focus_first()

func show_results(data: Dictionary) -> void:
	_run.hide()
	var pending_save := bool(data.get("pending", false))
	var back := _confirm_discard_rewards.bind(data) if pending_save else _emit_action.bind("lobby", null)
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	var shell := _page(740, back, actions)
	var reason := str(data.get("reason", "Run complete"))
	var arena := str(data.get("arena", ""))
	var seed := str(data.get("seed", ""))
	var setup: Dictionary = data.get("setup", {})
	var mode := Profile.setup_label(setup)
	var next_stage := int(data.get("next_stage", -1))
	_heading(shell, reason, "", true)
	var tickets := int(data.get("currency", 0))
	var ticket_text := "+%s   ·   %d in your pocket" % [_tickets(int(data.get("earned", 0))), tickets]
	if pending_save:
		ticket_text = "Run tickets pending   ·   %d in your pocket" % tickets
	_center_label(_paragraph(shell, ticket_text, 26, GOLD))
	if not pending_save:
		for unlock: String in data.get("unlocks", []):
			_center_label(_paragraph(shell, unlock, 24, GREEN, true))
		var goal := str(data.get("next_goal", ""))
		if next_stage >= 0:
			goal = Profile.Progression.stage_goal(next_stage)
		if not goal.is_empty():
			_center_label(_paragraph(shell, goal, 20, MUTED))
	var secret := str(data.get("secret", ""))
	if not secret.is_empty():
		_center_label(_paragraph(shell, "Secret found · %s" % secret, 21, GOLD))
	var final_hit := str(data.get("final_hit", "")).strip_edges()
	if not final_hit.is_empty():
		var hit := _paragraph(shell, final_hit, 21, CORAL)
		hit.name = "FinalHit"
		_center_label(hit)
	if bool(data.get("milestone", false)):
		var milestone := _label(shell, str(data.get("boss_name", "Crowned goose")) + " defeated", 21, GREEN)
		milestone.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not pending_save:
		for medal: Dictionary in data.get("medals", []):
			_center_label(_paragraph(shell, "Medal earned · %s" % medal.name, 21, GOLD))
	_metrics(shell, [["Survived", _time(float(data.get("elapsed", 0)))],
		["KOs", int(data.get("kills", 0))], ["Level", int(data.get("level", 1))],
		["Shrines", int(data.get("sites", 0))]])
	var location := " · ".join([arena, mode, seed].filter(func(part: String) -> bool: return not part.is_empty()))
	_center_label(_paragraph(shell, location, 18, MUTED))
	var record: Dictionary = data.get("seed_record", {})
	if not record.is_empty() and int(record.get("runs", 0)) > 1:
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
	var ticket_breakdown: Dictionary = data.get("ticket_breakdown", {})
	_show_ticket_breakdown(shell, ticket_breakdown)
	if not str(data.get("events", "")).is_empty():
		_center_label(_paragraph(shell, data.events, 19, GOLD))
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
	if next_stage >= 0:
		var play := "Play " + str(Profile.Progression.STAGES[next_stage].name)
		_button(run_actions, play, "next_stage", next_stage, true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		_button(run_actions, str(data.get("new_run_label", "New run")), "retry", null, true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if Profile.can_retry(setup):
		_button(run_actions, "Retry seed", "retry_seed").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var exit_actions := _row(actions, 10)
	_button(exit_actions, "Back to lobby", "lobby").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(exit_actions, "Quit game", "quit").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if Profile.can_retry(setup):
		_share_button = _setup_copy_button(shell, setup, "Copy setup code")
		_share_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_focus_first()

func _show_ticket_breakdown(shell: Control, values: Dictionary) -> void:
	var parts: Array[String] = []
	for item: Array in [["time", "Survival"], ["kills", "KOs"], ["champions", "Champions"],
			["pickups", "Pickups, caches and ward"], ["milestones", "Time milestones"], ["curse", "Triple or Trouble"], ["bonus", "Overtime bounty"]]:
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
	_heading(shell, "Discard unsaved rewards?", "This run’s tickets, records, medals and unlocks will be lost.")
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
				UI.activate(button)
		"up", "down", "left", "right":
			_move_focus(DIRECTIONS[direction.trim_prefix("ui_")])

func _move_focus(heading: Vector2) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var focused_index := _focus_targets.find(focused)
	if focused_index < 0:
		_focus_first()
		return
	if heading.x != 0.0 and AudioSettings.adjust(focused, roundi(heading.x)): return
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
		if control == focused or control == _share_button:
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
	elif heading.y < 0 and is_instance_valid(_share_button) and focused != _share_button:
		# The copy action follows the recap and can be below the scroll viewport.
		_share_button.grab_focus()
	elif is_instance_valid(_results_scroll) and heading.y != 0.0:
		_results_scroll.scroll_vertical += roundi(heading.y * _results_scroll.size.y * 0.75)

func _focus_first() -> void:
	if _focus_targets.is_empty():
		return
	var target := _focus_targets[0]
	if not _restore_focus.is_empty():
		for control in _focus_targets:
			if control.get_meta("focus_id", "") == _restore_focus:
				target = control
				break
	_restore_focus = ""
	target.grab_focus()
	if is_instance_valid(_results_scroll) and _results_scroll.is_ancestor_of(target):
		_reveal_entry(_results_scroll, target, target)

func _emit_action(action: String, payload: Variant) -> void:
	if action in ["equip", "buy", "select_stage", "buy_talent"]:
		_restore_focus = str(payload)
		_refresh_branch = _branch
	elif action == "start_daily" and payload != Profile.daily_setup():
		_refresh_branch = "Challenges"
	elif action in ["history_back", "lobby_back"]:
		_restore_focus = "Records"
	action_requested.emit(action, payload)

func _page(width: float, back: Callable = Callable(), results_actions: VBoxContainer = null) -> VBoxContainer:
	_clear_page()
	_back = back
	var backdrop := ColorRect.new()
	backdrop.color = Color("051415ad")
	_overlay = backdrop
	_root.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not _run.visible and _branch == "Records":
		menu_backdrop.mount(_overlay, MenuBackdrop.SURVIVAL)
		UI.backdrop_shade(_overlay, false)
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
	var surface := _panel(centre, CARD, 14 if get_viewport().get_visible_rect().size.y < 560 else 24, EDGE)
	surface.custom_minimum_size.x = card_width
	return _column(surface, 10)

func _clear_page() -> void:
	audio_settings_open = false
	audio_warning = null
	if is_instance_valid(_overlay):
		_root.remove_child(_overlay)
		_overlay.queue_free()
	_overlay = null
	_results_scroll = null
	_share_button = null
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
		var card := _panel(row, WELL, 7)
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
	var panel := _panel(_run, GLASS, 6)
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
		button.add_theme_stylebox_override("normal", _style(Color("385044"), UI.BRASS, 8))
		button.add_theme_stylebox_override("hover", _style(Color("465e4d"), GOLD, 8))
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
	bar.add_theme_stylebox_override("background", _style(Color("314440"), Color.TRANSPARENT, 0, 3))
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

func _tickets(count: int) -> String:
	return "1 ticket" if count == 1 else "%d tickets" % count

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

func _style(background: Color, border: Color, padding: int, radius: int = 4) -> StyleBoxFlat:
	var style := UI.surface(background, border, Vector2.ONE * padding)
	style.set_corner_radius_all(radius)
	return style
