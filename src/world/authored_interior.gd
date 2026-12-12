extends Node3D
## The walkable outlines are authored in metres. Shared edges join the floor
## sections. Exposed edges carry collision even at the low camera cutaways.

const Evidence = preload("res://src/world/evidence_props.gd")
const FaneArt = preload("res://src/world/fane_art.gd")
const WATER = preload("res://src/world/dungeon_water.gdshader")
const Detail = preload("res://src/world/dungeon_detail.gd")
const SHELVES = preload("res://assets/scenery/props/Bookcase_2.gltf")
const STAND = preload("res://assets/scenery/props/BookStand.gltf")
const STONE = preload("res://assets/scenery/fane/stone_wall.png")
const TILES = preload("res://assets/scenery/fane/round_tiles.png")
const MOSS = preload("res://assets/scenery/fane/stylized_stone_floor_003.png")
const WOOD = preload("res://assets/scenery/ground/stylized_wood_planks_002.png")
const BARE_TREE = preload("res://assets/scenery/nature/Tree_Bare_1_C_Color1.gltf")
const ROCK = preload("res://assets/scenery/nature/Rock_2_A_Color1.gltf")
const IVEN = preload("res://assets/kaykit/Rogue_Hooded.glb")
const SkinnedModel = preload("res://src/player/skinned_model.gd")
const Quest = preload("res://src/game/authored_quest.gd")

const FANE_ANCHORS = {
	"entry": Vector3(0, 0.1, 12.6),
	"sunken_fane": Vector3(3.2, 0.1, -21.4),
	"fane_floodmark": Vector3(10.5, 0.1, -19),
	"fane_archive_record": Vector3(31, 0.1, -9),
	"fane_arch_pressure": Vector3(17, 0.1, -18.5),
	"fane_threshold": Vector3(17.5, 0.1, -20.3),
}
const HUSH_ANCHORS = {
	"entry": Vector3(0, 0.1, 14.8),
	"hush_return": Vector3(25.8, 0.1, -17.35),
	"hush_lamp_focus": Vector3(-17, 0.1, -5),
	"hush_echo_trial": Vector3(-0.85, 0.1, -25.15),
	"hush_watch_beacon": Vector3(13, 0.1, -22.6),
	"hush_shadow_guard": Vector3(24, 0.12, -12.5),
	"hush_shadow_spawn": Vector3(24, 0.12, -15),
	"hush_keeper": Vector3(23, 0.1, -20.2),
}

const FANE_FLOORS = {
	"vestibule": [[-7, 6], [7, 6], [7, 11], [4, 15], [-4, 15], [-7, 11]],
	"west_turn": [[-16, 6], [-10, 6], [-7, 6], [-7, 11], [-16, 11]],
	"west_gallery": [[-18, -14], [-10, -14], [-10, 6], [-16, 6], [-18, 6], [-18, 5], [-18, 1.8], [-18, -9], [-18, -13]],
	# A flooded gap separates the rubble from a vaulted outer aisle.
	"cloister_south": [[-23, 1.8], [-18, 1.8], [-18, 5], [-23, 5], [-27, 1.8]],
	"cloister": [[-27, -9], [-23, -9], [-23, 1.8], [-27, 1.8]],
	"cloister_north": [[-27, -9], [-23, -13], [-18, -13], [-18, -9], [-23, -9]],
	"floodgate": [[-18, -22], [-10, -22], [-10, -21], [-10, -16], [-10, -14], [-18, -14]],
	"crossing": [[-10, -21], [-3, -21], [-3, -16], [-10, -16]],
	"survey": [[-3, -26], [9, -26], [9, -22], [9, -16], [9, -12], [2, -12], [-1, -12], [-3, -12], [-3, -16], [-3, -21]],
	"threshold_neck": [[9, -22], [13, -22], [13, -16], [9, -16]],
	"threshold_bay": [[13, -24], [22, -24], [22, -21], [22, -17], [22, -14], [21, -14], [15, -14], [13, -14], [13, -16], [13, -22]],
	"east_gallery": [[15, -14], [21, -14], [21, -11], [21, -7], [21, 6], [15, 6]],
	"archive_balcony": [[22, -21], [33, -21], [33, -17], [29, -17], [22, -17]],
	"archive_steps": [[29, -17], [33, -17], [33, -15], [29, -15]],
	"archive": [[25, -15], [29, -15], [33, -15], [35, -15], [38, -12], [38, -5], [35, -2], [25, -2], [25, -7], [25, -11]],
	"archive_bridge": [[21, -11], [25, -11], [25, -7], [21, -7]],
	"east_turn": [[7, 6], [15, 6], [21, 6], [21, 11], [7, 11]],
}

# The survey room's omitted south wall meets this opening exactly. Keep the
# alcove off the floor plan until the false wall is gone.
const SCRIPTORIUM := [[-2, -12], [-1, -12], [2, -12], [3, -12], [3, -6.5], [-2, -6.5]]
const OLD_LEDGER := Vector3(0.5, 0.12, -7.75)

const HUSH_FLOORS = {
	"threshold": [[-7, 7], [-4, 4], [5, 4], [8, 7], [8, 14], [4, 18], [-4, 18], [-7, 15], [-7, 12]],
	"west_ramp": [[-18, -2], [-13, -2], [-7, 7], [-7, 12], [-18, 4]],
	"candle_marsh": [[-23, -10], [-21, -10], [-17, -10], [-13, -10], [-10, -7], [-13, -2], [-18, -2], [-22, 1], [-26, -3]],
	"bent_bridge": [[-13, -10], [-4, -21], [0, -19], [-10, -7]],
	"ruin": [[-10, -33], [3, -33], [8, -28], [8, -25], [8, -20], [5, -17], [0, -19], [-4, -21], [-9, -25], [-9.25, -27], [-9.75, -31]],
	"reed_walk": [[-23, -16], [-19, -16], [-17, -10], [-21, -10]],
	"lily_pool": [[-24, -22], [-20, -22], [-17, -19], [-19, -16], [-23, -16], [-26, -19]],
	"reed_turn": [[-21, -27], [-17, -27], [-20, -22], [-24, -22]],
	"bell_walk": [[-21, -31], [-9.75, -31], [-9.25, -27], [-17, -27], [-21, -27]],
	"keeper_approach": [[8, -25], [15, -25], [18, -22], [16, -17], [8, -20]],
	"keeper_island": [[15, -31], [23, -32], [30, -27], [30, -17], [27, -11], [22, -9], [16, -14], [16, -17], [18, -22]],
	"ferry_path": [[22, -9], [27, -11], [24, 0], [19, 1]],
	"landing": [[19, 1], [24, 0], [26, 4], [23, 11], [16, 12], [15, 7], [16, 3]],
	"ferry_planks": [[8, 7], [15, 7], [16, 12], [8, 14]],
}
const HUSH_BOARDWALKS := ["west_ramp", "bent_bridge", "reed_walk", "reed_turn", "bell_walk", "ferry_path", "ferry_planks"]

