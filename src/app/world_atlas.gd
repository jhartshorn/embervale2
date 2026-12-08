extends Control

const CampaignTerrain = preload("res://src/world/campaign_terrain.gd")
const CoastalTraffic = preload("res://src/world/coastal_traffic.gd")
const InteractionCue = preload("res://src/world/interaction_cue.gd")
const RefugeMarker = preload("res://src/world/respawn_refuge_marker.gd")
const MapExploration = preload("res://src/game/map_exploration.gd")
const INK := Color("17231f")
const LAND := Color("293b35")
const PAPER := Color("fff4d9")
const GOLD := Color("ffd17a")
const DEATH_GOLD := Color("f8be58")
const DISPATCH := Color("a8e5dc")
const MAP_REFRESH := 0.15
const MAX_GRID_COORDINATE := 2147483647
const LANDMARK_SHAPES := {
	"inn": [Vector2(-1, -0.75), Vector2(-0.64, -0.75), Vector2(-0.64, -0.26),
		Vector2(0.7, -0.26), Vector2(1, 0), Vector2(1, 0.67), Vector2(0.64, 0.67),
		Vector2(0.64, 0.4), Vector2(-0.64, 0.4), Vector2(-0.64, 0.67), Vector2(-1, 0.67)],
	"hamlet": [Vector2(-1, -0.07), Vector2(0, -0.91), Vector2(1, -0.07),
		Vector2(0.73, -0.07), Vector2(0.73, 0.75), Vector2(-0.73, 0.75), Vector2(-0.73, -0.07)],
	"fort": [Vector2(-1, 0.8), Vector2(-1, -0.74), Vector2(-0.64, -0.74), Vector2(-0.64, -0.25),
		Vector2(-0.19, -0.25), Vector2(-0.19, -0.74), Vector2(0.19, -0.74), Vector2(0.19, -0.25),
		Vector2(0.64, -0.25), Vector2(0.64, -0.74), Vector2(1, -0.74), Vector2(1, 0.8)],
	"ruin": [Vector2(-0.92, 0.75), Vector2(-0.92, -0.14), Vector2(-0.62, -0.79), Vector2(0.62, -0.79),
		Vector2(0.92, -0.14), Vector2(0.92, 0.75), Vector2(0.4, 0.75), Vector2(0.4, -0.12),
		Vector2(0.23, -0.34), Vector2(-0.23, -0.34), Vector2(-0.4, -0.12), Vector2(-0.4, 0.75)],
	"crossing": [Vector2(-1, 0.5), Vector2(-1, -0.27), Vector2(-0.54, -0.7), Vector2(0.54, -0.7),
		Vector2(1, -0.27), Vector2(1, 0.5), Vector2(0.66, 0.5), Vector2(0.66, 0.03),
		Vector2(-0.66, 0.03), Vector2(-0.66, 0.5)],
	"waypost": [Vector2(-0.84, -0.77), Vector2(0.51, -0.77), Vector2(0.95, -0.34),
		Vector2(0.51, 0.09), Vector2(0.02, 0.09), Vector2(0.02, 0.95), Vector2(-0.39, 0.95),
		Vector2(-0.39, 0.09), Vector2(-0.84, 0.09)],
}
const DIAMOND := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]

var world: Node3D:
	set(value):
		world = value
		if _viewport != null and follow_player:
			_viewport.world_3d = world.get_world_3d() if is_instance_valid(world) else null
			_picture.visible = is_instance_valid(world)
			_refresh_in = 0.0
		_picture_world_area = Rect2()
		queue_redraw()
var follow_player := false
var text_scale := 1.0:
	set(value):
		if is_equal_approx(text_scale, value): return
		text_scale = value
		queue_redraw()
var draw_annotations := true
var span := 100.0
var min_span := 24.0
var max_span := 340.0
var centre := Vector2.ZERO
var area_name := "":
	set(value):
		if area_name == value: return
		area_name = value
		if draw_annotations: queue_redraw()
var landmarks: Array[Dictionary] = []:
	set(value):
		if landmarks == value: return
		landmarks = value
		if draw_annotations: queue_redraw()

