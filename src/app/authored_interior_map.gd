extends Control

const Map := preload("res://src/app/cartography.gd")

var floors: Dictionary
var gates: Array[Vector4] = []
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
	if sheet.size.x <= 24.0 or sheet.size.y <= 24.0: return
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
	Map.draw_floors(self, shapes, projection, player_point, gates)
	Map.frame(self, sheet, scale_px, 5, text_scale)
	var entries := [["player", "You"]]
	var player := projection * player_point
	var goal := projection * objective if objective.is_finite() else Vector2.INF
	if goal.is_finite(): entries.append(["objective", "Objective"])
	if not exits.is_empty(): entries.append(["exit", "Exit"])
	if not gates.is_empty(): entries.append(["gate", "Closed gate"])
	# A fixed-size pin can conceal an entire landing on Stillmere's long plan.
	var radius := clampf(scale_px * 3.6, 5.0, 10.0)
	if goal.is_finite() and _covers_gate(goal, projection, radius + 5.0):
		# Leave the barrier in place and lead back to the real objective.
		for side: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
			var pin := goal + side * (2.0 * radius + 8.0)
			if not sheet.grow(-radius - 3).has_point(pin): continue
			if player.distance_to(pin) < 2.0 * radius + 4.0 or _covers_gate(pin, projection, radius + 5.0): continue
			draw_line(goal, pin, Map.GOLD, 1.5, true)
			draw_circle(goal, 2, Map.GOLD)
			goal = pin
			break
	for point in exits:
		var door := projection * point
		# An exit may also be the objective. Move only its doorway symbol.
		if player.distance_to(door) < 27.0 or goal.distance_to(door) < 25.0:
			var side := Vector2.RIGHT if door.x < sheet.get_center().x else Vector2.LEFT
			for direction: Vector2 in [side, -side, Vector2.UP, Vector2.DOWN]:
				var beside := door + direction * 31.0
				if not sheet.grow(-12.0).has_point(beside): continue
				if player.distance_to(beside) < 27.0 or goal.distance_to(beside) < 25.0: continue
				if _covers_gate(beside, projection, radius + 7.0): continue
				draw_line(door, beside, Map.PAPER, 1.5, true)
				door = beside
				break
		Map.icon(self, door, "exit", radius + 1.0)
	Map.player(self, player, player_yaw, radius)
	if goal.is_finite(): Map.objective(self, goal, player, "objective", radius)
	Map.legend(self, sheet, region, entries, text_scale)


func _covers_gate(point: Vector2, projection: Transform2D, clearance: float) -> bool:
	for gate in gates:
		var a := projection * Vector2(gate.x, gate.y)
		var b := projection * Vector2(gate.z, gate.w)
		if point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b)) < clearance: return true
	return false