# Each sequence walks its loop from the entrance junction. The final point
# joins index 1. The Fane's east gallery edge depends on its sluice grate.
const FANE_WAYPOINTS := [
	Vector2(0, 12.6), Vector2(0, 8.5), Vector2(-12, 8.5),
	Vector2(-12, -2), Vector2(-15.8, -5.8), Vector2(-15.8, -11.1),
	Vector2(-13, -18.4), Vector2(1, -18.4), Vector2(3.2, -21.4),
	Vector2(7, -19), Vector2(17.5, -19), Vector2(17.5, -20.3),
	Vector2(18, -9), Vector2(18, 8.5),
]
const FANE_WAYPOINT_IDS := {"entry": 0, "sunken_fane": 8, "fane_threshold": 11, "fane_floodmark": 9,
	"fane_arch_pressure": 10, "fane_archive_record": 15}
const SLUICE_EDGE := Vector2i(12, 13)
const FERRY_EDGE := Vector2i(14, 1)
const HUSH_WAYPOINTS := [
	Vector2(0, 14.8), Vector2(0, 9.8), Vector2(-8.5, 9.8),
	Vector2(-16.2, -1.5), Vector2(-16.5, -7.7), Vector2(-11.8, -8.7),
	Vector2(-1.7, -20.7), Vector2(3, -22.6), Vector2(14, -22.6),
	Vector2(18.9, -20.2), Vector2(23, -20.2), Vector2(23.1, -10),
	Vector2(21.3, 1.5), Vector2(19, 9.6), Vector2(7, 9.6),
]
const HUSH_WAYPOINT_IDS := {"entry": 0, "hush_return": 10, "hush_keeper": 10, "hush_lamp_focus": 4}
const GUIDE_START := 100
const GUIDE_REFRESH_DISTANCE_SQUARED := 0.41 * 0.41
const GUIDE_CORNER_DISTANCE_SQUARED := 0.65 * 0.65


const WARM := Color("f0b575")
const HUSH_GREEN := Color("b0f2df")
static var _box_source := BoxMesh.new()

var space_id := "fane"
var motion := true
var _detail: Detail
var _ripples: ShaderMaterial
var spawn_checked := false
var _lantern_claimed := false
var _arch_glow: MeshInstance3D
var _lantern: Node3D
var _keeper: Node3D
var _sluice_light: MeshInstance3D
var _grate: StaticBody3D
var _grate_shape: CollisionShape3D
var _solids: StaticBody3D
var _materials: Dictionary
var _batches: Dictionary = {}
var _boundary: Dictionary = {}
var _crossing_floors: Array[PackedVector2Array] = []
var _route := AStar2D.new()
var _guide_id := ""
var _guide_from := Vector2.INF
var _guide_result := Vector3.INF
var _stage := ""
var _flood_trace: Node3D
var _beacon: Node3D
var _ferry_bar: StaticBody3D
var _ferry_collision: CollisionShape3D
var _focus_lights: Node3D
var _keeper_reflection: Node3D
var _false_wall: StaticBody3D
var _scriptorium: Node3D


# Both the main doorway and the return shortcut lead into each wing.
func crossed(_stage: String, point: Vector2) -> bool:
	for floor_shape in _crossing_floors:
		if Geometry2D.is_point_in_polygon(point, floor_shape): return true
	return false


func closed_gates() -> Array[Vector4]:
	var gates: Array[Vector4] = []
	if space_id == "fane" and not _lantern_claimed:
		gates.append(Vector4(15, -3.4, 21, -3.4))
	elif space_id == "hush" and not Quest.passed(_stage, Quest.HUSH_LAMP_FOCUS):
		gates.append(Vector4(8.13, 7, 8.13, 14))
	return gates


func map_floors() -> Dictionary:
	if space_id == "hush": return HUSH_FLOORS
	if is_instance_valid(_scriptorium) and _scriptorium.visible:
		return FANE_FLOORS.merged({"scriptorium": SCRIPTORIUM})
	return FANE_FLOORS


func reveal_scriptorium() -> void:
	# Latch for this visit. Lowering the lamp inside must never trap a player.
	if not is_instance_valid(_false_wall) or _scriptorium.visible: return
	_false_wall.hide()
	_false_wall.collision_layer = 0
	_scriptorium.show()
	_guide_id = ""


func anchor(id: String) -> Vector3:
	var anchors := HUSH_ANCHORS if space_id == "hush" else FANE_ANCHORS
	return anchors.get(id, Vector3.INF)


func pin_anchor(id: String, target: Vector3) -> Vector3:
	match id:
		Quest.SUNKEN_FANE: return _lantern.global_position + Vector3.UP
		Quest.FANE_THRESHOLD: return _arch_glow.global_position + Vector3.UP * 1.65
		Quest.HUSH_KEEPER: return _keeper.global_position + Vector3.UP * 1.67
		Quest.HUSH_RETURN: return _keeper_reflection.global_position + Vector3.UP * 2.5
	return target + Vector3.UP * 1.65


func set_lantern_claimed(claimed: bool) -> void:
	if _lantern_claimed != claimed:
		_guide_id = ""
	_lantern_claimed = claimed
	if space_id == "fane" and _route.has_point(SLUICE_EDGE.x):
		var connected := _route.are_points_connected(SLUICE_EDGE.x, SLUICE_EDGE.y)
		if claimed and not connected:
			_route.connect_points(SLUICE_EDGE.x, SLUICE_EDGE.y)
		elif not claimed and connected:
			_route.disconnect_points(SLUICE_EDGE.x, SLUICE_EDGE.y)
	if _lantern == null:
		return
	_lantern.visible = not claimed
	_grate.position.y = 3.2 if claimed else 0.0
	_grate_shape.set_deferred("disabled", claimed)
	_sluice_light.visible = claimed


func set_quest_stage(stage: String) -> void:
	_stage = stage
	if space_id == "fane":
		if is_instance_valid(_flood_trace):
			_flood_trace.visible = Quest.passed(stage, Quest.SUNKEN_FANE)
		return
	if is_instance_valid(_keeper_reflection):
		_keeper_reflection.visible = stage == Quest.HUSH_RETURN
	if not is_instance_valid(_ferry_bar):
		return
	_beacon.visible = Quest.passed(stage, Quest.HUSH_ECHO_TRIAL)
	var lit := Quest.passed(stage, Quest.HUSH_LAMP_FOCUS)
	_focus_lights.visible = lit
	_ferry_bar.position.y = -2.0 if lit else 0.0
	_ferry_collision.set_deferred("disabled", lit)
	if _route.are_points_connected(FERRY_EDGE.x, FERRY_EDGE.y) == lit:
		return
	_guide_id = ""
	if lit:
		_route.connect_points(FERRY_EDGE.x, FERRY_EDGE.y)
	else:
		_route.disconnect_points(FERRY_EDGE.x, FERRY_EDGE.y)


