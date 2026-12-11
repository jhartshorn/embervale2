extends Node3D

const Terrain = preload("res://src/world/campaign_terrain.gd")
const Surface = preload("res://src/world/authored_surface.gd")
const CoastStory = preload("res://src/world/authored_coast_story.gd")
const ValleySites = preload("res://src/world/authored_valley_sites.gd")
const Interior = preload("res://src/world/authored_interior.gd")
const Player = preload("res://src/player/player.gd")
const Combat = preload("res://src/combat/player_combat.gd")
const Quest = preload("res://src/game/authored_quest.gd")
const INTERACT_DISTANCE := 3.0
const OUTSIDE_PROMPT := "The cliffs mark the end of the valley."
const ROUTE_LOOKAHEAD := 22.0
const PORTAL_APPROACH := Vector2(0, 2.45)

var app: Node
var session: RefCounted
var router: RefCounted
var geography: RefCounted
var player: CharacterBody3D
var terrain: Node3D
var surface: Node3D
var interior: Node3D
var coast: Node3D
var valley_sites: Node3D
var spawn_checked := false
var enemies: Array[Node3D] = []
var projectiles: Array[Dictionary] = []
var active_area := ""
var _roads: Array[PackedVector2Array] = []
var _road_metres: Array[PackedFloat32Array] = []
var _landmarks := {}


func _ready() -> void:
	active_area = session.area
	if active_area == "surface":
		_build_surface()
	else:
		interior = Interior.new()
		interior.space_id = active_area
		add_child(interior)
		update_quest()
	var start := anchor(session.checkpoint)
	if not start.is_finite():
		push_error("Missing authored checkpoint: " + session.checkpoint)
		return
	if active_area == "surface":
		var offset := Vector2(-1.6, 3.8) if session.checkpoint == "wayfarers_rest" else PORTAL_APPROACH
		var arrival := Vector2(start.x, start.z) + offset
		start = surface.ground(arrival, 0.15)
	else:
		var spawn_offset := Vector3(0, 0.13, 0)
		if session.checkpoint == "entry" or session.checkpoint == "fane_threshold":
			spawn_offset.z = 0.8
		start += spawn_offset
	session.data.position = [start.x, start.y, start.z]
	player = Player.new()
	player.app = app
	player.world = self
	player.session = session
	player.router = router
	player.use_overland_lamp = false
	add_child(player)
	if is_instance_valid(terrain): terrain.focus = player
	_finish_spawn.call_deferred()


func _finish_spawn() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	spawn_checked = true


func _build_surface() -> void:
	_create_environment()
	_roads = geography.roads()
	for road in _roads:
		var metres := PackedFloat32Array([0])
		for index in range(1, road.size()):
			metres.append(metres[-1] + road[index - 1].distance_to(road[index]))
		_road_metres.append(metres)
	for site: Dictionary in geography.landmarks():
		_landmarks[site.id] = site
	var start: Vector2 = _landmarks[session.checkpoint].point
	if session.checkpoint == "sunken_fane": start += PORTAL_APPROACH
	terrain = Terrain.new()
	terrain.authored_geography = geography
	terrain.initial_position = Vector3(start.x, geography.height_at(start.x, start.y), start.y)
	add_child(terrain)
	surface = Surface.new()
	surface.terrain = terrain
	surface.geography = geography
	add_child(surface)
	coast = CoastStory.new()
	coast.geography = geography
	surface.add_child(coast)
	valley_sites = ValleySites.new()
	valley_sites.geography = geography
	surface.add_child(valley_sites)
	update_quest()


func update_quest() -> void:
	if active_area == "fane":
		interior.set_lantern_claimed(session.data.lantern)
		interior.set_arch_open(session.quest.stage in ["fane_threshold", "hush_keeper"])
	elif active_area == "surface":
		surface.set_tidewatch_warning(Quest.finished(session.quest))
		coast.set_state(session.coast_story)


func anchor(id: String) -> Vector3:
	if active_area == "surface":
		if id.begins_with("brine_") and id != "brine_head":
			for target in coast.targets(session.coast_story):
				if target.id == id: return target.position
		if id in ["alder_hollow", "cinder_overlook"]:
			for target in valley_sites.targets():
				if target.id == id: return target.position
		if id == "fane_entry":
			var map_point: Vector2 = _landmarks.sunken_fane.point + PORTAL_APPROACH
			return surface.to_global(surface.ground(map_point, 0.10))
		return surface.anchor(id)
	if id in ["fane_exit", "hush_exit"]: return interior.anchor("entry")
	if id == "fane_arch_closed": return interior.anchor("fane_threshold")
	return interior.anchor(id)


