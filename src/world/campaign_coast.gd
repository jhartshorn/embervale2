extends RefCounted

const CoastalPlan = preload("res://src/world/coastal_plan.gd")
const CENTER = Vector2(768.0, 384.0)
const ROAD_FORK = Vector2(384.0, 0.0)
const DRY_DATUM = -20.0

var plan: RefCounted
var fork_road_south: float


func _init(seed: String) -> void:
	plan = CoastalPlan.create(seed)
	fork_road_south = road_south_at(ROAD_FORK.x)


func bridge_coordinates() -> Vector2:
	return CENTER + plan.bridge_center


func intersects_block(origin: Vector2, size: float) -> bool:
	var minimum = CENTER + Vector2.ONE * CoastalPlan.MIN_COORD
	var maximum = CENTER + Vector2.ONE * CoastalPlan.MAX_COORD
	return origin.x < maximum.x and origin.y < maximum.y and origin.x + size > minimum.x and origin.y + size > minimum.y


# Reserve the original river, crossing and shore in the centre. Fade into
# the surrounding hills without changing the main road, towns or forts.
func coast_weight(x: float, z: float) -> float:
	var across = absf(x - CENTER.x)
	var along = z - CENTER.y
	if across >= 384.0 or along <= -320.0 or along >= 384.0: return 0.0
	var east_west = 1.0 - smoothstep(256.0, 384.0, across)
	return east_west * smoothstep(-320.0, -224.0, along) * (1.0 - smoothstep(320.0, 384.0, along))


func blend_height(x: float, z: float, overland: float) -> float:
	var height = overland
	var weight = coast_weight(x, z)
	if weight > 0.0:
		height = lerpf(overland, plan.height_at(x - CENTER.x, z - CENTER.y), weight)
	var access_weight = access_road_weight(x, z)
	if access_weight > 0.0:
		var ramp = smoothstep(0.0, fork_road_south - 24.0, z)
		height = lerpf(height, CoastalPlan.ROAD_HEIGHT * ramp, access_weight)
	return height


func access_road_weight(x: float, z: float) -> float:
	if x < ROAD_FORK.x - 18.0 or x > ROAD_FORK.x + 146.0 or z < 0.0 or z > CENTER.y + 112.0:
		return 0.0
	var north_leg = Vector2(x - ROAD_FORK.x, maxf(z - fork_road_south, 0.0)).length()
	var north_weight = (1.0 - smoothstep(6.0, 18.0, north_leg)) * smoothstep(0.0, 15.0, z)
	var road_end = ROAD_FORK.x + 128.0
	var beyond_east_leg = maxf(maxf(ROAD_FORK.x - x, x - road_end), 0.0)
	var east_leg = Vector2(beyond_east_leg, z - road_south_at(clampf(x, ROAD_FORK.x, road_end))).length()
	return maxf(north_weight, 1.0 - smoothstep(6.0, 18.0, east_leg))


func road_south_at(x: float) -> float:
	return CENTER.y + plan.road_z(x - CENTER.x)


# The same datum clips rendered water and identifies unsafe footing.
func water_level(x: float, z: float) -> float:
	return lerpf(DRY_DATUM, plan.water_height(z - CENTER.y), coast_weight(x, z))


func local_region(x: float, z: float) -> String:
	if coast_weight(x, z) <= 0.5: return ""
	var along = z - CENTER.y
	if along >= plan.shore_z(x - CENTER.x) and coast_weight(x, z) > 0.7: return "The Sea"
	if along >= CoastalPlan.SEA_REACH_Z: return "Coastal Flats"
	return "Coastal Valley"