var _viewport: SubViewport
var _camera: Camera3D
var _picture: TextureRect
var _frame: StyleBoxFlat
var _preview: Node3D
var _last_area := Rect2()
var _picture_world_area := Rect2()
var _last_cell_origin := PackedInt64Array()
var _last_explored_count := 0
var _last_player_pose := Vector3.INF
var _refresh_in := 0.0
var _preview_pending := false
var _dragging := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE if follow_player or not draw_annotations else MOUSE_FILTER_STOP
	if draw_annotations: centre_player()
	_frame = StyleBoxFlat.new()
	_frame.bg_color = Color.TRANSPARENT
	_frame.border_color = Color("9f8b62")
	_frame.set_border_width_all(2)
	_frame.set_corner_radius_all(5)
	_viewport = SubViewport.new()
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.gui_disable_input = true
	_viewport.positional_shadow_atlas_size = 0
	add_child(_viewport)
	if is_instance_valid(world):
		if not follow_player and "terrain" in world and world.terrain is CampaignTerrain:
			_create_preview(world.terrain)
		else:
			_viewport.world_3d = world.get_world_3d()
	_camera = Camera3D.new()
	# The atlas draws its own annotations. Waypost lettering and focus cues belong to the player view.
	_camera.cull_mask &= ~(CampaignTerrain.WAYPOST_LABEL_MASK | InteractionCue.SCENE_LAYER)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.far = 110.0
	_camera.rotation_degrees.x = -90.0
	_camera.environment = _map_environment()
	_viewport.add_child(_camera)
	_camera.make_current()

	_picture = TextureRect.new()
	_picture.show_behind_parent = true
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.texture = _viewport.get_texture()
	_picture.visible = is_instance_valid(world)
	add_child(_picture)
	resized.connect(_layout)
	visibility_changed.connect(_visibility_changed)
	theme_changed.connect(queue_redraw)
	_layout()


func _map_environment() -> Environment:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = LAND
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("eef1da")
	environment.ambient_light_energy = 0.82
	return environment


func _create_preview(terrain: Node3D) -> void:
	_viewport.own_world_3d = true
	_preview = CampaignTerrain.new()
	_preview.map_preview = true
	_preview.seed = terrain.seed
	_preview.coastal_plan = terrain.coastal_plan
	_preview.campaign_coast = terrain.campaign_coast
	_preview.district_attachment = terrain.district_attachment
	_preview.include_stone_circles = terrain.include_stone_circles
	_preview.stone_circle_records = terrain.stone_circle_records
	_preview.include_abandoned_mines = terrain.include_abandoned_mines
	_preview.abandoned_mine_records = terrain.abandoned_mine_records
	_preview.origin_chunk_x = terrain.origin_chunk_x
	_preview.origin_chunk_z = terrain.origin_chunk_z
	_viewport.add_child(_preview)
	var plan: RefCounted = terrain.coastal_plan
	var origin := Vector2(terrain._global_x(0.0), terrain._global_z(0.0))
	if terrain.campaign_coast != null:
		plan = terrain.campaign_coast.plan
		origin -= terrain.campaign_coast.CENTER
	if plan != null:
		var crossing := CoastalTraffic.new()
		crossing.bridge_only = true
		_viewport.add_child(crossing)
		crossing.configure(plan, origin)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	sun.light_color = Color("fff5dd")
	sun.light_energy = 0.55
	_viewport.add_child(sun)


func _map_rect() -> Rect2:
	var frame := Rect2(Vector2.ZERO, size)
	return frame.grow(-3.0) if draw_annotations else frame


func _layout() -> void:
	var area := _map_rect()
	_picture.position = area.position
	_picture.size = area.size
	# Match the projection to the UI rect even when capping render resolution.
	var resolution := area.size * minf(1.5, 1440.0 / maxf(1.0, area.size.x))
	_viewport.size = Vector2i(resolution.round()).max(Vector2i(2, 2))
	_picture_world_area = Rect2()
	_refresh_in = 0.0
	queue_redraw()


func _visibility_changed() -> void:
	_dragging = false
	_refresh_in = 0.0
	if not is_visible_in_tree():
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	elif draw_annotations:
		queue_redraw()


func _has_player() -> bool:
	return is_instance_valid(world) and is_instance_valid(world.player) and world.player.is_inside_tree()


