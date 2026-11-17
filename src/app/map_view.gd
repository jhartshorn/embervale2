extends Control

const Generator = preload("res://src/world/generator.gd")
var session: RefCounted

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("202e28"))
	var scale_factor = minf(size.x / 460, size.y / 330)
	var centre = size / 2
	var water = Rect2(centre + Vector2(-14, -165) * scale_factor, Vector2(28, 330) * scale_factor)
	draw_rect(water, Color("4b7777"))
	for id in ["bridge", "causeway", "footbridge"]:
		var pos = Generator.position(session.manifest, id)
		var y = centre.y + pos.z * scale_factor
		draw_line(Vector2(centre.x - 20 * scale_factor, y), Vector2(centre.x + 20 * scale_factor, y), Color("ba9c64"), 4)
	for id in ["inn", "reeve", "miller", "ferryman", "recipient", "fane", "stone", "officer"]:
		if not id in session.data.discovered: continue
		var pos = Generator.position(session.manifest, id)
		var at = centre + Vector2(pos.x, pos.z) * scale_factor
		draw_circle(at, 4, Color("d3cbaa"))
		draw_string(ThemeDB.fallback_font, at + Vector2(7, -5), id.capitalize(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("dbd6b6"))
	var p: Array = session.data.position
	if session.data.space == "surface": draw_circle(centre + Vector2(p[0], p[2]) * scale_factor, 6, Color("f1ca7b"))
	else: draw_string(ThemeDB.fallback_font, Vector2(24, 32), "Below the Sunken Fane", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("e4d1a4"))
