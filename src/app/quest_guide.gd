extends Control

const FONT = preload("res://assets/fonts/Barlow-Regular.ttf")
const Glyphs = preload("res://src/input/glyphs.gd")
const Cartography = preload("res://src/app/cartography.gd")
const FieldObjective = preload("res://src/app/authored_objective.gd")
const GOLD := Color("ffd384")
const PAPER := Color("fff5dc")
const INK := Color("0b1a18")
const BRASS := Color("aa8953")
const HUD_GUTTER := 8.0
const SIDE_INSET := 24.0
const COMPASS_WIDTH := 60.0
const END_PADDING := 16.0
const DIAMOND := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]

var marker_id := ""
var action_text := ""
var controller := false
var top_inset := 104.0

var _frame := StyleBoxFlat.new()
var _direction := Vector2.ZERO
var _pin := Vector2.INF
var _pin_covered := false
var _heading := ""
var _shown_interaction := ""
var _detail := ""
var _binding := ""
var _controller := false
var _text_scale := 1.0
var _status_panel := Rect2()
var _vitals_panel := Rect2()
var _card := Rect2()
var _distance_only := false
var _distance_width := 0.0
var _heading_height := 0.0
var _detail_height := 0.0
var _leading_width := COMPASS_WIDTH


func _ready() -> void:
	name = "QuestGuide"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.bg_color = Color("0b1b1af0")
	_frame.border_color = Color("c7a467ab")
	_frame.set_border_width_all(1)
	_frame.set_corner_radius_all(5)
	_frame.shadow_color = Color("030c0b66")
	_frame.shadow_size = 5
	_frame.shadow_offset = Vector2(0, 2)
	resized.connect(_measure)
	hide()


func update_target(player_position: Vector3, camera: Camera3D, marker: Dictionary, text_scale: float,
		binding_hint: String = "", focused_id: String = "", status_panel := Rect2(), vitals_panel := Rect2()) -> void:
	var target: Vector3 = marker.get("position", Vector3.INF)
	if not target.is_finite() or not is_instance_valid(camera):
		marker_id = ""
		action_text = ""
		hide()
		return
	marker_id = marker.get("id", "")
	var offset := target - player_position
	offset.y = 0.0
	var distance := offset.length()
	var via: String = marker.get("via", "")
	var reached := via.is_empty() and distance <= float(marker.get("reach", 1.5))
	# Use the same ground-plane axes as walking, including the indoor camera rotation.
	var right := camera.global_basis.x
	var back := right.cross(Vector3.UP)
	var direction := Vector2.ZERO if reached else Vector2(offset.dot(right), offset.dot(back)).normalized()
	var name_text: String = marker.get("name", "Main quest")
	var action: String = marker.get("action", name_text)
	var close := via.is_empty() and distance <= 4.0
	var focus_matches: bool = not marker.get("requires_focus", false) or focused_id == marker.get("focus_id", marker_id)
	var binding := binding_hint if close and focus_matches else ""
	_shown_interaction = marker.get("focus_id", "") if not binding.is_empty() else ""
	var authored := marker.has("chapter_name")
	var heading := FieldObjective.heading(marker_id, action) if authored else action
	if not binding.is_empty(): heading = marker.get("prompt", heading)
	var approach := via if not via.is_empty() else name_text
	if authored and via.is_empty():
		approach = "Wayfarer’s Rest" if marker_id == FieldObjective.Quest.WAYFARERS_REST else ""
	var proximity := "Here" if reached else "%d\u00a0m" % roundi(float(marker.get("distance_label", distance)))
	var detail := proximity if approach.is_empty() or action.findn(approach) >= 0 else "%s · %s" % [approach, proximity]
	if close and not focus_matches: detail = "Face the marked target"
	if not binding.is_empty() and marker.has("prompt"): detail = ""
	var distance_only := authored and detail == proximity
	var anchor := target + Vector3.UP * 1.5
	var pin := Vector2.INF if camera.is_position_behind(anchor) else camera.unproject_position(anchor) - Vector2(0, 21)
	var changed := action_text.is_empty() or heading != _heading or detail != _detail or text_scale != _text_scale \
		or binding != _binding or controller != _controller or distance_only != _distance_only \
		or status_panel != _status_panel or vitals_panel != _vitals_panel
	action_text = action
	if changed:
		_distance_only = distance_only
		_heading = heading
		_detail = detail
		_binding = binding
		_controller = controller
		_text_scale = text_scale
		_status_panel = status_panel
		_vitals_panel = vitals_panel
		_measure()
	if direction != _direction or pin != _pin:
		_direction = direction
		_pin = pin
		queue_redraw()
	show()


