extends Control

const FONT = preload("res://assets/fonts/Barlow-Regular.ttf")
const GOLD := Color("ffd17a")
const PAPER := Color("f6efd9")
const INK := Color("101b18")
const TOP := 104.0
const HUD_GUTTER := 8.0
const SIDE_INSET := 24.0
const DIAMOND := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]

var marker_id := ""
var action_text := ""

var _frame := StyleBoxFlat.new()
var _direction := Vector2.ZERO
var _pin := Vector2.INF
var _pin_covered := false
var _heading := ""
var _detail := ""
var _text_scale := 1.0
var _content_width := 0.0
var _status_panel := Rect2()
var _vitals_panel := Rect2()


func _ready() -> void:
	name = "QuestGuide"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.bg_color = Color("101b18f5")
	_frame.border_color = Color("ae8c54")
	_frame.set_border_width_all(1)
	_frame.set_corner_radius_all(6)
	resized.connect(queue_redraw)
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
	var heading := action
	var close := via.is_empty() and distance <= 4.0
	var focus_matches: bool = not marker.get("requires_focus", false) or focused_id == marker_id
	if not binding_hint.is_empty() and close and focus_matches:
		heading = "%s  %s" % [binding_hint, action]
	var approach := via if not via.is_empty() else name_text
	var proximity := "Here" if reached else "%d m" % roundi(float(marker.get("distance_label", distance)))
	var detail := proximity if approach.is_empty() or action.findn(approach) >= 0 else "%s · %s" % [approach, proximity]
	if close and not focus_matches: detail = "Face the marked target"
	var anchor := target + Vector3.UP * 1.5
	var pin := Vector2.INF if camera.is_position_behind(anchor) else camera.unproject_position(anchor)
	action_text = action
	var text_changed := heading != _heading or detail != _detail or text_scale != _text_scale
	if text_changed:
		var title_width := FONT.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(25.0 * text_scale)).x
		var detail_width := FONT.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(19.0 * text_scale)).x
		_content_width = ceilf(maxf(title_width, detail_width))
	if direction != _direction or pin != _pin or text_changed \
			or status_panel != _status_panel or vitals_panel != _vitals_panel:
		_direction = direction
		_pin = pin
		_heading = heading
		_detail = detail
		_text_scale = text_scale
		_status_panel = status_panel
		_vitals_panel = vitals_panel
		queue_redraw()
	show()


func cover_pin(prompt: Control, notice: Control) -> void:
	var covered := (prompt.visible and prompt.get_rect().grow(16.0).has_point(_pin)) or (
		notice.visible and notice.get_rect().grow(16.0).has_point(_pin))
	if covered != _pin_covered:
		_pin_covered = covered
		queue_redraw()


func _draw() -> void:
	if action_text.is_empty(): return
	var title_size := roundi(25.0 * _text_scale)
	var detail_size := roundi(19.0 * _text_scale)
	var card := card_bounds()
	var text_width := card.size.x - 66.0
	var playfield := Rect2(Vector2.ZERO, size).grow(-24.0)
	if not _pin_covered and playfield.has_point(_pin) and not card.grow(16.0).has_point(_pin):
		_draw_diamond(_pin, 15.0, INK)
		_draw_diamond(_pin, 11.0, GOLD)
		_draw_diamond(_pin, 4.0, INK)
	draw_style_box(_frame, card)
	var compass := card.position + Vector2(27.0, card.size.y * 0.5)
	_draw_diamond(compass, 21.0, Color("94764a"))
	_draw_diamond(compass, 19.0, INK)
	if _direction.is_zero_approx():
		_draw_diamond(compass, 8.0, GOLD)
	else:
		var side := _direction.orthogonal()
		draw_colored_polygon(PackedVector2Array([compass + _direction * 13.0,
			compass - _direction * 8.0 + side * 7.0, compass - _direction * 4.0,
			compass - _direction * 8.0 - side * 7.0]), GOLD)
	draw_string(FONT, card.position + Vector2(51.0, 27.0 * _text_scale), _heading,
		HORIZONTAL_ALIGNMENT_LEFT, text_width + 1.0, title_size, GOLD)
	draw_string(FONT, card.position + Vector2(51.0, 49.0 * _text_scale), _detail,
		HORIZONTAL_ALIGNMENT_LEFT, text_width + 1.0, detail_size, PAPER)


func card_bounds() -> Rect2:
	if action_text.is_empty(): return Rect2()
	var text_width := minf(_content_width, maxf(0.0, size.x - 104.0))
	return _card_rect(Vector2(text_width + 66.0, 60.0 * _text_scale))


func _card_rect(card_size: Vector2) -> Rect2:
	var card := Rect2(Vector2((size.x - card_size.x) * 0.5, TOP), card_size)
	if _vitals_panel.has_area() and card.intersects(_vitals_panel.grow(HUD_GUTTER)):
		var left_edge := _vitals_panel.position.x - HUD_GUTTER - card_size.x
		if left_edge >= SIDE_INSET:
			card.position.x = left_edge
		else:
			card.position.y = _vitals_panel.end.y + HUD_GUTTER
	if _status_panel.has_area() and card.intersects(_status_panel.grow(HUD_GUTTER)):
		card.position.y = _status_panel.end.y + HUD_GUTTER
	return card


func _draw_diamond(point: Vector2, radius: float, colour: Color) -> void:
	var vertices := PackedVector2Array()
	for direction: Vector2 in DIAMOND:
		vertices.append(point + direction * radius)
	draw_colored_polygon(vertices, colour)
