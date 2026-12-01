extends Control

const CampaignRoute = preload("res://src/world/campaign_route.gd")
const GROUND = Color("293b35")
const ROAD = Color("8e846a")
const DISCOVERED = Color("d1c8ae")
const TRACKED = Color("ffd17a")
const PLAYER = Color("fff8e8")

var route: Dictionary
var position_world: Vector3
var passed: Array
var waypoint: String
var road_rect: Rect2
var world_rect: Rect2


func _ready() -> void:
	custom_minimum_size.y = 144.0
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _map_point(world_position: Vector3) -> Vector2:
	var ratio := (Vector2(world_position.x, world_position.z) - world_rect.position) / world_rect.size
	return road_rect.position + ratio * road_rect.size


func _inn_road() -> Array[Vector3]:
	var link := CampaignRoute.next_link(route, "wayfarers_rest", "district_road")
	var points: Array[Vector3] = []
	if link.get("to") != "district_road": return points
	points.append(CampaignRoute.position(route, "wayfarers_rest"))
	for cm: Array in link.waypoints_cm:
		points.append(Vector3(cm[0], cm[1], cm[2]) / 100.0)
	points.append(Vector3(CampaignRoute.position(route, "district_road").x, 0, 0))
	return points


func _draw() -> void:
	if route.is_empty(): return
	road_rect = Rect2(Vector2(24, 16), size - Vector2(48, 32))
	var inn_road := _inn_road()
	var known_stops := passed.duplicate()
	known_stops.append("district_road")
	if not inn_road.is_empty() and not known_stops.has("wayfarers_rest"): known_stops.append("wayfarers_rest")
	if not waypoint.is_empty() and not known_stops.has(waypoint): known_stops.append(waypoint)
	var bounds := Rect2(Vector2(0, -76), Vector2(1536, 152)).expand(Vector2(position_world.x, position_world.z))
	for id in known_stops:
		var site := CampaignRoute.site(route, id)
		if site.get("space", "") != "overland": continue
		var stop := CampaignRoute.position(route, id)
		bounds = bounds.expand(Vector2(stop.x, stop.z))
	for point in inn_road:
		bounds = bounds.expand(Vector2(point.x, point.z))
	world_rect = bounds
	draw_rect(Rect2(Vector2.ZERO, size), GROUND)
	draw_line(_map_point(Vector3(bounds.position.x, 0, 0)), _map_point(Vector3(bounds.end.x, 0, 0)), ROAD, 4.0, true)
	if not inn_road.is_empty():
		var path := PackedVector2Array(inn_road.map(_map_point))
		draw_polyline(path, TRACKED if waypoint == "wayfarers_rest" else ROAD, 2.0, true)
	if not waypoint.is_empty():
		var destination := CampaignRoute.position(route, waypoint)
		if waypoint == "wayfarers_rest" and not inn_road.is_empty(): destination = inn_road[-1]
		if destination.is_finite():
			draw_line(_map_point(Vector3(position_world.x, 0, 0)),
				_map_point(Vector3(destination.x, 0, 0)), TRACKED, 3.0, true)
	for id in known_stops:
		var site := CampaignRoute.site(route, id)
		if site.get("space", "") != "overland": continue
		var world_point := CampaignRoute.position(route, id)
		var point := _map_point(world_point)
		var colour := TRACKED if id == waypoint else DISCOVERED
		if id != "wayfarers_rest":
			draw_line(_map_point(Vector3(world_point.x, 0, 0)), point, colour if id == waypoint else ROAD, 2.0, true)
		draw_colored_polygon(PackedVector2Array([point - Vector2(0, 6), point + Vector2(6, 0),
			point + Vector2(0, 6), point - Vector2(6, 0)]), colour)
	var player := _map_point(position_world)
	draw_circle(player, 7.0, GROUND, true, -1.0, true)
	draw_circle(player, 4.5, PLAYER, true, -1.0, true)
