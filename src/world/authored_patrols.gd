extends Node
## Track travel in permanent atlas coordinates. Only physical actors and
## their destinations live in the moving terrain frame.

const Campaign = preload("res://src/world/campaign_enemies.gd")
const Campfire := preload("res://src/world/authored_campfire.gd")
const Night = preload("res://src/game/night_encounters.gd")
const Session = preload("res://src/game/authored_session.gd")
const Keepsakes = preload("res://src/game/authored_keepsakes.gd")
const QuestSites = preload("res://src/world/authored_quest_sites.gd")
const DAY_KINDS = ["skirmisher", "charger", "skirmisher", "goblin"]
const REGIONAL := {"ridge": "troll", "upland": "troll", "hills": "ogre", "desert": "ogre"}
const CELL := 64.0
const DAY_LIMIT := 3
const NIGHT_LIMIT := 8
const PACK_DELAY := 6.0
const MAX_HUNTERS := 2
const REFRESH := 0.5
const RETIRE_DISTANCE := 102.0


class Hunter extends Campaign.CampaignEnemy:
	var travel := false
	var camp := false
	var first_sight := Vector2.INF

	func _patrol_draw() -> int:
		return hash(id)

	func _starting_health() -> int:
		return max_hp if camp else world.session.patrol_health(id, max_hp)

	func _record_recovery(restored: int) -> bool:
		return camp or world.session.record_patrol_health(id, restored)

	func _record_damage(amount: int, _credit: bool) -> bool:
		if hp <= 0 or retreating or amount <= 0: return false
		var remaining := maxi(0, hp - amount)
		var before: int = world.session.data.hp
		# A camp attack has no permanent post or respawn timer.
		if camp:
			if remaining == 0: world.session.reward_patrol_defeat()
		elif not world.session.record_patrol_health(id, remaining):
			return false
		hp = remaining
		if hp == 0:
			world.app.toast("Hollowed defeated. Recovered 1 HP." if world.session.data.hp > before else "Hollowed defeated.")
		return true

	func _aware_of_player(distance: float, target: Vector3) -> bool:
		if not super._aware_of_player(distance, target):
			if not engaged(): first_sight = Vector2.INF
			return false
		var here: Vector2 = world.global_map_point()
		if first_sight == Vector2.INF or distance <= maxf(4.0, combat_profile.trigger):
			first_sight = here
		# Give up a long chase, but keep fighting a player who stays close.
		return first_sight.distance_squared_to(here) <= 38.0 ** 2


var world: Node3D
var last_night := false
var dawn_grace := false
var active := {}
var campfire: Node3D
var _shelters := {}
var _previous := Vector2.INF
var _departure := Vector2.INF
var _heading := Vector2.ZERO
var _spacing := 0.0
var _awaiting_contact := false
var _refresh := 0.0
var _pack_delay := 0.0
var _quiet := 0.0
var _transition_tick := -10000


func _ready() -> void:
	last_night = world.session.patrol_night()
	for site in world.geography.landmarks():
		if site.kind == "pass": continue
		var radius := 38.0 if site.kind == "settlement" else 24.0
		if site.id == "river_bridge": radius = 26.0
		# Shelter the orchard yard without also closing the bend to patrols.
		if site.id == "thornapple": radius = 21.0
		_reserve(site.point, radius)
	# Crews on the outer piers share the town's protection.
	_reserve(Vector2(674, 169), 35.0)
	for station: Array in QuestSites.STATIONS.values():
		_reserve(world.surface.places[station[0]] + station[1], 10.0)
	for site: Dictionary in Keepsakes.SITES.values():
		_reserve(site.point, 4.5)


func _cell(point: Vector2) -> Vector2i:
	return Vector2i((point / CELL).floor())


func _reserve(point: Vector2, radius: float) -> void:
	var cell := _cell(point)
	for x in range(cell.x - 1, cell.x + 2):
		for z in range(cell.y - 1, cell.y + 2):
			var key := Vector2i(x, z)
			if not _shelters.has(key): _shelters[key] = []
			_shelters[key].append([point, radius])


