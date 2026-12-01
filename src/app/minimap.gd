extends Control

# A north-up local map. This is a view of the current scene and discovery
# state, not a second saved map or a source of quest information.
const Generator = preload("res://src/world/generator.gd")
const MapView = preload("res://src/app/map_view.gd")
const SURFACE_IDS = MapView.SURFACE_IDS + MapView.CROSSING_IDS
const SURFACE_SCALE = 1.55
const DUNGEON_SCALE = 2.4
var app: Node
var refresh_timer = 0.0
var frame_style: StyleBoxFlat
var atlas: Control

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	frame_style = MapView.map_frame()
	resized.connect(_update_view)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	refresh_timer -= delta
	if refresh_timer <= 0.0:
		refresh_timer = 0.1
		_update_view()

func _has_world() -> bool:
	return is_instance_valid(app) and app.session != null and is_instance_valid(app.world) and is_instance_valid(app.world.player)

func _map_scale() -> float:
	return DUNGEON_SCALE if app.session.data.space in ["dungeon", "hush"] else SURFACE_SCALE

func _update_view() -> void:
	var show_atlas: bool = _has_world() and app.session.data.space != "dungeon"
	if is_instance_valid(atlas) and (not show_atlas or atlas.world != app.world):
		remove_child(atlas)
		atlas.queue_free()
		atlas = null
	if show_atlas and size.y > 2.0 * MapView.FRAME_WIDTH:
		if not is_instance_valid(atlas):
			atlas = MapView.new_atlas(app.world, true)
			add_child(atlas)
		atlas.span = (size.y - 2.0 * MapView.FRAME_WIDTH) / _map_scale()
	queue_redraw()

func map_rect() -> Rect2:
	return Rect2(Vector2.ONE * MapView.INSET, size - Vector2.ONE * MapView.INSET * 2.0)

func point(position: Vector3) -> Vector2:
	if not _has_world(): return size / 2.0
	var player: Vector3 = app.world.player.global_position
	return size / 2.0 + Vector2(position.x - player.x, position.z - player.z) * _map_scale()

func visible_landmarks() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _has_world(): return result
	var discovered: Array = app.session.data.discovered
	if app.session.data.space == "hush": return MapView.hush_landmarks(app.world)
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

# Keep the off-screen quest indicator within the frame.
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
	if not is_instance_valid(atlas): draw_rect(Rect2(Vector2.ZERO, size), MapView.LAND)
	if frame_style != null: draw_style_box(frame_style, Rect2(Vector2.ZERO, size))
	if not bounds.has_area() or not _has_world(): return
	if app.session.data.space == "dungeon":
		for landmark in visible_landmarks():
			var centre = point(landmark.position)
			var room_bounds = Rect2(centre - Vector2.ONE * 7.0 * DUNGEON_SCALE, Vector2.ONE * 14.0 * DUNGEON_SCALE).intersection(bounds)
			if room_bounds.has_area(): draw_rect(room_bounds, MapView.ROOM)
	else:
		for landmark in visible_landmarks():
			var location = point(landmark.position)
			if bounds.grow(-5.0).has_point(location):
				draw_circle(location, 5, MapView.INK, true, -1, true)
				draw_circle(location, 3.5, MapView.LANDMARK, true, -1, true)
	MapView.draw_north(self, bounds)
	var marker = visible_quest_marker()
	if not marker.is_empty():
		var location = point(marker.position)
		var marker_bounds = bounds.grow(-11.0)
		if marker_bounds.has_point(location):
			MapView.draw_objective(self, location)
		else:
			var clipped = _clip_line(size / 2.0, location, marker_bounds)
			if clipped.size() == 2:
				location = clipped[1]
				var direction = (location - size / 2.0).normalized()
				var side = direction.orthogonal()
				MapView.draw_icon(self, PackedVector2Array([location + direction * 8, location - direction * 6 + side * 6, location - direction * 6 - side * 6]), MapView.OBJECTIVE)
	MapView.draw_player(self, size / 2.0, app.world.player.rotation.y)