func global_map_point() -> Vector2:
	if active_area != "surface" or not is_instance_valid(player): return _landmarks.get("sunken_fane", {}).get("point", Vector2(480, -30))
	var point: Vector3 = surface.to_local(player.global_position)
	return Vector2(point.x, point.z)


func active_targets() -> Array[Dictionary]:
	var aim := Quest.objective(session.quest)
	var result: Array[Dictionary] = []
	match active_area:
		"surface":
			if aim.get("id") in ["wayfarers_rest", "tidewatch"]: result.append(_target(aim.id, Quest.prompt(aim.id)))
			if aim.get("id") != "wayfarers_rest": result.append(_target("fane_entry", "Enter the Sunken Fane"))
			result.append_array(coast.targets(session.coast_story))
			result.append_array(valley_sites.targets())
		"fane":
			result.append(_target("fane_exit", "Return to the surface"))
			if aim.get("id") in ["sunken_fane", "fane_threshold"]: result.append(_target(aim.id, Quest.prompt(aim.id)))
			if aim.get("id") == "hush_keeper": result.append(_target("fane_threshold", "Cross into the Hush"))
			if aim.get("id") == "tidewatch" or Quest.finished(session.quest):
				result.append(_target("fane_arch_closed", "Check the quiet arch"))
		"hush":
			if aim.get("id") == "hush_keeper":
				result.append(_target("hush_keeper", Quest.prompt("hush_keeper")))
				result.append(_target("hush_exit", "Retreat to the Sunken Fane"))
			elif aim.get("id") == "hush_return":
				result.append(_target("hush_return", Quest.prompt("hush_return")))
	return result


func _target(id: String, prompt: String) -> Dictionary:
	return {"id": id, "prompt": prompt, "position": anchor(id)}


func focused() -> Dictionary:
	var closest := INTERACT_DISTANCE * INTERACT_DISTANCE
	var result := {}
	for target in active_targets():
		var point: Vector3 = target.position
		var distance := player.global_position.distance_squared_to(point)
		if distance <= closest and visible_between(player.action_origin(), point + Vector3.UP * 0.99):
			closest = distance
			result = target
	return result


func guide_target(objective: Dictionary) -> Dictionary:
	if objective.is_empty(): return {}
	var marker := objective.duplicate()
	if active_area == "surface" and objective.space != "surface":
		marker.name = "Sunken Fane entrance"
		marker.action = "Enter the Sunken Fane" if objective.id == "sunken_fane" else "Return to the Sunken Fane"
		marker.id = "fane_entry"
		marker.position = anchor(marker.id)
	elif active_area == "fane" and objective.space == "surface":
		marker.id = "fane_exit"
		marker.name = "Fane stair"
		marker.action = "Leave the Fane for " + ("Tidewatch" if objective.id == "tidewatch" else "Wayfarer’s Rest")
		marker.position = anchor(marker.id)
	elif active_area == "fane" and objective.space == "hush":
		marker.id = "fane_threshold"
		marker.name = "Fane arch"
		marker.action = "Cross back into the Hush"
		marker.position = anchor(marker.id)
	else:
		marker.position = anchor(marker.id)
	if active_area == "surface" and marker.id in ["fane_entry", "tidewatch"]:
		_guide_along_road(marker)
	elif active_area != "surface":
		var waypoint: Vector3 = interior.guidance_path(marker.id, player.global_position)
		if waypoint.is_finite() and not waypoint.is_equal_approx(marker.position):
			marker.position = waypoint
			marker.via = "Follow the lamps" if active_area == "hush" else "Follow the gallery"
	return marker


func _guide_along_road(marker: Dictionary) -> void:
	var current := global_map_point()
	if player.global_position.distance_squared_to(marker.position) < 27.0 * 27.0:
		if marker.id == "fane_entry": _guide_fane_approach(marker, current)
		return
	var main := _roads[0]
	var target_id := "sunken_fane" if marker.id == "fane_entry" else "tidewatch"
	var stop: Vector2 = _landmarks[target_id].point
	var stop_index := main.find(stop)
	if stop_index < 1: return
	var nearest := current
	var best_distance := INF
	var segment := 1
	var route_index := 0
	for candidate in _roads.size():
		var road := _roads[candidate]
		# Near a junction, let the main road take over before the last step.
		if candidate != 0 and current.distance_squared_to(road[0]) < 4.0: continue
		for index in range(1, road.size()):
			var point := Geometry2D.get_closest_point_to_segment(current, road[index - 1], road[index])
			var distance := point.distance_squared_to(current)
			if distance < best_distance:
				best_distance = distance
				nearest = point
				segment = index
				route_index = candidate
	var path := _roads[route_index]
	var end := stop_index if route_index == 0 else 0
	var metres := _road_metres[route_index]
	var along := metres[segment - 1] + nearest.distance_to(path[segment - 1])
	var length_left := absf(metres[end] - along) + sqrt(best_distance)
	if route_index != 0:
		var junction := main.find(path[0])
		if junction >= 0: length_left += absf(_road_metres[0][stop_index] - _road_metres[0][junction])
	var next := nearest
	if best_distance < 14.0 * 14.0:
		next = _road_step(path, nearest, segment, end)
	marker.via = "Follow the road"
	marker.distance_label = length_left
	marker.position = surface.to_global(surface.road_position(next) + Vector3.UP * 0.45)