func _protected(point: Vector2, margin := 0.0) -> bool:
	for site: Array in _shelters.get(_cell(point), []):
		if point.distance_squared_to(site[0]) <= (float(site[1]) + margin) ** 2: return true
	return false


func in_shelter(at: Vector3) -> bool:
	var point: Vector3 = world.surface.to_local(at)
	return world.home != null or _protected(Vector2(point.x, point.z))


func can_pursue(origin: Vector3, target: Vector3) -> bool:
	return not in_shelter(origin) and not in_shelter(target)


func can_step(origin: Vector3, target: Vector3, _retiring := false) -> bool:
	return not in_shelter(target) or in_shelter(origin)


func danger() -> bool:
	if world.enemies.is_empty() or in_shelter(world.player.global_position): return false
	for actor: Hunter in world.enemies:
		if not actor.retreating and (actor.engaged() or actor.position.distance_squared_to(world.player.position) < 14.0 ** 2):
			return true
	return false


# Check the route before rolling for an attack. A bank, cliff or shelter
# must never turn a successful ambush roll into a free night's sleep.
func camp_approaches() -> Array[Vector3]:
	var approaches: Array[Vector3] = []
	var here: Vector2 = world.global_map_point()
	var player: Vector3 = world.player.global_position
	if in_shelter(player): return approaches
	# Prefer the sides of the screen, clear of the wake-up message.
	var right: Vector3 = world.player.camera.global_basis.x
	for index in 12:
		var direction := Vector2(right.x, right.z).rotated((index / 2) * PI / 6.0)
		if index % 2 == 1: direction = -direction
		var offset := direction * (6.5 if approaches.is_empty() else 8.0)
		var candidate := player + Vector3(offset.x, 0.0, offset.y)
		if not approaches.is_empty() and candidate.distance_squared_to(approaches[0]) < 5.0 ** 2: continue
		if not _open_approach(here, here + offset): continue
		var feet := Campaign.Pathfinder.ground_step(world.player, player, candidate, world.terrain)
		if not feet.is_finite() or world.terrain.is_submerged(feet, -0.35): continue
		if not world.visible_between(feet + Vector3.UP, player + Vector3.UP): continue
		approaches.append(feet)
		if approaches.size() == MAX_HUNTERS: break
	return approaches


func _open_approach(here: Vector2, point: Vector2) -> bool:
	for site: Array in _shelters.get(_cell(here), []):
		var closest := Geometry2D.get_closest_point_to_segment(site[0], here, point)
		if closest.distance_squared_to(site[0]) <= float(site[1]) ** 2: return false
	return true


func ambush_camp(approaches: Array[Vector3]) -> void:
	# The clock jumped while paused. Start the new roster before its first
	# physics tick so a very late ambush also gets the normal dawn grace.
	last_night = true
	dawn_grace = false
	_pack_delay = PACK_DELAY
	_light_campfire()
	for index in approaches.size():
		var hunter := Hunter.new()
		hunter.camp = true
		_deploy(hunter, "camp/%d" % index, "skirmisher" if index == 0 else "charger", approaches[index])
		hunter._remember_target(world.player.global_position)


func _light_campfire() -> void:
	var here: Vector3 = world.player.global_position
	var ahead := Vector3.UP.cross(world.player.camera.global_basis.x)
	# Keep the flames clear of the player's silhouette and both attackers.
	for angle: float in [-PI / 5.0, PI / 5.0, -PI * 0.75, PI * 0.75]:
		var spot := here + ahead.rotated(Vector3.UP, angle) * 2.5
		var ground := Campaign.Pathfinder.ground_step(world.player, here, spot, world.terrain)
		if not ground.is_finite() or world.terrain.is_submerged(ground, -0.18): continue
		var ray := PhysicsRayQueryParameters3D.create(ground + Vector3.UP * 0.2, ground - Vector3.UP * 0.3, 1)
		var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y < 0.95: continue
		campfire = Campfire.new()
		campfire.motion = world.app.settings.get("bob", 1.0)
		campfire.ground_normal = hit.normal
		campfire.position = world.surface.to_local(hit.position)
		world.surface.add_child(campfire)
		break