func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	if not _has_player():
		if _last_player_pose != Vector3.INF:
			_last_player_pose = Vector3.INF
			queue_redraw()
		return
	var player_position: Vector3 = world.player.global_position
	if follow_player:
		centre = Vector2(player_position.x, player_position.z)
	var area := _map_rect()
	if not area.has_area() or span <= 0.0: return
	var extent := area.size * span / area.size.y
	var world_area := Rect2(centre - extent / 2.0, extent)
	var moved := not _last_area.is_equal_approx(world_area)
	if _preview != null and (moved or _preview_pending):
		_preview_pending = _preview.preview_area(world_area)
		if _preview.preview_changed: _refresh_in = 0.0
	var explored_count := MapExploration.cells(world).size()
	if explored_count != _last_explored_count:
		_last_explored_count = explored_count
		queue_redraw()
	if draw_annotations:
		var player_pose := Vector3(player_position.x, world.player.rotation.y, player_position.z)
		if world_area != _last_area or player_pose != _last_player_pose:
			_last_player_pose = player_pose
			queue_redraw()
	_last_area = world_area
	if follow_player: _refresh_in -= delta
	var cell_origin := MapExploration.cell_origin(world)
	var rebased := cell_origin != _last_cell_origin
	if _refresh_in <= 0.0 or rebased or (moved and not follow_player):
		_refresh_in = MAP_REFRESH
		_last_cell_origin = cell_origin
		_camera.position = Vector3(centre.x, 68.0, centre.y)
		_camera.size = span
		# The fog follows the camera used for this texture, including between minimap refreshes.
		var picture_extent := Vector2(float(_viewport.size.x) / _viewport.size.y, 1.0) * span
		var picture_world_area := Rect2(centre - picture_extent / 2.0, picture_extent)
		if rebased or _picture_world_area != picture_world_area:
			_picture_world_area = picture_world_area
			queue_redraw()
		if DisplayServer.get_name() != "headless":
			_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func world_to_map(position: Vector3) -> Vector2:
	var area := _map_rect()
	return area.get_center() + (Vector2(position.x, position.z) - centre) * area.size.y / span


func centre_player() -> void:
	if not _has_player(): return
	var position: Vector3 = world.player.global_position
	centre = Vector2(position.x, position.z)


func pan_by(screen_delta: Vector2) -> void:
	var height := _map_rect().size.y
	if height > 0.0:
		centre -= screen_delta * span / height


func zoom_by(factor: float, anchor: Vector2) -> void:
	var area := _map_rect()
	if not area.has_area() or factor <= 0.0: return
	var next_span := clampf(span / factor, min_span, max_span)
	centre += (anchor - area.get_center()) * (span - next_span) / area.size.y
	span = next_span


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					var direction := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
					zoom_by(pow(1.18, direction * maxf(event.factor, 1.0)), event.position)
					accept_event()
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE:
				_dragging = event.pressed
				accept_event()
	elif event is InputEventMouseMotion and _dragging:
		pan_by(event.relative)
		accept_event()


func _draw() -> void:
	var bounds := _map_rect()
	if not bounds.has_area(): return
	var explored := MapExploration.cells(world) if _has_player() else {}
	draw_shroud(self, bounds, _picture_world_area, explored)
	if not draw_annotations or _frame == null: return
	draw_style_box(_frame, Rect2(Vector2.ZERO, size))
	var compass_size := roundi(22 * text_scale)
	_draw_label(self, bounds.position + Vector2(10, compass_size + 5), "N", PAPER, compass_size)
	if not _has_player(): return
	var player_point := world_to_map(world.player.global_position)
	var visible_landmarks: Array[Dictionary] = []
	var dungeon := world.has_method("map_landmarks")
	for landmark in landmarks:
		var point := world_to_map(landmark.position)
		var tracked: bool = landmark.get("tracked", false)
		var dispatch: bool = landmark.get("dispatch", false)
		var kind: String = landmark.get("kind", "")
		var known: bool = landmark.get("known", false) or tracked or dispatch \
			or kind in ["death_gold", "active_respawn_refuge", "pump_running", "dungeon_shortcut"]
		if not known and not MapExploration.is_revealed(world, landmark.position): continue
		if follow_player and not dungeon and kind.is_empty() and not tracked and not dispatch: continue
		if not bounds.grow(-10.0).has_point(point):
			if kind == "death_gold":
				draw_death_gold(self, point, bounds)
			elif kind == "main_quest" or (tracked and follow_player):
				_draw_pointer(point.clamp(bounds.position + Vector2.ONE * 11.0, bounds.end - Vector2.ONE * 11.0),
					bounds.get_center().direction_to(point), DISPATCH if kind == "tracked_quest" else GOLD)
			continue
		visible_landmarks.append({
			"point": point, "name": landmark.name, "kind": kind, "tracked": tracked, "dispatch": dispatch,
		})
	if follow_player:
		draw_local_landmarks(self, visible_landmarks, bounds, player_point, area_name, text_scale)
	else:
		var occupied := _label_obstacles(bounds, player_point, text_scale)
		# Draw prominent locations over ordinary landmarks and place their labels first.
		visible_landmarks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return _landmark_priority(a) < _landmark_priority(b))
		for landmark in visible_landmarks:
			var radius := 8.0 if landmark.tracked else (7.0 if landmark.dispatch else 5.0)
			var colour := _landmark_colour(landmark)
			_draw_landmark(self, landmark.point, landmark.kind, radius, colour, landmark.tracked)
		visible_landmarks.reverse()
		for landmark in visible_landmarks:
			_try_label(self, landmark.point, landmark.name, _landmark_colour(landmark),
				20 if landmark.tracked or landmark.kind == "active_respawn_refuge" else 17, bounds, occupied)
	if bounds.grow(-13.0).has_point(player_point):
		_draw_pointer(player_point, Vector2.UP.rotated(-world.player.rotation.y), PAPER)


