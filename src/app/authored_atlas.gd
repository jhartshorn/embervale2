extends Control

const Map := preload("res://src/app/cartography.gd")
const MAP_RESOLUTION := Vector2i(336, 280)
const LOCAL_SPAN := Vector2(1570, 1050)
const OPENING := Rect2(-238, -316, 1165, 725)

var geography: RefCounted
var chart: Texture2D
var _terrain: TextureRect
var player_point := Vector2.ZERO
var player_yaw := 0.0
var region := ""
var objective_id := ""
var side_id := ""
var overview := false:
	set(value):
		if overview == value: return
		overview = value
		_markers.clear()
		_select("")
		queue_redraw()
var inspected := ""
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
	resized.connect(queue_redraw)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func():
		if _hovering: _select(""))


func _select(title: String, hover := false) -> void:
	_hovering = hover
	if title == inspected: return
	inspected = title
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion or event is InputEventMouseButton): return
	var title := ""
	var nearest := INF
	for marker in _markers:
		if marker.get("hidden", false) and marker.title != inspected: continue
		var distance: float = marker.point.distance_squared_to(event.position)
		if distance > (marker.radius + 6.0) ** 2: continue
		if marker.get("hidden", false):
			# A temporarily revealed symbol is drawn above its neighbours.
			title = marker.title
			break
		if distance < nearest:
			title = marker.title
			nearest = distance
	_select(title, true)


func browse(direction: int) -> void:
	if _markers.is_empty(): return
	var current := _markers.find_custom(func(marker): return marker.title == inspected)
	if current < 0: current = -1 if direction > 0 else 0
	_select(_markers[posmod(current + direction, _markers.size())].title)


func map_area() -> Rect2:
	var bounds: Rect2 = geography.bounds()
	if overview: return bounds
	if OPENING.grow(-40.0).has_point(player_point): return OPENING
	var origin := (player_point - LOCAL_SPAN * 0.5).clamp(bounds.position, bounds.end - LOCAL_SPAN)
	return Rect2(origin, LOCAL_SPAN)


func _draw() -> void:
	var all: Rect2 = geography.bounds()
	var area := map_area()
	var sheet := Map.sheet_rect(size, area.size.aspect(), text_scale)
	if not sheet.has_area(): return
	var scale_px := sheet.size.y / area.size.y
	var projection := Transform2D(0.0, Vector2.ONE * scale_px, 0.0, sheet.position - area.position * scale_px)
	Map.chart_crop(_terrain, chart, sheet, area, all)
	if chart == null: draw_rect(sheet, Color("425943"))
	Map.paths(self, Map.clip_paths(Map.rivers(geography), area), projection, true, 2.0 if overview else 4.0)
	Map.paths(self, Map.clip_paths(geography.roads(), area), projection, false, 1.6 if overview else 2.5)
	for path in Map.clip_paths([shore_trail], area):
		var trail := projection * path
		for index in range(1, trail.size()):
			draw_dashed_line(trail[index - 1], trail[index], Map.PAPER, 1.5, 4.0, false)
	var scale_m := 1000 if overview else 100
	Map.frame(self, sheet, scale_px, scale_m, text_scale)
	var entries := [["player", "You"]]
	var sites: Array[Dictionary] = geography.landmarks()
	for site in sites:
		if site.id == objective_id and site.id != side_id: entries.append(["objective", site.title])
		if site.id == side_id: entries.append(["story", site.title])
	entries.append_array([["settlement", "Settlement"], ["quest", "Entrance"], ["discovery", "Landmark"]])
	Map.legend(self, sheet, region if not region.is_empty() else "Embervale", entries, text_scale)
	_draw_landmarks(sites, sheet, projection)


