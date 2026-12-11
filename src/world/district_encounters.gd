extends Node

const Enemy = preload("res://src/combat/enemy.gd")
const Generator = preload("res://src/world/generator.gd")
const Night = preload("res://src/game/night_encounters.gd")
const Terrain = preload("res://src/world/terrain.gd")
const River = preload("res://src/world/river.gd")
const TravelPatrols = preload("res://src/world/travel_patrols.gd")

const CELL_SIZE = 52.0
const PACK_SIZE = 4
const PACK_REINFORCEMENTS = ["goblin", "wraith"]
const LIVE_LIMIT = 8
const PACK_INTERVAL = 6.0
const SPAWN_NEAR = 25.0
const SPAWN_FAR = 78.0
const UNLOAD_FAR = 98.0
const RETRY = 0.5
const SWEEP_OFFSETS = [-2.5, 2.5, -7.5, 7.5]
const SWEEP_STANDOFF = 5.0
const SWEEP_TICKS = 20 * 60
const SWEEP_SPEED = 2.8


class Patrol extends Enemy:
	var nocturnal := false
	var retiring := false
	var withdrawing := false
	var patrol_offset := 0
	var search_ticks := 0
	var last_seen := Vector3.ZERO
	var sweep_target := Vector3.INF
	var sweep_until := 0

	func _ready() -> void:
		roaming = true
		daytime_patrol = not nocturnal
		patrol_offset = Generator.draw(world.session.manifest.seed, "district-enemies", id + "/patrol") % 8
		super._ready()

	func engaged() -> bool:
		return search_ticks > 0 or phase in ["chase", "windup", "active", "recovery"]

	func _aware_of_player(distance: float, target: Vector3) -> bool:
		return _can_notice_player(distance, target, nocturnal and Night.is_night(int(world.session.data.tick)))

	func _pursuit_destination(_distance: float, target: Vector3, aware: bool) -> Vector3:
		if aware:
			_remember_target(target)
			return target
		if search_ticks <= 0: return Vector3.INF
		search_ticks -= 1
		var destination := world.to_global(last_seen)
		if global_position.distance_squared_to(destination) <= 0.64:
			search_ticks = 0
		return destination if search_ticks > 0 else Vector3.INF

	func _remember_target(target: Vector3) -> void:
		# District-local coordinates already follow floating-origin shifts.
		sweep_target = Vector3.INF
		last_seen = world.to_local(target)
		search_ticks = ROAMING_SEARCH_TICKS

	func _can_engage_guard() -> bool:
		if not super._can_engage_guard() or withdrawing: return false
		if not nocturnal: return true
		var tick := int(world.session.data.tick)
		return (not retiring and Night.is_night(tick)) or (Night.dawn_grace_active(tick) and engaged())

	func _change_guard_focus(guard: Node3D) -> void:
		super._change_guard_focus(guard)
		search_ticks = 0
		if guard != null: _remember_target(guard.global_position)

	func _patrol_destination() -> Vector3:
		if sweep_target != Vector3.INF:
			var target := world.to_global(sweep_target)
			if not retiring and int(world.session.data.tick) < sweep_until and global_position.distance_squared_to(target) > 1.0:
				return target
			sweep_target = Vector3.INF
		return _roaming_patrol_destination(patrol_offset, false)

	func _patrol_speed() -> float:
		return SWEEP_SPEED if sweep_target != Vector3.INF else super._patrol_speed()

	func _physics_process(delta: float) -> void:
		if phase == "dead":
			super._physics_process(delta)
			return
		if not _combat_playing(): return
		if not is_instance_valid(world.player): return
		if retiring and not withdrawing:
			withdrawing = not engaged() or not Night.dawn_grace_active(int(world.session.data.tick))
		var position_is_protected: bool = world.district_encounters.protected(global_position)
		var target_is_protected: bool = world.district_encounters.protected(world.player.global_position)
		var guard := _active_guard()
		if not withdrawing and (guard != null or (not position_is_protected and not target_is_protected)):
			super._physics_process(delta)
			return
		# Protected ground and dawn withdrawal cancel attacks in flight.
		search_ticks = 0
		phase = "return"
		phase_tick += 1
		_cancel_attack()
		_advance_regeneration(false)
		velocity.x = 0
		velocity.z = 0
		if hit_reaction_ticks > 0: hit_reaction_ticks -= 1
		var destination: Vector3 = home if position_is_protected else _patrol_destination()
		if withdrawing:
			destination = Night.retreat_destination(world.player.camera, global_position, home, world.player.global_position)
		if global_position.distance_to(destination) > 0.75:
			_move_towards(destination, delta, 2.4 if withdrawing else _patrol_speed())
		if not is_on_floor(): velocity.y -= 14.0 * delta
		move_and_slide()
		_animate_motion()

	func _can_flank_to(target: Vector3) -> bool:
		if not super._can_flank_to(target): return false
		for point: Vector3 in [global_position.lerp(target, 0.5), target]:
			if world.district_encounters.protected(point) and not _can_follow_guard_to(point): return false
		return true

	func _move_towards(target: Vector3, delta: float, speed: float) -> void:
		super._move_towards(target, delta, speed)
		var next := global_position + Vector3(velocity.x, 0.0, velocity.z) * delta
		var rules: Node = world.district_encounters
		# A withdrawing patrol can cross a road on its way out. Refuges stay protected.
		var origin_protected: bool = rules.sheltered(global_position) if withdrawing else rules.protected(global_position)
		var next_protected: bool = rules.sheltered(next) if withdrawing else rules.protected(next)
		if not origin_protected and next_protected and not _can_follow_guard_to(next):
			velocity.x = 0
			velocity.z = 0

	func hit(amount: int, push_direction: Vector3 = Vector3.ZERO) -> void:
		# A night patrol cannot be farmed by shooting it from a shelter.
		var player: Node3D = world.player
		if nocturnal and is_instance_valid(player) and world.district_encounters.sheltered(player.global_position):
			world.app.toast("Step outside shelter to fight the Hollowed.")
			return
		var previous_hp: int = hp
		super.hit(amount, push_direction)
		if hp > 0 and hp < previous_hp and not retiring and is_instance_valid(player) and _active_guard() == null and not world.district_encounters.protected(player.global_position):
			_remember_target(player.global_position)


