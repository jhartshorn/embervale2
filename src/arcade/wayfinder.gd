extends Control
## A single destination, labelled before the player commits to a detour.
## Keep the arrow in the visible play area when the actual landmark is offscreen.

const FACE = preload("res://assets/fonts/Barlow-Regular.ttf")
const INK := Color("071b1aef")

var _heading := Vector2.ZERO
var _caption := ""
var _target := Vector2.ZERO
var _color: Color
var _font_size: int


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func point_to(camera: Camera3D, player: Vector2, destination: Vector2, caption: String,
		tint: Color, text_scale: float) -> void:
	var delta := destination - player
	_target = camera.unproject_position(Vector3(destination.x, 1.8, destination.y))
	_heading = Vector2(delta.x, delta.y * 0.85).normalized()
	_color = tint
	_font_size = roundi((16 if size.x < 900 else 19) * text_scale)
	_caption = caption
	if delta.length() > 15:
		_caption += "  %d m" % ceili(delta.length())
	accessibility_name = _caption
	show()
	queue_redraw()


func _draw() -> void:
	if _caption.is_empty():
		return
	var text_size := FACE.get_string_size(_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size)
	var half := (text_size * 0.5).ceil() + Vector2(9, 4)
	var center := size * 0.5
	var margin := half + Vector2(22, minf(132.0, size.y * 0.26))
	var position_on_screen := _target - Vector2(0, half.y + 14.0)
	var arrow := Vector2.DOWN
	if not Rect2(margin, size - 2 * margin).has_point(position_on_screen):
		arrow = _heading
		var extent := center - margin
		var travel := minf(extent.x / maxf(absf(arrow.x), 0.001), extent.y / maxf(absf(arrow.y), 0.001))
		position_on_screen = center + arrow * travel
	position_on_screen = position_on_screen.round()
	var bounds := Rect2(position_on_screen - half, half * 2.0)
	draw_rect(bounds, INK)
	draw_line(bounds.position, Vector2(bounds.end.x, bounds.position.y), _color, 2.0)
	var text_start := position_on_screen - text_size * 0.5 + Vector2.DOWN * FACE.get_ascent(_font_size)
	draw_string(FACE, text_start.round(), _caption, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size, _color)
	var along := minf(half.x / maxf(absf(arrow.x), 0.001), half.y / maxf(absf(arrow.y), 0.001))
	var base := position_on_screen + arrow * (along + 3.0)
	var side := arrow.orthogonal() * 7.0
	draw_colored_polygon(PackedVector2Array([base - side, base + arrow * 12.0, base + side]), _color)
