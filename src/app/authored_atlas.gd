extends Control

const FONT = preload("res://assets/fonts/Barlow-Regular.ttf")
const INK := Color("162728")
const PAPER := Color("f5edcf")
const GOLD := Color("ffce76")
const STORY := Color("aaebdc")
const STORY_RADIUS := 12.0
const MAP_RESOLUTION := Vector2i(336, 280)
const LOCAL_SPAN := Vector2(1570, 1050)
const SETTLEMENT_GOLD := Color("f6dc9a")
const OPENING := Rect2(-238, -316, 1165, 725)

var geography: RefCounted
var chart: Texture2D
var player_point := Vector2.ZERO
var objective_id := ""
var side_id := ""
var overview := false
var text_scale := 1.0
var shore_trail: PackedVector2Array


static func render_chart(geography: RefCounted) -> Image:
	var bounds: Rect2 = geography.bounds()
	var image := Image.create_empty(MAP_RESOLUTION.x, MAP_RESOLUTION.y, false, Image.FORMAT_RGB8)
	for y in MAP_RESOLUTION.y:
		for x in MAP_RESOLUTION.x:
			var point := bounds.position + (Vector2(x, y) + Vector2(0.5, 0.5)) / Vector2(MAP_RESOLUTION) * bounds.size
			var height: float = geography.height_at(point.x, point.y)
			var wet: float = geography.water_level(point.x, point.y)
			var soil: Color = geography.atlas_colour(point.x, point.y, height)
			var shade := floorf(maxf(0, height) / 10.0) * 0.022
			var land := soil.lightened(clampf(shade, 0.0, 0.48))
			var water := Color("375b66").lightened(clampf(0.08 + height * 0.006, 0.0, 0.12))
			image.set_pixel(x, y, water if wet >= height else land)
	return image


func _ready() -> void:
	resized.connect(queue_redraw)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func map_area() -> Rect2:
	var bounds: Rect2 = geography.bounds()
	if overview: return bounds
	if OPENING.has_point(player_point): return OPENING
	var origin := (player_point - LOCAL_SPAN * 0.5).clamp(bounds.position, bounds.end - LOCAL_SPAN)
	return Rect2(origin, LOCAL_SPAN)


func _draw() -> void:
	var all: Rect2 = geography.bounds()
	var area := map_area()
	var scale_px := minf((size.x - 26.0) / area.size.x, (size.y - 22.0) / area.size.y)
	if scale_px <= 0.0: return
	var sheet := Rect2((size - area.size * scale_px) * 0.5, area.size * scale_px)
	var convert := func(p: Vector2) -> Vector2: return sheet.position + (p - area.position) * scale_px
	draw_rect(sheet.grow(2.0), Color("8a896c"))
	draw_rect(sheet, Color("506655"))
	if chart != null:
		var ratio := Vector2(MAP_RESOLUTION) / all.size
		var crop := Rect2((area.position - all.position) * ratio, area.size * ratio)
		draw_texture_rect_region(chart, sheet, crop)
	for road: PackedVector2Array in geography.roads():
		_trace(road, area, convert, Color("dbc895"), 1.3 if overview else 1.65)
	for knots in [geography.RIVER, geography.ALDER_FORK]:
		for index in range(1, knots.size()):
			var a := Vector2(knots[index - 1].x, knots[index - 1].z)
			var b := Vector2(knots[index].x, knots[index].z)
			if area.has_point(a) and area.has_point(b):
				draw_line(convert.call(a), convert.call(b), Color("70a6ac"), 2.0, true)
	for index in range(1, shore_trail.size()):
		if area.has_point(shore_trail[index - 1]) and area.has_point(shore_trail[index]):
			draw_dashed_line(convert.call(shore_trail[index - 1]), convert.call(shore_trail[index]), Color("f5edcf"), 1.4, 4.0, false)
	_draw_landmarks(area, sheet, convert)
	if area.has_point(player_point):
		var player: Vector2 = convert.call(player_point)
		draw_circle(player, 7.0, INK, true, -1.0, true)
		draw_circle(player, 4.5, Color("b8eee1"), true, -1.0, true)
	draw_string(FONT, sheet.position + Vector2(12, 24), "↑ N", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(18.0 * text_scale), PAPER)


