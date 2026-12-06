extends CanvasLayer

signal action_requested(action: String, payload: Variant)

const BODY_FONT = preload("res://assets/fonts/Barlow-Regular.ttf")
const TITLE_FONT = preload("res://assets/fonts/CrimsonText-Regular.ttf")
const INK := Color("fff3da")
const MUTED := Color("c4bbba")
const GOLD := Color("ffd081")
const GREEN := Color("a6e2ae")
const CORAL := Color("ff877b")
const EDGE := Color("5d5062")
const CARD := Color("211c29f7")
const WELL := Color("332b3e")
const DIRECTIONS := {"up": Vector2.UP, "down": Vector2.DOWN,
	"left": Vector2.LEFT, "right": Vector2.RIGHT}

var _text_scale := 1.0
var _root: Control
var _run: Control
var _overlay: Control
var _buttons: Array[Button] = []
var _focus_targets: Array[Control] = []
var _back: Callable
var _restore_focus := ""
var _pause_button: Button
var _controls_label: Label
var _health: ProgressBar
var _experience: ProgressBar
var _dash: ProgressBar
var _boss: ProgressBar
var _boss_card: PanelContainer
var _boss_label: Label
var _powers_card: PanelContainer
var _health_label: Label
var _experience_label: Label
var _clock_label: Label
var _wave_label: Label
var _kill_label: Label
var _ability_label: Label
var _notice: Label
var _notice_card: PanelContainer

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
	_run.hide()

func _build_run_hud() -> void:
	_run = Control.new()
	_run.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_run)
	_run.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vitals_card := _hud_card(Control.PRESET_TOP_LEFT, Vector2(22, 18))
	var vitals := _column(vitals_card, 4)
	vitals.custom_minimum_size.x = 210
	_health_label = _label(vitals, "", 17)
	_health = _bar(vitals, CORAL, 10)
	_experience_label = _label(vitals, "", 17)
	_experience = _bar(vitals, GREEN, 7)

	var clock := _centered_box(_hud_card(Control.PRESET_CENTER_TOP, Vector2(0, 18)))
	_clock_label = _label(clock, "00:00", 31, INK, true)
	_wave_label = _label(clock, "", 16, GOLD)

	var kill_row := _row(_hud_card(Control.PRESET_TOP_RIGHT, Vector2(-22, 18)), 10)
	_label(kill_row, "KOs", 17, MUTED)
	_kill_label = _label(kill_row, "0", 24, GOLD)

	_boss_card = _hud_card(Control.PRESET_CENTER_TOP, Vector2(0, 111 + 28 * maxf(0, _text_scale - 1)))
	var boss_contents := _centered_box(_boss_card)
	boss_contents.custom_minimum_size.x = 290
	_boss_label = _label(boss_contents, "Crowned goose", 17, CORAL)
	_boss = _bar(boss_contents, CORAL, 8)
	_boss_card.hide()

	_notice_card = _hud_card(Control.PRESET_CENTER_BOTTOM, Vector2(0, -89))
	_notice = _label(_notice_card, "", 21, GOLD)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.custom_minimum_size.x = 420
	_notice_card.hide()

	_powers_card = _hud_card(Control.PRESET_BOTTOM_LEFT, Vector2(22, -18))
	var powers := _column(_powers_card, 4)
	_ability_label = _label(powers, "", 18)
	_ability_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ability_label.custom_minimum_size.x = 315

	var controls := _column(_hud_card(Control.PRESET_BOTTOM_RIGHT, Vector2(-22, -18)), 5)
	_controls_label = _label(controls, "", 17, MUTED)
	_controls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_controls_label.hide()
	var actions := _row(controls, 12)
	actions.alignment = BoxContainer.ALIGNMENT_END
	var dash_contents := _column(actions, 3)
	dash_contents.custom_minimum_size.x = 72
	dash_contents.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_label(dash_contents, "Dash", 16, MUTED)
	_dash = _bar(dash_contents, GOLD, 6)
	_pause_button = _button(actions, "Pause", "pause", null, false, false)
	_pause_button.focus_mode = Control.FOCUS_NONE