static func draw_shroud(canvas: Control, bounds: Rect2, world_area: Rect2, cells: Dictionary) -> void:
	if not bounds.has_area(): return
	if not world_area.has_area() or cells.is_empty():
		canvas.draw_rect(bounds, Color.BLACK)
		return
	var grid_start := (world_area.position / MapExploration.CELL_SIZE).floor()
	var grid_end := (world_area.end / MapExploration.CELL_SIZE).ceil()
	var grid_size := grid_end - grid_start
	# The road overview can span farther than the local 32-bit drawing grid.
	if not grid_start.is_finite() or not grid_end.is_finite() \
			or minf(grid_start.x, grid_start.y) < -MAX_GRID_COORDINATE \
			or maxf(grid_end.x, grid_end.y) > MAX_GRID_COORDINATE \
			or maxf(grid_size.x, grid_size.y) > MAX_GRID_COORDINATE:
		canvas.draw_rect(bounds, Color.BLACK)
		return
	var first := Vector2i(grid_start)
	var end := Vector2i(grid_end)
	var visible := Rect2i(first, end - first)
	var revealed := _visible_explored_cells(visible, cells)
	if revealed.is_empty():
		canvas.draw_rect(bounds, Color.BLACK)
		return
	var scale := bounds.size / world_area.size
	# Fill the gaps between revealed cells and the full strips between their rows.
	var row := first.y - 1
	var next_x := end.x
	for cell in revealed:
		if cell.y != row:
			_draw_shroud_block(canvas, bounds.position, world_area, scale, Rect2i(next_x, row, end.x - next_x, 1))
			_draw_shroud_block(canvas, bounds.position, world_area, scale,
				Rect2i(first.x, row + 1, visible.size.x, cell.y - row - 1))
			row = cell.y
			next_x = first.x
		_draw_shroud_block(canvas, bounds.position, world_area, scale, Rect2i(next_x, row, cell.x - next_x, 1))
		next_x = cell.x + 1
	_draw_shroud_block(canvas, bounds.position, world_area, scale, Rect2i(next_x, row, end.x - next_x, 1))
	_draw_shroud_block(canvas, bounds.position, world_area, scale,
		Rect2i(first.x, row + 1, visible.size.x, end.y - row - 1))


static func _visible_explored_cells(visible: Rect2i, cells: Dictionary) -> Array[Vector2i]:
	var revealed: Array[Vector2i] = []
	if cells.size() < visible.size.x * visible.size.y:
		for cell: Vector2i in cells:
			if visible.has_point(cell): revealed.append(cell)
		revealed.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	else:
		for z in range(visible.position.y, visible.end.y):
			for x in range(visible.position.x, visible.end.x):
				var cell := Vector2i(x, z)
				if cells.has(cell): revealed.append(cell)
	return revealed


static func _draw_shroud_block(canvas: Control, screen_origin: Vector2, world_area: Rect2, scale: Vector2,
		block: Rect2i) -> void:
	if not block.has_area(): return
	var world_block := Rect2(Vector2(block.position) * MapExploration.CELL_SIZE,
		Vector2(block.size) * MapExploration.CELL_SIZE).intersection(world_area)
	canvas.draw_rect(Rect2(screen_origin + (world_block.position - world_area.position) * scale,
		world_block.size * scale), Color.BLACK)