func _draw_landmarks(sites: Array[Dictionary], sheet: Rect2, projection: Transform2D) -> void:
	_markers.clear()
	var player: Vector2 = projection * player_point
	var reserved: Array[Rect2] = [Rect2(player, Vector2.ZERO).grow(16)]
	if sheet.size.x < 210 or sheet.size.y < 210:
		reserved.append(Rect2(sheet.position, Vector2(22, 25)))
	else:
		reserved.append(Rect2(sheet.position + Vector2(4, 3), Vector2(49, 61)))
		reserved.append(Rect2(Vector2(sheet.position.x, sheet.end.y - 56), Vector2(124, 56)))
	var focused := false
	var dense := overview or sheet.size.y < 310.0
	sites.sort_custom(func(a: Dictionary, b: Dictionary): return _priority(a) > _priority(b))
	for site in sites:
		var point: Vector2 = projection * site.point
		var kind: String = site.kind
		if site.id == objective_id: kind = "objective"
		if site.id == side_id: kind = "story"
		var special := kind in ["objective", "story"]
		if not sheet.has_point(point):
			if not special: continue
			var edge := sheet.grow(-16.0)
			var start := player.clamp(edge.position, edge.end)
			var ray := start.direction_to(point)
			var distance := INF
			for axis in 2:
				if is_zero_approx(ray[axis]): continue
				var limit := edge.position[axis] if ray[axis] < 0 else edge.end[axis]
				distance = minf(distance, (limit - start[axis]) / ray[axis])
			point = start + ray * distance if is_finite(distance) else start
		var colour := Map.GOLD if kind == "objective" else (Map.STORY if kind == "story" else Map.PAPER)
		var radius := 13.0 if special else (5.0 if sheet.size.y < 210 else (7.0 if dense else 10.0))
		# Put the objective around the player on arrival. Separate paired
		# sites (such as Tidewatch and its gate) on the nearby sheet.
		if special and site.point.distance_to(player_point) < 12.0 and not focused:
			point = player
			radius = 18.0
			draw_circle(player, radius, Map.INK, false, 6.0, true)
			draw_circle(player, radius, colour, false, 3.0, true)
			focused = true
		else:
			var anchor := point
			point = _symbol_point(point, radius, reserved, sheet, player)
			if not point.is_finite():
				# On a very small sheet a cluster may have no spare space.
				# Keep the site in the browse order and show it on focus.
				point = anchor.clamp(sheet.position + Vector2.ONE * radius, sheet.end - Vector2.ONE * radius)
				if not special:
					_markers.append({"point": point, "title": site.title, "radius": radius, "hidden": true, "kind": kind})
					continue
			# Near a sheet edge, a full diamond can only fit sideways. Use
			# a smaller diamond on the player's rim to keep the true bearing.
			var bearing := player.direction_to(anchor)
			if special and bearing.dot(player.direction_to(point)) < 0.92:
				point = player + bearing * 18.0
				radius = 6.0
			elif point != anchor and (not overview or special or inspected == site.title):
				draw_line(anchor, point, Map.INK, 3.0, true)
				draw_line(anchor, point, colour, 1.0, true)
			Map.icon(self, point, kind, radius)
		reserved.append(Rect2(point, Vector2.ZERO).grow(radius + 2))
		_markers.append({"point": point, "title": site.title, "radius": radius})
	if not focused: draw_circle(player, 14.0, Color("102824a0"), true, -1.0, true)
	Map.player(self, player, player_yaw)
	_markers.sort_custom(func(a, b): return a.point.x < b.point.x)
	for marker in _markers:
		if marker.title == inspected:
			if marker.get("hidden", false): Map.icon(self, marker.point, marker.kind, marker.radius)
			draw_circle(marker.point, marker.radius + 5, Map.INK, false, 4.0, true)
			draw_circle(marker.point, marker.radius + 5, Map.PAPER, false, 2.0, true)
			return
	if not inspected.is_empty(): _select("")


func _symbol_point(anchor: Vector2, radius: float, occupied: Array[Rect2], sheet: Rect2, player: Vector2) -> Vector2:
	# Favour the bearing from the player, especially when a destination is
	# only a few pixels away at valley scale. Try both sides of that ray.
	var limit := sheet.grow(-radius - 3)
	var bearing := player.direction_to(anchor)
	if bearing.is_zero_approx(): bearing = Vector2.UP
	for turn in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6, 7, -7, 8]:
		var direction := bearing.rotated(float(turn) * PI / 8.0)
		for offset in range(0 if turn == 0 else 6, 49, 6):
			var point := (anchor + direction * offset).clamp(limit.position, limit.end)
			var box := Rect2(point, Vector2.ZERO).grow(radius + 2)
			if not occupied.any(func(other: Rect2): return box.intersects(other)):
				return point
	return Vector2.INF


func _priority(site: Dictionary) -> int:
	if site.id == side_id: return 4
	if site.id == objective_id: return 3
	if site.kind == "settlement" or (site.kind == "quest" and site.id != "sea_gate"): return 2
	return 1
