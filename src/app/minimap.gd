extends Control

# A north-up local map. This is a view of the current scene and discovery
# state, not a second saved map or a source of quest information.
const Generator = preload("res://src/world/generator.gd")
const MapView = preload("res://src/app/map_view.gd")
const SURFACE_IDS = ["inn", "reeve", "miller", "carter", "ferryman", "recipient", "fane", "stone", "officer", "bridge", "causeway", "footbridge"]
const SURFACE_SCALE = 1.55
const DUNGEON_SCALE = 2.4
const INSET = 8.0
var app: Node
var refresh_timer = 0.0
var frame_style: StyleBoxFlat

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	frame_style = StyleBoxFlat.new()
	frame_style.bg_color = Color("142b26")
	frame_style.border_color = Color("d7b876")
	frame_style.set_border_width_all(2)
	frame_style.set_corner_radius_all(6)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	refresh_timer -= delta
	if refresh_timer <= 0.0:
		refresh_timer = 0.1
		queue_redraw()

func map_rect() -> Rect2:
	return Rect2(Vector2(INSET, INSET), size - Vector2.ONE * INSET * 2.0)

func point(position: Vector3) -> Vector2:
	if not is_instance_valid(app) or not is_instance_valid(app.world) or not is_instance_valid(app.world.player) or app.session == null:
		return size / 2.0
	var player: Vector3 = app.world.player.global_position
	var scale_factor = DUNGEON_SCALE if app.session.data.space == "dungeon" else SURFACE_SCALE
	return size / 2.0 + Vector2(position.x - player.x, position.z - player.z) * scale_factor

func visible_landmarks() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not is_instance_valid(app) or not is_instance_valid(app.world) or not is_instance_valid(app.world.player) or app.session == null:
		return result
	var discovered: Array = app.session.data.discovered
	if app.session.data.space == "dungeon":
		for room in app.session.manifest.rooms:
			var id = "room/" + str(room.id)
			if id in discovered:
				result.append({"id": id, "position": Vector3(room.x, 0, room.z)})
	else:
		for id in SURFACE_IDS:
			if id in discovered and app.session.manifest.positions.has(id):
				result.append({"id": id, "position": Generator.position(app.session.manifest, id)})
		for id in MapView.CASTLE_SITES:
			if id in discovered:
				result.append({"id": id, "position": MapView.CASTLE_SITES[id].position})
	return result

func visible_quest_marker() -> Dictionary:
	if not is_instance_valid(app) or app.session == null or not is_instance_valid(app.world): return {}
	return MapView.resolve_quest_marker(app.session, app.world)

# Clip roads explicitly: the map's own draw commands are not clipped by
# Control.clip_contents, and long seeded roads may start outside the view.
func _clip_line(a: Vector2, b: Vector2, bounds: Rect2) -> PackedVector2Array:
	var d = b - a
	var low = 0.0
	var high = 1.0
	for axis in 2:
		var lo = bounds.position[axis]
		var hi = bounds.end[axis]
		if absf(d[axis]) < 0.00001:
			if a[axis] < lo or a[axis] > hi: return PackedVector2Array()
		else:
			var t1 = (lo - a[axis]) / d[axis]
			var t2 = (hi - a[axis]) / d[axis]
			low = maxf(low, minf(t1, t2))
			high = minf(high, maxf(t1, t2))
			if low > high: return PackedVector2Array()
	return PackedVector2Array([a + d * low, a + d * high])

func _draw() -> void:
	var bounds = map_rect()
	# A small framed map echoes the menu's pine-and-brass treatment while
	# leaving the existing map bounds, markers and touch-free HUD unchanged.
	if frame_style != null: draw_style_box(frame_style, Rect2(Vector2.ZERO, size))
	draw_rect(bounds.grow(2.0), Color("4e5b42"), false, 1.0)
	if not is_instance_valid(app) or not is_instance_valid(app.world) or not is_instance_valid(app.world.player) or app.session == null: return
	var dungeon = app.session.data.space == "dungeon"
	draw_rect(bounds, Color("263c33") if dungeon else Color("526c4d"))
	if dungeon:
		for landmark in visible_landmarks():
			var centre = point(landmark.position)
			var room_bounds = Rect2(centre - Vector2.ONE * 7.0 * DUNGEON_SCALE, Vector2.ONE * 14.0 * DUNGEON_SCALE).intersection(bounds)
			if room_bounds.has_area(): draw_rect(room_bounds, Color("819786"))
	else:
		# Surface district terrain spans a straight north-south river.
		var river_left = point(Vector3(-14, 0, 0)).x
		var river_right = point(Vector3(14, 0, 0)).x
		var left = maxf(bounds.position.x, river_left)
		var right = minf(bounds.end.x, river_right)
		if left < right: draw_rect(Rect2(Vector2(left, bounds.position.y), Vector2(right - left, bounds.size.y)), Color("527f7d"))
		for road in app.world.road_paths:
			var points: PackedVector3Array = road.points
			for i in range(1, points.size()):
				var clipped = _clip_line(point(points[i - 1]), point(points[i]), bounds.grow(-2.0))
				if clipped.size() == 2: draw_line(clipped[0], clipped[1], Color("ceb78a"), 2.5, true)
		for id in ["bridge", "causeway", "footbridge"]:
			if id not in app.session.data.discovered: continue
			var location: Vector3 = Generator.position(app.session.manifest, id)
			var clipped = _clip_line(point(location + Vector3(-17, 0, 0)), point(location + Vector3(17, 0, 0)), bounds.grow(-2.0))
			if clipped.size() == 2: draw_line(clipped[0], clipped[1], Color("e0c798"), 3.0, true)
		for landmark in visible_landmarks():
			var location = point(landmark.position)
			if bounds.grow(-5.0).has_point(location): draw_circle(location, 3.5, Color("f4e3b7"))
	var marker = visible_quest_marker()
	if not marker.is_empty():
		var location = point(marker.position)
		var marker_bounds = bounds.grow(-8.0)
		var offscreen = not marker_bounds.has_point(location)
		if offscreen:
			var clipped = _clip_line(size / 2.0, location, marker_bounds)
			if clipped.size() == 2: location = clipped[1]
		var icon: PackedVector2Array
		if offscreen:
			var direction = (location - size / 2.0).normalized()
			var tangent = Vector2(-direction.y, direction.x)
			icon = PackedVector2Array([location + direction * 6, location - direction * 5 + tangent * 5, location - direction * 5 - tangent * 5])
		else:
			icon = PackedVector2Array([location + Vector2(0, -6), location + Vector2(6, 0), location + Vector2(0, 6), location + Vector2(-6, 0)])
		draw_colored_polygon(icon, Color("efbd64"))
		var outline = icon.duplicate()
		outline.append(icon[0])
		draw_polyline(outline, Color("352818"), 1.5, true)
	# Facing follows the actual character and is independent of camera motion.
	var yaw: float = app.world.player.rotation.y
	var forward = Vector2(-sin(yaw), -cos(yaw))
	var side = Vector2(-forward.y, forward.x)
	var center = size / 2.0
	draw_colored_polygon(PackedVector2Array([center + forward * 7.0, center - forward * 5.0 + side * 4.0, center - forward * 5.0 - side * 4.0]), Color("fff2cf"))
	draw_string(get_theme_default_font(), Vector2(bounds.position.x + 5, bounds.position.y + 15), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("f4ecd7"))
