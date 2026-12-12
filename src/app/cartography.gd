extends RefCounted
## Shared symbology for the valley chart, floor plans and live compass.

const FONT := preload("res://assets/fonts/Barlow-Regular.ttf")
const TITLE := preload("res://assets/fonts/CrimsonText-Regular.ttf")
const INK := Color("0c201f")
const PAPER := Color("fff2d4")
const BRASS := Color("bb975a")
const GOLD := Color("ffcf66")
const MINT := Color("75ffe5")
const STORY := Color("c8bdff")
const RIVER := Color("64adb6")
const ROAD := Color("f4d79b")
const ROOM := Color("72857a")
const ROOM_ACTIVE := Color("a7bb96")
const CUT := Color("203c3c")
const GATE := Color("ff976e")
const HOUSE := [Vector2(-1, -0.08), Vector2(0, -0.95), Vector2(1, -0.08), Vector2(0.76, -0.08),
	Vector2(0.76, 0.82), Vector2(0.2, 0.82), Vector2(0.2, 0.18), Vector2(-0.2, 0.18),
	Vector2(-0.2, 0.82), Vector2(-0.76, 0.82), Vector2(-0.76, -0.08)]
const ARCH := [Vector2(-0.9, 0.78), Vector2(-0.9, -0.32), Vector2(-0.46, -0.87),
	Vector2(0.46, -0.87), Vector2(0.9, -0.32), Vector2(0.9, 0.78), Vector2(0.35, 0.78),
	Vector2(0.35, -0.16), Vector2(0, -0.49), Vector2(-0.35, -0.16), Vector2(-0.35, 0.78)]
const PEAK := [Vector2(-1, 0.65), Vector2(-0.2, -0.95), Vector2(0.2, -0.1),
	Vector2(0.51, -0.57), Vector2(1, 0.65)]
const DIAMOND := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
const ARROW := [Vector2(0, -1.2), Vector2(0.84, 0.86), Vector2(0, 0.51), Vector2(-0.84, 0.86)]


static func _stamp(canvas: Control, point: Vector2, shape: Array, radius: float, colour: Color, angle := 0.0) -> void:
	var outline := PackedVector2Array()
	for vertex: Vector2 in shape:
		outline.append(point + vertex.rotated(angle) * radius)
	canvas.draw_colored_polygon(outline, colour)
	if shape == ARROW:
		outline.append(outline[0])
		canvas.draw_polyline(outline, colour, 1.0, true)


static func player(canvas: Control, point: Vector2, yaw: float, radius := 10.0) -> void:
	_stamp(canvas, point, ARROW, radius * 1.4, INK, -yaw)
	_stamp(canvas, point, ARROW, radius, MINT, -yaw)


static func objective(canvas: Control, point: Vector2, player_point: Vector2,
		kind := "objective", radius := 8.0) -> void:
	# Draw over the player on arrival. Shrink the dot without moving its centre.
	var clearance := smoothstep(8.0, 16.0 + radius, point.distance_to(player_point))
	icon(canvas, point, kind, lerpf(3.5, radius, clearance))


static func objective_arrow(canvas: Control, point: Vector2, bearing: Vector2) -> void:
	var angle := Vector2.UP.angle_to(bearing)
	_stamp(canvas, point, ARROW, 14.0, INK, angle)
	_stamp(canvas, point, ARROW, 10.5, GOLD, angle)
	canvas.draw_circle(point, 4.0, INK, true, -1.0, true)
	canvas.draw_circle(point, 2.0, GOLD, true, -1.0, true)


static func icon(canvas: Control, at: Vector2, kind: String, radius: float) -> void:
	match kind:
		"gate":
			_gate(canvas, at - Vector2.RIGHT * radius, at + Vector2.RIGHT * radius)
		"travel":
			canvas.draw_circle(at, radius + 1.5, INK, false, 4, true)
			canvas.draw_circle(at, radius + 1.5, MINT, false, 2, true)
		"field_pin":
			_stamp(canvas, at, DIAMOND, radius + 3.0, INK)
			_stamp(canvas, at, DIAMOND, radius, GOLD)
			_stamp(canvas, at, DIAMOND, radius * 0.57, INK)
			_stamp(canvas, at, DIAMOND, radius * 0.24, GOLD)
		"objective", "story":
			var colour := STORY if kind == "story" else GOLD
			canvas.draw_circle(at, radius + 2.0, INK, true, -1.0, true)
			canvas.draw_circle(at, radius, colour, true, -1.0, true)
			if radius >= 5.0:
				canvas.draw_circle(at, radius * 0.65, INK, true, -1.0, true)
				canvas.draw_circle(at, radius * 0.37, colour, true, -1.0, true)
		"settlement", "quest", "exit", "pass", "crossing":
			canvas.draw_circle(at, radius + 1.5, INK, true, -1.0, true)
			if kind == "crossing":
				for direction in [-1, 1]:
					var base := at + Vector2(0.0, direction * radius * 0.32)
					canvas.draw_line(base - Vector2(0.78 * radius, 0), base + Vector2(0.78 * radius, 0), PAPER, 2.0, true)
			else:
				var shape := HOUSE if kind == "settlement" else (PEAK if kind == "pass" else ARCH)
				_stamp(canvas, at, shape, radius * 0.83, PAPER)
		_:
			canvas.draw_circle(at, radius * 0.65 + 1.5, INK, true, -1.0, true)
			canvas.draw_circle(at, radius * 0.55, PAPER, true, -1.0, true)


