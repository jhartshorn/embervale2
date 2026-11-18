extends Control

const Generator = preload("res://src/world/generator.gd")
var session: RefCounted
var pan = Vector2.ZERO
var zoom = 1.0

func map_scale() -> float:
	if session.data.space == "dungeon": return minf(size.x / 95, size.y / 110) * zoom
	return minf(size.x / 460, size.y / 330) * zoom

func point(position: Vector3) -> Vector2:
	var offset = Vector2(position.x, position.z + (36 if session.data.space == "dungeon" else 0))
	return size / 2 + pan + offset * map_scale()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("202e28"))
	if session.data.space == "dungeon":
		for room in session.manifest.rooms:
			if not "room/" + str(room.id) in session.data.discovered: continue
			var location = point(Vector3(room.x, 0, room.z))
			draw_rect(Rect2(location - Vector2.ONE * 7 * map_scale(), Vector2.ONE * 14 * map_scale()), Color("5b7362"))
			draw_string(ThemeDB.fallback_font, location + Vector2(0, -5), room.id.capitalize(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("dbd6b6"))
	else:
		var centre = point(Vector3.ZERO)
		var water = Rect2(centre + Vector2(-14, -165) * map_scale(), Vector2(28, 330) * map_scale())
		draw_rect(water, Color("4b7777"))
		for id in ["bridge", "causeway", "footbridge"]:
			if not id in session.data.discovered: continue
			var pos = Generator.position(session.manifest, id)
			draw_line(point(pos + Vector3(-20, 0, 0)), point(pos + Vector3(20, 0, 0)), Color("ba9c64"), 4)
		for id in ["inn", "reeve", "miller", "carter", "ferryman", "recipient", "fane", "stone", "officer"]:
			if not id in session.data.discovered: continue
			var location = point(Generator.position(session.manifest, id))
			draw_circle(location, 4, Color("d3cbaa"))
			draw_string(ThemeDB.fallback_font, location + Vector2(7, -5), id.capitalize(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("dbd6b6"))
	var p: Array = session.data.position
	draw_circle(point(Vector3(p[0], p[1], p[2])), 6, Color("f1ca7b"))

func centre_player() -> void:
	var p: Array = session.data.position
	pan = Vector2.ZERO
	pan = size / 2 - point(Vector3(p[0], p[1], p[2]))
	queue_redraw()