func _break_camp() -> void:
	if campfire:
		campfire.queue_free()
		campfire = null


func clear_active() -> void:
	_break_camp()
	for id: String in active.keys(): _remove(id)
	_previous = Vector2.INF
	_pack_delay = 0.0
	_refresh = 0.0
	_quiet = 0.0


func _remove(id: String) -> void:
	var hunter = active[id]
	active.erase(id)
	if is_instance_valid(hunter):
		world.enemies.erase(hunter)
		world.remove_child(hunter)
		hunter.queue_free()


func shift_origin(shift: Vector3) -> void:
	for hunter in active.values():
		if is_instance_valid(hunter): hunter.shift_origin(shift)


func _physics_process(delta: float) -> void:
	if not world.spawn_checked or not world.app.playing(): return
	_refresh -= delta
	_pack_delay = maxf(0.0, _pack_delay - delta)
	var night: bool = world.session.patrol_night()
	if night != last_night:
		last_night = night
		_transition_tick = world.session.valley_ticks
		_previous = Vector2.INF
		_pack_delay = 0.0
	elif _refresh > 0.0: return
	_refresh = REFRESH
	if world.home:
		_recover()
		return
	dawn_grace = not night and world.session.valley_ticks - _transition_tick < Night.DAWN_GRACE_TICKS
	var here: Vector2 = world.global_map_point()
	_retire()
	_recover()
	var due := _advance(here)
	if _protected(here): return
	var limit := NIGHT_LIMIT if night else DAY_LIMIT
	var free := MAX_HUNTERS
	for hunter: Hunter in world.enemies:
		if hunter.engaged() or hunter.sweep_target != Vector3.INF: free -= 1
	if due and free > 0 and active.size() < limit:
		_intercept(here, mini(free, limit - active.size()))
	var ambient := limit - (2 if night else 1)
	if active.size() < ambient and _pack_delay <= 0.0:
		_populate(here, ambient, free if night and _heading == Vector2.ZERO else 0)


func _retire() -> void:
	var camera: Camera3D = world.player.camera
	if campfire and campfire.global_position.distance_squared_to(world.player.global_position) > 32.0 ** 2:
		_break_camp()
	for id: String in active.keys():
		# Corpses finish their own animation before freeing the node.
		if not is_instance_valid(active[id]):
			active.erase(id)
			continue
		var actor: Hunter = active[id]
		if actor.hp <= 0: continue
		var distance := actor.position.distance_squared_to(world.player.position)
		if actor.night_patrol != last_night or actor.retreating:
			if actor.camp and dawn_grace and actor.engaged(): continue
			if not Night.in_retirement_view(camera, actor.position):
				_remove(id)
			elif not actor.engaged() or world.session.valley_ticks - _transition_tick >= Night.DAWN_GRACE_TICKS:
				actor.retreating = true
			continue
		if actor.travel and actor.engaged(): _awaiting_contact = false
		if not actor.travel and actor.sweep_target.is_finite() and actor.sweep_target.distance_squared_to(world.player.position) > 30.0 ** 2:
			actor.sweep_target = Vector3.INF
		if distance > RETIRE_DISTANCE ** 2 and not Night.in_retirement_view(camera, actor.position):
			_remove(id)


# Very long valley journeys have no field potions. Recover gradually only
# after escaping a fight, keeping a reason to take shelter between packs.
func _recover() -> void:
	var data: Dictionary = world.session.data
	if data.hp <= 0 or data.hp >= Session.MAX_HP or danger():
		_quiet = 0.0
		return
	_quiet += REFRESH
	if _quiet >= 6.0:
		data.hp += 1
		_quiet -= 4.0


