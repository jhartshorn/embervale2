extends Control
## North-up compass. The chart and world use the same metre coordinates.
## No second 3D camera, surface sampling or saved discovery state is needed.

const Harbour := preload("res://src/world/authored_harbour.gd")
const Map := preload("res://src/app/cartography.gd")
const OUTDOOR_RADIUS := 44.0
const Signs := preload("res://src/world/authored_junction_signs.gd")
const INDOOR_RADIUS := 21.0
const RIM := 10.0
const REFRESH_MSEC := 67

var geography: RefCounted
var chart: Texture2D:
	set(value):
		chart = value
		if _map != null: _map.queue_redraw()
var _terrain: TextureRect
var _map: Control
var _mask: Control
var _north: Control
var _origin := Vector2.INF
var _point := Vector2.INF
var _target := Vector2.INF
var _on_pier := false
var _yaw := 0.0
var _exits := PackedVector2Array()
var _area := ""
var _sites: Array[Dictionary] = []
var _doors: Array = []
var _groves := PackedVector2Array()
var _floors: Array[PackedVector2Array] = []
var _roads: Array[PackedVector2Array] = []
var _rivers: Array[PackedVector2Array] = []
var _next_update := 0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_mask = Control.new()
	_mask.mouse_filter = MOUSE_FILTER_IGNORE
	_mask.clip_children = CLIP_CHILDREN_AND_DRAW
	add_child(_mask)
	_mask.draw.connect(func(): _mask.draw_circle(size * 0.5, _radius(), Map.INK, true, -1.0, true))
	_map = Control.new()
	_map.mouse_filter = MOUSE_FILTER_IGNORE
	_mask.add_child(_map)
	_terrain = Map.chart_layer(_map)
	_map.draw.connect(_draw_map)
	_north = Control.new()
	_north.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_north)
	_north.draw.connect(_draw_north)
	resized.connect(_layout)
	_layout()


func _radius() -> float:
	return maxf(1.0, minf(size.x, size.y) * 0.5 - RIM)


func _layout() -> void:
	_mask.size = size
	_map.size = size
	_north.queue_redraw()
	_mask.queue_redraw()
	_map.queue_redraw()
	queue_redraw()


func track(world: Node3D, marker: Dictionary) -> void:
	visible = world.home == null
	if not visible: return
	var now := Time.get_ticks_msec()
	var changed: bool = _area != world.active_area
	if not changed and now < _next_update: return
	_next_update = now + REFRESH_MSEC
	var player: Vector3 = world.player.global_position
	var surface: bool = world.active_area == "surface"
	var point: Vector2 = world.global_map_point() if surface else Vector2(player.x, player.z)
	var target: Vector3 = marker.get("position", Vector3.INF)
	# Use the guide's local offset so stream rebases never move the destination.
	var destination := point + Vector2(target.x - player.x, target.z - player.z) if target.is_finite() else Vector2.INF
	var yaw: float = world.player.rotation.y
	var exits: PackedVector2Array = PackedVector2Array() if surface else world.exit_points()
	if not changed and _point == point and _target == destination and _yaw == yaw and _exits == exits: return
	_exits = exits
	_point = point
	_target = destination
	_on_pier = marker.get("on_pier", false)
	_yaw = yaw
	if changed:
		_area = world.active_area
		if surface:
			_sites = geography.landmarks()
			_doors = world.doorways.doors.values()
			_groves.clear()
			for group: Array in world.surface.GROVES: _groves.append_array(group)
		else:
			_floors = Map.floor_shapes(world.interior.map_floors())
	if surface and (changed or _origin.distance_squared_to(point) >= OUTDOOR_RADIUS * OUTDOOR_RADIUS):
		_origin = point
		var cache := Rect2(point, Vector2.ZERO).grow(OUTDOOR_RADIUS * 2.1)
		_roads = Map.clip_paths(geography.roads(), cache)
		_rivers = Map.clip_paths(Map.rivers(geography), cache)
	_map.queue_redraw()