var world: Node3D
var active: Dictionary = {}
var road_cells: Dictionary = {}
var shelters: Array[Vector3] = []
var landings: Array[Vector3] = []
var sites: Dictionary = {}
var site_epoch := -2
var refresh := 0.0
var pack_delay := 0.0
var last_night := false
var last_dawn_grace := false


func _ready() -> void:
	road_cells = Terrain._road_index(world, 16.0, 0.0)
	for entry in [["inn", 34.0], ["reeve", 34.0], ["miller", 20.0], ["recipient", 35.0], ["fane", 30.0]]:
		var point: Vector3 = Generator.position(world.session.manifest, entry[0])
		shelters.append(Vector3(point.x, entry[1], point.z))
	for id in ["bridge", "causeway", "footbridge"]:
		landings.append(Generator.position(world.session.manifest, id))


func sheltered(position: Vector3) -> bool:
	return _sheltered(world.to_local(position))

func _sheltered(position: Vector3) -> bool:
	var point := Vector2(position.x, position.z)
	var host: Node3D = world.surface_host
	if is_instance_valid(host):
		var surface: Vector3 = world.to_global(position)
		var terrain: Node3D = host.terrain
		var world_point := Vector2(terrain._global_x(surface.x), terrain._global_z(surface.z))
		if host.refuge_shelters(world_point): return true
	if world._castle_reserved(point, 5.0): return true
	for site in shelters:
		if point.distance_squared_to(Vector2(site.x, site.z)) <= site.y * site.y: return true
	for landing in landings:
		if absf(position.x - landing.x) <= 28.0 and absf(position.z - landing.z) <= 9.0: return true
	return false


func _near_road(global_point: Vector3) -> bool:
	var position: Vector3 = world.to_local(global_point)
	var point := Vector2(position.x, position.z)
	var cell := Vector2i(floori(point.x / 16.0), floori(point.y / 16.0))
	for segment in road_cells.get(cell, []):
		var nearest := Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1])
		if point.distance_squared_to(nearest) <= segment[2] * segment[2]: return true
	return false


func protected(position: Vector3) -> bool:
	return sheltered(position) or (not Night.is_night(int(world.session.data.tick)) and _near_road(position))