func _draw_landmarks(area: Rect2, sheet: Rect2, convert: Callable) -> void:
	var markers: Array[Dictionary] = []
	var reserved: Array[Rect2] = [Rect2(sheet.position + Vector2(8, 3), Vector2(45, 28))]
	for site: Dictionary in geography.landmarks():
		if not area.has_point(site.point): continue
		var point: Vector2 = convert.call(site.point)
		var gold: bool = site.id == objective_id
		var side: bool = site.id == side_id
		var town: bool = site.get("kind") == "settlement" or site.id in ["wayfarers_rest", "tidewatch"]
		var radius := STORY_RADIUS if side else (7.0 if gold else 4.5)
		var colour := GOLD if gold else (STORY if side else (SETTLEMENT_GOLD if town else PAPER))
		reserved.append(Rect2(point - Vector2.ONE * (radius + 2.0), Vector2.ONE * (radius + 2.0) * 2.0))
		markers.append({"site": site, "point": point, "radius": radius, "colour": colour, "town": town, "side": side})
	if area.has_point(player_point):
		var player: Vector2 = convert.call(player_point)
		reserved.append(Rect2(player - Vector2.ONE * 9.0, Vector2.ONE * 18.0))
	markers.sort_custom(func(a: Dictionary, b: Dictionary): return _priority(a.site) < _priority(b.site))
	for marker in markers:
		var point: Vector2 = marker.point
		draw_circle(point, marker.radius, INK)
		if marker.side:
			var axis := Vector2(0, STORY_RADIUS - 1.0)
			var diamond := PackedVector2Array([point - axis, point - axis.orthogonal(),
				point + axis, point + axis.orthogonal(), point - axis])
			draw_polyline(diamond, STORY, 2.0, true)
			draw_circle(point, 2.7, marker.colour)
		elif marker.town:
			draw_rect(Rect2(point - Vector2.ONE * 2.8, Vector2.ONE * 5.6), marker.colour)
		else:
			draw_circle(point, marker.radius - 1.8, marker.colour)
	markers.reverse()
	var font_size := roundi((14.0 if overview else 16.0) * text_scale)
	for marker in markers:
		_place_label(marker, reserved, sheet, font_size)


func _place_label(marker: Dictionary, reserved: Array[Rect2], sheet: Rect2, font_size: int) -> void:
	var label: String = marker.site.title
	var width := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var point: Vector2 = marker.point
	var top := FONT.get_ascent(font_size)
	var bottom := FONT.get_descent(font_size)
	var gap := float(marker.radius) + 6.0
	var left := -width - gap
	var up := -gap - bottom
	var down := gap + top
	var options := [
		Vector2(gap, -2.0), Vector2(left, -2.0), Vector2(gap, up), Vector2(left, up),
		Vector2(gap, down), Vector2(left, down), Vector2(-width * 0.5, up), Vector2(-width * 0.5, down),
		Vector2(gap, up - top), Vector2(left, up - top),
		Vector2(gap, down + top), Vector2(left, down + top),
	]
	for offset: Vector2 in options:
		var position := point + offset
		var candidate := Rect2(position - Vector2(2.0, top + 2.0), Vector2(width + 4.0, top + bottom + 4.0))
		if not sheet.grow(-3.0).encloses(candidate): continue
		if reserved.any(func(box: Rect2): return box.intersects(candidate)): continue
		reserved.append(candidate)
		var label_point := point.clamp(candidate.position, candidate.end)
		if label_point.distance_squared_to(point) > 14.0 * 14.0:
			draw_line(point.move_toward(label_point, marker.radius + 1.0), label_point, Color("e6dfc58c"), 1.0, true)
		draw_string_outline(FONT, position, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, INK)
		draw_string(FONT, position, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, marker.colour)
		return


func _priority(site: Dictionary) -> int:
	if site.id == side_id: return 4
	if site.id == objective_id: return 3
	if site.get("kind") in ["settlement", "quest"] or site.id in ["wayfarers_rest", "tidewatch", "sunken_fane"]: return 2
	return 1


func _trace(path: PackedVector2Array, area: Rect2, convert: Callable, colour: Color, width: float) -> void:
	var visible := PackedVector2Array()
	for point in path:
		if area.has_point(point):
			visible.append(convert.call(point))
		else:
			if visible.size() > 1: draw_polyline(visible, colour, width, true)
			visible.clear()
	if visible.size() > 1: draw_polyline(visible, colour, width, true)