static func draw_local_landmarks(canvas: Control, markers: Array[Dictionary], bounds: Rect2,
		player_point: Vector2, current_name: String, text_scale := 1.0) -> void:
	var ordered := markers.duplicate()
	# Keep prominent locations readable when two sites project to the same place.
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_priority := _landmark_priority(a)
		var b_priority := _landmark_priority(b)
		if a_priority != b_priority: return a_priority > b_priority
		return player_point.distance_squared_to(a.point) < player_point.distance_squared_to(b.point))
	var icons: Array[Rect2] = []
	var shown: Array[Dictionary] = []
	var occupied := _label_obstacles(bounds, player_point, text_scale)
	for marker in ordered:
		var radius := 8.0 if marker.tracked else 6.5
		var marker_radius := 10.0 if marker.kind in ["death_gold", "active_respawn_refuge"] else radius
		var extent := Vector2.ONE * (marker_radius + 1.5)
		var footprint := Rect2(marker.point - extent, extent * 2.0)
		if not bounds.encloses(footprint) or icons.any(func(other: Rect2): return footprint.intersects(other)): continue
		icons.append(footprint)
		shown.append(marker)
		var colour := _landmark_colour(marker)
		_draw_landmark(canvas, marker.point, marker.kind, radius, colour, marker.tracked)
	occupied.append_array(icons)
	var area := current_name.replace("’", "'").to_lower()
	for marker in shown:
		if marker.kind.is_empty() or marker.name.replace("’", "'").to_lower() == area: continue
		var colour := _landmark_colour(marker)
		if _try_label(canvas, marker.point, marker.name, colour, roundi(15 * text_scale), bounds, occupied): break


static func _landmark_priority(marker: Dictionary) -> int:
	if marker.kind == "main_quest": return 5
	if marker.kind == "death_gold": return 4
	if marker.kind == "active_respawn_refuge": return 3
	return 2 if marker.tracked else (1 if marker.dispatch else 0)


static func _label_obstacles(bounds: Rect2, player_point: Vector2, text_scale: float) -> Array[Rect2]:
	var compass_extent := 12.0 + 22.0 * text_scale
	var occupied: Array[Rect2] = [Rect2(bounds.position, Vector2.ONE * compass_extent)]
	if bounds.grow(-13.0).has_point(player_point):
		occupied.append(Rect2(player_point - Vector2.ONE * 13.0, Vector2.ONE * 26.0))
	return occupied


static func _try_label(canvas: Control, point: Vector2, name: String, colour: Color, font_size: int,
		bounds: Rect2, occupied: Array[Rect2]) -> bool:
	if name.is_empty(): return false
	var font := canvas.get_theme_default_font()
	var text_size := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	for offset in [Vector2(12.0, -text_size.y / 2.0), Vector2(-12.0 - text_size.x, -text_size.y / 2.0),
			Vector2(-text_size.x / 2.0, -14.0 - text_size.y), Vector2(-text_size.x / 2.0, 14.0)]:
		var label := Rect2(point + offset, text_size).grow(2.0)
		if not bounds.encloses(label) or occupied.any(func(other: Rect2): return label.intersects(other)): continue
		occupied.append(label)
		_draw_label(canvas, point + offset + Vector2(0.0, font.get_ascent(font_size)), name, colour, font_size)
		return true
	return false


static func _draw_label(canvas: Control, at: Vector2, copy: String, colour: Color, font_size: int) -> void:
	var font := canvas.get_theme_default_font()
	canvas.draw_string_outline(font, at, copy, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, INK)
	canvas.draw_string(font, at, copy, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)


static func _landmark_colour(marker: Dictionary) -> Color:
	if marker.kind == "death_gold": return DEATH_GOLD
	if marker.kind in ["respawn_refuge", "active_respawn_refuge"]:
		return refuge_colour(marker.kind == "active_respawn_refuge")
	if marker.kind == "tracked_quest": return DISPATCH
	if marker.tracked or marker.kind in ["dungeon_objective", "dungeon_shortcut"]: return GOLD
	if marker.dispatch or marker.kind == "pump_running": return DISPATCH
	return PAPER


