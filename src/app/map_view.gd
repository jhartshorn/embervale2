extends Control

const Generator = preload("res://src/world/generator.gd")
var session: RefCounted
var world: Node3D
var pan = Vector2.ZERO
var zoom = 1.0

const PLACE_NAMES = {
	"inn": "Wayfarer's Rest", "reeve": "Reeve's office", "miller": "Mill",
	"carter": "Carter", "ferryman": "Ferry landing", "recipient": "Mere's End",
	"fane": "Sunken Fane", "stone": "Old waystone", "officer": "Hold officer",
	"bridge": "Wagon bridge", "causeway": "Northern causeway", "footbridge": "South footbridge",
	"keeper": "Fane keeper", "innkeeper": "Innkeeper", "cart": "Grain wagon",
}
const CASTLE_SITES = {
	"west_watchtower": {"name": "West watchtower", "position": Vector3(-165, 0, 20)},
	"east_watchtower": {"name": "East watchtower", "position": Vector3(120, 0, -5)},
	"fort": {"name": "River March Fort", "position": Vector3(150, 0, 100)},
}

# The session decides whether an objective's location is known. This resolver
# only converts that authorised stable ID into a current position in this space.
static func resolve_quest_marker(active_session: RefCounted, active_world: Node3D) -> Dictionary:
	if active_session == null or not is_instance_valid(active_world): return {}
	var id: String = active_session.marker_target()
	if id.is_empty(): return {}
	if active_session.data.space == "dungeon":
		if not id.begins_with("room/"): return {}
		var room_id = id.trim_prefix("room/")
		for room in active_session.manifest.rooms:
			if str(room.id) == room_id:
				return {"id": id, "position": Vector3(room.x, 0, room.z), "name": room_id.capitalize()}
		return {}
	if id.begins_with("room/"): return {}
	if id == "cart": return {"id": id, "position": active_session.cart_position(), "name": PLACE_NAMES.get(id, "Objective")}
	if active_world.npcs.has(id):
		var actor = active_world.npcs[id].node
		if is_instance_valid(actor): return {"id": id, "position": actor.global_position, "name": PLACE_NAMES.get(id, "Objective")}
	if active_session.manifest.positions.has(id):
		return {"id": id, "position": Generator.position(active_session.manifest, id), "name": PLACE_NAMES.get(id, "Objective")}
	if CASTLE_SITES.has(id): return {"id": id, "position": CASTLE_SITES[id].position, "name": CASTLE_SITES[id].name}
	return {}

func visible_quest_marker() -> Dictionary:
	return resolve_quest_marker(session, world)

func map_scale() -> float:
	if session.data.space == "dungeon": return minf(size.x / 95, size.y / 110) * zoom
	return minf(size.x / 460, size.y / 330) * zoom

func point(position: Vector3) -> Vector2:
	var offset = Vector2(position.x, position.z + (36 if session.data.space == "dungeon" else 0))
	return size / 2 + pan + offset * map_scale()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("202e28"))
	var marker = visible_quest_marker()
	if session.data.space == "dungeon":
		for room in session.manifest.rooms:
			if not "room/" + str(room.id) in session.data.discovered: continue
			var location = point(Vector3(room.x, 0, room.z))
			draw_rect(Rect2(location - Vector2.ONE * 7 * map_scale(), Vector2.ONE * 14 * map_scale()), Color("5b7362"))
			if marker.get("id", "") != "room/" + str(room.id):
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
			if marker.get("id", "") == id: continue
			var location = point(Generator.position(session.manifest, id))
			draw_circle(location, 4, Color("d3cbaa"))
			draw_string(ThemeDB.fallback_font, location + Vector2(7, -5), PLACE_NAMES[id], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("dbd6b6"))
		for id in CASTLE_SITES:
			if not id in session.data.discovered: continue
			if marker.get("id", "") == id: continue
			var site: Dictionary = CASTLE_SITES[id]
			var location = point(site.position)
			draw_circle(location, 4, Color("d3cbaa"))
			draw_string(ThemeDB.fallback_font, location + Vector2(7, -5), site.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("dbd6b6"))
	if not marker.is_empty():
		var lead = point(marker.position)
		if Rect2(Vector2.ZERO, size).grow(-12).has_point(lead):
			var diamond = PackedVector2Array([lead + Vector2(0, -8), lead + Vector2(8, 0), lead + Vector2(0, 8), lead + Vector2(-8, 0)])
			draw_colored_polygon(diamond, Color("f7de91"))
			draw_string(ThemeDB.fallback_font, lead + Vector2(12, 16), marker.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("f7de91"))
	var p: Array = session.data.position
	draw_circle(point(Vector3(p[0], p[1], p[2])), 6, Color("f1ca7b"))

func centre_player() -> void:
	var p: Array = session.data.position
	pan = Vector2.ZERO
	pan = size / 2 - point(Vector3(p[0], p[1], p[2]))
	queue_redraw()