func guidance_path(id: String, from: Vector3) -> Vector3:
	var objective := "entry" if id in ["fane_exit", "hush_exit"] else id
	var destination := anchor(objective)
	if not destination.is_finite() or not spawn_checked:
		return destination
	var here := Vector2(from.x, from.z)
	if _guide_id == objective and here.distance_squared_to(_guide_from) <= GUIDE_REFRESH_DISTANCE_SQUARED:
		var waypoint := Vector2(_guide_result.x, _guide_result.z)
		if _guide_result == destination or here.distance_squared_to(waypoint) > GUIDE_CORNER_DISTANCE_SQUARED:
			return _guide_result

	_guide_id = objective
	_guide_from = here
	_guide_result = destination
	if _walk_clear(here, Vector2(destination.x, destination.z)):
		return destination

	var points := HUSH_WAYPOINTS if space_id == "hush" else FANE_WAYPOINTS
	var ids := HUSH_WAYPOINT_IDS if space_id == "hush" else FANE_WAYPOINT_IDS
	_route.add_point(GUIDE_START, here)
	for index in _route.get_point_ids():
		if index != GUIDE_START and _walk_clear(here, _route.get_point_position(index)):
			_route.connect_points(GUIDE_START, index, false)
	var goal: int = ids.get(objective, -1)
	if goal < 0: goal = _waypoint_at(Vector2(destination.x, destination.z), points)
	var path := _route.get_id_path(GUIDE_START, goal)
	if path.size() > 1:
		var next := _route.get_point_position(path[1])
		if path.size() > 2 and here.distance_squared_to(next) <= GUIDE_CORNER_DISTANCE_SQUARED and _walk_clear(here, _route.get_point_position(path[2])):
			next = _route.get_point_position(path[2])
		_guide_result = _point(next, 0.1)
	_route.remove_point(GUIDE_START)
	return _guide_result


func _waypoint_at(point: Vector2, waypoints: Array) -> int:
	var nearest := 0
	var distance := INF
	for index in waypoints.size():
		var candidate: Vector2 = waypoints[index]
		var gap := point.distance_squared_to(candidate)
		if gap >= distance or not _walk_clear(point, candidate):
			continue
		distance = gap
		nearest = index
	return nearest


func _walk_clear(from: Vector2, to: Vector2) -> bool:
	if from.distance_squared_to(to) < 0.01:
		return true
	var across := (to - from).normalized().orthogonal()
	for offset in [-0.29, 0.0, 0.29]:
		var shift := across * float(offset)
		if not visible_between(_point(from + shift, 0.34), _point(to + shift, 0.34)):
			return false
	return true


func _build_route(hush: bool) -> void:
	var points := HUSH_WAYPOINTS if hush else FANE_WAYPOINTS
	for index in points.size():
		_route.add_point(index, points[index])
		if index > 0 and (hush or index != SLUICE_EDGE.y):
			_route.connect_points(index - 1, index)
	_route.connect_points(points.size() - 1, 1)
	# The low bridge lets you flank the archive from the sluice walk.
	# In the Hush, a longer path through the reeds reaches the back of the bell.
	if hush:
		_link_path(4, 7, [Vector2(-19, -7), Vector2(-21.5, -19), Vector2(-19, -29), Vector2(-6, -29), Vector2(-1, -25)])
	else:
		_link_path(10, 12, [Vector2(31, -19), Vector2(31, -9)])
		_link_path(2, 6, [Vector2(-13, 3.4), Vector2(-18, 3.4), Vector2(-23, 3.4),
			Vector2(-25, 1), Vector2(-25, -3), Vector2(-25, -9), Vector2(-23, -11.6), Vector2(-16, -11.6)])


func _link_path(start: int, end: int, points: Array[Vector2]) -> void:
	var previous := start
	for point in points:
		var id := _route.get_point_count()
		_route.add_point(id, point)
		_route.connect_points(previous, id)
		previous = id
	_route.connect_points(previous, end)


func visible_between(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func set_arch_open(open: bool) -> void:
	if is_instance_valid(_arch_glow): _arch_glow.visible = open


func set_motion(enabled: bool) -> void:
	motion = enabled
	if _detail: _detail.set_motion(enabled)
	if _ripples: _ripples.set_shader_parameter("motion", float(enabled))


func _ready() -> void:
	_detail = Detail.new(self)
	var hush := space_id == "hush"
	name = "TheHush" if hush else "SunkenFane"
	_materials = {
		"floor": FaneArt.floor_material(Color("acccbc") if hush else Color("ad9e89"), MOSS if hush else TILES, 0.17 if hush else 0.20),
		"walk": _material(Color("a0b7ad"), WOOD, 0.36),
		"boardwalk": FaneArt.floor_material(Color("d1ebdc"), WOOD, 0.24),
		"reed": _material(Color("b2b58a")),
		"stone": _material(Color("9bc7be") if hush else Color("c2b29c"), STONE, 0.48),
		"trim": _material(Color("7ca79c") if hush else Color("969487"), STONE, 0.54),
		"bronze": _material(Color("6f8475") if hush else Color("ab8457")),
		"iron": _material(Color("576260")),
		"glow": Evidence.unlit(HUSH_GREEN if hush else WARM),
		"threshold": Evidence.unlit(HUSH_GREEN),
	}
	_light_world(hush)
	_solids = StaticBody3D.new()
	_solids.name = "WalkableGeometry"
	_solids.collision_layer = 1
	_solids.collision_mask = 0
	add_child(_solids)
	_floors(HUSH_FLOORS if hush else FANE_FLOORS, hush)
	_build_route(hush)
	for edge: Array in _boundary.values():
		if not hush and edge[0] == Vector2(2, -12) and edge[1] == Vector2(-1, -12): continue
		_guard_edge(edge[0], edge[1], edge[2], hush)
	_water(hush)
	if hush:
		_build_hush()
	else:
		_build_fane()
	for material: String in _batches:
		_mesh(self, _batches[material].commit(), _materials[material], Vector3.ZERO)
	_batches.clear()
	_detail.finish(motion)
	_boundary.clear()
	set_quest_stage(_stage)
	spawn_checked = true


func _light_world(hush: bool) -> void:
	var atmosphere := Environment.new()
	atmosphere.background_mode = Environment.BG_COLOR
	atmosphere.background_color = Color("133346") if hush else Color("20182b")
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color = Color("95c4ec") if hush else Color("a4b3d8")
	atmosphere.ambient_light_energy = 0.52 if hush else 0.49
	atmosphere.fog_enabled = true
	atmosphere.fog_light_color = atmosphere.background_color
	atmosphere.fog_density = 0.020 if hush else 0.009
	var environment := WorldEnvironment.new()
	environment.environment = atmosphere
	add_child(environment)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-54, -32, 0)
	key.light_color = Color("a6e2d9") if hush else Color("cedee0")
	key.light_energy = 0.68 if hush else 0.70
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 32.0
	add_child(key)


func _floors(layout: Dictionary, hush: bool) -> void:
	var collision_faces := PackedVector3Array()
	for id: String in layout:
		var polygon := PackedVector2Array()
		for coord: Array in layout[id]:
			polygon.push_back(Vector2(coord[0], coord[1]))
		if id in ["threshold_neck", "threshold_bay", "east_gallery", "archive_bridge", "archive", "archive_balcony",
				"keeper_approach", "keeper_island"]:
			_crossing_floors.append(polygon)
		for i in polygon.size():
			var from := polygon[i]
			var to := polygon[(i + 1) % polygon.size()]
			var key := Vector4(from.x, from.y, to.x, to.y)
			var reverse := Vector4(to.x, to.y, from.x, from.y)
			if not _boundary.erase(reverse):
				_boundary[key] = [from, to, id]
		var floor := _batch("boardwalk" if hush and id in HUSH_BOARDWALKS else "floor")
		var triangles := Geometry2D.triangulate_polygon(polygon)
		for index in triangles:
			var point := _point(polygon[index])
			floor.set_normal(Vector3.UP)
			floor.set_uv(polygon[index])
			floor.add_vertex(point)
			collision_faces.push_back(point)
	var surface := ConcavePolygonShape3D.new()
	surface.set_faces(collision_faces)
	_shape(_solids, surface, Vector3.ZERO)