static func _draw_landmark(canvas: Control, point: Vector2, kind: String, radius: float, colour: Color, tracked: bool) -> void:
	if kind == "death_gold":
		_draw_death_gold_coin(canvas, point)
		return
	if kind in ["respawn_refuge", "active_respawn_refuge"]:
		draw_refuge(canvas, point, kind == "active_respawn_refuge")
		return
	if kind == "mill" and not tracked:
		canvas.draw_circle(point, radius + 1.25, INK, true, -1.0, true)
		canvas.draw_circle(point, radius - 0.5, colour, false, 2.0, true)
		canvas.draw_line(point - Vector2.ONE * radius * 0.65, point + Vector2.ONE * radius * 0.65, colour, 1.5, true)
		canvas.draw_line(point - Vector2(1, -1) * radius * 0.65, point + Vector2(1, -1) * radius * 0.65, colour, 1.5, true)
		return
	if kind == "pump_idle" or kind == "pump_running":
		var running := kind == "pump_running"
		canvas.draw_circle(point, radius, colour, running, -1.0 if running else 2.0, true)
		return
	if kind == "mine" or kind == "dungeon_shortcut":
		var arch := PackedVector2Array()
		if kind == "mine":
			for corner in [Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1)]:
				arch.append(point + corner * radius)
		else:
			arch.append(point + Vector2(-radius, radius))
			for index in 9:
				arch.append(point + Vector2.from_angle(PI + float(index) * PI / 8.0) * radius)
			arch.append(point + Vector2(radius, radius))
		canvas.draw_polyline(arch, INK, 4.0, true)
		canvas.draw_polyline(arch, colour, 2.0, true)
		return
	var vertices := PackedVector2Array()
	var shape: Array = DIAMOND if tracked else LANDMARK_SHAPES.get(kind, DIAMOND)
	for vertex: Vector2 in shape:
		vertices.append(point + vertex * radius)
	canvas.draw_colored_polygon(vertices, colour)
	vertices.append(vertices[0])
	canvas.draw_polyline(vertices, INK, 1.8, true)
	if kind == "inn" and not tracked:
		canvas.draw_circle(point + Vector2(-0.33, -0.45) * radius, radius * 0.16, colour, true, -1.0, true)


static func refuge_colour(active: bool) -> Color:
	return RefugeMarker.ACTIVE_COLOUR if active else RefugeMarker.INACTIVE_COLOUR


static func draw_refuge(canvas: Control, point: Vector2, active: bool) -> void:
	var radius := 9.5 if active else 7.0
	var colour := refuge_colour(active)
	canvas.draw_circle(point, radius + 1.5, INK, true, -1.0, true)
	if active:
		canvas.draw_circle(point, radius, colour, false, 1.6, true)
	var flame := PackedVector2Array()
	for vertex: Vector2 in RefugeMarker.FLAME_SHAPE:
		flame.append(point + vertex * radius * 0.72 - Vector2(0, 0.6))
	canvas.draw_colored_polygon(flame, colour)
	var base := point + Vector2(0, radius * 0.60)
	canvas.draw_line(base - Vector2(radius * 0.44, 0), base + Vector2(radius * 0.44, 0), colour, 1.5, true)


static func draw_death_gold(canvas: Control, point: Vector2, bounds: Rect2) -> void:
	if bounds.grow(-10.0).has_point(point):
		_draw_death_gold_coin(canvas, point)
		return
	var inner := bounds.grow(-15.0)
	if not inner.has_area(): return
	var centre := inner.get_center()
	var direction := centre.direction_to(point)
	if direction.is_zero_approx(): return
	var half_extent := inner.size * 0.5
	var edge_distance := minf(half_extent.x / maxf(absf(direction.x), 0.0001),
		half_extent.y / maxf(absf(direction.y), 0.0001))
	var marker := centre + direction * edge_distance
	var side := direction.orthogonal()
	var arrow := PackedVector2Array([marker + direction * 14.0,
		marker + direction * 7.0 + side * 5.0, marker + direction * 7.0 - side * 5.0])
	canvas.draw_colored_polygon(arrow, DEATH_GOLD)
	arrow.append(arrow[0])
	canvas.draw_polyline(arrow, INK, 1.5, true)
	_draw_death_gold_coin(canvas, marker)


static func _draw_death_gold_coin(canvas: Control, point: Vector2) -> void:
	canvas.draw_circle(point, 8.5, INK, true, -1.0, true)
	canvas.draw_circle(point, 6.5, DEATH_GOLD, false, 2.0, true)
	canvas.draw_line(point + Vector2.UP * 3.0, point + Vector2.DOWN * 3.0, DEATH_GOLD, 2.0, true)


func _draw_pointer(point: Vector2, forward: Vector2, colour: Color) -> void:
	var side := forward.orthogonal()
	_polygon(PackedVector2Array([point + forward * 11.0, point - forward * 7.0 + side * 7.0,
		point - forward * 4.0, point - forward * 7.0 - side * 7.0]), colour)


func _polygon(shape: PackedVector2Array, colour: Color) -> void:
	draw_colored_polygon(shape, colour)
	shape.append(shape[0])
	draw_polyline(shape, INK, 2.5, true)