static func clip_paths(paths: Array, area: Rect2) -> Array[PackedVector2Array]:
	var bounds := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y),
		area.end, Vector2(area.position.x, area.end.y)])
	var clipped: Array[PackedVector2Array] = []
	for path: PackedVector2Array in paths:
		if path.size() > 1: clipped.append_array(Geometry2D.intersect_polyline_with_polygon(path, bounds))
	return clipped


static func rivers(geography: RefCounted) -> Array[PackedVector2Array]:
	var paths: Array[PackedVector2Array] = []
	for knots in [geography.RIVER, geography.ALDER_FORK]:
		var path := PackedVector2Array()
		for knot: Vector3 in knots:
			path.append(Vector2(knot.x, knot.z))
		paths.append(path)
	return paths


static func paths(canvas: Control, lines: Array[PackedVector2Array], projection: Transform2D,
		water: bool, width: float) -> void:
	var ink := Color("1d4754") if water else Color("3e3226cc")
	for line in lines:
		var trace := projection * line
		canvas.draw_polyline(trace, ink, width + 1.8, true)
		canvas.draw_polyline(trace, RIVER if water else ROAD, width, true)


static func floor_shapes(floors: Dictionary) -> Array[PackedVector2Array]:
	var shapes: Array[PackedVector2Array] = []
	for polygon: Array in floors.values():
		var shape := PackedVector2Array()
		for point: Array in polygon: shape.append(Vector2(point[0], point[1]))
		shapes.append(shape)
	return shapes


static func draw_floors(canvas: Control, shapes: Array[PackedVector2Array], projection: Transform2D,
		player_point: Vector2, gates: Array[Vector4]) -> void:
	for shape in shapes:
		var tile := projection * shape
		var here := Geometry2D.is_point_in_polygon(player_point, shape)
		canvas.draw_colored_polygon(tile, ROOM_ACTIVE if here else ROOM)
		tile.append(tile[0])
		canvas.draw_polyline(tile, CUT, 2.0, true)
	for gate in gates:
		_gate(canvas, projection * Vector2(gate.x, gate.y), projection * Vector2(gate.z, gate.w))


# Crosspieces distinguish a closed gate from a room seam without relying on hue.
static func _gate(canvas: Control, a: Vector2, b: Vector2) -> void:
	var post := a.direction_to(b).orthogonal() * clampf(a.distance_to(b) * 0.25, 3.0, 5.0)
	var bars := PackedVector2Array([a, b, a - post, a + post, b - post, b + post])
	canvas.draw_multiline(bars, INK, 5.0, true)
	canvas.draw_multiline(bars, GATE, 2.5, true)


static func sheet_rect(size: Vector2, aspect: float, text_scale: float) -> Rect2:
	var key_width := clampf(258.0 * text_scale, 242.0, 340.0)
	var area := Rect2(Vector2.ZERO, size).grow(-8.0)
	# The key carries the bearing to a selected quest beyond the sheet.
	# Share compact layouts with it even when text is enlarged.
	if area.size.x >= 480.0 and area.size.y >= 105.0:
		area.size.x -= minf(key_width, area.size.x * 0.45) + 32.0
	var height := minf(area.size.y, area.size.x / aspect)
	var extent := Vector2(aspect, 1.0) * height
	return Rect2(area.get_center() - extent * 0.5, extent)