func _physics_process(delta: float) -> void:
	if not world.spawn_checked or world.hush_staging or not world.app.playing(): return
	refresh -= delta
	pack_delay = maxf(0.0, pack_delay - delta)
	var tick := int(world.session.data.tick)
	if refresh > 0.0 and (Night.is_night(tick) == last_night
		and Night.dawn_grace_active(tick) == last_dawn_grace and Night.epoch(tick) == site_epoch):
		return
	refresh = RETRY
	_refresh()


func _refresh() -> void:
	var state: Dictionary = world.session.data
	var tick := int(state.tick)
	var epoch := Night.epoch(tick)
	var night := Night.is_night(tick)
	var dawn_grace := Night.dawn_grace_active(tick)
	last_night = night
	last_dawn_grace = dawn_grace
	var player_position: Vector3 = world.player.global_position
	var camera: Camera3D = world.player.camera
	if epoch != site_epoch:
		sites.clear()
		site_epoch = epoch
		pack_delay = 0.0
	for id: String in active.keys():
		if not is_instance_valid(active[id]):
			active.erase(id)
			continue
		var enemy: Patrol = active[id]
		var distance := _horizontal_distance_squared(enemy.global_position, player_position)
		if enemy.sweep_target != Vector3.INF and _horizontal_distance_squared(world.to_global(enemy.sweep_target), player_position) > 30.0 ** 2:
			enemy.sweep_target = Vector3.INF
		var old := not id.begins_with("night/%d/" % epoch)
		var leaving := distance > UNLOAD_FAR * UNLOAD_FAR
		if enemy.hp > 0 and (not night or old):
			enemy.retiring = true
			var visible := Night.in_retirement_view(camera, enemy.global_position) if is_instance_valid(camera) else (
				dawn_grace and not leaving and (distance <= SPAWN_NEAR * SPAWN_NEAR or enemy.engaged()))
			if visible: continue
			leaving = true
		if old or leaving:
			world.enemies.erase(enemy)
			world.remove_child(enemy)
			enemy.queue_free()
			active.erase(id)
	if not night or pack_delay > 0.0 or active.size() >= LIVE_LIMIT or not is_instance_valid(camera): return
	var local_player: Vector3 = world.to_local(player_position)
	if _sheltered(local_player): return
	var player_cell := Vector2i(floori(local_player.x / CELL_SIZE), floori(local_player.z / CELL_SIZE))
	var candidates: Array[Dictionary] = []
	for x in range(player_cell.x - 2, player_cell.x + 3):
		for z in range(player_cell.y - 2, player_cell.y + 3):
			var cell := Vector2i(x, z)
			var center := Vector3((x + 0.5) * CELL_SIZE, 0.0, (z + 0.5) * CELL_SIZE)
			if _horizontal_distance_squared(center, local_player) > pow(SPAWN_FAR + CELL_SIZE, 2): continue
			var pack := _site(cell, epoch)
			if pack.is_empty(): continue
			var members: Array[Dictionary] = []
			for member in pack:
				var distance := _horizontal_distance_squared(member.position, local_player)
				if distance < SPAWN_NEAR * SPAWN_NEAR or distance > SPAWN_FAR * SPAWN_FAR: continue
				if camera.is_position_in_frustum(world.to_global(member.position) + Vector3.UP): continue
				var id := Night.spawn_id(state, member.id)
				if id.is_empty() or active.has(id): continue
				var candidate: Dictionary = member.duplicate()
				candidate.id = id
				members.append(candidate)
			if not members.is_empty():
				var origin: Vector3 = pack[0].position
				candidates.append({"members": members, "distance": _horizontal_distance_squared(origin, local_player), "cell": cell, "origin": origin})
	candidates.sort_custom(func(a, b):
		# A partly visible site can leave a lone eligible actor. Prefer a pair
		# before spending a whole spawn interval on one straggler.
		if (a.members.size() == 1) != (b.members.size() == 1): return b.members.size() == 1
		if a.distance == b.distance: return a.cell < b.cell
		return a.distance < b.distance)
	if candidates.is_empty(): return
	var nearest := candidates[0]
	var origin: Vector3 = nearest.origin
	var player_point := Vector2(local_player.x, local_player.z)
	var approach := (player_point - Vector2(origin.x, origin.z)).normalized()
	var sweep_center := player_point - approach * SWEEP_STANDOFF
	var roster: Array = world.surface_host.enemies if is_instance_valid(world.surface_host) else world.enemies
	var sweep_slots := TravelPatrols.sweep_capacity(roster)
	# Vary the leading pair across sites without changing any patrol's saved identity.
	var lead := posmod(nearest.cell.x + nearest.cell.y + epoch, nearest.members.size())
	for index in nearest.members.size():
		if active.size() >= LIVE_LIMIT: break
		var member: Dictionary = nearest.members[(lead + index) % nearest.members.size()]
		var spawned: Patrol = world._enemy(member.id, member.position, member.kind)
		if spawned == null: continue
		active[member.id] = spawned
		pack_delay = PACK_INTERVAL
		if sweep_slots > 0:
			# Fan out toward a fixed patch of ground. Normal sight takes over on contact.
			spawned.sweep_target = _ground(sweep_center + approach.orthogonal() * SWEEP_OFFSETS[index])
			if spawned.sweep_target != Vector3.INF:
				spawned.sweep_until = tick + SWEEP_TICKS
				sweep_slots -= 1


