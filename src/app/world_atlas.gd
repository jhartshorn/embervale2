extends Control

const CampaignTerrain = preload("res://src/world/campaign_terrain.gd")
const CoastalTraffic = preload("res://src/world/coastal_traffic.gd")
const INK := Color("17231f")
const LAND := Color("293b35")
const PAPER := Color("fff4d9")
const GOLD := Color("ffd17a")
const DISPATCH := Color("a8e5dc")
const MAP_REFRESH := 0.15

var world: Node3D:
	set(value):
		world = value
		if _viewport != null and follow_player:
			_viewport.world_3d = world.get_world_3d() if is_instance_valid(world) else null
			_picture.visible = is_instance_valid(world)
			_refresh_in = 0.0
		if draw_annotations: queue_redraw()
var follow_player := false
var draw_annotations := true
var span := 100.0
var min_span := 24.0
var max_span := 340.0
var centre := Vector2.ZERO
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
	# The atlas draws its own map labels. Keep physical sign lettering in the player view.
	_camera.cull_mask &= ~CampaignTerrain.WAYPOST_LABEL_MASK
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
		_refresh_in = 0.0
	var camera_position := Vector3(centre.x, 68.0, centre.y)
	if _camera.position != camera_position: _camera.position = camera_position
	if _camera.size != span: _camera.size = span
	if draw_annotations:
		var player_pose := Vector3(player_position.x, world.player.rotation.y, player_position.z)
		if world_area != _last_area or player_pose != _last_player_pose:
			_last_player_pose = player_pose
			queue_redraw()
	_last_area = world_area
	if follow_player: _refresh_in -= delta
	if _refresh_in <= 0.0 or (moved and not follow_player):
		_refresh_in = MAP_REFRESH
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
	if not draw_annotations or _frame == null: return
	var bounds := _map_rect()
	if not bounds.has_area(): return
	draw_style_box(_frame, Rect2(Vector2.ZERO, size))
	_label(bounds.position + Vector2(10, 27), "N", PAPER, 22)
	if not _has_player(): return
	var occupied: Array[Rect2] = [Rect2(bounds.position, Vector2(34, 34))]
	var player_point := world_to_map(world.player.global_position)
	var detail := not follow_player
	if bounds.grow(-13.0).has_point(player_point):
		occupied.append(Rect2(player_point - Vector2.ONE * 13.0, Vector2.ONE * 26.0))
	for landmark in landmarks:
		var point := world_to_map(landmark.position)
		var tracked: bool = landmark.get("tracked", false)
		var dispatch: bool = landmark.get("dispatch", false)
		if not bounds.grow(-10.0).has_point(point):
			if tracked and follow_player:
				_draw_pointer(point.clamp(bounds.position + Vector2.ONE * 11.0, bounds.end - Vector2.ONE * 11.0),
					bounds.get_center().direction_to(point), GOLD)
			continue
		var radius := 8.0 if tracked else (7.0 if dispatch else 5.0)
		var colour := GOLD if tracked or landmark.get("kind") == "dungeon_objective" else (DISPATCH if dispatch else PAPER)
		match landmark.get("kind", ""):
			"hamlet": draw_circle(point, radius, colour, true, -1.0, true)
			"fort": draw_rect(Rect2(point - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), colour)
			"ruin":
				_polygon(PackedVector2Array([point + Vector2.UP * radius, point + Vector2(radius, radius),
					point + Vector2(-radius, radius)]), colour)
			"mine":
				draw_polyline(PackedVector2Array([point + Vector2(-radius, radius),
					point + Vector2(-radius, -radius), point + Vector2(radius, -radius),
					point + Vector2(radius, radius)]), colour, 2.0, true)
			"dungeon_shortcut":
				colour = GOLD
				draw_arc(point, radius, PI, TAU, 10, colour, 2.0, true)
				draw_line(point + Vector2(-radius, 0), point + Vector2(-radius, radius), colour, 2.0, true)
				draw_line(point + Vector2(radius, 0), point + Vector2(radius, radius), colour, 2.0, true)
			"pump_idle":
				draw_circle(point, radius, colour, false, 2.0, true)
			"pump_running":
				colour = DISPATCH
				draw_circle(point, radius, colour, true, -1.0, true)
			_:
				_polygon(PackedVector2Array([point + Vector2.UP * radius, point + Vector2.RIGHT * radius,
					point + Vector2.DOWN * radius, point + Vector2.LEFT * radius]), colour)
		if detail and not landmark.name.is_empty():
			var font_size := 20 if tracked else 17
			var text_size := get_theme_default_font().get_string_size(landmark.name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
			for offset in [Vector2(12.0, -text_size.y / 2.0), Vector2(-12.0 - text_size.x, -text_size.y / 2.0),
				Vector2(-text_size.x / 2.0, -12.0 - text_size.y), Vector2(-text_size.x / 2.0, 12.0)]:
				var label := Rect2(point + offset, text_size).grow(2.0)
				if not bounds.encloses(label) or occupied.any(func(other: Rect2): return label.intersects(other)): continue
				occupied.append(label)
				_label(point + offset + Vector2(0.0, get_theme_default_font().get_ascent(font_size)), landmark.name, colour, font_size)
				break
	if bounds.grow(-13.0).has_point(player_point):
		_draw_pointer(player_point, Vector2.UP.rotated(-world.player.rotation.y), PAPER)


func _label(at: Vector2, copy: String, colour: Color, font_size: int) -> void:
	var font := get_theme_default_font()
	draw_string_outline(font, at, copy, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, INK)
	draw_string(font, at, copy, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)


func _draw_pointer(point: Vector2, forward: Vector2, colour: Color) -> void:
	var side := forward.orthogonal()
	_polygon(PackedVector2Array([point + forward * 11.0, point - forward * 7.0 + side * 7.0,
		point - forward * 4.0, point - forward * 7.0 - side * 7.0]), colour)


func _polygon(shape: PackedVector2Array, colour: Color) -> void:
	draw_colored_polygon(shape, colour)
	shape.append(shape[0])
	draw_polyline(shape, INK, 2.5, true)
