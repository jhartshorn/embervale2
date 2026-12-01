extends RefCounted

# The resident district retains its save-space coordinates. The overland
# frame is a translation on the same four-metre mesh lattice.
const OFFSET = Vector2(656.0, -384.0)
const CORE = Vector2(220.0, 180.0)
const ENTER = Vector2(234.0, 194.0)
const EXIT = Vector2(244.0, 204.0)
const SOUTH_GATE = Vector2(-106.0, 180.0)
const SEAM_WIDTH = 36.0
const ROAD_X = 550.0
const JOIN_GRASS = Color(0.15, 0.23, 0.13)
const BRANCH_COLOUR = Color("897b60")
const River = preload("res://src/world/river.gd")

# These samples are written by the district layout builder before a worker
# can receive the attachment. All later consumers only read them.
var field: Dictionary = {}
var river_profile: Dictionary = {}
# Render and physics resources are cooked and reused on the main thread.
var ground_meshes: Dictionary = {}

static func to_global(point: Vector3) -> Vector3:
	return point + Vector3(OFFSET.x, 0.0, OFFSET.y)

static func to_district(point: Vector3) -> Vector3:
	return point - Vector3(OFFSET.x, 0.0, OFFSET.y)

static func contains(local: Vector3, limit: Vector2 = CORE) -> bool:
	return absf(local.x) <= limit.x and absf(local.z) <= limit.y

static func outside_distance(world_x: float, world_z: float) -> float:
	var dx := maxf(absf(world_x - OFFSET.x) - CORE.x, 0.0)
	var dz := maxf(absf(world_z - OFFSET.y) - CORE.y, 0.0)
	return sqrt(dx * dx + dz * dz)

static func contains_block(world_x: float, world_z: float, size: float) -> bool:
	var west := world_x - OFFSET.x
	var north := world_z - OFFSET.y
	return west >= -CORE.x and west + size <= CORE.x and north >= -CORE.y and north + size <= CORE.y

static func inner_distance(local_x: float, local_z: float) -> float:
	return minf(CORE.x - absf(local_x), CORE.y - absf(local_z))

static func road_distance(world_x: float, world_z: float) -> float:
	# The straight approach joins the inn yard in the west bank and the
	# existing highway on the overland side.
	var ends := maxf(OFFSET.y - 26.0 - world_z, world_z + 4.0)
	return Vector2(world_x - ROAD_X, maxf(ends, 0.0)).length()

static func road_colour_weight(world_x: float, world_z: float) -> float:
	return 1.0 - smoothstep(4.0, 10.0, road_distance(world_x, world_z))

static func road_ground_weight(world_x: float, world_z: float) -> float:
	return smoothstep(9.0, 26.0, road_distance(world_x, world_z))

static func closed_river(manifest: Dictionary) -> Dictionary:
	var profile := River.create(manifest)
	var rows: Array = profile.rows
	for row in rows.size():
		var z := River.Z_MIN + row * River.STEP
		var reach := smoothstep(0.0, 28.0, CORE.y - absf(z))
		var banks: Vector2 = rows[row]
		var middle := (banks.x + banks.y) * 0.5
		rows[row] = Vector2.ONE * middle + (banks - Vector2.ONE * middle) * reach
	return profile