func _draw_map() -> void:
	if not _point.is_finite(): return
	var centre := size * 0.5
	var radius := _radius()
	var surface := _area == "surface"
	var metres := OUTDOOR_RADIUS if surface else INDOOR_RADIUS
	var scale_px := radius / metres
	var projection := Transform2D(0.0, Vector2.ONE * scale_px, 0.0, centre - _point * scale_px)
	_terrain.visible = surface
	if surface:
		var area := Rect2(_point, Vector2.ZERO).grow(metres)
		var sheet := Rect2(centre, Vector2.ZERO).grow(radius)
		Map.chart_crop(_terrain, chart, sheet, area, geography.bounds())
		if chart == null: _map.draw_rect(sheet, Color("405e49"))
		for grove in _groves:
			if not area.has_point(grove): continue
			var trees := projection * grove
			for at in [trees, trees + Vector2(7, 5), trees + Vector2(-5, 5)]:
				_map.draw_circle(at, 5.0, Color("183e2c"), true, -1.0, true)
				_map.draw_circle(at + Vector2.UP, 3.5, Color("386342"), true, -1.0, true)
		Map.paths(_map, _rivers, projection, true, 10.0)
		Map.paths(_map, _roads, projection, false, 3.0)
		if _point.distance_squared_to(Harbour.CENTRE) < 82.0 ** 2:
			_draw_harbour(projection, scale_px)
		for door: Dictionary in _doors:
			if not area.has_point(door.at): continue
			var loft: bool = door.id == "wayfarers_rest_0"
			var roof: Vector2 = Vector2(-4, -10) if loft else door.at - door.normal * 3.5
			var across: Vector2 = door.normal.orthogonal() * 4.0 * scale_px
			var location := projection * roof
			_map.draw_line(location - across, location + across, Map.INK, scale_px * 8.0, true)
			across *= 0.82
			_map.draw_line(location - across, location + across, Color("c4744c"), scale_px * 6.0, true)
			location -= door.normal * 1.5 * scale_px
			_map.draw_line(location - across, location + across, Color("f0bb78"), scale_px * 3.0, true)
		var goal_point := Vector2.INF
		if _target.is_finite():
			var goal := (_target - _point) * scale_px
			goal_point = centre + goal.normalized() * clampf(goal.length(), 23, radius - 20)
		for sign in Signs.JUNCTIONS:
			if not area.has_point(sign[1]): continue
			var post: Vector2 = projection * sign[1]
			if post.distance_to(centre) < 24.0 or post.distance_to(goal_point) < 20.0: continue
			_map.draw_circle(post, 7.5, Map.INK, true, -1.0, true)
			_map.draw_line(post + Vector2(0, -5), post + Vector2(0, 5), Map.PAPER, 1.6, true)
			_map.draw_line(post + Vector2(-4, -2), post + Vector2(5, -2), Map.PAPER, 2.0, true)
			_map.draw_line(post + Vector2(-5, 1), post + Vector2(3, 1), Map.PAPER, 2.0, true)
		for site in _sites:
			if not area.has_point(site.point): continue
			var at: Vector2 = projection * site.point
			if centre.distance_to(at) < 24 or centre.distance_to(at) > radius - 9.0: continue
			Map.icon(_map, at, site.kind, 8.0)
	else:
		Map.draw_floors(_map, _floors, projection, _point)
		for door in _exits: Map.icon(_map, projection * door, "exit", 8.0)
	if _target.is_finite():
		var delta := (_target - _point) * scale_px
		# Offsetting a nearby turn to clear the player icon puts it in the
		# water. Show its direction until there is room for a small pin.
		if _on_pier and delta.length() < 16.0:
			var a := delta.angle()
			_map.draw_arc(centre, 15, a - 0.5, a + 0.5, 12, Map.INK, 6.0, true)
			_map.draw_arc(centre, 15, a - 0.5, a + 0.5, 12, Map.GOLD, 3.0, true)
		elif _on_pier and delta.length() < 24.0:
			Map.icon(_map, centre + delta, "objective", 5.0)
		elif delta.length() < 2.0 * scale_px:
			_map.draw_circle(centre, 16.0, Map.INK, false, 5.0, true)
			_map.draw_circle(centre, 16.0, Map.GOLD, false, 2.5, true)
		elif delta.length() < 24.0:
			Map.icon(_map, centre + delta.normalized() * 23.0, "objective", 8.0)
		else:
			Map.icon(_map, centre + delta.limit_length(radius - 20.0), "objective", 10.0)
	Map.player(_map, centre, _yaw)


func _draw_harbour(projection: Transform2D, scale_px: float) -> void:
	for border in [true, false]:
		var width := Harbour.WIDTH * scale_px + (2.0 if border else 0.0)
		for path: Array in Harbour.WALKWAYS:
			var last: Vector3 = path[0]
			for i in range(1, path.size()):
				var p: Vector3 = path[i]
				_map.draw_line(projection * Vector2(last.x, last.z), projection * Vector2(p.x, p.z),
					Map.INK if border else Color("c89660"), width, true)
				last = p
	var lamp := projection * Vector2(Harbour.LIGHT.x, Harbour.LIGHT.z)
	_map.draw_circle(lamp, 8.0, Map.INK, true, -1.0, true)
	_map.draw_line(lamp + Vector2.UP * 2.0, lamp + Vector2.DOWN * 5.0, Map.PAPER, 6.0)
	_map.draw_line(lamp + Vector2(-3, 1), lamp + Vector2(3, 1), Color("c2432d"), 2.0)
	_map.draw_circle(lamp + Vector2.UP * 4.0, 2.5, Map.GOLD, true, -1.0, true)


func _draw_north() -> void:
	var point := size * 0.5 - Vector2(0, _radius() + 2.0)
	_north.draw_circle(point, 11, Map.INK, true, -1.0, true)
	_north.draw_circle(point, 11, Map.BRASS, false, 1.4, true)
	Map.label(_north, point + Vector2(-5.5, 6), "N", Map.PAPER, 16)


func _draw() -> void:
	var centre := size * 0.5
	var radius := _radius()
	draw_circle(centre, radius + 8.0, Map.INK, true, -1.0, true)
	draw_circle(centre, radius + 7.0, Map.BRASS, false, 1.5, true)
	draw_circle(centre, radius + 1.0, Map.BRASS, false, 1.2, true)
	for index in 32:
		var ray := Vector2.UP.rotated(index * TAU / 32.0)
		var cardinal := index % 8 == 0
		draw_line(centre + ray * (radius + (1.0 if cardinal else 3.5)), centre + ray * (radius + 6),
			Map.PAPER if cardinal else Map.BRASS, 2.4 if cardinal else 1.0, true)