func _advance(here: Vector2) -> bool:
	var step := here - _previous
	_previous = here
	if step.length_squared() > 12.0 ** 2:
		_departure = here
		_heading = Vector2.ZERO
		_awaiting_contact = false
		_spacing = 22.0 if last_night else 48.0
		return false
	if step.length_squared() < 0.25:
		_heading = Vector2.ZERO
		return false
	var direction := step.normalized()
	_heading = direction if _heading.dot(direction) < 0.5 else _heading.lerp(direction, 0.45).normalized()
	var interval := 48.0 if _awaiting_contact else _spacing
	# Leave a wounded walker a few extra seconds to break contact between
	# night pairs on the long trips between valley settlements.
	if last_night and not _awaiting_contact and world.session.data.hp <= Session.MAX_HP / 2:
		interval += 24.0
	return here.distance_squared_to(_departure) >= interval ** 2


func _along(path: PackedVector2Array, distance: float) -> Vector2:
	for i in range(1, path.size()):
		var length := path[i - 1].distance_to(path[i])
		if length >= distance: return path[i - 1].move_toward(path[i], distance)
		distance -= length
	return path[-1]


func _id(cell: Vector2i, slot: int) -> String:
	return "%s/%d/%d/%d" % ["night" if last_night else "day", cell.x, cell.y, slot]


func _kind(cell: Vector2i, draw: int, slot: int) -> String:
	if not last_night: return DAY_KINDS[draw % DAY_KINDS.size()]
	if slot == 6: return "skirmisher"
	var centre := (Vector2(cell) + Vector2.ONE * 0.5) * CELL
	var biome: String = world.geography.biome_at(centre.x, centre.y)
	var elite: String = REGIONAL.get(biome, "wraith")
	if slot == 7: return ["charger", "goblin", elite][hash(cell) % 3]
	return ["skirmisher", "charger", "goblin", "skirmisher", elite, "charger"][slot]


# Hash the spatial coordinates directly. The final digits of a string
# slot ID otherwise give whole regions the same remainder modulo three.
static func scout_crosses(cell: Vector2i) -> bool:
	return hash(cell) % 3 == 0


func _intercept(here: Vector2, slots: int) -> void:
	for actor: Hunter in world.enemies:
		if actor.travel and actor.sweep_target != Vector3.INF: return
		if actor.position.distance_squared_to(world.player.position) < 8.0 ** 2: return
	var path: PackedVector2Array = world.roads.patrol_path(here, _heading, 98.0)
	# Short approaches work on a hillside. A long view downhill can expose
	# the whole bend, so try farther along the same road before giving up.
	for ahead: float in [36.0, 56.0, 72.0, 86.0]:
		var centre := _along(path, ahead)
		var cell := _cell(centre)
		var placed := false
		for index in (2 if last_night else 1):
			var slot := 6 + index if last_night else 2
			var id := _id(cell, slot)
			if active.has(id) or world.session.patrol_health(id, Night.MAX_ENEMY_HP) == 0: continue
			var draw := hash(id)
			var forward := ahead + float(draw % 5) - 2.0 + index * 6.0
			var post := _along(path, forward)
			var side := post.direction_to(_along(path, forward + 2.0)).orthogonal()
			if index == 0 and (last_night or draw % 2 == 0): side = -side
			# Most daylight scouts skirt the road. Some set out from
			# closer to the verge and aim for the far side of the path.
			var verge := 7.0 + float((draw >> 5) % 5)
			var flank := verge * 0.60
			if last_night:
				verge = 5.0 if index == 0 else 8.0
				flank = 0.8 if index == 0 else 4.0
			elif scout_crosses(cell):
				verge = 4.5
				flank = -0.5
			var target := _along(path, ahead * 0.65 + index * 5.0)
			if _protected(target, 4.0): continue
			for offset: float in [verge, -6.0, 10.0, -12.0, 3.0]:
				var point := post + side * offset
				var crossing := target + side * signf(offset) * flank
				if not _spawn(id, _kind(cell, draw, slot), point, crossing, true): continue
				_departure = here
				_spacing = (59.0 if last_night else 92.0) + float(draw % 20)
				_awaiting_contact = true
				placed = true
				slots -= 1
				break
			if slots == 0: return
		if placed: return