func _site(cell: Vector2i, epoch: int) -> Array[Dictionary]:
	if not sites.has(cell):
		sites[cell] = _build_site(cell, epoch)
	return sites[cell]


func _build_site(cell: Vector2i, epoch: int) -> Array[Dictionary]:
	var seed: String = world.session.manifest.seed
	var stream := "district/%d/%d/%d" % [epoch, cell.x, cell.y]
	for attempt in 6:
		var draw := Generator.draw(seed, "night-encounters", stream, attempt)
		var center := (Vector2(cell) + Vector2(0.2 + float(draw % 601) / 1000.0, 0.2 + float((draw >> 14) % 601) / 1000.0)) * CELL_SIZE
		var direction := Vector2.from_angle(float((draw >> 29) % 8) * TAU / 8.0)
		var members: Array[Dictionary] = []
		# The original pair chooses the site. Extra patrols use nearby ground when available.
		for slot in PACK_SIZE:
			var axis := direction if slot < 2 else direction.orthogonal()
			var point := center + axis * (-3.4 if slot % 2 == 0 else 3.4)
			var position := _ground(point)
			if position == Vector3.INF:
				if slot < 2: break
				continue
			var id := Night.enemy_id(epoch, cell, slot)
			var kind := "charger" if slot == 1 and draw % 2 == 0 else "skirmisher"
			if slot >= 2: kind = PACK_REINFORCEMENTS[slot - 2]
			members.append({"id": id, "position": position, "kind": kind, "slot": slot})
		if members.size() >= 2: return members
	return []


func _ground(point: Vector2) -> Vector3:
	if point.x < Terrain.X_MIN + 8.0 or point.x > Terrain.X_MAX - 8.0: return Vector3.INF
	if point.y < Terrain.Z_MIN + 8.0 or point.y > Terrain.Z_MAX - 8.0: return Vector3.INF
	var position := Vector3(point.x, 0.0, point.y)
	if _sheltered(position): return Vector3.INF
	var banks := River.edges(world.river_profile, point.y)
	if point.x > banks.x - 5.0 and point.x < banks.y + 5.0: return Vector3.INF
	var expected: float = world.terrain_height(point.x, point.y)
	position.y = expected
	var space := world.get_world_3d().direct_space_state
	var world_point: Vector3 = world.to_global(position)
	var ray := PhysicsRayQueryParameters3D.create(world_point + Vector3.UP * 16.0, world_point - Vector3.UP * 2.0, 1)
	var hit := space.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < 0.76 or absf(hit.position.y - expected) > 0.65: return Vector3.INF
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.56
	var clearance := PhysicsShapeQueryParameters3D.new()
	clearance.shape = capsule
	clearance.transform = Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * 0.88)
	clearance.collision_mask = 1
	if not space.intersect_shape(clearance, 1).is_empty(): return Vector3.INF
	return world.to_local(hit.position + Vector3.UP * 0.06)


static func _horizontal_distance_squared(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length_squared()
