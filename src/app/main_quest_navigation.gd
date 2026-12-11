extends RefCounted

const Route = preload("res://src/world/campaign_route.gd")
const DistrictLandscape = preload("res://src/world/district_landscape.gd")
const Generator = preload("res://src/world/generator.gd")
const HushWorld = preload("res://src/world/hush_world.gd")
const FaneSluice = preload("res://src/world/fane_sluice.gd")
const CourtSite = preload("res://src/world/court_breach_site.gd")
const CourtBreach = preload("res://src/game/court_breach.gd")
const Finale = preload("res://src/game/campaign_finale.gd")
const CampaignRelay = preload("res://src/world/campaign_relay.gd")
const Forts = preload("res://src/world/campaign_forts.gd")
const ReliefSite = preload("res://src/world/fort_relief_site.gd")
const ThornrestReliefSite = preload("res://src/world/thornrest_relief_site.gd")
const Navigation = preload("res://src/app/navigation_landmarks.gd")
const Pathfinder = preload("res://src/world/campaign_pathfinder.gd")
const DistrictSession = preload("res://src/game/session.gd")
const BellWarden = preload("res://src/combat/bell_warden.gd")
const Festival = preload("res://src/game/festival_emergency.gd")

const ROAD_LABEL := "King’s Road"
const DISTRICT_ROAD_LABEL := "Wayfarer’s Rest road"
const GATE_Z := Forts.CENTRE_Z + Forts.HALF_WIDTH
const FANE_DOORS := [-9.0, -27.0, -45.0, -63.0]

var _last_search := 0
var _search_world := 0
var _search_id := ""
var _search_from := Vector3.INF
var _search_target := Vector3.INF
var _local_waypoint := Vector3.INF
var _branch_owner: RefCounted
var _branch := PackedVector2Array()


static func district_destination(current: RefCounted, sites: Node3D, id: String) -> Vector3:
	var live := is_instance_valid(sites)
	if id in ["dawn_alarm", "dawn_ward", "dawn/raider"]:
		if id == "dawn/raider" and live and is_instance_valid(sites.dawn_raider):
			return sites.to_local(sites.dawn_raider.global_position)
		return DistrictSession.dawn_opening_position(current.manifest, id)
	if id.begins_with("hush_person/"):
		var person := id.trim_prefix("hush_person/")
		if live and is_instance_valid(sites.hush_world):
			var actor: Node3D = sites.hush_world.people.get(person, {}).get("actor")
			if is_instance_valid(actor): return sites.to_local(actor.global_position)
		var record: Dictionary = current.data.hush.people.get(person, {})
		return HushWorld.anchor_position(current.manifest, current.data, record.get("anchor", "mere_square"))
	if live and sites.npcs.has(id):
		var actor: Node3D = sites.npcs[id].node
		if is_instance_valid(actor): return sites.to_local(actor.global_position)
	if current.data.space == "dungeon":
		match id:
			"fane_exit": return Vector3(0, 0, 5)
			"archive_stair": return DistrictSession.HushRescue.ARCHIVE_STAIR
			"hush_warden_seal": return BellWarden.HOME + BellWarden.SEAL_OFFSET
			"fane_prep": return BellWarden.PREPARATION
			"fane_sluice_release": return FaneSluice.RELEASE_POSITION
			"room/lantern": return Vector3(0, 0, -18)
			"room/mechanism": return Vector3(-signf(current.manifest.rooms[-1].x) * 3.0, 0, -36)
			"room/archive": return Vector3(0, 0, -74)
			"room/shortcut": return Vector3(signf(current.manifest.rooms[-1].x) * 19.0, 0, -36)
			"fane/wraith":
				if live and is_instance_valid(sites.fane_wraith): return sites.fane_wraith.position
				return Vector3(current.manifest.rooms[-1].x, 0, -36)
			"fane/skirmisher":
				if live and is_instance_valid(sites.fane_skirmisher): return sites.fane_skirmisher.position
				return Vector3(0, 0.1, -36)
			"fane_warden":
				if live and is_instance_valid(sites.bell_warden): return sites.bell_warden.position
	var anchor := HushWorld.anchor_position(current.manifest, current.data, id)
	match id:
		"cart": return current.cart_position()
		"fane": return anchor + Vector3(0, 0, -3)
		"bridge": return anchor + Vector3.LEFT * 18.0
		"footbridge": return anchor + Vector3.RIGHT * 19.0
		"miller", "reeve", "recipient", "surface_refuge": return anchor + Vector3.BACK * 3.0
		"hush_visit":
			return HushWorld.anchor_position(current.manifest, current.data, "mere_square") + Vector3(-2.6, 0, 2.5)
		"hush_message":
			return HushWorld.anchor_position(current.manifest, current.data, "mere_square") + Vector3(-3, 0, 3.5)
		"hush_roster":
			return HushWorld.anchor_position(current.manifest, current.data, "mere_storehouse") + Vector3(6, 0, 4.5)
	return anchor


