extends Control

# Each integer is one quarter of a heart. Two rows hold the supported maximum
# of 20 hearts without covering the resource text or the minimap.
const PER_ROW = 10
const STEP = 28.0
const ROW_HEIGHT = 26.0
const HEART_WIDTH = 24.0
const HEART_HEIGHT = 22.0
var health_quarters = 12
var max_quarters = 12

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_health(current: int, maximum: int) -> void:
	var maximum_safe = maxi(0, maximum)
	var current_safe = clampi(current, 0, maximum_safe)
	if current_safe == health_quarters and maximum_safe == max_quarters: return
	health_quarters = current_safe
	max_quarters = maximum_safe
	queue_redraw()

# Clip the heart polygon to a vertical fill boundary. A partially filled heart
# is a continuous left-to-right quarter rather than four disconnected blocks.
func _clip_fill(points: PackedVector2Array, right: float) -> PackedVector2Array:
	var output = PackedVector2Array()
	if points.is_empty(): return output
	var previous = points[-1]
	var previous_inside = previous.x <= right
	for current in points:
		var current_inside = current.x <= right
		if current_inside != previous_inside:
			var t = (right - previous.x) / (current.x - previous.x)
			output.append(previous.lerp(current, t))
		if current_inside: output.append(current)
		previous = current
		previous_inside = current_inside
	return output

func _draw() -> void:
	var count = ceili(float(max_quarters) / 4.0)
	for index in count:
		var row = index / PER_ROW
		var in_row = mini(PER_ROW, count - row * PER_ROW)
		var column = index % PER_ROW
		var origin = Vector2(size.x - in_row * STEP + column * STEP, row * ROW_HEIGHT)
		var p = PackedVector2Array([
			Vector2(0.50, 0.22), Vector2(0.38, 0.08), Vector2(0.22, 0.06),
			Vector2(0.08, 0.16), Vector2(0.03, 0.32), Vector2(0.06, 0.48),
			Vector2(0.18, 0.64), Vector2(0.50, 0.94), Vector2(0.82, 0.64),
			Vector2(0.94, 0.48), Vector2(0.97, 0.32), Vector2(0.92, 0.16),
			Vector2(0.78, 0.06), Vector2(0.62, 0.08),
		])
		for i in p.size(): p[i] = origin + p[i] * Vector2(HEART_WIDTH, HEART_HEIGHT)
		draw_colored_polygon(p, Color("4c2027"))
		var amount = clampi(health_quarters - index * 4, 0, 4)
		if amount > 0:
			var fill = _clip_fill(p, origin.x + HEART_WIDTH * float(amount) / 4.0)
			if fill.size() >= 3: draw_colored_polygon(fill, Color("df3e46"))
		var outline = p.duplicate()
		outline.append(p[0])
		draw_polyline(outline, Color("2b171a"), 1.5, true)
