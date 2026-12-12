extends Control

const Map := preload("res://src/app/cartography.gd")
const Details := preload("res://src/app/authored_map_details.gd")
const MAP_RESOLUTION := Vector2i(336, 280)
const Exploration := preload("res://src/game/authored_exploration.gd")
const ASPECT := 1.55
const NEARBY_HEIGHT := 80.0
const MIN_HEIGHT := 24.0
const ZOOM_STEP := 1.22
const COMPASS := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]

var geography: RefCounted
var exploration: Exploration
var visited := {}
var chart: Texture2D
var details: Details
var _terrain: TextureRect
var _surface: Control
var player_point := Vector2.ZERO
var player_yaw := 0.0
var region := ""
var objective_id := ""
var objective_point := Vector2.INF
var side_id := ""
var side_points := PackedVector2Array()
var _height := NEARBY_HEIGHT
var _centre := Vector2.INF
var _dragging := false
var overview: bool:
	get: return _height >= _fit_height()
	set(value):
		_height = INF if value else NEARBY_HEIGHT
		_centre = Vector2.INF
		_view_changed()
var inspected := ""
var _selected_key := ""
var _markers: Array[Dictionary] = []
var _hovering := false
var text_scale := 1.0
var shore_trail: PackedVector2Array


static func render_chart(geography: RefCounted) -> Image:
	var bounds: Rect2 = geography.bounds()
	var image := Image.create_empty(MAP_RESOLUTION.x, MAP_RESOLUTION.y, false, Image.FORMAT_RGBA8)
	var previous := PackedFloat32Array()
	previous.resize(MAP_RESOLUTION.x)
	# Northwest relief lighting. Reuse heights as the worker walks each row.
	for y in MAP_RESOLUTION.y:
		var west := 0.0
		for x in MAP_RESOLUTION.x:
			var point := bounds.position + (Vector2(x, y) + Vector2(0.5, 0.5)) / Vector2(MAP_RESOLUTION) * bounds.size
			var height: float = geography.height_at(point.x, point.y)
			var wet: float = geography.water_level(point.x, point.y)
			var soil: Color = geography.atlas_colour(point.x, point.y, height)
			var slope := (height - west if x else 0.0) + (height - previous[x] if y else 0.0)
			previous[x] = height
			west = height
			var shade := clampf(slope * 0.013, -0.27, 0.27)
			var land := soil.lerp(Color("102e27"), 0.42)
			land = land.lerp(Color("e2cc9c"), smoothstep(30.0, 220.0, height) * 0.36)
			land = land.lightened(shade) if shade > 0.0 else land.darkened(-shade)
			land.a = 0.12 + clampf(height / 300.0, 0.0, 0.88)
			var water := Color(0.10, 0.32, 0.38, 0.04 * (1.0 - smoothstep(0.0, 15.0, wet - height)))
			image.set_pixel(x, y, water if wet >= height else land)
	return image


func _ready() -> void:
	_terrain = Map.chart_layer(self)
	_terrain.clip_contents = true
	_surface = Control.new()
	_surface.mouse_filter = MOUSE_FILTER_IGNORE
	_terrain.add_child(_surface)
	_surface.draw.connect(_draw_surface)
	texture_filter = TEXTURE_FILTER_LINEAR
	resized.connect(queue_redraw)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func():
		if _hovering: _select())


func _select(marker: Dictionary = {}, hover := false) -> void:
	_hovering = hover
	var id: String = marker.get("key", "")
	if id == _selected_key: return
	_selected_key = id
	inspected = marker.get("title", "")
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var sheet := Map.sheet_rect(size, ASPECT, text_scale)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed and sheet.has_point(event.position)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var steps: float = event.factor if event.factor > 0 else 1.0
			zoom_by(pow(ZOOM_STEP, steps if event.button_index == MOUSE_BUTTON_WHEEL_UP else -steps), event.position)
			accept_event()
			return
	elif event is InputEventMagnifyGesture:
		zoom_by(event.factor, event.position)
		accept_event()
		return
	elif event is InputEventPanGesture:
		zoom_by(pow(ZOOM_STEP, -event.delta.y * 0.2), event.position)
		accept_event()
		return
	elif event is InputEventMouseMotion:
		if _dragging and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			pan_by(-event.relative / sheet.size.y)
			return
	else: return
	var closest := {}
	var nearest := INF
	for marker in _markers:
		if marker.get("hidden", false) and marker.key != _selected_key: continue
		var distance: float = marker.point.distance_squared_to(event.position)
		if distance > (marker.radius + 6.0) ** 2: continue
		if marker.get("hidden", false):
			# A temporarily revealed symbol is drawn above its neighbours.
			closest = marker
			break
		if distance < nearest:
			closest = marker
			nearest = distance
	_select(closest, true)


