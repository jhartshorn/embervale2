extends Control
## Keep the tent and fire together as the valley stretches across the page.


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	if size.x <= 0 or size.y <= 0: return
	var unit := minf(size.y / 100.0, size.x / 320.0)
	var w := size.x / unit
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * unit)
	var sky := Color("102735")
	var haze := Color("78a79b")
	draw_polygon([Vector2.ZERO, Vector2(w, 0), Vector2(w, 100), Vector2(0, 100)], [sky, sky, haze, haze])
	for i in 42:
		draw_circle(Vector2((i * 41 % 103 + 1) * w / 105, 4 + i * i * 19 % 41),
			0.8 if i % 5 == 0 else 0.45, Color("fff3dbbf"))
	var moon := Vector2(w * 0.64, 26)
	for radius in [23, 17, 13]: draw_circle(moon, radius, Color("fff3db13"))
	draw_circle(moon, 10, Color("fff1be"), true, -1.0, true)
	for layer in 3:
		var ridge := PackedVector2Array([Vector2(0, 100)])
		for i in 41:
			var y := 39 + 16 * layer + 10 * sin(i * 0.53 + layer * 3) + 4 * sin(i * 2.5)
			ridge.append(Vector2(w * i / 40, y))
		ridge.append(Vector2(w, 100))
		draw_colored_polygon(ridge, [Color("3e6568"), Color("274f53"), Color("163b3c")][layer])
	draw_rect(Rect2(0, 78, w, size.y / unit - 78), Color("0b2122"))
	for i in 23:
		var x := w * (0.045 + i * 17 % 29 * 0.01)
		_pine(x if i % 2 == 0 else w - x, 20 + i * 37 % 56)

	draw_set_transform(Vector2(size.x * 0.5, 0), 0, Vector2.ONE * unit)
	draw_line(Vector2(-5, 45), Vector2(26, 82), Color("c9a867"))
	draw_colored_polygon([Vector2(-73, 82), Vector2(-43, 47), Vector2(-5, 45), Vector2(17, 82),
		Vector2(-25, 85)], Color("aa5d36"))
	draw_colored_polygon([Vector2(-25, 85), Vector2(-5, 45), Vector2(17, 82)], Color("ffd283"))
	draw_colored_polygon([Vector2(-18, 85), Vector2(-5, 51), Vector2(8, 83)], Color("542e25"))
	draw_line(Vector2(-43, 47), Vector2(-83, 83), Color("c9a867"))
	draw_line(Vector2(-43, 47), Vector2(-5, 45), Color("ffda91"), 1.5, true)
	for radius in range(26, 9, -2): draw_circle(Vector2(42, 74), radius, Color("ff82220e"))
	draw_line(Vector2(32, 86), Vector2(52, 82), Color("995331"), 3.0, true)
	draw_line(Vector2(32, 82), Vector2(52, 86), Color("dd8440"), 3.0, true)
	draw_colored_polygon([Vector2(36, 82), Vector2(34, 71), Vector2(39, 74), Vector2(43, 60),
		Vector2(46, 73), Vector2(50, 68), Vector2(48, 82)], Color("ff8b35"))
	draw_colored_polygon([Vector2(38, 82), Vector2(42, 70), Vector2(46, 82)], Color("fff3af"))
	for ember in [Vector2(47, 56), Vector2(40, 49), Vector2(37, 62)]:
		draw_circle(ember, 0.9, Color("ffce75"))


func _pine(x: float, height: float) -> void:
	var ink := Color("0b2122")
	draw_line(Vector2(x, 80), Vector2(x, 80 - height * 0.5), ink, 2.0)
	for i in 3:
		var top := Vector2(x, 80 - height * (1 - i * 0.21))
		var base := top + Vector2.DOWN * height * 0.44
		var half_width := Vector2.RIGHT * height * (0.10 + i * 0.038)
		draw_colored_polygon([top, base - half_width, base + half_width], ink)
