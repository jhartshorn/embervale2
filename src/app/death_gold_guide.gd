extends Control

const FONT = preload("res://assets/fonts/Barlow-Regular.ttf")
const GOLD := Color("ffd17a")
const PAPER := Color("f6efd9")

var _frame := StyleBoxFlat.new()
var _direction := Vector2.ZERO
var _caption := ""
var _detail := ""
var _text_scale := 1.0


func _ready() -> void:
	name = "DeathGoldGuide"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.bg_color = Color("101b18ed")
	_frame.border_color = Color("987749")
	_frame.set_border_width_all(1)
	_frame.set_corner_radius_all(6)
	resized.connect(queue_redraw)
	hide()


func update_target(player_position: Vector3, camera: Camera3D, target: Vector3, amount: int,
		via: String = "", text_scale: float = 1.0) -> void:
	if not target.is_finite() or amount <= 0 or not is_instance_valid(camera):
		hide()
		return
	var offset := target - player_position
	offset.y = 0.0
	var right := camera.global_basis.x
	var back := right.cross(Vector3.UP)
	var direction := Vector2(offset.dot(right), offset.dot(back)).normalized()
	var caption := "%d fallen gold" % amount
	var distance := "%d m" % roundi(offset.length())
	var detail := distance if via.is_empty() else "%s · %s" % [via, distance]
	if direction != _direction or caption != _caption or detail != _detail or text_scale != _text_scale:
		_direction = direction
		_caption = caption
		_detail = detail
		_text_scale = text_scale
		queue_redraw()
	show()


func _draw() -> void:
	if _caption.is_empty(): return
	var title_size := roundi(23.0 * _text_scale)
	var detail_size := roundi(18.0 * _text_scale)
	var title_width := FONT.get_string_size(_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	var detail_width := FONT.get_string_size(_detail, HORIZONTAL_ALIGNMENT_LEFT, -1, detail_size).x
	var card_size := Vector2(ceilf(maxf(title_width, detail_width)) + 64.0, 58.0 * _text_scale)
	var card := Rect2(Vector2((size.x - card_size.x) * 0.5, 20.0), card_size)
	draw_style_box(_frame, card)
	var compass := card.position + Vector2(27.0, card_size.y * 0.5)
	draw_circle(compass, 16.0, Color("735738"), false, 2.0, true)
	if _direction.is_zero_approx():
		draw_circle(compass, 5.0, GOLD, true, -1.0, true)
	else:
		var side := _direction.orthogonal()
		draw_colored_polygon(PackedVector2Array([compass + _direction * 12.0,
			compass - _direction * 7.0 + side * 6.0, compass - _direction * 4.0,
			compass - _direction * 7.0 - side * 6.0]), GOLD)
	draw_string(FONT, card.position + Vector2(50.0, 26.0 * _text_scale), _caption,
		HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, GOLD)
	draw_string(FONT, card.position + Vector2(50.0, 48.0 * _text_scale), _detail,
		HORIZONTAL_ALIGNMENT_LEFT, -1, detail_size, PAPER)