static func overland_destination(world: Node3D, route: Dictionary, origin: Vector3, id: String) -> Vector3:
	var fort := Route.position(route, "nessa_fort")
	match id:
		"nessa/gate/0", "nessa/gate/1":
			var site: Node3D = world.fort_relief_site
			if is_instance_valid(site):
				for raider in site.raiders:
					if is_instance_valid(raider) and raider.id == id: return raider.global_position + origin
			return fort + (Vector3(-1.5, 0, 12) if id.ends_with("/0") else Vector3(1.5, 0, 15))
		"nessa_relief_crews":
			var site: Node3D = world.fort_relief_site
			var progress: float = world.session.data.get("fort_relief", {}).get("escort_progress", 0.0)
			if is_instance_valid(site): progress = site.progress
			return fort + Vector3(0, 0, lerpf(ReliefSite.DEPARTURE, ReliefSite.ARRIVAL, progress) - 2.5)
		"thornrest_finish":
			var plan: String = world.session.data.get("thornrest_work", {}).get("plan", "anchor")
			return Route.position(route, "thornrest") + ThornrestReliefSite.finish_offset(plan)
		"court_confrontation": return CourtSite.WORLD_POSITION + CourtSite.DEVICE_OFFSET + Vector3.BACK * 0.4
		CourtBreach.SERVICE_PANEL: return CourtSite.WORLD_POSITION + CourtSite.SERVICE_PANEL_OFFSET
		Finale.RELEASE_HANDLE: return Route.position(route, "last_relay") + CampaignRelay.RELEASE_HANDLE_OFFSET
		"court_escape": return CourtSite.WORLD_POSITION + Vector3.BACK * 17.0
	return Route.position(route, id)


func surface(objective: Dictionary, world: Node3D, district: RefCounted, sites: Node3D, origin: Vector3) -> Dictionary:
	if objective.is_empty(): return {}
	var attachment: RefCounted = world.terrain.district_attachment
	var player: Vector3 = world.player.global_position + origin
	var from_district: Vector3 = attachment.district_position(player)
	if not objective.get("pinned", false) and objective.id in ["festival_family", "festival_workers", "festival_volunteers"]:
		objective = _nearest_market_group(objective, district, from_district)
	var id: String = objective.id
	var to_district: bool = objective.space == "surface"
	var destination: Vector3 = attachment.world_position(district_destination(district, sites, id)) if to_district \
		else overland_destination(world, world.session.manifest.route, origin, id)
	if not destination.is_finite(): return {}
	if id in ["thornrest_finish", Finale.RELEASE_HANDLE]:
		var site: Node3D = world.thornrest_relief_site if id == "thornrest_finish" else world.finale_stations.get("last_relay")
		if is_instance_valid(site):
			var instruction: Dictionary = site.guidance()
			objective = objective.duplicate()
			if not instruction.is_empty():
				destination = instruction.position + origin
				objective.erase("input")
				objective.merge(instruction, true)
			elif id == "thornrest_finish":
				objective.action = "Check on the crew"
			else:
				objective.name = "Release wheel"
				objective.action = "Turn the release wheel"
	if _branch_owner != attachment:
		_branch_owner = attachment
		_branch = DistrictLandscape.connection_points(district.manifest)
	var local_district := absf(from_district.x) < 215.0 and from_district.z < 125.0 and from_district.z > -175.0
	var route_step := {}
	if to_district:
		if not local_district:
			if player.z > -200.0 and attachment.branch_distance(player.x, player.z) > 24.0:
				route_step = _overland_step(player, _point(_branch[-1]))
			if route_step.is_empty(): route_step = _district_branch(player, _branch, true)
		else:
			route_step = _river_step(district, attachment, from_district, destination)
			if route_step.is_empty() and id == "festival_refuge" and is_instance_valid(sites) and is_instance_valid(sites.hush_world):
				var group: Vector3 = sites.hush_world.festival_escort_position()
				if group.is_finite() and _distance(from_district, group) > sites.hush_world.ESCORT_LEASH:
					route_step = _step(attachment.world_position(group), "Waiting group")
					objective = objective.duplicate()
					objective.action = "Return to the waiting group"
	elif id == "court_escape":
		if absf(player.x - destination.x) > 1.1 and player.z < destination.z - 2.0:
			route_step = _step(Vector3(destination.x, 0, player.z), "Center lane")
	elif local_district or (player.z < -8.0 and attachment.branch_distance(player.x, player.z) < 20.0):
		route_step = _river_step(district, attachment, from_district, _point(_branch[0]))
		if route_step.is_empty(): route_step = _district_branch(player, _branch, false)
	else:
		route_step = _overland_step(player, destination)
	destination -= origin
	destination.y = world.terrain.height_at(destination.x, destination.z)
	if not route_step.is_empty():
		var next: Vector3 = route_step.position - origin
		next.y = world.terrain.height_at(next.x, next.z)
		route_step.position = next
	return _resolve(objective, world, destination, route_step, world.terrain)