func show_lobby(profile: Dictionary, offers: Array) -> void:
	_run.hide()
	var shell := _page(1060, _emit_action.bind("return_to_title", null))
	var layout := _row(shell, 31)
	var hero := _column(layout, 11)
	hero.custom_minimum_size.x = 432
	hero.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_label(hero, "Embervale Arcade", 21, GOLD)
	_paragraph(hero, "Horde Happy Hour", 56, INK, true)
	_paragraph(hero, "Weapons fire on their own. Dodge mobs and collect XP crystals.", 25)
	_paragraph(hero, "End a run from Pause and keep your tickets. Defeat the five-minute champion for a bonus cache.", 22, MUTED)
	_button(hero, "Start run", "start", null, true)
	_button(hero, "Back to title", "return_to_title")

	var counter_card := _panel(layout, WELL, 17)
	counter_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var counter := _column(counter_card, 10)
	var record_header := _row(counter, 12)
	var heading := _label(record_header, "Arcade records", 27, INK, true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(record_header, "%s tickets" % int(profile.get("currency", 0)), 22, GOLD)
	_metrics(counter, [["Best time", _time(float(profile.get("best_time", 0)))],
		["Most KOs", int(profile.get("best_kills", 0))], ["Runs", int(profile.get("runs", 0))]])
	_spacer(counter, 5)
	_label(counter, "Starter weapons", 25, INK, true)
	_paragraph(counter, "Trade tickets for a different weapon to start with.", 18, MUTED)
	var message := _save_message(profile)
	if not message.is_empty():
		_paragraph(counter, message, 18, CORAL)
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
		card.accessibility_name = "%s, %s" % [weapon_name, status]
		card.accessibility_description = description
		card.set_meta("focus_id", id)
		card.focus_mode = Control.FOCUS_ALL
		var focus := _style(CARD, GOLD, 10)
		focus.set_border_width_all(2)
		card.focus_entered.connect(card.add_theme_stylebox_override.bind("panel", focus))
		card.focus_exited.connect(card.add_theme_stylebox_override.bind("panel", _style(CARD, Color.TRANSPARENT, 10)))
		_focus_targets.append(card)
		return
	var button := _button(entry, "Equip" if owned else price_text, "equip" if owned else "buy", id)
	button.accessibility_name = "Equip %s" % weapon_name if owned else "Buy %s for %s" % [weapon_name, price_text]
	button.accessibility_description = description
	button.set_meta("focus_id", id)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER

func show_run() -> void:
	_clear_page()
	_run.show()

func update_run(data: Dictionary) -> void:
	var hp := float(data.get("health", 0))
	var max_hp := float(data.get("max_health", 1))
	_health_label.text = "%d / %d health" % [ceili(hp), ceili(max_hp)]
	_health.value = hp / maxf(1, max_hp)
	var level := int(data.get("level", 1))
	var xp := int(data.get("xp", 0))
	var xp_goal := int(data.get("xp_goal", 1))
	_experience_label.text = "Level %d  ·  %d / %d XP" % [level, xp, xp_goal]
	_experience.value = float(xp) / maxi(1, xp_goal)
	var elapsed := float(data.get("elapsed", 0))
	_clock_label.text = _time(elapsed)
	_wave_label.text = str(data.arena) if elapsed < 2.6 else "Wave %d" % int(data.get("wave", 1))
	_kill_label.text = str(int(data.get("kills", 0)))
	var boss_max := float(data.get("boss_max_health", 0))
	_boss_card.visible = boss_max > 0
	if _boss_card.visible:
		_boss.value = float(data.get("boss_health", 0)) / boss_max
		var count := int(data.get("boss_count", 1))
		_boss_label.text = "Crowned goose" if count == 1 else "%d crowned geese · combined health" % count
	var notice := str(data.get("notice", ""))
	_notice_card.visible = not notice.is_empty()
	_notice.text = notice
	var abilities: Array = data.get("abilities", [])
	_ability_label.text = "  ·  ".join(abilities)
	_powers_card.visible = not abilities.is_empty()
	_dash.value = float(data.get("dash", 1.0))
	var controls := str(data.get("controls", "")).split("  ·  ", false)
	_controls_label.visible = controls.size() > 1
	_pause_button.text = "Pause" if controls.is_empty() else controls[-1]
	if _controls_label.visible:
		_controls_label.text = "  ·  ".join(controls.slice(0, -1))

func show_upgrades(offers: Array) -> void:
	var shell := _page(980)
	_heading(shell, "Choose an upgrade")
	var choices := _row(shell, 12)
	for offer: Dictionary in offers:
		var button := _button(choices, "", "upgrade", str(offer.id))
		button.custom_minimum_size = Vector2(306, 218)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var padding := MarginContainer.new()
		padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for edge in ["left", "top", "right", "bottom"]:
			padding.add_theme_constant_override("margin_" + edge, 15)
		button.add_child(padding)
		padding.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var card := _column(padding, 9)
		var rank := int(offer.get("rank", 1))
		var gain := int(offer.get("gain", 1))
		var rank_text := "New upgrade" if rank <= 1 else "Rank %d" % rank
		if gain > 1:
			rank_text = "+%d ranks  ·  Rank %d" % [gain, rank]
		button.accessibility_name = "%s, %s" % [offer.name, rank_text]
		button.accessibility_description = str(offer.description)
		_paragraph(card, rank_text, 17, GOLD)
		_paragraph(card, str(offer.name), 30, INK, true)
		_paragraph(card, str(offer.description), 21, MUTED)
		padding.minimum_size_changed.connect(_fit_upgrade_card.bind(button, padding))
	_focus_first()

func _fit_upgrade_card(button: Button, contents: Control) -> void:
	button.custom_minimum_size.y = maxf(218.0, contents.get_combined_minimum_size().y)

func show_pause() -> void:
	var shell := _page(426, _emit_action.bind("resume", null))
	_heading(shell, "Paused")
	_button(shell, "Resume run", "resume", null, true)
	var end_button := _button(shell, "End run", "")
	end_button.pressed.connect(_confirm_end_run)
	_focus_first()

func _confirm_end_run() -> void:
	var shell := _page(426, show_pause)
	_heading(shell, "End this run?", "You’ll keep the tickets you earned.")
	_button(shell, "Keep fighting", "resume", null, true)
	_button(shell, "End run", "end_run")
	_focus_first()

func show_cashout(tickets: int) -> void:
	var shell := _page(534, _emit_action.bind("continue_run", null))
	_heading(shell, "The champion is toast", "Bank %d tickets now or stay and earn more. You keep your tickets if the horde gets you." % tickets)
	_button(shell, "Keep fighting", "continue_run", null, true)
	_button(shell, "Cash out", "end_run")
	_focus_first()

func show_results(data: Dictionary) -> void:
	_run.hide()
	var pending_save := bool(data.get("pending", false))
	var back := _confirm_discard_rewards.bind(data) if pending_save else _emit_action.bind("lobby", null)
	var shell := _page(620, back)
	var reason := str(data.get("reason", "Run complete"))
	var arena := str(data.get("arena", ""))
	var seed := str(data.get("seed", ""))
	var location := arena if seed.is_empty() else "%s  ·  %s" % [arena, seed]
	_heading(shell, reason, location)
	if bool(data.get("milestone", false)):
		var milestone := _label(shell, "Crowned goose defeated", 21, GREEN)
		milestone.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_metrics(shell, [["Survived", _time(float(data.get("elapsed", 0)))],
		["KOs", int(data.get("kills", 0))], ["Level", int(data.get("level", 1))]])
	var tickets := int(data.get("currency", 0))
	var ticket_text := "+%d tickets   ·   %d in your pocket" % [int(data.get("earned", 0)), tickets]
	if pending_save:
		ticket_text = "Run tickets pending   ·   %d in your pocket" % tickets
	var ticket_label := _label(shell, ticket_text, 25, GOLD)
	ticket_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var best := _label(shell, "Best time %s   ·   Most KOs %d" % [_time(float(data.get("best_time", 0))),
		int(data.get("best_kills", 0))], 19, MUTED)
	best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var message := _save_message(data)
	if not message.is_empty():
		var error_label := _paragraph(shell, message, 19, CORAL)
		error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if pending_save:
		_button(shell, "Retry saving rewards", "save_rewards", null, true)
		var discard := _button(shell, "Discard unsaved rewards", "")
		discard.pressed.connect(_confirm_discard_rewards.bind(data))
		_focus_first()
		return
	_spacer(shell, 7)
	var actions := _row(shell, 10)
	for action in [["Retry", "retry"], ["Arcade lobby", "lobby"], ["Quit game", "quit"]]:
		var button := _button(actions, action[0], action[1], null, action[1] == "retry")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_focus_first()

func _confirm_discard_rewards(data: Dictionary) -> void:
	var keep := show_results.bind(data)
	var shell := _page(550, keep)
	_heading(shell, "Discard unsaved rewards?", "This run’s tickets and records will be lost.")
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
	if focused not in _focus_targets:
		_focus_first()
		return
	var origin := focused.get_global_rect().get_center()
	var closest: Control
	var best_score := INF
	for control in _focus_targets:
		if control == focused:
			continue
		if heading.y != 0.0 and control.has_meta("focus_id") != focused.has_meta("focus_id"):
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

func _page(width: float, back: Callable = Callable()) -> VBoxContainer:
	_clear_page()
	_back = back
	var backdrop := ColorRect.new()
	backdrop.color = Color("100d17b8")
	_overlay = backdrop
	_root.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_overlay.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_top = 18
	scroll.offset_bottom = -18
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(centre)
	var surface := _panel(centre, CARD, 26, EDGE)
	surface.custom_minimum_size.x = width
	return _column(surface, 13)

func _clear_page() -> void:
	if is_instance_valid(_overlay):
		_root.remove_child(_overlay)
		_overlay.queue_free()
	_overlay = null
	_buttons.clear()
	_focus_targets.clear()
	_back = Callable()

func _heading(parent: Control, title: String, subtitle: String = "") -> void:
	var header := _column(parent, 0)
	_center_label(_paragraph(header, title, 53, GOLD, true))
	if not subtitle.is_empty():
		_center_label(_paragraph(header, subtitle, 22, MUTED))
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
		return "The arcade profile could not be saved."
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