func browse(direction: int) -> void:
	if _markers.is_empty(): return
	var current := _markers.find_custom(func(marker): return marker.key == _selected_key)
	if current < 0: current = -1 if direction > 0 else 0
	_select(_markers[posmod(current + direction, _markers.size())])


func inspected_site() -> String:
	for marker in _markers:
		if marker.key == _selected_key: return marker.id
	return ""


# Fit only the explored footprint. The shorter axis gets black margins.
func _fit_height() -> float:
	var known := exploration.bounds().size
	return maxf(known.y, known.x / ASPECT)


func map_area() -> Rect2:
	var known := exploration.bounds()
	var span := Vector2(ASPECT, 1.0) * minf(_height, _fit_height())
	var travel := (known.size - span).max(Vector2.ZERO) * 0.5
	var centre := _centre if _centre.is_finite() else player_point
	centre = centre.clamp(known.get_center() - travel, known.get_center() + travel)
	return Rect2(centre - span * 0.5, span)


func _view_changed() -> void:
	_markers.clear()
	_select()
	queue_redraw()


func zoom_by(factor: float, cursor := Vector2.INF) -> void:
	if not is_finite(factor) or factor <= 0.0: return
	var area := map_area()
	var height := clampf(area.size.y / factor, MIN_HEIGHT, _fit_height())
	if is_equal_approx(height, area.size.y): return
	var sheet := Map.sheet_rect(size, ASPECT, text_scale)
	if sheet.has_point(cursor):
		var pivot := (cursor - sheet.get_center()) / sheet.size.y
		_centre = area.get_center() + pivot * (area.size.y - height)
	elif factor > 1.0 and not _selected_key.is_empty():
		# Keep the selected survey point through subsequent trigger ticks,
		# even while the explored bounds prevent centring it onscreen.
		for marker in _markers:
			if marker.key == _selected_key:
				_centre = area.position + (marker.point - sheet.position) * (area.size.y / sheet.size.y)
				break
	elif overview:
		_centre = player_point
	_height = height
	_view_changed()


# Units are fractions of the current view height, independent of zoom or input.
func pan_by(offset: Vector2) -> void:
	if offset.is_zero_approx() or overview: return
	var area := map_area()
	_centre = area.get_center() + offset * area.size.y
	_centre = map_area().get_center()
	if _centre.is_equal_approx(area.get_center()): return
	_view_changed()


func chart_sheet() -> Rect2:
	return Map.sheet_rect(size, ASPECT, text_scale)


func _draw() -> void:
	var area := map_area()
	var sheet := chart_sheet()
	if sheet.size.x < 24.0 or sheet.size.y < 24.0 or not area.has_area(): return
	var scale_px := sheet.size.y / area.size.y
	var projection := Transform2D(0.0, Vector2.ONE * scale_px, 0.0, sheet.position - area.position * scale_px)
	var all: Rect2 = geography.bounds()
	Map.chart_crop(_terrain, chart, sheet, area, all)
	_surface.queue_redraw()
	# Composite after all terrain and paths, including while the survey loads.
	var fog := exploration.fog_texture()
	var texels := fog.get_size() / all.size
	draw_texture_rect_region(fog, sheet, Rect2((area.position - all.position) * texels, area.size * texels))
	var scale_m := 1
	for length: int in [2, 5, 10, 20, 50, 100, 200, 500, 1000, 2000]:
		if scale_px * length > minf(110.0, sheet.size.x * 0.25): break
		scale_m = length
	Map.frame(self, sheet, scale_px, scale_m, text_scale)
	_draw_landmarks(sheet, projection)


# Keep detailed scenery and wide strokes clipped to the chart beneath the fog.
func _draw_surface() -> void:
	var area := map_area()
	if not area.has_area(): return
	var scale_px := _terrain.size.y / area.size.y
	var projection := Transform2D(0.0, Vector2.ONE * scale_px, 0.0, -area.position * scale_px)
	if chart == null: _surface.draw_rect(Rect2(Vector2.ZERO, _terrain.size), Color("425943"))
	var close := details != null and scale_px >= 1.0
	if close: details.groves(_surface, area, projection)
	Map.paths(_surface, Map.clip_paths(Map.rivers(geography), area), projection, true, clampf(6.0 * scale_px, 2, 18))
	Map.paths(_surface, Map.clip_paths(geography.roads(), area), projection, false, clampf(1.5 * scale_px, 1.6, 6))
	if close: details.buildings(_surface, area, projection, scale_px)
	for path in Map.clip_paths([shore_trail], area):
		var trail := projection * path
		for index in range(1, trail.size()):
			_surface.draw_dashed_line(trail[index - 1], trail[index], Map.PAPER, 1.5, 4.0, false)


