extends Control

const FONT = preload("res://assets/fonts/Barlow-Regular.ttf")
const INK := Color("162728")
const PAPER := Color("f5edcf")
const GOLD := Color("ffce76")
const MAP_RESOLUTION := Vector2i(192, 120)
const OPENING := Rect2(-238, -316, 1165, 725)

var geography: RefCounted
var chart: Texture2D
var player_point := Vector2.ZERO
var objective_id := ""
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
			var shore: float = geography.shore_z(point.x) - point.y
			var soil := Color("6d8259").lerp(Color("909176"), 1.0 - smoothstep(25.0, 130.0, shore))
			soil = soil.lerp(Color("8e816b"), smoothstep(20.0, 110.0, height))
			var shade := floorf(maxf(0, height) / 10.0) * 0.022
			var land := soil.lightened(clampf(shade, 0.0, 0.48))
			var water := Color("375b66").lightened(clampf(0.08 + height * 0.006, 0.0, 0.12))
			image.set_pixel(x, y, water if wet >= height else land)
	return image


func _ready() -> void:
	resized.connect(queue_redraw)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var all: Rect2 = geography.bounds()
	var area := all if overview else OPENING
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
		for index in range(1, road.size()):
			if not area.has_point(road[index - 1]) or not area.has_point(road[index]): continue
			draw_line(convert.call(road[index - 1]), convert.call(road[index]), Color("dbc895"), 1.65, true)
	for knots in [geography.RIVER, geography.ALDER_FORK]:
		for index in range(1, knots.size()):
			var a := Vector2(knots[index - 1].x, knots[index - 1].z)
			var b := Vector2(knots[index].x, knots[index].z)
			if area.has_point(a) and area.has_point(b):
				draw_line(convert.call(a), convert.call(b), Color("70a6ac"), 2.0, true)
	for index in range(1, shore_trail.size()):
		if area.has_point(shore_trail[index - 1]) and area.has_point(shore_trail[index]):
			draw_dashed_line(convert.call(shore_trail[index - 1]), convert.call(shore_trail[index]), Color("f5edcf"), 1.4, 4.0, false)
	var labels: Array[Rect2] = []
	var font_size := roundi(16.0 * text_scale)
	var above := 8.0 * text_scale
	var below := 21.0 * text_scale
	for site: Dictionary in geography.landmarks():
		if not area.has_point(site.point): continue
		var pin: Vector2 = convert.call(site.point)
		var gold: bool = site.id == objective_id
		draw_circle(pin, 7.0 if gold else 4.5, INK)
		draw_circle(pin, 5.2 if gold else 2.7, GOLD if gold else PAPER)
		var label: String = site.title
		var width := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var options := [Vector2(8, -above), Vector2(-width - 8, -above), Vector2(8, below), Vector2(-width - 8, below)]
		var position := pin + Vector2(8, below)
		for offset: Vector2 in options:
			var candidate := Rect2(pin + offset - Vector2(2, font_size - 1), Vector2(width + 4, font_size + 4))
			if not sheet.grow(-3.0).encloses(candidate): continue
			if labels.any(func(box: Rect2): return box.intersects(candidate)): continue
			labels.append(candidate)
			position = pin + offset
			break
		draw_string_outline(FONT, position, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, INK)
		draw_string(FONT, position, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, GOLD if gold else PAPER)
	if area.has_point(player_point):
		var player: Vector2 = convert.call(player_point)
		draw_circle(player, 7.0, INK, true, -1.0, true)
		draw_circle(player, 4.5, Color("b8eee1"), true, -1.0, true)
	draw_string(FONT, sheet.position + Vector2(12, 24), "↑ N", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(18.0 * text_scale), PAPER)