func _road_step(path: PackedVector2Array, nearest: Vector2, segment: int, end: int) -> Vector2:
	var next := nearest
	var step := 1 if segment <= end else -1
	var index := segment if step > 0 else segment - 1
	var remaining := ROUTE_LOOKAHEAD
	while index >= 0 and index < path.size():
		var corner := path[index]
		var metres := next.distance_to(corner)
		if index == end or metres >= remaining:
			return next.move_toward(corner, remaining)
		next = corner
		remaining -= metres
		index += step
	return next


func _guide_fane_approach(marker: Dictionary, current: Vector2) -> void:
	var entrance: Vector2 = _landmarks.sunken_fane.point
	var offset := current - entrance
	# Keep the approach clear of the arch columns and plinth on either side.
	if offset.y >= 2.2: return
	var side := -1.0 if offset.x < 0.0 else 1.0
	var corner := entrance + Vector2(side * 4.5, 3.2 if absf(offset.x) >= 3.8 else offset.y)
	marker.name = "Fane steps"
	marker.via = "Approach the south steps"
	marker.position = surface.to_global(surface.ground(corner, 0.28))


func surface_region(point: Vector2) -> String:
	return "Tidewatch Quay" if Surface.QUAY.has_point(point) else geography.region_at(point.x, point.y)


func _physics_process(delta: float) -> void:
	if not spawn_checked or not app.playing(): return
	session.data.tick += 1
	if int(session.data.tick) - int(session.data.last_resource_spend) > 85:
		session.data.stamina = minf(100, session.data.stamina + 18.0 * delta)
		session.data.magicka = minf(100, session.data.magicka + 18.0 * delta)
	Combat.update_projectiles(self, delta)
	if active_area != "surface" or maxf(absf(player.position.x), absf(player.position.z)) < 1024.0: return
	var shift: Vector3 = terrain.rebase(player.position)
	surface.position -= shift
	for body in surface.find_children("*", "CollisionObject3D", true, false):
		body.force_update_transform()
	for bolt in projectiles:
		if is_instance_valid(bolt.node): bolt.node.position -= shift
	player.position -= shift
	player.last_ground -= shift
	player.camera.global_position -= shift
	player.reset_physics_interpolation()
	terrain.follow_position(player.position)


func coastal_hazard(point: Vector3) -> String:
	if active_area != "surface": return ""
	var original: Vector3 = surface.to_local(point)
	if not geography.bounds().has_point(Vector2(original.x, original.z)): return OUTSIDE_PROMPT
	var level: float = geography.water_level(original.x, original.z)
	if level > -19.0 and original.y < level - 0.06:
		return "The current pushes you back to dry ground. Look for a crossing."
	return ""


func is_campaign() -> bool:
	return true


func is_indoors() -> bool:
	return active_area != "surface" or surface.inside_inn(player.global_position if is_instance_valid(player) else Vector3.ZERO)


func hostiles_near(_point: Vector3, _radius: float) -> bool:
	return false


func visible_between(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func melee(attacker: Node3D, heavy: bool, hit_ids: Dictionary) -> void:
	Combat.melee(self, attacker, heavy, hit_ids)


func shove(from: Vector3, direction: Vector3) -> void:
	Combat.shove(self, from, direction)


func fire_bolt(from: Vector3, direction: Vector3, charged: bool) -> void:
	Combat.fire_bolt(self, from, direction, charged)


func _create_environment() -> void:
	var ambience := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("849f9f")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("c8d3c3")
	environment.ambient_light_energy = 0.49
	environment.fog_enabled = true
	environment.fog_light_color = Color("9bb2ab")
	environment.fog_density = 0.0038
	ambience.environment = environment
	add_child(ambience)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, -44, 0)
	sun.light_color = Color("ffe5c4")
	sun.light_energy = 0.72
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 42.0
	add_child(sun)