# Fixed wilderness posts share the budget with the moving encounters.
# Only an exposed, stationary traveller draws an extra night search.
func _populate(here: Vector2, limit: int, sweeps: int) -> void:
	var origin := _cell(here)
	var candidates: Array[Dictionary] = []
	for x in range(origin.x - 1, origin.x + 2):
		for z in range(origin.y - 1, origin.y + 2):
			var cell := Vector2i(x, z)
			for slot in (6 if last_night else 2):
				var id := _id(cell, slot)
				if active.has(id): continue
				var draw := hash(id + "/post")
				var point := Vector2(cell) * CELL + Vector2(5 + draw % 54, 5 + (draw >> 10) % 54)
				var distance := point.distance_to(here)
				if distance < 28.0 or distance > 86.0 or _protected(point, 6.0): continue
				if world.geography.road_weight(point.x, point.y) > 0.0: continue
				candidates.append({"id": id, "point": point, "distance": distance, "kind": _kind(cell, draw, slot)})
	candidates.sort_custom(func(a, b): return a.distance < b.distance)
	var count := 0
	for site in candidates:
		if active.size() >= limit or count >= 3: break
		if world.session.patrol_health(site.id, Night.MAX_ENEMY_HP) == 0: continue
		var target := Vector2.INF
		if sweeps > 0:
			var direction: Vector2 = here.direction_to(site.point)
			target = here + direction * 5.0 + direction.orthogonal() * (2.5 if sweeps == 2 else -2.5)
		if _spawn(site.id, site.kind, site.point, target, false):
			count += 1
			sweeps -= 1
	if last_night and count > 0: _pack_delay = PACK_DELAY


func _spawn(id: String, kind: String, point: Vector2, crossing: Vector2, travel: bool) -> bool:
	if _protected(point, 6.0): return false
	var ground: Vector3 = world.surface.to_global(world.surface.ground(point))
	var distance := ground.distance_squared_to(world.player.position)
	if distance < (27.0 if last_night else 24.0) ** 2 or distance > 100.0 ** 2: return false
	if not world.terrain.chunks.has(world.terrain._chunk_key(ground)): return false
	for actor: Hunter in world.enemies:
		if actor.position.distance_squared_to(ground) < (5.0 if last_night else 14.0) ** 2: return false
	var feet := Campaign.Pathfinder.ground_at(world.player, ground, world.terrain)
	if not feet.is_finite() or world.terrain.is_submerged(feet, -0.35): return false
	var camera: Camera3D = world.player.camera
	for lift: float in [0.25, 1.0, 1.85]:
		var eye := feet + Vector3.UP * lift
		if camera.is_position_in_frustum(eye) and world.visible_between(camera.global_position, eye): return false
	var target := Vector3.INF
	if crossing.is_finite():
		if _protected(crossing, 2.0): return false
		target = world.surface.to_global(world.surface.ground(crossing))
		if world.terrain.is_submerged(target, 0.0): return false
	var hunter := Hunter.new()
	hunter.travel = travel
	hunter.sweep_target = target
	if target.is_finite():
		hunter.sweep_remaining = clampf(feet.distance_to(target) / hunter.SWEEP_SPEED + 2.0, 8.0, 30.0)
	_deploy(hunter, id, kind, feet)
	return true


func _deploy(hunter: Hunter, id: String, kind: String, feet: Vector3) -> void:
	hunter.world = world
	hunter.encounter_rules = self
	hunter.id = id
	hunter.kind = kind
	hunter.position = feet
	hunter.roaming = true
	hunter.night_patrol = last_night
	hunter.daytime_patrol = not last_night
	world.add_child(hunter)
	world.enemies.append(hunter)
	active[id] = hunter
