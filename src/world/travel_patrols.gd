extends RefCounted

const Generator = preload("res://src/world/generator.gd")
const Night = preload("res://src/game/night_encounters.gd")

const MAX_SWEEPERS := 2
const CELL_SIZE := 64.0
const FIRST_DAY_LEG := 48.0
const FIRST_NIGHT_LEG := 22.0
const DAY_SPACING := 92.0
const NIGHT_SPACING := 59.0
const LOOK_AHEAD := 36.0
# Leave room for the forward and lateral offsets inside the 90 m day radius.
const FAR_APPROACH := 86.5
const MISSED_SPACING := 48.0
const DAY_KINDS := ["skirmisher", "charger", "skirmisher", "goblin"]

var previous := Vector2.INF
var departure := Vector2.INF
var heading := Vector2.ZERO
var spacing := FIRST_DAY_LEG
var awaiting_contact := false


# The district and overland actors share the surface roster. A new pack can
# patrol its own ground while another pair searches for or fights the player.
static func sweep_capacity(enemies: Array) -> int:
	var free := MAX_SWEEPERS
	for actor in enemies:
		if not is_instance_valid(actor) or not actor.can_process() or actor.hp <= 0 or not actor.roaming: continue
		if "sweep_target" in actor and (actor.sweep_target != Vector3.INF or actor.engaged()):
			free -= 1
			if free == 0: break
	return free


func shift_origin(shift: Vector3) -> void:
	var offset := Vector2(shift.x, shift.z)
	previous -= offset
	departure -= offset


# Sample at the spawner's half-second refresh. Measure actual displacement,
# so circling a fight, waiting or reloading cannot queue a wave.
func advance(position: Vector3, night: bool) -> bool:
	var here := Vector2(position.x, position.z)
	var step := here - previous
	previous = here
	if step.length_squared() > 12.0 * 12.0:
		departure = here
		spacing = FIRST_NIGHT_LEG if night else FIRST_DAY_LEG
		awaiting_contact = false
		heading = Vector2.ZERO
		return false
	if step.length_squared() < 0.25:
		heading = Vector2.ZERO
		return false
	var direction := step.normalized()
	heading = direction if heading.dot(direction) < 0.5 else heading.lerp(direction, 0.45).normalized()
	# A turn can take the player past the whole group without a sighting.
	# Allow an earlier retry in that case, once the previous sweep is over.
	var interval := MISSED_SPACING if awaiting_contact else spacing
	return here.distance_squared_to(departure) >= interval * interval


func placed(night: bool, draw: int) -> void:
	departure = previous
	awaiting_contact = true
	spacing = (NIGHT_SPACING if night else DAY_SPACING) + float(draw % 20)


func align_to_road(terrain: Node3D) -> void:
	var routes: RefCounted = terrain.samples.valley_routes
	if routes == null: return
	var point := Vector2(terrain._global_x(previous.x), terrain._global_z(previous.y))
	heading = routes.road_heading(point, heading, LOOK_AHEAD)


# Walking into the long end of the camera view can expose every nearby
# approach. Stage farther along the route, still checking each body at spawn.
func approach_distance(terrain: Node3D, camera: Camera3D) -> float:
	if not is_instance_valid(camera): return LOOK_AHEAD
	for ahead: float in [LOOK_AHEAD, 58.0, 82.0]:
		var point := previous + heading * ahead
		var eye := Vector3(point.x, terrain.height_at(point.x, point.y) + 1.0, point.y)
		if not camera.is_position_in_frustum(eye): return ahead
	return FAR_APPROACH


# The cell owns the wounds and replacement clock. The approach through it
# depends on the traveller's heading. Targets stay fixed once the patrol sets out.
func plan(terrain: Node3D, state: Dictionary, night: bool, elites: Array, ahead: float = LOOK_AHEAD) -> Array[Dictionary]:
	var centre := previous + heading * ahead
	var x := floori(terrain._global_x(centre.x) / CELL_SIZE)
	var z := floori(terrain._global_z(centre.y) / CELL_SIZE)
	# A cell on a region boundary must keep the same kind on the return trip.
	var region: int = terrain.samples.region_index((x + 0.5) * CELL_SIZE, (z + 0.5) * CELL_SIZE)
	var tick := int(state.tick)
	var result: Array[Dictionary] = []
	var side := heading.orthogonal()
	for index in (2 if night else 1):
		var base := Night.enemy_id_at(Night.epoch(tick), x, z, Night.NIGHT_TRAVEL_SLOT + index) if night else (
			Night.day_enemy_id(Night.day_epoch(tick), x, z, Night.DAY_TRAVEL_SLOT))
		var id := Night.spawn_id(state, base)
		if id.is_empty(): continue
		var draw := Generator.draw(terrain.seed, "travel-patrols", base)
		var kind: String = DAY_KINDS[draw % DAY_KINDS.size()]
		if night: kind = "skirmisher" if index == 0 else ["charger", "goblin", elites[region]][draw % 3]
		var lateral := side * (-1.0 if index == 0 else 1.0)
		if not night and draw % 2 == 0: lateral = -lateral
		var forward := centre + heading * (index * 6.0 + float(draw % 5) - 2.0)
		var points: Array[Vector2] = []
		# The lead hunter cuts across the road. Its partner hangs back to
		# one side, leaving time to turn, dodge or run between their attacks.
		var lead := night and index == 0
		var verge := 5.0 if lead else 8.0
		if not night: verge += float((draw >> 5) % 5)
		for distance: float in [verge, -6.0, 10.0, 13.5, -13.5]:
			points.append(forward + lateral * distance)
		var flank := 0.8 if lead else 4.0
		if not night: flank = verge * 0.72
		var crossing := previous + heading * (ahead * 0.65 + index * 5.0) + lateral * flank
		result.append({"id": id, "kind": kind, "night": night, "points": points, "crossing": crossing, "draw": draw})
	return result