static func frame(canvas: Control, sheet: Rect2, scale_px: float, scale_m: int, text_scale: float) -> void:
	canvas.draw_rect(sheet.grow(2.0), INK, false, 4.0)
	canvas.draw_rect(sheet.grow(3.0), BRASS, false, 1.0)
	for x in [-1, 1]:
		for y in [-1, 1]:
			var corner := sheet.get_center() + sheet.grow(3.0).size * Vector2(x, y) * 0.5
			canvas.draw_line(corner, corner - Vector2(19 * x, 0), PAPER, 2.0)
			canvas.draw_line(corner, corner - Vector2(0, 19 * y), PAPER, 2.0)
	if sheet.size.x < 210 or sheet.size.y < 210:
		label(canvas, sheet.position + Vector2(7, 21), "N", PAPER, 17)
		return
	var compass := sheet.position + Vector2(31, 45)
	canvas.draw_circle(compass, 14.0, INK, true, -1.0, true)
	canvas.draw_circle(compass, 13.0, BRASS, false, 1.3, true)
	_stamp(canvas, compass + Vector2.UP * 5.0, ARROW, 9.0, PAPER)
	_stamp(canvas, compass + Vector2.DOWN * 6.0, ARROW, 6.0, BRASS, PI)
	var letter_size := roundi(19 * text_scale)
	label(canvas, compass - Vector2(FONT.get_string_size("N", 0, -1, letter_size).x / 2.0, 17.0), "N", PAPER, letter_size)
	var bar := Vector2(sheet.position.x + 17.0, sheet.end.y - 18.0)
	var length := Vector2(scale_px * scale_m, 0)
	var mark := PackedVector2Array([bar + Vector2.UP * 5, bar, bar + length, bar + length + Vector2.UP * 5])
	canvas.draw_polyline(mark, INK, 4.5, true)
	canvas.draw_polyline(mark, PAPER, 2.0, true)
	label(canvas, bar + Vector2(0, -10), "%d m" % scale_m, PAPER, roundi(16.0 * text_scale))


static func label(canvas: Control, at: Vector2, value: String, colour: Color, font_size: int) -> void:
	canvas.draw_string_outline(FONT, at.round(), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, INK)
	canvas.draw_string(FONT, at.round(), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)


static func legend(canvas: Control, sheet: Rect2, region: String, entries: Array, text_scale: float) -> void:
	var left := sheet.end.x + 32.0
	var width := canvas.size.x - 8.0 - left - sheet.position.x
	if width < 212.0 or sheet.size.y < 105.0: return
	if sheet.size.y < 270.0:
		entries = entries.filter(func(entry: Array): return entry[0] in ["player", "objective", "story", "exit", "travel", "gate"])
	var gap := minf(44.0 * text_scale, sheet.size.y / (entries.size() + 2.1))
	var head := Vector2(left, sheet.get_center().y - (entries.size() - 1) * gap * 0.5 - gap * 0.4)
	var heading_size := roundi(minf(32.0 * text_scale, gap))
	while heading_size > 18 and TITLE.get_string_size(region, 0, -1, heading_size).x > width: heading_size -= 1
	canvas.draw_string(TITLE, head.round(), region, HORIZONTAL_ALIGNMENT_LEFT, width, heading_size, PAPER)
	var rule := head + Vector2(0, gap * 0.38)
	canvas.draw_line(rule, rule + Vector2(width, 0), BRASS, 1.0)
	_stamp(canvas, rule + Vector2(width, 0), DIAMOND, 4.0, GOLD)
	for index in entries.size():
		var kind: String = entries[index][0]
		var copy: String = entries[index][1]
		var at := head + Vector2(14, gap * (index + 1.15))
		var colour := GOLD if kind == "objective" else (STORY if kind == "story" else PAPER)
		if kind == "player": player(canvas, at, 0.0)
		else: icon(canvas, at, kind, minf(11.0, gap * 0.32))
		var font_size := roundi(minf(21.0 * text_scale, gap * 0.82))
		while font_size > 16 and FONT.get_string_size(copy, 0, -1, font_size).x > width - 39.0: font_size -= 1
		canvas.draw_string(FONT, (at + Vector2(24, font_size * 0.33)).round(), copy,
			HORIZONTAL_ALIGNMENT_LEFT, width - 38, font_size, colour)


static func chart_layer(parent: Control) -> TextureRect:
	var chart := TextureRect.new()
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chart.show_behind_parent = true
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://src/app/authored_chart.gdshader")
	chart.material = shader
	parent.add_child(chart)
	return chart


static func chart_crop(layer: TextureRect, chart: Texture2D, sheet: Rect2, area: Rect2, bounds: Rect2) -> void:
	layer.texture = chart
	layer.position = sheet.position
	layer.size = sheet.size
	var offset := (area.position - bounds.position) / bounds.size
	var extent := area.size / bounds.size
	layer.material.set_shader_parameter("crop", Vector4(offset.x, offset.y, extent.x, extent.y))