static func _nearest_market_group(objective: Dictionary, district: RefCounted, player: Vector3) -> Dictionary:
	var next := objective.duplicate()
	var shortest := INF
	var groups := Festival.outcomes(district.data.festival)
	for group: String in Festival.RESCUE_GOALS:
		if groups[group].status != "present": continue
		var id := "festival_" + group
		var distance := _distance(player, district_destination(district, null, id))
		if distance >= shortest: continue
		shortest = distance
		next.id = id
		next.name = Festival.GROUPS[group].name
	return next


func district_interior(objective: Dictionary, world: Node3D) -> Dictionary:
	if objective.is_empty(): return {}
	var destination := district_destination(world.session, world, objective.id)
	if not destination.is_finite(): return {}
	var step := {}
	if world.session.data.space == "dungeon":
		var player: Vector3 = world.player.global_position
		if not world.gallery_layout.is_empty() and objective.get("input") == "interact":
			# Map room objectives to their physical interaction areas while
			# retaining the room IDs for route and map tracking.
			objective = objective.duplicate()
			objective.focus_id = {"room/lantern": "lantern", "fane_exit": "ascend",
				"fane_prep": "hush_fane_prep"}.get(objective.id, objective.id)
			objective.requires_focus = true
		if not world.gallery_layout.is_empty() and (absf(player.x) > 7.0 or absf(destination.x) > 7.0):
			var route := _site_route(world.gallery_layout, player, {objective.id: destination})
			if not route.is_empty(): step = _site_step(world.gallery_layout, route.path)
		else:
			step = _fane_step(player, destination)
	elif objective.id == "return_threshold" and world.session.data.get("dawn_quest", false) \
			and world.session.data.hush.people.miri.status == "follow" \
			and _distance(world.player.global_position, destination) <= 5.0:
		objective = objective.duplicate()
		if "miri" in world.hush_survivors_at_return():
			objective.action = "Bring Miri to safety"
		else:
			objective.action = "Wait for Miri to catch up"
			objective.erase("input")
	return _resolve(objective, world, destination, step)


