extends Control

const Generator = preload("res://src/world/generator.gd")
var session: RefCounted
var world: Node3D
var pan = Vector2.ZERO
var zoom = 1.0
var frame_style: StyleBoxFlat

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	frame_style = StyleBoxFlat.new()
	frame_style.bg_color = Color("20372e")
	frame_style.border_color = Color("d7b876")
	frame_style.set_border_width_all(2)
	frame_style.set_corner_radius_all(6)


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

# A Control's own draw commands are not clipped by clip_contents. Keep panned
# map content and labels inside the frame rather than painting over menus.
func _clip_line(a: Vector2, b: Vector2, bounds: Rect2) -> PackedVector2Array:
	var delta = b - a
	var low = 0.0
	var high = 1.0
	for axis in 2:
		var lo = bounds.position[axis]
		var hi = bounds.end[axis]
		if absf(delta[axis]) < 0.00001:
			if a[axis] < lo or a[axis] > hi: return PackedVector2Array()
		else:
			var t1 = (lo - a[axis]) / delta[axis]
			var t2 = (hi - a[axis]) / delta[axis]
			low = maxf(low, minf(t1, t2))
			high = minf(high, maxf(t1, t2))
			if low > high: return PackedVector2Array()
	return PackedVector2Array([a + delta * low, a + delta * high])

func _map_label(at: Vector2, label: String, font_size: int, colour: Color, bounds: Rect2, occupied: Array[Rect2]) -> void:
	var font = get_theme_default_font()
	var available = bounds.end.x - at.x
	if at.x < bounds.position.x or available < 20.0: return
	var text = label
	while not text.is_empty() and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > available:
		text = text.left(text.length() - 1)
	if text.length() < label.length():
		while not text.is_empty() and font.get_string_size(text + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > available:
			text = text.left(text.length() - 1)
		text += "…"
	if text.is_empty(): return
	var text_width = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	# Neighbouring settlements can be only a few pixels apart. Try a few
	# nearby lines so their names stay legible instead of drawing atop each other.
	for shift in [0.0, 20.0, -20.0, 40.0, -40.0, 60.0, -60.0]:
		var pos = at + Vector2(0, shift)
		var area = Rect2(pos - Vector2(0, font_size), Vector2(text_width, font_size + 4.0))
		if not bounds.encloses(area): continue
		var overlap = false
		for other in occupied:
			if area.intersects(other): overlap = true; break
		if overlap: continue
		occupied.append(area)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)
		return

func _draw() -> void:
	# The full map uses the same framed surface as the local map and menus.
	if frame_style != null: draw_style_box(frame_style, Rect2(Vector2.ZERO, size))
	draw_rect(Rect2(Vector2(5, 5), size - Vector2(10, 10)), Color("516b53"), false, 1.0)
	var bounds = Rect2(Vector2(8, 8), size - Vector2(16, 16))
	var marker = visible_quest_marker()
	var labels: Array[Rect2] = []
	# Leave space for the tracked objective label before placing other names.
	if not marker.is_empty():
		var objective = point(marker.position)
		if bounds.grow(-4).has_point(objective):
			var label_width = get_theme_default_font().get_string_size(marker.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
			labels.append(Rect2(objective + Vector2(10, -5), Vector2(label_width + 3, 25)))
	if session.data.space == "dungeon":
		for room in session.manifest.rooms:
			if not "room/" + str(room.id) in session.data.discovered: continue
			var location = point(Vector3(room.x, 0, room.z))
			var visible_room = Rect2(location - Vector2.ONE * 7 * map_scale(), Vector2.ONE * 14 * map_scale()).intersection(bounds)
			if visible_room.has_area(): draw_rect(visible_room, Color("6b8270"))
			if marker.get("id", "") != "room/" + str(room.id):
				_map_label(location + Vector2(0, -5), room.id.capitalize(), 16, Color("f4ecd7"), bounds, labels)
	else:
		var centre = point(Vector3.ZERO)
		var water = Rect2(centre + Vector2(-14, -165) * map_scale(), Vector2(28, 330) * map_scale())
		water = water.intersection(bounds)
		if water.has_area(): draw_rect(water, Color("527f7d"))
		for id in ["bridge", "causeway", "footbridge"]:
			if not id in session.data.discovered: continue
			var pos = Generator.position(session.manifest, id)
			var line = _clip_line(point(pos + Vector3(-20, 0, 0)), point(pos + Vector3(20, 0, 0)), bounds.grow(-3))
			if line.size() == 2: draw_line(line[0], line[1], Color("d2b786"), 4)
		for id in ["inn", "reeve", "miller", "carter", "ferryman", "recipient", "fane", "stone", "officer"]:
			if not id in session.data.discovered: continue
			if marker.get("id", "") == id: continue
			var location = point(Generator.position(session.manifest, id))
			if bounds.grow(-5).has_point(location): draw_circle(location, 4, Color("f4e3b7"))
			_map_label(location + Vector2(7, -5), PLACE_NAMES[id], 16, Color("f4ecd7"), bounds, labels)
		for id in CASTLE_SITES:
			if not id in session.data.discovered: continue
			if marker.get("id", "") == id: continue
			var site: Dictionary = CASTLE_SITES[id]
			var location = point(site.position)
			if bounds.grow(-5).has_point(location): draw_circle(location, 4, Color("f4e3b7"))
			_map_label(location + Vector2(7, -5), site.name, 16, Color("f4ecd7"), bounds, labels)
	if not marker.is_empty():
		var lead = point(marker.position)
		if Rect2(Vector2.ZERO, size).grow(-12).has_point(lead):
			var diamond = PackedVector2Array([lead + Vector2(0, -8), lead + Vector2(8, 0), lead + Vector2(0, 8), lead + Vector2(-8, 0)])
			draw_colored_polygon(diamond, Color("efcf8c"))
			# Remove the reserved rectangle so the tracked label can occupy it.
			if not labels.is_empty(): labels.remove_at(0)
			_map_label(lead + Vector2(12, 16), marker.name, 19, Color("efcf8c"), bounds, labels)
	var p: Array = session.data.position
	var player_point = point(Vector3(p[0], p[1], p[2]))
	if bounds.grow(-7).has_point(player_point): draw_circle(player_point, 6, Color("f4d18e"))

func centre_player() -> void:
	var p: Array = session.data.position
	pan = Vector2.ZERO
	pan = size / 2 - point(Vector3(p[0], p[1], p[2]))
	queue_redraw()
