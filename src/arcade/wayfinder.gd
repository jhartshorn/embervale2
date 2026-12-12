extends Control
## Keep one destination readable without covering the mage or the current HUD.

const FACE = preload("res://assets/fonts/Barlow-Regular.ttf")
const INK := Color("071b1aef")
const ARROW_LENGTH := 14.0

var _heading := Vector2.ZERO
var _caption := ""
var _target := Vector2.ZERO
var _color: Color
var _font_size: int
var _cards: Array[Node]
var _avoid: Array[Rect2] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The run HUD is built once, before this overlay. Sizes change as notices,
	# the ward and boss health appear, so only cache the controls themselves.
	_cards = get_parent().find_children("*", "PanelContainer", true, false)


func point_to(camera: Camera3D, player: Vector2, destination: Vector2, caption: String,
		tint: Color, text_scale: float) -> void:
	var delta := destination - player
	# Once the mage reaches a landmark its model is the clearest target.
	if delta.length_squared() < 4.0 * 4.0:
		hide()
		return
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


func _measure_clearance(half: Vector2) -> void:
	_avoid.clear()
	var margin := half + Vector2.ONE * (ARROW_LENGTH + 3)
	var mage := Vector2(0.068, 0.075) * size
	_avoid.append(Rect2(size * 0.5 - mage - margin, (mage + margin) * 2.0))
	for card: Control in _cards:
		if card.is_visible_in_tree():
			var rect := card.get_global_rect()
			_avoid.append(Rect2(rect.position - global_position - margin, rect.size + margin * 2.0))


func _clear(point: Vector2) -> bool:
	for area in _avoid:
		if area.has_point(point):
			return false
	return true


func _edge_position(screen: Rect2) -> Vector2:
	var center := screen.get_center()
	var travel := minf(screen.size.x * 0.5 / maxf(absf(_heading.x), 0.001),
		screen.size.y * 0.5 / maxf(absf(_heading.y), 0.001))
	var ideal := (center + _heading * travel).clamp(screen.position, screen.end)
	if _clear(ideal):
		return ideal
	# If the clock blocks north, for instance, tuck the label just below it
	# or to one side. Keep the arrow pointing along the true compass bearing.
	var best := Vector2.INF
	var distance := INF
	var xs := PackedFloat32Array([ideal.x])
	var ys := PackedFloat32Array([ideal.y])
	for area in _avoid:
		xs.append(area.position.x - 1)
		xs.append(area.end.x)
		ys.append(area.position.y - 1)
		ys.append(area.end.y)
	for x in xs:
		if x < screen.position.x or x > screen.end.x:
			continue
		for y in ys:
			if y < screen.position.y or y > screen.end.y:
				continue
			var candidate := Vector2(x, y)
			var cost := candidate.distance_squared_to(ideal)
			if cost < distance and (candidate - center).dot(_heading) > 0 and _clear(candidate):
				best = candidate
				distance = cost
	return best


func _draw() -> void:
	if _caption.is_empty():
		return
	var text_size := FACE.get_string_size(_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size)
	var half := (text_size * 0.5).ceil() + Vector2(9, 4)
	_measure_clearance(half)
	var margin := half + Vector2.ONE * (ARROW_LENGTH + 8)
	var screen := Rect2(margin, size - 2 * margin)
	var position_on_screen := _target - Vector2(0, half.y + ARROW_LENGTH)
	var arrow := Vector2.DOWN
	if not screen.has_point(position_on_screen) or not _clear(position_on_screen):
		arrow = _heading
		position_on_screen = _edge_position(screen)
		if not position_on_screen.is_finite():
			return
	position_on_screen = position_on_screen.round()
	var bounds := Rect2(position_on_screen - half, half * 2.0)
	draw_rect(bounds, INK)
	draw_line(bounds.position, Vector2(bounds.end.x, bounds.position.y), _color, 2.0)
	var text_start := position_on_screen - text_size * 0.5 + Vector2.DOWN * FACE.get_ascent(_font_size)
	draw_string(FACE, text_start.round(), _caption, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size, _color)
	var along := minf(half.x / maxf(absf(arrow.x), 0.001), half.y / maxf(absf(arrow.y), 0.001))
	var base := position_on_screen + arrow * (along + 2.0)
	var side := arrow.orthogonal() * 7.0
	var tip := base + arrow * (ARROW_LENGTH - 2.0)
	draw_polyline(PackedVector2Array([base - side, tip, base + side, base - side]), INK, 3.0, true)
	draw_colored_polygon(PackedVector2Array([base - side, tip, base + side]), _color)
