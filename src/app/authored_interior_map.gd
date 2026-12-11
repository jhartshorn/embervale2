extends Control

const FONT = preload("res://assets/fonts/Barlow-Regular.ttf")
const INK := Color("172723")
const GOLD := Color("ffce76")
const PAPER := Color("dfd9bd")

var floors: Dictionary
var text_scale := 1.0
var player_point := Vector2.ZERO
var objective := Vector2.INF
var exit := Vector2.INF


func _ready() -> void:
	resized.connect(queue_redraw)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if floors.is_empty(): return
	var first := Vector2(floors.values()[0][0][0], floors.values()[0][0][1])
	var bounds := Rect2(first, Vector2.ZERO)
	for polygon: Array in floors.values():
		for point: Array in polygon:
			bounds = bounds.expand(Vector2(point[0], point[1]))
	bounds = bounds.grow(5.0)
	var scale_px := minf((size.x - 26.0) / bounds.size.x, (size.y - 22.0) / bounds.size.y)
	if scale_px <= 0.0: return
	var sheet := Rect2((size - bounds.size * scale_px) * 0.5, bounds.size * scale_px)
	var convert := func(p: Vector2) -> Vector2: return sheet.position + (p - bounds.position) * scale_px
	draw_rect(sheet.grow(2.0), Color("8a896c"))
	draw_rect(sheet, Color("375b61"))
	for id: String in floors:
		var tile := PackedVector2Array()
		for point: Array in floors[id]:
			tile.append(convert.call(Vector2(point[0], point[1])))
		draw_colored_polygon(tile, Color("969077"))
		tile.append(tile[0])
		draw_polyline(tile, Color("645e50"), 1.2, true)
	if exit.is_finite(): _pin(convert.call(exit), PAPER, "Exit")
	if objective.is_finite(): _pin(convert.call(objective), GOLD, "Objective")
	_pin(convert.call(player_point), Color("b8eee1"), "")
	draw_string(FONT, sheet.position + Vector2(11, 24), "↑ N", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(18.0 * text_scale), PAPER)


func _pin(at: Vector2, colour: Color, label: String) -> void:
	draw_circle(at, 6.5, INK, true, -1.0, true)
	draw_circle(at, 4.2, colour, true, -1.0, true)
	if label.is_empty(): return
	var position := at + Vector2(9, -6)
	var font_size := roundi(16.0 * text_scale)
	draw_string_outline(FONT, position, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, INK)
	draw_string(FONT, position, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)