func site_dungeon(world: Node3D, action: String, return_open: bool, guards: Dictionary) -> Dictionary:
	var layout: Dictionary = world.layout
	var mine: bool = layout.rooms.has("junction")
	var player: Vector3 = world.player.global_position
	var space: String = world.session.data.campaign_space
	var mark := {"space": space, "action": action}
	var targets := {}
	if return_open:
		mark.name = "Mine entrance" if mine else "Surface stair"
		mark.action = "Climb out of the mine" if mine else "Take the stair to the surface"
		targets[space + "/ascend"] = layout.targets.ascend.position
	elif guards.is_empty():
		mark.name = "Service gallery lever" if mine else "Burial chamber"
		targets[space + "/complete"] = layout.targets.complete.position
	else:
		mark.name = "Mine guard" if mine else "Burial chamber"
		for room: String in guards:
			var guard: Node3D = guards[room]
			targets[space + "/" + room] = guard.global_position if is_instance_valid(guard) else layout.rooms[room].center
	if guards.is_empty():
		mark.input = "interact"
		mark.requires_focus = true
	var route := _site_route(layout, player, targets, return_open, guards.is_empty())
	if route.is_empty(): return {}
	mark.id = route.id
	var step := _site_step(layout, route.path, mine and guards.is_empty() and not return_open)
	return _resolve(mark, world, targets[mark.id], step)


static func _river_step(district: RefCounted, attachment: RefCounted, from: Vector3, to: Vector3) -> Dictionary:
	var crossing := Navigation.district_river_waypoint(district, from, attachment.district_position(to))
	if not crossing.is_empty(): crossing.position = attachment.world_position(crossing.position)
	return crossing


static func _district_branch(player: Vector3, branch: PackedVector2Array, entering: bool) -> Dictionary:
	# Join the streamed road at the closest segment, then keep its next turn in view.
	var point := Vector2(player.x, player.z)
	var nearest := INF
	var segment := 0
	var projection := branch[0]
	for index in range(1, branch.size()):
		var closest := Geometry2D.get_closest_point_to_segment(point, branch[index - 1], branch[index])
		var distance := point.distance_squared_to(closest)
		if distance >= nearest: continue
		nearest = distance
		projection = closest
		segment = index
	var junction := branch[-1]
	if entering and player.z > -12.0 and nearest > 9.0 ** 2:
		if absf(player.x - junction.x) > 24.0 and absf(player.z) > 8.0:
			return _step(Vector3(player.x, 0, 0), ROAD_LABEL)
		return _step(_point(junction), DISTRICT_ROAD_LABEL)
	if nearest > 6.0 ** 2:
		return _step(_point(projection), DISTRICT_ROAD_LABEL)
	var next := segment - 1 if entering else segment
	var direction := -1 if entering else 1
	if point.distance_to(branch[next]) < 4.0: next += direction
	if next < 0 or next >= branch.size(): return {}
	return _step(_point(branch[next]), DISTRICT_ROAD_LABEL)


static func _overland_step(player: Vector3, destination: Vector3) -> Dictionary:
	for centre: Vector2 in Forts.CENTRES:
		var in_courtyard := absf(player.x - centre.x) < Forts.HALF_WIDTH and player.z < GATE_Z \
			and player.z > Forts.CENTRE_Z - Forts.HALF_WIDTH
		var enters_courtyard := absf(destination.x - centre.x) < Forts.HALF_WIDTH and destination.z < GATE_Z \
			and destination.z > Forts.CENTRE_Z - Forts.HALF_WIDTH
		if in_courtyard and not enters_courtyard:
			return _step(Vector3(centre.x, 0, GATE_Z + 2.0), "South gate")
		if enters_courtyard and not in_courtyard and (absf(player.x - centre.x) > 2.0 or player.z < GATE_Z):
			var approach := Vector3(centre.x, 0, GATE_Z + 3.0)
			var across := player.x - centre.x
			if player.z <= Forts.CENTRE_Z - Forts.HALF_WIDTH and absf(across) < Forts.HALF_WIDTH + 3.0:
				var side := -1.0 if across < 0.0 else 1.0
				return _step(Vector3(centre.x + side * (Forts.HALF_WIDTH + 4.0), 0, player.z), "South gate")
			if player.z < GATE_Z and absf(across) >= Forts.HALF_WIDTH:
				return _step(Vector3(player.x, 0, approach.z), "South gate")
			if absf(player.z - approach.z) < 24.0: return _step(approach, "South gate")
	if absf(player.x - destination.x) <= 6.0: return {}
	if absf(player.z) > 9.0 and _distance(player, destination) > 70.0:
		return _step(Vector3(player.x, 0, 0), ROAD_LABEL)
	if absf(destination.z) > 9.0 and absf(player.x - destination.x) > 55.0:
		return _step(Vector3(destination.x, 0, 0), ROAD_LABEL)
	return {}