func shows_prompt(id: String, prompt: String) -> bool:
	if not visible or id.is_empty() or _binding.is_empty(): return false
	return id == _shown_interaction or (id == marker_id and prompt == "%s  %s" % [_binding, _heading])


func cover_pin(prompt: Control, notice: Control) -> void:
	var covered := (prompt.visible and prompt.get_rect().grow(16.0).has_point(_pin)) or (
		notice.visible and notice.get_rect().grow(16.0).has_point(_pin))
	if covered != _pin_covered:
		_pin_covered = covered
		queue_redraw()


# Measure only when a line or its available space changes, never on camera motion.
func _measure() -> void:
	if action_text.is_empty(): return
	var title_size := roundi(24.0 * _text_scale)
	var detail_size := roundi(19.0 * _text_scale)
	_leading_width = COMPASS_WIDTH if _binding.is_empty() else 24.0 + Glyphs.width(_binding, _glyph_size(), _controller)
	var padding := _leading_width + END_PADDING
	var available := size.x - 2.0 * SIDE_INSET
	var left := _status_panel.end.x + HUD_GUTTER if _status_panel.end.y >= top_inset else SIDE_INSET
	var right := _vitals_panel.position.x - HUD_GUTTER if _vitals_panel.end.y >= top_inset else size.x - SIDE_INSET
	# Prefer two lines alongside the minimap to pushing a long objective into the playfield.
	if right - left >= padding + 210.0 * _text_scale:
		available = right - left
	elif right - SIDE_INSET >= padding + 210.0 * _text_scale:
		available = right - SIDE_INSET
	var heading_width := FONT.get_string_size(_heading, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	var detail_width := FONT.get_string_size(_detail, HORIZONTAL_ALIGNMENT_LEFT, -1, detail_size).x
	_distance_width = 0.0
	if _distance_only and available - padding > detail_width + 32 + 185 * _text_scale:
		_distance_width = ceilf(detail_width) + 32
		padding += _distance_width
	var text_width := minf(ceilf(maxf(heading_width, detail_width)) + 1, maxf(1, floorf(available - padding)))
	_heading_height = FONT.get_multiline_string_size(_heading, HORIZONTAL_ALIGNMENT_LEFT, text_width, title_size).y
	_detail_height = 0.0 if _detail.is_empty() or _distance_width > 0 else FONT.get_multiline_string_size(_detail, HORIZONTAL_ALIGNMENT_LEFT, text_width, detail_size).y
	var minimum := 54.0 if _binding.is_empty() else _glyph_size() + 16.0
	_card = _card_rect(Vector2(text_width + padding, maxf(minimum, _heading_height + _detail_height + 14)))
	queue_redraw()


func _glyph_size() -> float:
	return roundf(32 * _text_scale)


func _draw() -> void:
	if action_text.is_empty(): return
	var playfield := Rect2(Vector2.ZERO, size).grow(-24.0)
	if not _pin_covered and playfield.has_point(_pin) and not _card.grow(18).has_point(_pin) \
			and not _status_panel.grow(18).has_point(_pin) and not _vitals_panel.grow(18).has_point(_pin):
		Cartography.icon(self, _pin, "objective", 13.0)
	draw_style_box(_frame, _card)
	var center := Vector2(_card.position.x + _leading_width * 0.5, _card.get_center().y)
	if _binding.is_empty():
		_draw_compass(center)
	else:
		Glyphs.draw_glyph(self, Vector2(_card.position.x + 12, center.y - _glyph_size() * 0.5).round(), _binding, _glyph_size(), _controller)
	var start := Vector2(_card.position.x + _leading_width, center.y - (_heading_height + _detail_height) * 0.5)
	var text_width := _card.size.x - _leading_width - END_PADDING - _distance_width
	var title_size := roundi(24.0 * _text_scale)
	draw_multiline_string(FONT, (start + Vector2.DOWN * FONT.get_ascent(title_size)).round(), _heading,
		HORIZONTAL_ALIGNMENT_LEFT, text_width, title_size, -1, PAPER)
	if not _detail.is_empty():
		var detail_size := roundi(19.0 * _text_scale)
		if _distance_width > 0:
			var divider := Vector2(start.x + text_width + 16, center.y)
			draw_line(divider - Vector2(0, 11), divider + Vector2(0, 11), BRASS)
			var baseline := FONT.get_ascent(detail_size) - FONT.get_height(detail_size) * 0.5
			draw_string(FONT, (divider + Vector2(16, baseline)).round(), _detail, HORIZONTAL_ALIGNMENT_LEFT, -1, detail_size, GOLD)
		else:
			draw_multiline_string(FONT, (start + Vector2.DOWN * (_heading_height + FONT.get_ascent(detail_size))).round(), _detail,
				HORIZONTAL_ALIGNMENT_LEFT, text_width, detail_size, -1, GOLD)


func _draw_compass(center: Vector2) -> void:
	draw_circle(center, 19, Color("182f29"))
	draw_arc(center, 18.5, 0, TAU, 48, BRASS, 1.25, true)
	for point in DIAMOND:
		_draw_diamond(center + point * 19.0, 3.0, GOLD)
	if _direction.is_zero_approx():
		_draw_diamond(center, 8, GOLD)
		_draw_diamond(center, 4, INK)
	else:
		var side := _direction.orthogonal()
		var tip := center + _direction * 14
		var notch := center - _direction * 4
		var tail := center - _direction * 9
		draw_colored_polygon(PackedVector2Array([tip, tail + side * 8, notch, tail - side * 8]), GOLD)
		draw_colored_polygon(PackedVector2Array([tip, tail + side * 8, notch]), PAPER)


func card_bounds() -> Rect2:
	return Rect2() if action_text.is_empty() else _card


func _card_rect(card_size: Vector2) -> Rect2:
	var card := Rect2(Vector2(floorf((size.x - card_size.x) * 0.5), top_inset), card_size)
	if _vitals_panel.has_area() and card.intersects(_vitals_panel.grow(HUD_GUTTER)):
		var left_edge := _vitals_panel.position.x - HUD_GUTTER - card_size.x
		if left_edge >= SIDE_INSET:
			card.position.x = left_edge
		else:
			card.position.y = _vitals_panel.end.y + HUD_GUTTER
	if _status_panel.has_area() and card.intersects(_status_panel.grow(HUD_GUTTER)):
		var right_edge := _status_panel.end.x + HUD_GUTTER
		var limit := _vitals_panel.position.x - HUD_GUTTER if _vitals_panel.has_area() else size.x - SIDE_INSET
		if right_edge + card_size.x <= limit:
			card.position.x = right_edge
		else:
			card.position.y = _status_panel.end.y + HUD_GUTTER
	return card


func _draw_diamond(point: Vector2, radius: float, colour: Color) -> void:
	var vertices := PackedVector2Array()
	for direction: Vector2 in DIAMOND:
		vertices.append(point + direction * radius)
	draw_colored_polygon(vertices, colour)
