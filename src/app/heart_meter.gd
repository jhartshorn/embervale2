extends Control

# Each integer is one quarter of a heart. Two rows hold the supported maximum
# of 20 hearts without covering the resource text or the minimap.
const PER_ROW = 10
const STEP = 34.0
const ROW_HEIGHT = 30.0
const HEART_WIDTH = 30.0
const HEART_HEIGHT = 26.0
var left_aligned = false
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

# Clip a polygon to a horizontal or vertical half-plane. This preserves the
# heart's outline while allowing each quadrant to be filled independently.
func _clip_half_plane(points: PackedVector2Array, axis: int, boundary: float, keep_less: bool) -> PackedVector2Array:
	var output = PackedVector2Array()
	if points.is_empty(): return output
	var previous = points[-1]
	var previous_inside = previous[axis] <= boundary if keep_less else previous[axis] >= boundary
	for current in points:
		var current_inside = current[axis] <= boundary if keep_less else current[axis] >= boundary
		if current_inside != previous_inside:
			var t = (boundary - previous[axis]) / (current[axis] - previous[axis])
			output.append(previous.lerp(current, t))
		if current_inside: output.append(current)
		previous = current
		previous_inside = current_inside
	return output

# On damage, quadrants become dark clockwise from north-east: NE, SE, SW,
# then NW. Conversely, health fills NW, SW, SE, then NE.
func _filled_quadrants(amount: int) -> Array[String]:
	var order: Array[String] = ["nw", "sw", "se", "ne"]
	return order.slice(0, clampi(amount, 0, 4))

func _heart_amount(index: int) -> int:
	return clampi(health_quarters - index * 4, 0, 4)

func _quadrant_polygon(points: PackedVector2Array, centre: Vector2, quadrant: String) -> PackedVector2Array:
	var west = quadrant in ["nw", "sw"]
	var north = quadrant in ["nw", "ne"]
	var horizontal = _clip_half_plane(points, 0, centre.x, west)
	return _clip_half_plane(horizontal, 1, centre.y, north)

func _draw() -> void:
	var count = ceili(float(max_quarters) / 4.0)
	for index in count:
		var row = index / PER_ROW
		var in_row = mini(PER_ROW, count - row * PER_ROW)
		var column = index % PER_ROW
		var row_start = 0.0 if left_aligned else size.x - in_row * STEP
		var origin = Vector2(row_start + column * STEP, row * ROW_HEIGHT)
		var p = PackedVector2Array([
			Vector2(0.50, 0.22), Vector2(0.38, 0.08), Vector2(0.22, 0.06),
			Vector2(0.08, 0.16), Vector2(0.03, 0.32), Vector2(0.06, 0.48),
			Vector2(0.18, 0.64), Vector2(0.50, 0.94), Vector2(0.82, 0.64),
			Vector2(0.94, 0.48), Vector2(0.97, 0.32), Vector2(0.92, 0.16),
			Vector2(0.78, 0.06), Vector2(0.62, 0.08),
		])
		for i in p.size(): p[i] = origin + p[i] * Vector2(HEART_WIDTH, HEART_HEIGHT)
		draw_colored_polygon(p, Color("4c2027"))
		var amount = _heart_amount(index)
		if amount == 4:
			draw_colored_polygon(p, Color("df3e46"))
		else:
			var centre = origin + Vector2(HEART_WIDTH, HEART_HEIGHT) / 2.0
			for quadrant in _filled_quadrants(amount):
				var fill = _quadrant_polygon(p, centre, quadrant)
				if fill.size() >= 3: draw_colored_polygon(fill, Color("df3e46"))
		var outline = p.duplicate()
		outline.append(p[0])
		draw_polyline(outline, Color("2b171a"), 1.5, true)