static func _fane_step(player: Vector3, destination: Vector3) -> Dictionary:
	# The main gallery has narrow openings between each chamber.
	var crosses_branch := absf(destination.x) > 7.0 or absf(player.x) > 7.0
	if crosses_branch and absf(player.z + 36.0) < 7.5 and absf(player.x) < 7.0 \
			and absf(destination.x) > 7.0 and absf(player.z + 36.0) > 1.0:
		return _step(Vector3(player.x, 0, -36), "Side passage")
	if absf(player.x) > 7.0 and absf(destination.x) < 7.0:
		return _step(Vector3(0, 0, -36), "Main passage")
	var north := destination.z < player.z
	for index in FANE_DOORS.size():
		var door: float = FANE_DOORS[index if north else FANE_DOORS.size() - index - 1]
		var direction := -1.0 if north else 1.0
		if (door - player.z) * direction < -0.5 or (destination.z - door) * direction <= 0.0: continue
		var entry := Vector3(0, 0, door - direction * 3.0)
		var exit := Vector3(0, 0, door + direction * 3.0)
		if absf(player.x) > 1.25 and (entry.z - player.z) * direction > 0.5: return _step(entry, "Main passage")
		return _step(exit, "Main passage")
	return {}


# Link the player and moving guards to their room, or to both ends of a passage.
# Only the entry end of the return tunnel is barred. Its far end and any side
# rooms are accessible from the final chamber even before claiming the reward.
static func _site_anchors(layout: Dictionary, point: Vector3, return_open: bool, drained: bool) -> Array:
	var here := Vector2(point.x, point.z)
	for id: String in layout.rooms:
		var room: Dictionary = layout.rooms[id]
		var centre := Vector2(room.center.x, room.center.z)
		if Rect2(centre - room.size * 0.5, room.size).has_point(here): return [id]
	var nearest := INF
	var passage := []
	for link: Array in layout.links:
		var a: Vector3 = layout.rooms[link[0]].center
		var b: Vector3 = layout.rooms[link[1]].center
		var closest := Geometry2D.get_closest_point_to_segment(here, Vector2(a.x, a.z), Vector2(b.x, b.z))
		var distance := here.distance_squared_to(closest)
		if distance >= nearest: continue
		nearest = distance
		passage = link
	if not return_open and "entry" in passage and "return" in passage: return ["return"]
	if not drained and "junction" in passage and "flooded" in passage: return ["junction"]
	return passage


static func _site_route(layout: Dictionary, player: Vector3, targets: Dictionary, return_open := true, drained := true) -> Dictionary:
	var names: Array = layout.rooms.keys()
	var graph := AStar3D.new()
	for index in names.size():
		graph.add_point(index, layout.rooms[names[index]].center)
	for link: Array in layout.links:
		if not return_open and "entry" in link and "return" in link: continue
		if not drained and "junction" in link and "flooded" in link: continue
		graph.connect_points(names.find(link[0]), names.find(link[1]))
	var start := names.size()
	var end := start + 1
	var origins := _site_anchors(layout, player, return_open, drained)
	graph.add_point(start, player)
	for room: String in origins: graph.connect_points(start, names.find(room), false)
	# Compare walking distances so the guide follows either branch of the mine loop.
	var shortest := INF
	var result := {}
	for id: String in targets:
		var destination: Vector3 = targets[id]
		var goals := _site_anchors(layout, destination, return_open, drained)
		graph.add_point(end, destination)
		if origins == goals:
			graph.connect_points(start, end, false)
		else:
			for room: String in goals: graph.connect_points(names.find(room), end, false)
		var path := graph.get_point_path(start, end)
		graph.remove_point(end)
		if path.is_empty(): continue
		var length := 0.0
		for index in range(1, path.size()): length += _distance(path[index - 1], path[index])
		if length < shortest:
			shortest = length
			result = {"id": id, "path": path}
	return result