func _draw_landmarks(sheet: Rect2, projection: Transform2D) -> void:
	_markers.clear()
	var player := projection * player_point
	var you := "You" if sheet.has_point(player) else "You · " + _bearing(sheet, player, player)
	var entries := [["player", you]]
	var reserved: Array[Rect2] = [Rect2(player, Vector2.ZERO).grow(16)]
	if sheet.size.x < 210 or sheet.size.y < 210:
		reserved.append(Rect2(sheet.position, Vector2(22, 25)))
	else:
		reserved.append(Rect2(sheet.position + Vector2(4, 3), Vector2(49, 61)))
		reserved.append(Rect2(Vector2(sheet.position.x, sheet.end.y - 56), Vector2(134, 56)))
	var sites: Array[Dictionary] = geography.landmarks()
	var goals: Array[Dictionary] = []
	for site in sites:
		if site.id == objective_id:
			_add_goal(goals, entries, site, "objective", objective_point, sheet, projection)
		if site.id == side_id:
			var points := side_points if not side_points.is_empty() else PackedVector2Array([site.point])
			for index in points.size():
				_add_goal(goals, entries, site, "story", points[index], sheet, projection, index)
	for goal in goals:
		reserved.append(Rect2(goal.point, Vector2.ZERO).grow(goal.radius + 2))
	entries.append_array([["settlement", "Settlement"], ["quest", "Entrance"], ["discovery", "Landmark"]])
	if not visited.is_empty(): entries.append(["travel", "Fast travel"])
	Map.legend(self, sheet, region if not region.is_empty() else "Embervale", entries, text_scale)

	# Keep ordinary sites at survey coordinates too. In a crowded cluster,
	# browsing can bring an obscured symbol to the front without moving it.
	var radius := 6.0 if sheet.size.y < 210 else (7.0 if map_area().size.y > 1000 else 10.0)
	for site in sites:
		if site.id == objective_id or site.id == side_id: continue
		var point: Vector2 = projection * site.point
		if not sheet.has_point(point) or not exploration.is_revealed(site.point): continue
		var box := Rect2(point, Vector2.ZERO).grow(radius + 2)
		var hidden := reserved.any(func(other: Rect2): return box.intersects(other))
		if not hidden:
			Map.icon(self, point, site.kind, radius)
			if visited.has(site.id): Map.icon(self, point, "travel", radius)
			reserved.append(box)
		_markers.append({"key": site.id, "id": site.id, "point": point, "title": site.title, "radius": radius, "hidden": hidden, "kind": site.kind})
	if sheet.has_point(player): Map.player(self, player, player_yaw)
	for goal in goals:
		Map.objective(self, goal.point, player, goal.kind, goal.radius)
		if visited.has(goal.id): Map.icon(self, goal.point, "travel", goal.radius)
		_markers.append(goal)
	_markers.sort_custom(func(a, b): return a.point.x < b.point.x)
	for marker in _markers:
		if marker.key == _selected_key:
			if marker.kind in ["objective", "story"]:
				Map.objective(self, marker.point, player, marker.kind, marker.radius)
			elif marker.get("hidden", false):
				Map.icon(self, marker.point, marker.kind, marker.radius)
			if visited.has(marker.id): Map.icon(self, marker.point, "travel", marker.radius)
			draw_circle(marker.point, marker.radius + 5, Map.INK, false, 4.0, true)
			draw_circle(marker.point, marker.radius + 5, Map.PAPER, false, 2.0, true)
			return
	if not inspected.is_empty(): _select()


# When the player is off the sheet, give directions from the visible centre
# so that following a bearing always pans towards the missing point.
static func _bearing(sheet: Rect2, player: Vector2, point: Vector2) -> String:
	var origin := player if sheet.has_point(player) else sheet.get_center()
	return COMPASS[posmod(roundi((point - origin).angle() / (PI / 4.0)), 8)]


func _add_goal(goals: Array[Dictionary], entries: Array, site: Dictionary, kind: String,
		at: Vector2, sheet: Rect2, projection: Transform2D, index := 0) -> void:
	if not at.is_finite(): return
	var point := projection * at
	var title := "Main quest" if kind == "objective" else "Regional story"
	# Shared sites need different captions as well as separate hit targets.
	if objective_id != side_id and exploration.is_revealed(at): title = site.title
	if not sheet.has_point(point):
		# A distant quest never enlarges the sheet or creates a false edge pin.
		title += " · " + _bearing(sheet, projection * player_point, point)
	else:
		if index > 0: title += " (%d)" % (index + 1)
		goals.append({"key": kind + str(index), "id": site.id, "point": point, "title": title, "radius": 10.0, "kind": kind})
	if index == 0: entries.append([kind, title])
