extends Control

const Map := preload("res://src/app/cartography.gd")

var floors: Dictionary
var text_scale := 1.0
var player_point := Vector2.ZERO
var player_yaw := 0.0
var region := ""
var objective := Vector2.INF
var exits := PackedVector2Array()


func _ready() -> void:
	resized.connect(queue_redraw)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if floors.is_empty(): return
	var shapes := Map.floor_shapes(floors)
	var bounds := Rect2(shapes[0][0], Vector2.ZERO)
	for polygon in shapes:
		for point in polygon: bounds = bounds.expand(point)
	bounds = bounds.grow(6.0)
	var sheet := Map.sheet_rect(size, bounds.size.aspect(), text_scale)
	if not sheet.has_area(): return
	var scale_px := sheet.size.y / bounds.size.y
	var projection := Transform2D(0.0, Vector2.ONE * scale_px, 0.0, sheet.position - bounds.position * scale_px)
	draw_rect(sheet, Color("163434"))
	var step := scale_px * 5.0
	for axis in 2:
		var across := Vector2.RIGHT if axis == 0 else Vector2.DOWN
		var along := Vector2.DOWN if axis == 0 else Vector2.RIGHT
		for index in range(1, ceili(sheet.size[axis] / step)):
			var at := sheet.position + across * step * index
			draw_line(at, at + along * sheet.size, Color("afc6b312"), 1.0)
	Map.draw_floors(self, shapes, projection, player_point)
	Map.frame(self, sheet, scale_px, 5, text_scale)
	var entries := [["player", "You"]]
	var player := projection * player_point
	if objective.is_finite():
		entries.append(["objective", "Objective"])
		if player.distance_to(projection * objective) < 21.0:
			draw_circle(player, 18, Map.GOLD, false, 3.0, true)
		else: Map.icon(self, projection * objective, "objective", 13.0)
	if not exits.is_empty(): entries.append(["exit", "Exit"])
	for point in exits:
		var door := projection * point
		# Keep the doorway visible beside the player at the arrival point.
		if player.distance_to(door) < 27.0:
			var beside := player + Vector2.RIGHT * (31.0 if player.x < sheet.get_center().x else -31.0)
			draw_line(door, beside, Map.PAPER, 1.5, true)
			door = beside
		Map.icon(self, door, "exit", 11.0)
	Map.player(self, player, player_yaw)
	Map.legend(self, sheet, "Floor plan", entries, text_scale)