static func _site_step(layout: Dictionary, path: PackedVector3Array, steam := false) -> Dictionary:
	if path.size() == 2: return {}
	var player := path[0]
	var waypoint := path[1]
	# A moving enemy can be in the adjoining corridor. Once lined up, keep
	# pointing through the door instead of sending the player back to centre.
	if path.size() == 3:
		var direction := path[2] - waypoint
		var across := Vector3.BACK if absf(direction.x) > absf(direction.z) else Vector3.RIGHT
		if absf((player - waypoint).dot(across)) <= 1.1: return {}
	# Line up with a narrow doorway before turning into a connecting corridor.
	if path.size() > 3:
		var axis := waypoint.direction_to(path[2])
		var offset := player - waypoint
		if steam and waypoint == layout.rooms.flooded.center and path[2] == layout.rooms.terminal.center:
			# Follow the nearer side lane past the grate, then line up with the exit.
			var side := axis.cross(Vector3.UP)
			var lateral := offset.dot(side)
			if absf(lateral) > layout.rooms.flooded.size.x * 0.5:
				return _step(waypoint + side * signf(lateral) * 2.55, "Lower tracks")
			var turn := waypoint + axis * 2.9
			if offset.dot(axis) < 2.4:
				return _step(turn + side * (2.55 if lateral >= 0.0 else -2.55), "Around the steam")
			if absf(lateral) > 1.1: return _step(turn, "Lower tracks")
		if absf(offset.dot(axis.cross(Vector3.UP))) <= 1.1: waypoint = path[2]
	return _step(waypoint, "Passage")


func _resolve(objective: Dictionary, world: Node3D, destination: Vector3, step: Dictionary, terrain: Node3D = null) -> Dictionary:
	var mark := objective.duplicate()
	var id: String = objective.id
	if objective.get("input") == "interact" and (id.begins_with("dawn_") or id.begins_with("festival_")):
		mark.requires_focus = true
	var point: Vector3 = step.get("position", destination)
	mark.position = point
	mark.destination = destination
	if step.has("via"): mark.via = step.via
	var assist := _around_obstacle(world, objective.id, point, terrain, step.is_empty())
	if assist.is_finite():
		mark.position = assist
		if not mark.has("via"): mark.via = "Clear path"
	return mark


func _around_obstacle(world: Node3D, id: String, target: Vector3, terrain: Node3D, interaction: bool) -> Vector3:
	var player: Node3D = world.player
	var from := player.global_position
	var distance := _distance(from, target)
	if distance < 2.6 or not world.spawn_checked or id == "court_escape": return Vector3.INF
	var now := Time.get_ticks_msec()
	if _search_world == world.get_instance_id() and _search_id == id and now - _last_search < 420 \
			and _distance(_search_from, from) < 4.0 and _distance(_search_target, target) < 2.0 \
			and (not _local_waypoint.is_finite() or _distance(_local_waypoint, from) > 1.25):
		return _local_waypoint
	_last_search = now
	_search_world = world.get_instance_id()
	_search_id = id
	_search_from = from
	_search_target = target
	_local_waypoint = Vector3.INF
	# Check ahead within the streamed colliders. Interactable props need room to stand beside them.
	var goal := target
	if distance > 18.0:
		goal = from.lerp(target, 18.0 / distance)
		goal.y = terrain.height_at(goal.x, goal.z) if terrain != null else from.y
	elif interaction:
		var approach := Vector3(from.x - target.x, 0, from.z - target.z).normalized()
		goal += approach * 1.6
	if Pathfinder.segment_clear(player, from, goal, terrain): return _local_waypoint
	var safe := Pathfinder.nearest_safe_point(player, goal, terrain, 4.5)
	if not safe.is_finite(): return _local_waypoint
	var path := Pathfinder.find_path(player, safe, terrain, 28.0, 128)
	for index in range(mini(path.size(), 4) - 1, -1, -1):
		var candidate: Vector3 = path[index]
		if not Pathfinder.segment_clear(player, from, candidate, terrain): continue
		if _distance(candidate, target) > 1.8: _local_waypoint = candidate
		break
	return _local_waypoint


static func _distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _point(value: Vector2) -> Vector3:
	return Vector3(value.x, 0.0, value.y)


static func _step(point: Vector3, via: String) -> Dictionary:
	return {"position": point, "via": via}