func _point(point: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(point.x, height, point.y)


func _guard_edge(from: Vector2, to: Vector2, section: String, hush: bool) -> void:
	var edge := to - from
	# All outlines wind consistently. Push the wall outwards so the listed
	# polygon remains the usable width, including diagonal Hush paths.
	var outside := Vector2(edge.y, -edge.x).normalized()
	var centre := (from + to) * 0.5 + outside * 0.22
	var turn := atan2(-edge.y, edge.x)
	var size := Vector3(edge.length() + 0.26, 2.45, 0.5)
	_solid(_point(centre, 0.91), size, turn)
	_detail.margin(_point(from), _point(to), -_point(outside), 0.65 if hush else 1.10)
	if hush and section in HUSH_BOARDWALKS:
		_boardwalk_rail(from, to, outside, turn)
	elif hush:
		_marsh_bank(from, to, outside, turn)
	else:
		var wall_height := 1.45 if outside.y < -0.75 else 0.52
		_block("stone", _point(centre, (wall_height - 0.58) * 0.5),
			Vector3(size.x, wall_height + 0.58, 0.54), turn)
		_block("trim", _point(centre, wall_height), Vector3(size.x + 0.06, 0.14, 0.69), turn)


func _boardwalk_rail(from: Vector2, to: Vector2, outside: Vector2, turn: float) -> void:
	var span := from.distance_to(to)
	var centre := from.lerp(to, 0.5) + outside * 0.16
	_block("walk", _point(centre, -0.19), Vector3(span + 0.05, 0.39, 0.34), turn)
	_block("walk", _point(centre, 0.51), Vector3(span + 0.09, 0.14, 0.14), turn)
	var posts := ceili(span / 2.35)
	for i in posts + 1:
		var foot := from.lerp(to, float(i) / posts) + outside * 0.16
		_block("trim", _point(foot, 0.08), Vector3(0.19, 1.14, 0.19), turn)


func _marsh_bank(from: Vector2, to: Vector2, outside: Vector2, turn: float) -> void:
	var span := from.distance_to(to)
	var pieces := ceili(span / 1.6)
	var centre := from.lerp(to, 0.5) + outside * 0.22
	_block("trim", _point(centre, -0.34), Vector3(span + 0.18, 0.68, 0.67), turn)
	for i in pieces:
		var bump := sin(from.x * 0.8 + to.y * 0.6 + i * 2.1)
		var point := from.lerp(to, (i + 0.5) / pieces) + outside * (0.32 + bump * 0.12)
		_block("stone", _point(point, -0.03), Vector3(span / pieces + 0.13, 0.40 + bump * 0.16, 0.81),
			turn + bump * 0.09)


func _water(hush: bool) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(Color("197582") if hush else Color("295167"))
	tool.set_normal(Vector3.UP)
	for point in [
		Vector3(-58, -0.62, -53), Vector3(58, -0.62, -53), Vector3(58, -0.62, 42),
		Vector3(-58, -0.62, -53), Vector3(58, -0.62, 42), Vector3(-58, -0.62, 42),
	]:
		tool.add_vertex(point)
	var material := ShaderMaterial.new()
	material.shader = WATER
	_ripples = material
	material.set_shader_parameter("glint", Color("60f9d6") if hush else Color("7eabbc"))
	material.set_shader_parameter("motion", float(motion))
	_mesh(self, tool.commit(), material, Vector3.ZERO)


func _build_fane() -> void:
	_cutaway_arch(Vector3(0, 0, 14.7), false)
	_detail.rose(Vector3(0, 0, 10.1), 2.25, Detail.COPPER)
	# The plugged conduits explain the dead end straight ahead. A paired
	# row of lamps and the bronze gutter turn west towards the open aisle.
	for z in [6.6, 10.55]:
		_block("bronze", Vector3(-8.8, 0.013, z), Vector3(8.3, 0.025, 0.09))
	for x in [-3.8, 0, 3.8]:
		var back := Vector3(x, 0, 4.9)
		_block("stone", back + Vector3.UP * 1.2, Vector3(2.85, 3.9, 1.3))
		_block("trim", back + Vector3.UP * 3.18, Vector3(3.16, 0.25, 1.55))
		var port := back + Vector3(0, 2.19, 0.69)
		var upright := Basis(Vector3.RIGHT, PI / 2)
		_detail.piece("drum", port, Vector3(1.3, 0.24, 1.3), Detail.INK, upright)
		_detail.piece("ring", port + Vector3.BACK * 0.16, Vector3.ONE * 1.4, Detail.COPPER, upright)
		for bar in [-0.32, 0.0, 0.32]:
			_detail.piece("box", port + Vector3(bar, 0, 0.16), Vector3(0.08, 1.15, 0.1), Detail.JADE)
	# Outside the ambulatory, piers sink into the reservoir. Keep the
	# centre clear for both approaches to the floodgate.
	for z in [3.2, -1.0, -5.5, -10.0]:
		for x in ([-28.25] if z > 1.0 or z < -9.0 else [-28.25, -21.6]):
			var foot := Vector3(x, -0.68, z)
			_block("stone", foot + Vector3.UP * 1.8, Vector3(1.55, 3.6, 1.65))
			for y in [1.05, 3.4]:
				_block("bronze", foot + Vector3.UP * y, Vector3(1.68, 0.14, 1.78))
			_block("trim", foot + Vector3.UP * 3.68, Vector3(1.87, 0.3, 1.84))
	for z in [1.4, -5.0, -9.15]: _lamp(Vector3(-26.55, 0, z), WARM)
	_lamp(Vector3(-17.95, 0, 4.75), WARM)
	_lamp(Vector3(-18.3, 0, -12.6), WARM)
	_detail.rose(Vector3(3.2, 0, -18.2), 3.20, Detail.COPPER)
	for point: Vector3 in [
		Vector3(-6.4, 0, 6.5), Vector3(-6.4, 0, 10.6), Vector3(-11.7, 0, 10.55), Vector3(-16.5, 0, 4.8), Vector3(-16.5, 0, -6.5),
		Vector3(-16.5, 0, -17.8), Vector3(-8.2, 0, -20.2), Vector3(-2, 0, -19.9),
		Vector3(8.0, 0, -21), Vector3(16, 0, -16.3), Vector3(20, 0, 2.7),
	]:
		_lamp(point, WARM)
	for point: Vector3 in [
		Vector3(-17.3, 0, 0.4), Vector3(-17.3, 0, -10.0), Vector3(-10.8, 0, -2.0),
		Vector3(-10.8, 0, -10.5), Vector3(-2, 0, -24.4), Vector3(7.7, 0, -24.4),
	]:
		_column(point, 1.6)
	_fallen_masonry(Vector3(-15.65, 0, 0.3), Vector3(4.45, 0.65, 2.4), -0.07)
	_fallen_masonry(Vector3(-12.2, 0, -8.0), Vector3(4.05, 0.84, 2.25), 0.14)
	_lamp(Vector3(-11.1, 0, 1.75), WARM)
	_lamp(Vector3(-16.1, 0, -8.0), WARM)
	_grate_walk()
	_survey_table()
	_build_scriptorium()
	_flood_marks()
	_masonry_arch(Vector3(17.5, 0, -22.1))
	for p: Vector3 in [
		Vector3(-25, -0.85, -18), Vector3(-29, -0.85, -14),
		Vector3(-12, -0.85, -30), Vector3(2, -0.85, -32), Vector3(18, -0.85, -30),
		Vector3(35, -0.85, -20), Vector3(41, -0.85, -5),
	]:
		_block("stone", p + Vector3.UP * 1.6, Vector3(2.4, 4.7, 4.8))
		_block("trim", p + Vector3.UP * 4.0, Vector3(2.8, 0.25, 5.2))
	_sluice_channel()
	_archive()
	_prop(FaneArt.BARREL, Vector3(-15, 0, -20.7), Vector3.ONE * 0.55, -0.2)
	_prop(FaneArt.CHEST, Vector3(-14.1, 0, -20.4), Vector3.ONE * 0.52, -0.2)
	_prop(FaneArt.BARREL, Vector3(8, 0, -13.1), Vector3.ONE * 0.54, 0.3)
	set_lantern_claimed(_lantern_claimed)


func _build_scriptorium() -> void:
	_false_wall = StaticBody3D.new()
	_false_wall.position = Vector3(0.5, 0, -11.8)
	_false_wall.collision_mask = 0
	add_child(_false_wall)
	var seal := BoxShape3D.new()
	seal.size = Vector3(3.18, 2.5, 0.5)
	_shape(_false_wall, seal, Vector3.UP)
	_mesh(_false_wall, _box_source, _materials.stone, Vector3.ZERO).scale = Vector3(3.22, 1.1, 0.54)
	_mesh(_false_wall, _box_source, _materials.trim, Vector3.UP * 0.52).scale = Vector3(3.22, 0.14, 0.69)
	Evidence.marks(_false_wall, Vector3(0, 0.62, 0)).scale = Vector3.ONE * 0.7
	_scriptorium = Node3D.new()
	_scriptorium.name = "ForgottenScriptorium"
	add_child(_scriptorium)
	_scriptorium.hide()
	# All collisions except the false wall stay fixed, even in reduced motion.
	var floor_box := Vector3(5, 0.34, 5.5)
	var centre := Vector3(0.5, -0.17, -9.25)
	_mesh(_scriptorium, _box_source, _material(Color("91b4ad"), TILES, 0.44), centre).scale = floor_box
	_solid(centre, floor_box)
	for index in [3, 4, 5]:
		var a := Vector2(SCRIPTORIUM[index][0], SCRIPTORIUM[index][1])
		var b := Vector2(SCRIPTORIUM[(index + 1) % 6][0], SCRIPTORIUM[(index + 1) % 6][1])
		var mid := _point((a + b) * 0.5)
		var span := Vector3(absf(a.x - b.x) + 0.28, 2.5, absf(a.y - b.y) + 0.28)
		_solid(mid + Vector3.UP, span)
		span.y = 0.95
		_mesh(_scriptorium, _box_source, _materials.trim, mid).scale = span
	var desk := Vector3(0.5, 0.36, -7.3)
	_mesh(_scriptorium, _box_source, _materials.walk, desk).scale = Vector3(2.9, 0.72, 0.8)
	_solid(desk, Vector3(2.9, 0.72, 0.8))
	Evidence.build(_scriptorium, desk + Vector3.UP * 0.36, "ledger").rotation.y = PI
	for x in [-0.55, 1.55]:
		Evidence.lantern(_scriptorium, Vector3(x, 0.72, -7.3))
	for step in 5:
		var mark := Vector3(0.5 + (0.13 if step % 2 else -0.13), 0.025, -13.0 + step * 0.88)
		_mesh(_scriptorium, _box_source, _materials.threshold, mark).scale = Vector3(0.2, 0.05, 0.43)


func _archive() -> void:
	# Paired lamps frame both approaches. The shelves leave the centre and
	# both sight lines open, with room to dodge along the outside walls.
	for point: Vector3 in [
		Vector3(22.6, 0, -20.65), Vector3(22.6, 0, -17.35),
		Vector3(29.4, 0, -14.7), Vector3(32.6, 0, -14.7),
		Vector3(24.6, 0, -10.6), Vector3(24.6, 0, -7.4),
		Vector3(35.4, 0, -3.7), Vector3(35.4, 0, -13.1),
	]:
		_lamp(point, WARM)
	_detail.rose(Vector3(31, 0, -9), 2.9, Detail.COPPER)
	for i in 5:
		var z := -11.3 + i * 1.40
		var foot := Vector3(37.42, 0, z)
		_prop(SHELVES, foot, Vector3(0.94, 0.86, 1.16), -PI / 2)
		_solid(foot + Vector3.UP, Vector3(0.62, 2.0, 1.40))
		for level in 3:
			for book in 6:
				if (i + level + book) % 5 == 0: continue
				var binding: Color = [Detail.JADE, Detail.COPPER, Detail.BONE, Color("8f4143")][(book + level + i) % 4]
				_detail.piece("box", foot + Vector3(-0.10, 0.79 + 0.34 * level, book * 0.18 - 0.45),
					Vector3(0.31, 0.27, 0.15), binding)
	for x in [26.1, 27.7, 34.4]:
		_prop(SHELVES, Vector3(x, 0, -14.6), Vector3.ONE, 0)
		_solid(Vector3(x, 1, -14.6), Vector3(1.45, 2.0, 0.45))
	var desk := Vector3(34.8, 0, -8.85)
	_prop(STAND, desk, Vector3.ONE * 1.18, -PI / 2)
	Evidence.build(self, desk + Vector3.UP * 1.64, "ledger").rotation.y = -PI / 2
	_solid(desk + Vector3.UP * 0.74, Vector3(0.57, 1.48, 0.57))


func _fallen_masonry(point: Vector3, size: Vector3, yaw: float) -> void:
	var centre := point + Vector3.UP * (size.y * 0.5)
	_block("stone", centre, size, yaw)
	_solid(centre, size, yaw)
	_block("trim", centre + Vector3(-0.74, size.y * 0.54, 0.26),
		Vector3(size.x * 0.52, 0.20, size.z * 0.72), yaw + 0.21)
	_block("stone", centre + Vector3(0.82, size.y * 0.57, -0.34), Vector3(0.82, 0.46, 0.66), yaw - 0.35)


func _survey_table() -> void:
	var point := Vector3(3.2, 0, -23.2)
	_block("trim", point + Vector3.UP * 0.12, Vector3(3.9, 0.24, 2.4))
	_block("stone", point + Vector3.UP * 0.58, Vector3(2.9, 0.92, 1.3))
	_block("bronze", point + Vector3.UP * 1.05, Vector3(3.1, 0.14, 1.55))
	_solid(point + Vector3.UP * 0.53, Vector3(3.1, 1.06, 1.55))
	Evidence.build(self, point + Vector3(-0.88, 1.12, 0), "mechanism")
	_lantern = Evidence.lantern(self, point + Vector3(0.82, 1.12, 0.12))
	_lamp(point + Vector3(-2.2, 0, -0.7), HUSH_GREEN)


func _flood_marks() -> void:
	var foot := Vector3(5.8, 0, -13.1)
	_block("stone", foot + Vector3.UP * 0.85, Vector3(2.40, 1.7, 0.55))
	_block("trim", foot + Vector3.UP * 1.74, Vector3(2.56, 0.21, 0.68))
	_flood_trace = Node3D.new()
	_flood_trace.name = "MarksInLanternLight"
	add_child(_flood_trace)
	# Light the approach to the flood trace as the player picks up the lamp.
	for index in 5:
		var point := Vector3(3.7, 0.022, -20.45).lerp(Vector3(10.5, 0.022, -19.0), index / 4.0)
		var stripe := _mesh(_flood_trace, _box_source, _materials.threshold, point)
		stripe.scale = Vector3(0.62, 0.035, 0.10)
		stripe.rotation.y = 1.36
	for line in 4:
		var rise := float(line) * 0.29
		var mark := BoxMesh.new()
		mark.size = Vector3(1.81 - rise, 0.040, 0.026)
		_mesh(_flood_trace, mark, _materials.threshold,
			foot + Vector3(-0.18 + rise * 0.32, 0.42 + rise, -0.29))


func _sluice_channel() -> void:
	# The iron teeth and broken weir reveal why the cistern flooded.
	for point: Vector3 in [Vector3(-6.3, -0.48, -7), Vector3(8.7, -0.48, -7)]:
		_block("stone", point + Vector3.UP * 0.7, Vector3(1.7, 1.8, 4.5))
		for i in range(-2, 3):
			_block("iron", point + Vector3(float(i) * 0.34, 1.32, 0), Vector3(0.14, 2.3, 0.17), 0.3)
	_block("trim", Vector3(1.4, -0.14, -5.7), Vector3(9.0, 0.42, 0.75), -0.2)
	_block("stone", Vector3(-5.1, -0.16, -4.4), Vector3(1.35, 0.45, 1.8), 0.31)
	_block("stone", Vector3(5.5, -0.13, -5.0), Vector3(1.15, 0.66, 0.9), -0.55)


func _grate_walk() -> void:
	var point := Vector3(18, 0, -3.4)
	for side in [-1, 1]:
		_block("stone", point + Vector3(side * 2.61, 1.55, 0), Vector3(0.43, 3.1, 0.73))
	_grate = StaticBody3D.new()
	_grate.name = "SluiceGrate"
	_grate.position = point
	_grate.collision_layer = 1
	_grate.collision_mask = 0
	add_child(_grate)
	var bars := SurfaceTool.new()
	bars.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(-6, 7):
		_append_box(bars, Vector3(i * 0.44, 1.27, 0), Vector3(0.105, 2.55, 0.12))
	for height in [0.26, 1.12, 2.25]:
		_append_box(bars, Vector3(0, height, 0), Vector3(5.8, 0.16, 0.17))
	_mesh(_grate, bars.commit(), _materials.iron, Vector3.ZERO)
	var solid := BoxShape3D.new()
	solid.size = Vector3(6.08, 2.6, 0.2)
	_grate_shape = _shape(_grate, solid, Vector3.UP * 1.3)
	_sluice_light = _mesh(self, _box_source, _materials.glow, point + Vector3.UP * 0.025)
	_sluice_light.scale = Vector3(4.8, 0.05, 0.23)


func _build_hush() -> void:
	_cutaway_arch(Vector3(0, 0, 16.6), true)
	_detail.rose(Vector3(0, 0, 10.1), 2.25, Detail.JADE)
	for water: Vector2 in [Vector2(-8.6, 4.0), Vector2(-4.2, 2.4), Vector2(1.5, 2.0),
		Vector2(6.5, 3.4), Vector2(10, 5.4), Vector2(-9, -3), Vector2(-17, -15),
		Vector2(-12, -16), Vector2(-25, -13), Vector2(-15, -22), Vector2(-4, -10),
		Vector2(0, -14), Vector2(10, -17), Vector2(15, -11), Vector2(19, -7), Vector2(27, -4)]:
		_detail.marsh(_point(water, -0.59), false)
	# A crescent of votive candles distinguishes the quiet reed detour.
	for i in 9:
		var flame := Vector3(-24.4 + i * 0.44, 0, -20.1 - sin(PI * i / 8) * 1.27)
		var h := 0.3 + 0.14 * (i % 3)
		_detail.piece("drum", flame + Vector3.UP * h * 0.5, Vector3(0.19, h, 0.19), Detail.BONE)
		_detail.piece("glass", flame + Vector3.UP * (h + 0.1), Vector3(0.12, 0.24, 0.12), Detail.FLAME)
		_detail.glow(flame + Vector3.UP * (h + 0.16), 1.2, Color(Detail.FLAME, 0.47))
	for point: Vector3 in [
		Vector3(-8.5, 0, 7.3), Vector3(-14.8, 0, 1.5), Vector3(-20.0, 0, -5.2),
		Vector3(-20.6, 0, -10.3), Vector3(-17.4, 0, -10.3), Vector3(-24.65, 0, -19),
		Vector3(-20.6, 0, -30.6), Vector3(-10.5, 0, -27.4), Vector3(-10.5, 0, -30.6),
		Vector3(-13.7, 0, -8.7), Vector3(-7.35, 0, -16.15), Vector3(-3.9, 0, -24.3),
		Vector3(5.9, 0, -24.0), Vector3(13, 0, -19.4), Vector3(23.1, 0, -11.9),
		Vector3(23.0, 0, -2.0), Vector3(19.2, 0, 8.9), Vector3(10.2, 0, 8.0),
	]:
		_lamp(point, HUSH_GREEN, 0.62)
	for p: Vector3 in [
		Vector3(-26, -0.6, 5), Vector3(-28, -0.6, -8), Vector3(-25.8, -0.6, -14.8),
		Vector3(-14, -0.6, -23), Vector3(-4, 0, -30.4), Vector3(2.6, 0, -30.7),
		Vector3(8, -0.6, -35), Vector3(13.5, -0.6, -12.4), Vector3(6, -0.6, -9.0),
		Vector3(1, -0.6, -0.6), Vector3(29.8, -0.6, 1.2), Vector3(32, -0.6, -23),
		Vector3(30, -0.6, -33), Vector3(-10, -0.6, 17.0),
	]:
		_hush_tree(p)
	for p: Vector3 in [
		Vector3(-25, -0.55, -11.5), Vector3(-24.4, -0.55, -13.1), Vector3(-27.5, -0.55, -20),
		Vector3(-11, -0.55, -34.6), Vector3(5.7, -0.55, -31.3), Vector3(14, -0.55, -33),
		Vector3(30.8, -0.55, -18), Vector3(27.5, -0.55, 8), Vector3(13.6, -0.55, 13.8),
		Vector3(8.8, -0.55, -7.5), Vector3(-3.1, -0.55, -8.4), Vector3(-3.6, -0.55, 1.5),
	]:
		var size := 6.7 + 1.8 * sin(p.x)
		var rock := _prop(ROCK, p + Vector3.DOWN * 0.48, Vector3(size, 4.1, size * 0.85), p.z * 0.17)
		rock.rotation.x = 0.38 + 0.23 * cos(p.z)
		rock.rotation.z = 0.36 * sin(p.x + p.z)
	for p: Vector3 in [
		Vector3(-10.2, -0.60, 10.9), Vector3(-21.7, -0.60, 5.2), Vector3(-26.5, -0.60, -8.0),
		Vector3(-15.8, -0.60, -11.2), Vector3(-5, -0.60, -12.3), Vector3(-3.3, -0.60, -7.0),
		Vector3(2.7, -0.60, -14.2), Vector3(6.7, -0.60, -16.9), Vector3(12.9, -0.60, -13.1),
		Vector3(19.2, -0.60, -8.7), Vector3(16, -0.60, -3.1), Vector3(10.3, -0.60, 4.2),
		Vector3(4, -0.60, 1.8), Vector3(10.4, -0.60, 14.5), Vector3(27.5, -0.60, 8.2),
		Vector3(30.8, -0.60, -12.2), Vector3(30.1, -0.60, -30.4),
	]:
		_reeds(p)
	_ruined_bell()
	_keeper_beacon()
	_ferry()
	_ferry_crossing()
	_keeper_shelter()
	_build_keeper_reflection()


func _keeper_beacon() -> void:
	var base := Vector3(HUSH_ANCHORS.hush_watch_beacon.x, 0, -24.35)
	_block("trim", base + Vector3.UP * 0.85, Vector3(0.78, 1.7, 0.78))
	for h in [0.23, 1.55, 2.62]:
		_block("bronze", base + Vector3.UP * h, Vector3(0.95, 0.18, 0.95))
	for side in [-1, 1]:
		_block("trim", base + Vector3(side * 0.36, 2.08, 0), Vector3(0.14, 1.0, 0.48))
	_beacon = Node3D.new()
	_beacon.position = base + Vector3.UP * 2.08
	add_child(_beacon)
	var flame := _mesh(_beacon, _box_source, _materials.threshold, Vector3.ZERO)
	flame.scale = Vector3(0.50, 0.86, 0.46)
	var pool := OmniLight3D.new()
	pool.light_color = HUSH_GREEN
	pool.light_energy = 3.0
	pool.omni_range = 8.0
	_beacon.add_child(pool)


func _build_keeper_reflection() -> void:
	_keeper_reflection = Node3D.new()
	_keeper_reflection.name = "ReflectionToFaneStairs"
	_keeper_reflection.position = HUSH_ANCHORS.hush_return - Vector3.UP * 0.1
	add_child(_keeper_reflection)

	var rim := TorusMesh.new()
	rim.inner_radius = 0.93
	rim.outer_radius = 1.15
	rim.rings = 28
	rim.ring_segments = 8
	var ring := _mesh(_keeper_reflection, rim, _materials.trim, Vector3.UP * 1.23)
	ring.rotation.x = PI * 0.5
	ring.scale.y = 0.48

	var surface := CylinderMesh.new()
	surface.top_radius = 0.94
	surface.bottom_radius = 0.94
	surface.height = 0.035
	surface.radial_segments = 28
	var glass := Evidence.unlit(Color("8adacaaa"))
	var sheen := _mesh(_keeper_reflection, surface, glass, Vector3.UP * 1.24)
	sheen.rotation.x = PI * 0.5

	# The lit stonework inside the reflection echoes the Fane stairs.
	for step in 4:
		var span := 1.55 - float(step) * 0.22
		var plinth := _mesh(_keeper_reflection, _box_source, _materials.threshold,
			Vector3(0, 0.47 + float(step) * 0.19, 0.06))
		plinth.scale = Vector3(span, 0.05, 0.10)


func _ferry_crossing() -> void:
	# Clearing the Candle Marsh opens the short path back to the entrance.
	_ferry_bar = StaticBody3D.new()
	_ferry_bar.name = "FerryChain"
	_ferry_bar.collision_mask = 0
	add_child(_ferry_bar)
	var bar := BoxShape3D.new()
	bar.size = Vector3(0.23, 1.9, 6.85)
	_ferry_collision = _shape(_ferry_bar, bar, Vector3(8.13, 0.89, 10.49))
	var chain := BoxMesh.new()
	chain.size = Vector3(0.16, 0.14, 6.85)
	_mesh(_ferry_bar, chain, _materials.bronze, Vector3(8.13, 0.91, 10.49))
	_focus_lights = Node3D.new()
	_focus_lights.name = "ReflectedKeeperMarks"
	add_child(_focus_lights)
	var lamp := CylinderMesh.new()
	lamp.top_radius = 0.16
	lamp.bottom_radius = 0.21
	lamp.height = 0.26
	var ferry_light := _mesh(_focus_lights, _box_source, _materials.threshold, Vector3(8.13, 0.025, 10.49))
	ferry_light.scale = Vector3(0.23, 0.05, 6.6)
	for mark: Vector3 in [Vector3(-4.4, 0.28, -24.0), Vector3(4.9, 0.26, -21.9),
		Vector3(13.45, 0.22, -24.1), Vector3(19.65, 0.22, -20.0), Vector3(25.15, 0.96, -22.66)]:
		_mesh(_focus_lights, lamp, _materials.threshold, mark)


func _ruined_bell() -> void:
	var base := Vector3(-1.3, 0, -29.35)
	for i in 3:
		_detail.piece("drum", base + Vector3.UP * (1.51 + i * 0.16),
			Vector3(1.75 - i * 0.21, 0.19, 1.75 - i * 0.21), Detail.GOLD if i == 0 else Detail.COPPER)
	_detail.piece("glass", base + Vector3.UP * 1.23, Vector3.ONE * 0.42, Detail.MOON)
	_detail.glow(base + Vector3.UP * 1.24, 2.4, Detail.MOON)
	_detail.piece("ring", base + Vector3.UP * 2.05, Vector3(3.6, 1.1, 3.6), Detail.GOLD, Basis(Vector3.RIGHT, PI / 2))
	for side in [-1, 1]:
		_column(base + Vector3(side * 2.2, 0, 0), 2.05)
	_block("stone", base + Vector3.UP * 2.84, Vector3(5.2, 0.45, 0.78))
	_block("bronze", base + Vector3.UP * 2.43, Vector3(0.10, 0.55, 0.10))
	var bell := CylinderMesh.new()
	bell.top_radius = 0.25
	bell.bottom_radius = 0.78
	bell.height = 0.70
	bell.radial_segments = 10
	_mesh(self, bell, _materials.bronze, base + Vector3.UP * 1.94)


func _ferry() -> void:
	var p := Vector3(24.65, -0.39, 3.9)
	_block("walk", p, Vector3(2.2, 0.34, 4.4), 0.26)
	for side in [-1, 1]:
		_block("trim", p + Vector3(side * 1.0, 0.16, 0), Vector3(0.20, 0.42, 4.4), 0.26)
	_block("walk", p + Vector3(0, 0.22, -0.08), Vector3(2.3, 0.12, 0.43), 0.26)
	_prop(FaneArt.BARREL, Vector3(22.7, 0, 4.7), Vector3.ONE * 0.55, 0.17)


func _keeper_shelter() -> void:
	var base := Vector3(23, 0, -23.1)
	_block("stone", base + Vector3(0, 1.15, -2.1), Vector3(7.1, 2.3, 0.65))
	_block("trim", base + Vector3(0, 2.4, -2.1), Vector3(7.45, 0.27, 0.88))
	_solid(base + Vector3(0, 1.2, -2.1), Vector3(7.2, 2.5, 0.75))
	for side in [-1, 1]:
		_column(base + Vector3(side * 3.15, 0, -0.2), 1.8)
		_lamp(base + Vector3(side * 2.25, 0, 0.45), HUSH_GREEN)
	FaneArt.inlay(self, base + Vector3.UP * 0.016, Vector2(6.2, 3.9))
	_keeper = _prop(IVEN, base + Vector3(0, 0, 0.65), Vector3.ONE * 0.68, 0.0)
	_keeper.name = "Iven"
	SkinnedModel.batch(_keeper)
	_keeper_idle(_keeper)
	Evidence.build(self, base + Vector3(1.18, 0.12, 0.15), "ledger")


func _keeper_idle(keeper: Node3D) -> void:
	var source := load("res://assets/kaykit/Rig_Medium_General.glb").instantiate() as Node3D
	var animations := source.get_node("AnimationPlayer") as AnimationPlayer
	var idle := animations.get_animation("Idle_A").duplicate(true) as Animation
	for track in range(idle.get_track_count() - 1, -1, -1):
		if not str(idle.track_get_path(track)).begins_with("Rig_Medium/Skeleton3D:"):
			idle.remove_track(track)
	source.free()
	idle.loop_mode = Animation.LOOP_LINEAR
	var library := AnimationLibrary.new()
	library.add_animation("idle", idle)
	var animator := AnimationPlayer.new()
	keeper.add_child(animator)
	animator.add_animation_library("", library)
	animator.play("idle")


func _reeds(point: Vector3) -> void:
	for i in 7:
		var offset := Vector3(sin(i * 2.1) * 0.43, 0, cos(i * 2.1) * 0.42)
		var height := 1.09 + sin(point.x + i) * 0.27
		var bend := Basis(Vector3.UP, i * 1.15) * Basis(Vector3.FORWARD, 0.16 + cos(i) * 0.10)
		var reed := point + offset + bend.y * (height * 0.5)
		if i % 2 == 0:
			_detail.piece("drum", reed + bend.y * height * 0.51, Vector3(0.073, 0.25, 0.073), Detail.COPPER, bend)
		var size := Basis.from_scale(Vector3(0.042, height, 0.065))
		_batch("reed").append_from(_box_source, 0, Transform3D(bend * size, reed))


func _hush_tree(point: Vector3) -> void:
	var size := 0.86 + absf(point.x) * 0.019
	_prop(BARE_TREE, point, Vector3.ONE * size, point.z * 0.28)
	if point.y >= 0.0:
		_solid(point + Vector3.UP * 1.3, Vector3(0.62, 2.7, 0.62))


func _column(point: Vector3, height: float) -> void:
	var column := _mesh(self, _box_source, _materials.stone, point + Vector3.UP * 1.8)
	FaneArt.dress_column(column, Color("9ab2a7"))
	column.scale = Vector3(1, height / 2.94, 1)
	column.position.y = point.y + 1.8 * column.scale.y
	_solid(point + Vector3.UP * 0.93, Vector3(0.86, 1.87, 0.86))


func _masonry_arch(point: Vector3) -> void:
	FaneArt.threshold(self, point)
	var light_slot := PlaneMesh.new()
	# Overlap the 4.14 m opening so the curved doorway masks the veil.
	light_slot.size = Vector2(4.38, 2.46)
	_arch_glow = _mesh(self, light_slot, _detail.veil, point + Vector3.UP * 1.22)
	_arch_glow.rotation.x = PI * 0.5
	for side in [-1, 1]:
		var pier := point + Vector3(side * 2.75, 1.15, 0)
		_solid(pier, Vector3(1.02, 2.3, 0.85))
		_lamp(point + Vector3(side * 2.4, 0, 0.86), HUSH_GREEN, 0.84)


func _cutaway_arch(point: Vector3, portal: bool) -> void:
	for side in [-1, 1]:
		var pier := point + Vector3(side * 2.2, 0, 0)
		_block("stone", pier + Vector3.UP * 0.78, Vector3(1.12, 1.56, 1.12))
		_block("trim", pier + Vector3.UP * 1.59, Vector3(1.32, 0.19, 1.25))
		_solid(pier + Vector3.UP * 0.8, Vector3(1.2, 1.6, 1.2))
		_lamp(pier + Vector3(0, 0, -0.88), HUSH_GREEN if portal else WARM)
	_block("threshold" if portal else "bronze", point + Vector3.UP * 0.025, Vector3(3.3, 0.05, 0.26))


func _lamp(point: Vector3, tint: Color, energy: float = 0.78) -> void:
	_detail.lamp(point, Detail.FLAME if tint == WARM else Detail.MOON, true)
	var pool := OmniLight3D.new()
	pool.position = point + Vector3.UP * 1.32
	pool.light_color = tint
	pool.light_energy = energy * 2.15
	pool.omni_range = 5.2
	add_child(pool)


func _prop(scene: PackedScene, point: Vector3, prop_scale: Vector3, yaw: float) -> Node3D:
	var prop := scene.instantiate() as Node3D
	prop.position = point
	prop.scale = prop_scale
	prop.rotation.y = yaw
	add_child(prop)
	return prop


func _material(tint: Color, texture: Texture2D = null, repeat: float = 1.0) -> StandardMaterial3D:
	var standard := StandardMaterial3D.new()
	standard.albedo_color = tint
	standard.roughness = 0.85
	if texture != null:
		standard.albedo_texture = texture
		standard.uv1_triplanar = true
		standard.uv1_world_triplanar = true
		standard.uv1_scale = Vector3.ONE * repeat
	return standard


func _batch(id: String) -> SurfaceTool:
	if not _batches.has(id):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batches[id] = tool
	return _batches[id]


func _block(id: String, point: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	_append_box(_batch(id), point, size, yaw)


func _append_box(tool: SurfaceTool, point: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(size)
	tool.append_from(_box_source, 0, Transform3D(basis, point))


func _mesh(parent: Node3D, mesh: Mesh, material: Material, point: Vector3) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	visual.position = point
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return visual


func _solid(point: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var box := BoxShape3D.new()
	box.size = size
	_shape(_solids, box, point, yaw)


func _shape(parent: StaticBody3D, shape: Shape3D, point: Vector3, yaw: float = 0.0) -> CollisionShape3D:
	var body := CollisionShape3D.new()
	body.shape = shape
	body.position = point
	body.rotation.y = yaw
	parent.add_child(body)
	return body
