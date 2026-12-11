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
var overview := false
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
	mouse_filter = Control.MOUSE_FILTER_IGNORE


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
	_draw_landmarks(sites, area, sheet, projection)


func _draw_landmarks(sites: Array[Dictionary], area: Rect2, sheet: Rect2, projection: Transform2D) -> void:
	var markers: Array[Dictionary] = []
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
		if not sheet.grow(-16).has_point(point):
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
		var box := Rect2(point, Vector2.ZERO).grow(radius + 2.0)
		var under_player := player.distance_to(point) < radius + 11.0
		var overlaps := reserved.any(func(rect: Rect2): return rect.intersects(box))
		if not special and overlaps and dense: continue
		if special and under_player:
			draw_circle(player, 18.0, Map.INK, false, 6.0, true)
			draw_circle(player, 18.0, colour, false, 3.0, true)
			focused = true
		elif not overlaps or special:
			Map.icon(self, point, kind, radius)
		reserved.append(box)
		markers.append({"site": site, "point": point, "radius": radius, "colour": colour, "special": special})
	for marker in markers:
		if sheet.size.y < 270.0: break
		var font_size := (17 if dense else 20) + (2 if marker.special else 0)
		_place_label(marker, reserved, sheet, roundi(font_size * text_scale))
	if not focused: draw_circle(player, 14.0, Color("102824a0"), true, -1.0, true)
	Map.player(self, player, player_yaw)


func _place_label(marker: Dictionary, reserved: Array[Rect2], sheet: Rect2, font_size: int) -> void:
	var label: String = marker.site.title
	var width := Map.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var point: Vector2 = marker.point
	var top := Map.FONT.get_ascent(font_size)
	var bottom := Map.FONT.get_descent(font_size)
	var gap := float(marker.radius) + 6.0
	var left := -width - gap
	var up := -gap - bottom
	var down := gap + top
	var centre := (top - bottom) * 0.5
	var options := [
		Vector2(gap, centre), Vector2(left, centre), Vector2(-width * 0.5, up), Vector2(-width * 0.5, down),
		Vector2(gap, up), Vector2(left, up), Vector2(gap, down), Vector2(left, down),
		Vector2(gap, up - top), Vector2(left, up - top),
		Vector2(gap, down + top), Vector2(left, down + top),
	]
	for offset: Vector2 in options:
		var position := point + offset
		var candidate := Rect2(position - Vector2(2.0, top + 2.0), Vector2(width + 4.0, top + bottom + 4.0))
		if not sheet.grow(-3.0).encloses(candidate): continue
		if reserved.any(func(box: Rect2): return box.intersects(candidate)): continue
		reserved.append(candidate)
		var label_point := point.clamp(candidate.position, candidate.end)
		if label_point.distance_squared_to(point) > 18.0 * 18.0:
			draw_line(point.move_toward(label_point, marker.radius + 1.0), label_point, Color("e6dfc58c"), 1.0, true)
		Map.label(self, position, label, marker.colour, font_size)
		return


func _priority(site: Dictionary) -> int:
	if site.id == side_id: return 4
	if site.id == objective_id: return 3
	if site.kind == "settlement" or (site.kind == "quest" and site.id != "sea_gate"): return 2
	return 1
