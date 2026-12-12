extends Node3D
## The three room networks use measured floor plans. Adjacent rooms share
## level-compatible openings, which also supply the indoor route guide.

const Evidence = preload("res://src/world/evidence_props.gd")
const FaneArt = preload("res://src/world/fane_art.gd")
const Flood := preload("res://src/world/highwater_flood.gd")
const WATER = preload("res://src/world/dungeon_water.gdshader")
const Detail = preload("res://src/world/dungeon_detail.gd")
const ROPE = preload("res://assets/scenery/props/Rope_2.gltf")
const ANCHOR = preload("res://assets/scenery/props/Prop_Anchor.gltf")
const BREAKWATER = preload("res://assets/scenery/props/Environment_Dock_Broken.gltf")
const STONE = preload("res://assets/scenery/fane/stone_wall.png")
const QUAY = preload("res://assets/scenery/ground/cozy_cobblestone.png")
const FLAGS = preload("res://assets/scenery/fane/stylized_stone_floor_010.png")
const COURT = preload("res://assets/scenery/fane/stylized_stone_floor_012.png")
const WOOD = preload("res://assets/scenery/ground/stylized_wood_planks_002.png")
const BARE_TREE = preload("res://assets/scenery/nature/Tree_Bare_1_C_Color1.gltf")
const IVEN = preload("res://assets/kaykit/Rogue_Hooded.glb")
const SkinnedModel = preload("res://src/player/skinned_model.gd")
const IDLE = preload("res://assets/kaykit/Rig_Medium_General.glb")
const WALK = preload("res://assets/kaykit/Rig_Medium_MovementBasic.glb")
const Quest = preload("res://src/game/authored_quest.gd")
const AMBER := Color("f6c487")
const AQUA := Color("9ae6d8")

# A floor lists its horizontal rectangle, then height and grade at its
# northwest corner. Undivided bays are safe to cross in a straight line.
const SEA_GATE := {
	"stairs": [Rect2(-6, 10, 12, 8), Vector3(4, 0, 0), "paving"],
	"wet_stair": [Rect2(-3, 0, 6, 10), Vector3(1, 0, 0.3), "paving"],
	"forebay": [Rect2(-10, -10, 19, 10), Vector3(1, 0, 0), "paving"],
	# The half-tide jetty meets the wooden piers midway along their length.
	"quay_steps": [Rect2(3, -16, 5, 6), Vector3(0, 0, 1.0 / 6.0), "paving"],
	"cargo_jetty": [Rect2(3, -20, 18, 4), Vector3.ZERO, "wood"],
	"east_ramp": [Rect2(9, -9, 10, 7), Vector3(1, -0.10, 0), "paving"],
	"gate": [Rect2(19, -15, 9, 14), Vector3.ZERO, "paving"],
	"tide_piers": [Rect2(21, -26, 5, 11), Vector3.ZERO, "wood"],
	"spillway": [Rect2(7, -35, 22, 9), Vector3.ZERO, "paving"],
	"west_lip": [Rect2(-6, -33, 13, 6), Vector3.ZERO, "paving"],
	"west_landing": [Rect2(-10, -33, 4, 6), Vector3.ZERO, "paving"],
	"west_ramp": [Rect2(-10, -27, 4, 9), Vector3(0, 0, 1.0 / 9.0), "paving"],
	"west_walk": [Rect2(-11, -18, 7, 8), Vector3(1, 0, 0), "paving"],
}
const HEADWORKS := {
	"entrance": [Rect2(-7, 18, 14, 10), Vector3(2.4, 0, 0), "paving"],
	"bridge": [Rect2(-3, 1, 6, 17), Vector3(2.4, 0, 0), "wood"],
	"great_deck": [Rect2(-12, -7, 24, 8), Vector3(2.4, 0, 0), "paving"],
	# A second high route looks directly into the turning wheel below.
	"wheel_gantry": [Rect2(5, -18, 5, 11), Vector3(2.4, 0, 0), "wood"],
	"inspection": [Rect2(4, -23, 15, 5), Vector3(2.4, 0, 0), "paving"],
	"upper": [Rect2(12, -9, 17, 10), Vector3(2.4, 0, 0), "paving"],
	"arch": [Rect2(19, -23, 10, 14), Vector3(2.4, 0, 0), "paving"],
	"charter": [Rect2(29, -22, 14, 11), Vector3(2.4, 0, 0), "paving"],
	"switchback": [Rect2(-12, -17, 7, 10), Vector3(-1, 0, 0.34), "paving"],
	"lower_walk": [Rect2(-16, -30, 11, 13), Vector3(-1, 0, 0), "wood"],
	"sluice": [Rect2(-16, -42, 20, 12), Vector3(-1, 0, 0), "paving"],
	"weir_bridge": [Rect2(4, -39, 13, 5), Vector3(-1, 0, 0), "wood"],
	"weir_turn": [Rect2(17, -39, 8, 5), Vector3(-1, 0, 0), "paving"],
	"far_ramp": [Rect2(17, -34, 8, 11), Vector3(-1, 0, 3.4 / 11.0), "paving"],
}
const HEADWORKS_HUSH := {
	"threshold": [Rect2(-6, 12, 12, 9), Vector3.ZERO, "paving"],
	"west_causeway": [Rect2(-19, 12, 13, 6), Vector3.ZERO, "wood"],
	"root_bridge": [Rect2(-19, 6, 4.5, 6), Vector3.ZERO, "wood"],
	"sunken_choir": [Rect2(-28, 1, 13.5, 5), Vector3.ZERO, "paving"],
	"choir_steps": [Rect2(-25, -1, 5, 2), Vector3.ZERO, "wood"],
	"drowned_court": [Rect2(-25, -13, 16, 12), Vector3.ZERO, "paving"],
	# The short catwalk and the wider ruined arcade both reach the watch platform.
	"chain_run": [Rect2(-13, -25, 4, 12), Vector3.ZERO, "wood"],
	"west_arcade": [Rect2(-25, -25, 6, 12), Vector3.ZERO, "paving"],
	"arcade_link": [Rect2(-25, -31, 12, 6), Vector3.ZERO, "wood"],
	"watch_platform": [Rect2(-13, -33, 16, 8), Vector3.ZERO, "paving"],
	"reed_walk": [Rect2(3, -31, 12, 5), Vector3.ZERO, "wood"],
	"keeper_dyke": [Rect2(15, -35, 13, 15), Vector3.ZERO, "paving"],
	"counterweight": [Rect2(19, -20, 6, 11), Vector3.ZERO, "wood"],
	"east_landing": [Rect2(13, -9, 12, 6), Vector3.ZERO, "paving"],
	"ferry_run": [Rect2(13, -3, 5, 17), Vector3.ZERO, "wood"],
	"east_link": [Rect2(6, 14, 12, 5), Vector3.ZERO, "wood"],
}
const SPILLWAY_DESK := Vector3(11, 0, -32.9)
const SEA_GATE_ANCHORS := {
	"entry": Vector3(0, 4.12, 15.2),
	"sea_gate_shutter": Vector3(24, 0.12, -11.2),
	"sea_gate_spillway": Vector3(11, 0.12, -31),
}
const HEADWORKS_ANCHORS := {
	"entry": Vector3(0, 2.52, 25.0),
	"headworks_threshold": Vector3(24, 2.52, -18.2),
	"headworks_relief": Vector3(-10.5, -0.88, -23.5),
	"headworks_sluice": Vector3(-6.2, -0.88, -36.5),
	Quest.HEADWORKS_SLUICE_TEST: Vector3(0.25, -0.88, -37),
	"headworks_charter": Vector3(38.7, 2.52, -18.3),
}
const HEADWORKS_HUSH_ANCHORS := {
	"entry": Vector3(0, 0.12, 18.1),
	"headworks_return": Vector3(0, 0.12, 18.1),
	"headworks_hush_reflector": Vector3(-17, 0.12, -6.5),
	Quest.HEADWORKS_HUSH_SIGNAL: Vector3(-6.6, 0.12, -28.3),
	Quest.HEADWORKS_HUSH_WARD: Vector3(19, 0.12, -32),
	Quest.HEADWORKS_HUSH_EXTRACT: Vector3(19, 0.12, -6),
	"headworks_hush_ward_spawn": Vector3(20, 0, -29),
	"headworks_iven": Vector3(23, 0.12, -26),
}
const EXITS := ["exit", "sea_gate_exit", "headworks_exit", "headworks_hush_exit"]
const ROOM_MARGIN := 0.045
const OPENING_REACH := 0.90

static var _box_mesh := BoxMesh.new()

var space_id := "sea_gate"
var motion := true
var _detail: Detail
var _marsh: Detail
var _wheel: Node3D
var _rooms: Array
var _route := AStar2D.new()
var _openings := {}
var _materials: Dictionary
var _batches := {}
var _solid: StaticBody3D
var _basin: MeshInstance3D
var _sluice: Flood
var _air: Environment
var _sun: DirectionalLight3D
var _watch_lamps: Node3D
var _sea_shutter: Node3D
var _seal_glow: Node3D
var _indicator: Node3D
var _keeper: Node3D
var _arch_crossbar: MeshInstance3D
var _watch_marker: MeshInstance3D
var _reflector: MeshInstance3D
var _reflector_signal: Node3D
var _ferry_lock: Node3D
var _ferry_lock_shape: CollisionShape3D
var _walk_lights: Node3D
var _refuge_lock: StaticBody3D
var _refuge_lock_shape: CollisionShape3D
var _keeper_tween: Tween
var _keeper_animator: AnimationPlayer
var _relief_valve: Node3D
var _relief_gauge: MeshInstance3D
var _stage := ""
var _outcome := ""


func anchor(id: String) -> Vector3:
	var objective := "entry" if id in EXITS else id
	if id in ["headworks_watch_crossing", "headworks_arch_retired"]: objective = Quest.HEADWORKS_THRESHOLD
	match space_id:
		"headworks": return HEADWORKS_ANCHORS.get(objective, Vector3.INF)
		"headworks_hush": return HEADWORKS_HUSH_ANCHORS.get(objective, Vector3.INF)
		_: return SEA_GATE_ANCHORS.get(objective, Vector3.INF)


func pin_anchor(id: String, target: Vector3) -> Vector3:
	match id:
		Quest.HEADWORKS_IVEN, Quest.HEADWORKS_CHARTER:
			return _keeper.global_position + Vector3.UP * 1.9
		Quest.SEA_GATE_SHUTTER, Quest.HEADWORKS_SLUICE:
			return _indicator.global_position + Vector3.UP * 1.1
		Quest.SEA_GATE_SPILLWAY: return to_global(SPILLWAY_DESK + Vector3.UP * 2.0)
		Quest.HEADWORKS_THRESHOLD: return _seal_glow.global_position + Vector3.UP * 1.8
	return target + Vector3.UP * 1.65


# Walk the same dogleg as the player. A restored return checkpoint starts
# Iven beside the arch so the player can continue without waiting for him.
func _rescue_keeper(stage: String) -> void:
	_keeper.visible = stage in [Quest.HEADWORKS_IVEN, Quest.HEADWORKS_HUSH_EXTRACT, Quest.HEADWORKS_RETURN]
	if _keeper_tween != null: _keeper_tween.kill()
	if is_instance_valid(_keeper_animator): _keeper_animator.play("idle", 0.15)
	var refuge := Vector3(23.3, 0, -28.4)
	var landing := Vector3(20.5, 0, -6.8)
	var arch := Vector3(2.4, 0, 17.5)
	if stage == Quest.HEADWORKS_HUSH_EXTRACT:
		_keeper.position = refuge
		_walk_keeper([Vector3(22, 0, -19), Vector3(22, 0, -7), landing])
	elif stage == Quest.HEADWORKS_RETURN:
		if _stage == Quest.HEADWORKS_HUSH_EXTRACT:
			var route: Array[Vector3] = []
			if _keeper.position.z < -7: route.append(Vector3(22, 0, -7))
			route.append_array([Vector3(15.5, 0, -6), Vector3(15.5, 0, 16), arch])
			_walk_keeper(route)
		else:
			_keeper.position = arch
	else:
		_keeper.position = refuge


func keeper_at_arch() -> bool:
	# A Mage can blink ahead of the walk. Keep the threshold closed until
	# Iven reaches the same landing, even if the player is faster.
	return _keeper.position.distance_to(HEADWORKS_HUSH_ANCHORS[Quest.HEADWORKS_RETURN]) < 4.0


func _walk_keeper(route: Array[Vector3]) -> void:
	# Take the inside line ahead of a sprinting player. At the arch the
	# keeper must already be in sight when the pair can cross.
	if not motion:
		_keeper.position = route.back()
		return
	_keeper_tween = create_tween()
	var start := _keeper.position
	for point in route:
		var direction := point - start
		_keeper_tween.tween_property(_keeper, "rotation:y", atan2(-direction.x, -direction.z), 0.10)
		_keeper_tween.tween_property(_keeper, "position", point, direction.length() / 9.7)
		start = point
	if is_instance_valid(_keeper_animator) and _keeper_animator.has_animation("walk"):
		_keeper_animator.play("walk", 0.15, 1.65)
		_keeper_tween.finished.connect(_keeper_animator.play.bind("idle", 0.15))


func closed_gates() -> Array[Vector4]:
	var gates: Array[Vector4] = []
	if space_id == "headworks_hush" and not Quest.passed(_stage, Quest.HEADWORKS_HUSH_SIGNAL):
		gates.append(Vector4(13, 14.14, 18, 14.14))
		gates.append(Vector4(3.08, -31, 3.08, -26))
	return gates


func map_floors() -> Dictionary:
	var floors := {}
	for id: String in _layout():
		var rect: Rect2 = _layout()[id][0]
		var polygon := []
		for point in _corners(rect):
			polygon.push_back([point.x, point.y])
		floors[id] = polygon
	return floors


# Test the actual floors so either approach works, even at the edge of
# a landing or when the player takes a longer loop around the basin.
const CROSSING_ROOMS := {
	Quest.SEA_GATE_TEST: ["tide_piers", "spillway"],
	Quest.HEADWORKS_HUSH_SIGNAL: ["watch_platform"],
	Quest.HEADWORKS_HUSH_EXTRACT: ["east_landing", "ferry_run", "threshold"],
	Quest.HEADWORKS_RELIEF: ["lower_walk", "weir_turn", "weir_bridge", "sluice"],
}


func crossed(stage: String, point: Vector2) -> bool:
	var layout := _layout()
	for room: String in CROSSING_ROOMS[stage]:
		var rect: Rect2 = layout[room][0]
		if rect.has_point(point): return true
	return false


func guidance_path(id: String, from: Vector3) -> Vector3:
	var destination := anchor(id)
	if not destination.is_finite() or _rooms.is_empty(): return destination
	var here := Vector2(from.x, from.z)
	var origin := _room_at(here)
	var goal := _room_at(Vector2(destination.x, destination.z))
	if origin < 0 or goal < 0 or origin == goal: return destination
	var path := _route.get_id_path(origin, goal)
	if path.size() < 2: return destination
	var room := path[1]
	var opening: Vector2 = _openings[Vector2i(origin, room)]
	var rect: Rect2 = _rooms[room][0]
	if space_id == "headworks" and _rooms[origin] == HEADWORKS.great_deck and _rooms[room] == HEADWORKS.switchback and absf(here.x - opening.x) > 0.67:
		# The top of the steep lower stair meets the great deck beside a
		# continuous stone guard. Line up before crossing its narrow lip.
		var approach := opening + Vector2(0, 1.12)
		return Vector3(approach.x, _height(origin, approach) + 0.12, approach.y)
	var portal := opening.clamp(rect.position + Vector2.ONE * OPENING_REACH, rect.end - Vector2.ONE * OPENING_REACH)
	return Vector3(portal.x, _height(room, portal) + 0.12, portal.y)


func set_quest_stage(stage: String) -> void:
	if not is_inside_tree() or not is_instance_valid(_basin):
		_stage = stage
		return
	if space_id == "headworks_hush" and stage != _stage and is_instance_valid(_keeper):
		_rescue_keeper(stage)
	var turning_wheel := _stage == Quest.HEADWORKS_SLUICE and stage == Quest.HEADWORKS_CHARTER
	_stage = stage
	# Machines remain in their committed state when a checkpoint mounts the room.
	if space_id == "sea_gate" and is_instance_valid(_sea_shutter):
		var sealed := Quest.passed(stage, Quest.SEA_GATE_SHUTTER)
		_sea_shutter.position.y = 0.0 if sealed else 2.8
		_seal_glow.visible = not sealed
		_indicator.visible = sealed
		_basin.position.y = -1.35 if sealed else -0.43
	elif space_id == "headworks" and is_instance_valid(_keeper):
		var relieved := Quest.passed(stage, Quest.HEADWORKS_RELIEF)
		var drained := Quest.passed(stage, Quest.HEADWORKS_SLUICE)
		# Iven braces the other stop while the player operates the wheel.
		# Move him to the charter table only after a committed release.
		_keeper.position = Vector3(39.6, 2.4, -18.9) if drained else Vector3(-10.5, -1, -37.3)
		_keeper.rotation.y = -0.22 if drained else 1.8
		_indicator.visible = drained
		_seal_glow.visible = not drained
		_sluice.set_drained(drained, motion and turning_wheel)
		if drained:
			_clear_flood(motion and turning_wheel)
		else:
			_basin.position.y = -1.97 if relieved else -1.42
		_relief_valve.rotation.z = PI / 3.0 if relieved else 0.0
		_relief_gauge.material_override = _materials.sea_light if relieved else _materials.lamps
	elif space_id == "headworks_hush" and is_instance_valid(_keeper):
		_set_reflector(Quest.passed(stage, Quest.HEADWORKS_HUSH_REFLECTOR))
		_set_hush_paths(Quest.passed(stage, Quest.HEADWORKS_HUSH_SIGNAL))
		if stage == Quest.COMPLETE: _clear_flood(false)


func _clear_flood(animate: bool) -> void:
	var clear := Color("e6daba")
	if animate:
		var light := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		light.tween_property(_basin, "position:y", -2.80, Flood.DURATION)
		light.tween_property(_air, "ambient_light_color", clear, Flood.DURATION)
		light.tween_property(_air, "fog_density", 0.004, Flood.DURATION)
		light.tween_property(_sun, "light_energy", 1.10, Flood.DURATION)
	else:
		_basin.position.y = -2.80
		_air.ambient_light_color = clear
		_air.fog_density = 0.004
		_sun.light_energy = 1.10


func set_charter_outcome(outcome: String) -> void:
	_outcome = outcome
	if is_instance_valid(_watch_marker): _watch_marker.visible = outcome == "watch"
	if not is_instance_valid(_arch_crossbar): return
	_arch_crossbar.visible = outcome == "seal"
	_keeper.visible = Quest.passed(_stage, Quest.HEADWORKS_RETURN) and outcome != "seal"
	var watched := _stage == "complete" and outcome == "watch"
	_watch_lamps.visible = watched
	if _stage == "complete": _seal_glow.visible = watched
	_seal_glow.material_override = _materials.watch_glow if watched else _detail.veil


func _layout() -> Dictionary:
	match space_id:
		"headworks": return HEADWORKS
		"headworks_hush": return HEADWORKS_HUSH
		_: return SEA_GATE


func set_motion(enabled: bool) -> void:
	motion = enabled
	if _detail: _detail.set_motion(enabled)
	if _marsh: _marsh.set_motion(enabled)
	if _basin: _basin.material_override.set_shader_parameter("motion", float(enabled))
	set_process(enabled and is_instance_valid(_wheel))


func _process(delta: float) -> void:
	_wheel.rotate_z(delta * 0.23)


func _ready() -> void:
	_detail = Detail.new(self)
	_rooms = _layout().values()
	var hush := space_id == "headworks_hush"
	var highland := space_id == "headworks"
	_lighting(hush, highland)
	_materials = {
		"paving": FaneArt.floor_material(Color("99aace") if hush else (Color("c6a998") if highland else Color("798d96")),
			COURT if hush else (FLAGS if highland else QUAY), 0.13 if hush else 0.20, 0.9),
		"wood": _stone(Color("899da0") if hush else Color("a99b7c"), WOOD, 0.35),
		"deck": FaneArt.floor_material(Color("abbdde") if hush else Color("d7c2a7"), WOOD, 0.22, 0.9),
		"masonry": _stone(Color("8fa3c6") if hush else (Color("bf9675") if highland else Color("8ba6b0")), STONE, 0.39),
		"coping": _stone(Color("c1c6b4") if not hush else Color("b1b1d7"), STONE, 0.34),
		"iron": _stone(Color("333f43")),
		"bronze": _stone(Color("bd8752") if not hush else Color("799e95")),
		"lamps": Evidence.unlit(AQUA if hush else AMBER),
		"sea_light": Evidence.unlit(Color("65b7be")),
		"watch_glow": Evidence.unlit(Color("366e6a")),
	}
	_solid = StaticBody3D.new()
	_solid.name = "WalkableStonework"
	_solid.collision_mask = 0
	add_child(_solid)
	_build_floor_network()
	_build_basin(hush, highland)
	match space_id:
		"headworks": _build_headworks()
		"headworks_hush": _build_hush()
		_: _build_sea_gate()
	for id: String in _batches:
		_mesh(self, _batches[id].commit(), _materials[id])
	_batches.clear()
	_detail.finish(motion)
	set_motion(motion)
	set_quest_stage(_stage)
	set_charter_outcome(_outcome)


func _corners(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])


func _height(index: int, point: Vector2) -> float:
	var floor: Array = _rooms[index]
	var rect: Rect2 = floor[0]
	var grade: Vector3 = floor[1]
	var local := point - rect.position
	return grade.x + grade.y * local.x + grade.z * local.y


func _point(room: int, point: Vector2) -> Vector3:
	return Vector3(point.x, _height(room, point), point.y)


func _room_at(point: Vector2) -> int:
	for index in _rooms.size():
		var rect: Rect2 = _rooms[index][0]
		if rect.grow(ROOM_MARGIN).has_point(point):
			return index
	return -1


func _build_floor_network() -> void:
	var faces := PackedVector3Array()
	for index in _rooms.size():
		var room: Array = _rooms[index]
		var rect: Rect2 = room[0]
		var grade: Vector3 = room[1]
		# Keep hand-triangulated floor arrays separate from appended prop meshes.
		var tool := _batch("deck" if room[2] == "wood" else room[2])
		var corners := _corners(rect)
		_route.add_point(index, rect.get_center())
		for corner in [0, 1, 2, 0, 2, 3]:
			var point := _point(index, corners[corner])
			tool.set_normal(Vector3(-grade.y, 1, -grade.z).normalized())
			tool.set_uv(corners[corner])
			tool.add_vertex(point)
			faces.push_back(point)
	var ground := ConcavePolygonShape3D.new()
	ground.set_faces(faces)
	_shape(ground, Transform3D.IDENTITY)
	for index in _rooms.size():
		var corners := _corners(_rooms[index][0])
		for side in 4:
			_build_edge(index, corners[side], corners[(side + 1) % 4])


func _build_edge(index: int, from: Vector2, to: Vector2) -> void:
	var edge := to - from
	var vertical := is_zero_approx(edge.x)
	var axis := 1 if vertical else 0
	var cross := 1 - axis
	var overlaps: Array[Vector2] = []
	for other in _rooms.size():
		if other == index: continue
		var candidate: Rect2 = _rooms[other][0]
		if not (is_equal_approx(from[cross], candidate.position[cross])
			or is_equal_approx(from[cross], candidate.end[cross])): continue
		var lo := maxf(minf(from[axis], to[axis]), candidate.position[axis])
		var hi := minf(maxf(from[axis], to[axis]), candidate.end[axis])
		if hi - lo < 0.15: continue
		var range_start := (lo - from[axis]) / edge[axis]
		var range_end := (hi - from[axis]) / edge[axis]
		var start := minf(range_start, range_end)
		var end := maxf(range_start, range_end)
		var a := from.lerp(to, start)
		var b := from.lerp(to, end)
		if absf(_height(index, a) - _height(other, a)) > 0.015 or absf(_height(index, b) - _height(other, b)) > 0.015:
			continue
		_route.connect_points(index, other)
		_openings[Vector2i(index, other)] = (a + b) * 0.5
		overlaps.append(Vector2(start, end))
	overlaps.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var cursor := 0.0
	for segment in overlaps:
		if segment.x - cursor > 0.002: _guard(index, from.lerp(to, cursor), from.lerp(to, segment.x))
		cursor = maxf(cursor, segment.y)
	if cursor < 0.998: _guard(index, from.lerp(to, cursor), to)


func _guard(room: int, a: Vector2, b: Vector2) -> void:
	var from := _point(room, a)
	var to := _point(room, b)
	var direction := (to - from).normalized()
	var inside := Vector3(-direction.z, 0, direction.x).normalized()
	var up := inside.cross(direction).normalized()
	var basis := Basis(direction, up, inside)
	var center := (from + to) * 0.5 - inside * 0.14
	var length := from.distance_to(to)
	var boarding: bool = _rooms[room][2] == "wood"
	_detail.margin(from, to, inside, 0.58 if boarding else 0.92)
	var tall := 1.10 if inside.z > 0.6 else 0.54
	var shape := BoxShape3D.new()
	shape.size = Vector3(length + 0.07, 2.55, 0.34)
	_shape(shape, Transform3D(basis, center + Vector3.UP * 0.89))
	if boarding:
		_block("wood", center - Vector3.UP * 0.17, Vector3(length + 0.04, 0.3, 0.35), basis)
		_block("wood", center + Vector3.UP * 0.72, Vector3(length + 0.04, 0.14, 0.12), basis)
		var posts := maxi(1, ceili(length / 2.4))
		for step in posts + 1:
			var post := from.lerp(to, float(step) / posts) - inside * 0.14
			_block("iron", post + Vector3.UP * 0.36, Vector3(0.16, 0.95, 0.16))
	else:
		_block("masonry", center + Vector3.UP * (tall * 0.5 - 0.18), Vector3(length + 0.05, tall + 0.36, 0.42), basis)
		_block("coping", center + Vector3.UP * tall, Vector3(length + 0.06, 0.14, 0.53), basis)


func _lighting(hush: bool, highland: bool) -> void:
	var air := Environment.new()
	_air = air
	var colour := Color("291f52") if hush else (Color("412e30") if highland else Color("18354b"))
	air.background_mode = Environment.BG_COLOR
	air.background_color = colour
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color("b9a2ea") if hush else (Color("b7bacd") if highland else Color("9fc2db"))
	air.ambient_light_energy = 0.54
	air.fog_enabled = true
	air.fog_light_color = colour
	air.fog_density = 0.020 if hush else 0.012
	var host := WorldEnvironment.new()
	host.environment = air
	add_child(host)
	var sun := DirectionalLight3D.new()
	_sun = sun
	sun.rotation_degrees = Vector3(-54, -24, 0)
	sun.light_energy = 0.63 if hush else 0.79
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 32.0
	sun.light_color = Color("94baff") if hush else (Color("ffdda4") if highland else Color("a7eeff"))
	add_child(sun)


func _build_basin(hush: bool, highland: bool) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	surface.set_color(Color("392a70") if hush else (Color("28505c") if highland else Color("267b80")))
	for point in [Vector3(-73, 0, -72), Vector3(78, 0, -72), Vector3(78, 0, 65),
		Vector3(-73, 0, -72), Vector3(78, 0, 65), Vector3(-73, 0, 65)]:
		surface.add_vertex(point)
	var water := ShaderMaterial.new()
	water.shader = WATER
	water.set_shader_parameter("glint", Color("c591ff") if hush else Color("88dddc"))
	_basin = _mesh(self, surface.commit(), water, Vector3(0, -0.72 if hush else -1.42, 0))
	_basin.name = "FloodWater"


func _exit_lamps(at: Vector3) -> void:
	for side in [-1, 1]:
		_lamp(at + Vector3(side * 2.1, 0, 0), AMBER)
	_block("bronze", at + Vector3.UP * 0.025, Vector3(4.0, 0.05, 0.25))


func _build_sea_gate() -> void:
	_exit_lamps(Vector3(0, 4, 16.8))
	_quayside()
	var stair_pitch := Basis(Vector3.RIGHT, -atan(0.30))
	for step in range(1, 10):
		var z := float(step)
		_block("coping", Vector3(0, 1.0 + z * 0.30 + 0.018, z), Vector3(5.58, 0.07, 0.17), stair_pitch)
	# The shutter closes in the brine alcove beside the low crossing.
	_block("masonry", Vector3(28.1, -0.85, -13.1), Vector3(6.7, 1.7, 1.82))
	for x in [25.2, 30.5]:
		_block("coping", Vector3(x, -0.2, -13.1), Vector3(1.48, 0.39, 2.11))
	_arch(Vector3(28.0, 0, -13.1), "bronze")
	_sea_shutter = Node3D.new()
	_sea_shutter.name = "TideShutter"
	_sea_shutter.position.x = 28.0
	_sea_shutter.position.z = -13.65
	add_child(_sea_shutter)
	var shutter := SurfaceTool.new()
	shutter.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bar in range(-5, 6):
		_box_in(shutter, Vector3(bar * 0.39, 1.33, 0), Vector3(0.30, 2.70, 0.26))
	for height: float in [0.30, 1.40, 2.50]:
		_box_in(shutter, Vector3(0, height, 0.19), Vector3(4.29, 0.18, 0.13))
	_mesh(_sea_shutter, shutter.commit(), _materials.iron)
	var door := StaticBody3D.new()
	door.collision_mask = 0
	_sea_shutter.add_child(door)
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.29, 2.7, 0.26)
	var slab := CollisionShape3D.new()
	slab.shape = shape
	slab.position.y = 1.35
	door.add_child(slab)
	_seal_glow = _disc(Vector3(28, 1.52, -13.74), 1.58, 1.52, "sea_light")
	_seal_glow.material_override = _detail.veil
	_indicator = _disc(Vector3(25.1, 1.14, -10.3), 0.17, 0.18, "lamps")
	_pedestal(Vector3(25.1, 0, -10.3), "mechanism")
	_pedestal(SPILLWAY_DESK, "register")
	_lamp(Vector3(-5.2, 4, 11.9), AMBER, true)
	_lamp(Vector3(8.4, 1, -7.5), AMBER, true)
	_lamp(Vector3(22.1, 0, -12.6), AQUA, true)
	_lamp(Vector3(12.8, 0, -33.7), AMBER, true)
	for point in [Vector3(25.7, 0, -21), Vector3(-7.3, 0, -30), Vector3(-9.8, 1, -12.8)]:
		_lamp(point, AMBER)
	for x in [-12.7, -0.1, 13.0, 28.7]:
		_block("masonry", Vector3(x, -0.25, -37.5), Vector3(2.2, 6.1, 1.8))
		_block("coping", Vector3(x, 2.91, -37.5), Vector3(2.54, 0.3, 2.05))
	for x in [-4, 0, 8, 12, 16]:
		_block("iron", Vector3(x, -1.16, -23.1), Vector3(0.22, 1.12, 4.8))
	_prop(FaneArt.BARREL, Vector3(-8.1, 1, -6.1), 0.65)
	_prop(FaneArt.CHEST, Vector3(26.9, 0, -29.0), 0.56)


func _build_headworks() -> void:
	_exit_lamps(Vector3(0, 2.4, 26.9))
	_millworks()
	_arch(Vector3(24, 2.4, -21.4), "bronze")
	_watch_lamps = Node3D.new()
	add_child(_watch_lamps)
	for side in [-1, 1]:
		Evidence.lantern(_watch_lamps, Vector3(24 + side * 2.46, 4.1, -20.56))
	_seal_glow = _disc(Vector3(24, 3.77, -21.46), 1.60, 1.70, "sea_light")
	_seal_glow.material_override = _detail.veil
	var gate := Vector3(-6.2, -1.58, -41.65)
	_arch(gate, "bronze")
	_sluice = Flood.new()
	_sluice.position = gate
	add_child(_sluice)
	for side in [-1, 1]:
		for step in 3:
			var base := gate + Vector3(side * (3.5 + step * 1.6), 0, 0)
			var height := 2.6 - step * 0.46
			_block("masonry", base + Vector3.UP * (height * 0.5), Vector3(1.6, height, 1.1))
			_block("coping", base + Vector3.UP * height, Vector3(1.65, 0.21, 1.36))
	_pedestal(Vector3(-6.2, -1, -38.7), "mechanism")
	_indicator = _disc(Vector3(-6.2, 0.2, -38.7), 0.23, 0.22, "lamps")
	_pedestal(Vector3(37, 2.4, -19.3), "register")
	var bolt := BoxMesh.new()
	bolt.size = Vector3(4.45, 0.30, 0.47)
	_arch_crossbar = _mesh(self, bolt, _materials.iron, Vector3(24, 3.32, -20.83))
	_watch_marker = _disc(Vector3(26.65, 3.17, -20.71), 0.23, 0.23, "lamps")
	_keeper = _iven(Vector3(39.6, 2.4, -18.9))
	_lamp(Vector3(2.45, 2.4, 17.4), AMBER, true)
	_lamp(Vector3(20.3, 2.4, -21.25), AQUA, true)
	_lamp(Vector3(-9.15, -1, -39.4), AMBER, true)
	_build_relief()
	# Identify the lower landing from either of the two ramps.
	_block("bronze", Vector3(-10.5, -0.98, -23.5), Vector3(7, 0.04, 0.62))
	for x in [-14.8, -6.2]: _lamp(Vector3(x, -1, -23.5), AMBER)
	for x in [5, 10, 16]:
		_lamp(Vector3(x, -1, -38.55), AMBER)
		_lamp(Vector3(x, -1, -34.45), AMBER)
	_lamp(Vector3(40.9, 2.4, -20.6), AMBER)
	for x in [-1, 1]:
		for z in [3.0, 9.5, 16.0]:
			_block("masonry", Vector3(x * 2.15, 0.42, z), Vector3(1.07, 3.75, 1.03))
	for z in [-6.0, -12.8, -23.6]:
		var y: float = 2.4 if z >= -6.0 else (-1.0 if z < -17.0 else -1.0 + (z + 17.0) * 0.34)
		_lamp(Vector3(-11.45, y, z), AMBER)
	_waterwheel(Vector3(-0.2, 0.3, -21.7))
	for x in [9.5, 13.4, 17.3]:
		_block("masonry", Vector3(x, 0.51, -29.4), Vector3(1.34, 4.65, 1.34))
	_block("coping", Vector3(13.4, 2.92, -29.4), Vector3(9.60, 0.45, 1.8))


func _build_hush() -> void:
	_drowned_quay()
	_keeper = _iven(Vector3(23.3, 0, -28.4))
	_keeper.visible = false
	_watch_marker = _disc(Vector3(2.42, 0.99, 19.61), 0.20, 0.20, "lamps")
	_block("masonry", Vector3(22.8, 0.77, -32.4), Vector3(7.7, 1.54, 0.74))
	_block("coping", Vector3(22.8, 1.53, -32.4), Vector3(7.9, 0.16, 0.97))
	for side in [-1, 1]:
		_block("masonry", Vector3(22.8 + side * 4.0, 0.61, -31.4), Vector3(0.72, 1.22, 2.67))
	_block("wood", Vector3(21.3, 0.18, -30.95), Vector3(2.15, 0.40, 0.96))
	_prop(FaneArt.BARREL, Vector3(25.9, 0, -30.7), 0.42)
	_lamp(Vector3(-3.2, 0, 19.5), AQUA, true)
	_lamp(Vector3(-22.2, 0, -10.5), AQUA, true)
	_lamp(Vector3(25.7, 0, -29.7), AQUA, true)
	for point in [Vector3(-11.0, 0, 12.45), Vector3(-18.6, 0, 8.0), Vector3(-24.6, 0, 0.3),
		Vector3(-9.35, 0, -16.3), Vector3(-11.9, 0, -24.4), Vector3(-9.2, 0, -30.4),
		Vector3(2.0, 0, -28.4), Vector3(12.9, 0, -30.55), Vector3(21.3, 0, -19.8),
		Vector3(24.1, 0, -9.8), Vector3(14.9, 0, -5.3), Vector3(17.6, 0, 9.8)]:
		_lamp(point, AQUA)
	for point in [Vector3(-26.7, -0.38, -7), Vector3(-24, -0.58, 8.4), Vector3(-16.4, -0.58, -18.6),
		Vector3(-4.4, -0.68, -22.7), Vector3(4.1, -0.60, -35), Vector3(16, -0.49, -37.8),
		Vector3(32, -0.50, -22.4), Vector3(11, -0.53, -14.2), Vector3(8.6, -0.59, -3.2)]:
		var tree := _prop(BARE_TREE, point, 0.82 + fposmod(point.x, 3.0) * 0.18)
		tree.reparent(_basin)
		tree.position.y = -0.12
	for x in [-21.2, -17.9, -14.5]:
		_block("masonry", Vector3(x, 0.86, -11.7), Vector3(0.82, 2.35, 1.2))
		_block("coping", Vector3(x, 1.99, -11.7), Vector3(1.12, 0.20, 1.48))
	# A row of arches frames the longer west route. The paired lamps
	# on both sides of the pool lead to the same watch platform.
	for z in [-14.5, -19.0, -23.5]:
		# Broken transverse spans leave an open slot over the player.
		_arch(Vector3(-22, 0, z), "bronze", true)
	for x in [-22, -11]:
		for side in [-1, 1]:
			var edge: float = x + side * (2.50 if x == -22 else 1.70)
			_lamp(Vector3(edge, 0, -13.45), AQUA)
			_lamp(Vector3(edge, 0, -24.55), AQUA)
	for end in [Vector3(-6.6, 0, -28.3), Vector3(19, 0, -6)]:
		_block("bronze", end + Vector3.UP * 0.017, Vector3(0.64, 0.034, 5.6))
		for side in [-1, 1]:
			_lamp(end + Vector3(0, 0, side * 2.7), AMBER)
	_waterwheel(Vector3(-5.5, -0.8, -17.5))
	_build_reflector()
	_build_refuge_lock()


func _build_relief() -> void:
	var pedestal := Vector3(-13.65, -1, -23.45)
	_block("masonry", pedestal + Vector3.UP * 0.65, Vector3(1.42, 1.30, 0.82))
	_block("bronze", pedestal + Vector3.UP * 1.35, Vector3(1.54, 0.16, 0.97))
	_relief_gauge = _disc(pedestal + Vector3(0.53, 1.12, 0.44), 0.19, 0.22, "lamps")
	_relief_valve = Node3D.new()
	_relief_valve.name = "ReliefValve"
	_relief_valve.position = pedestal + Vector3(-0.19, 1.08, 0.49)
	add_child(_relief_valve)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.24
	ring.outer_radius = 0.31
	ring.rings = 12
	ring.ring_segments = 8
	var frame := _mesh(_relief_valve, ring, _materials.bronze)
	frame.rotation.x = PI * 0.5
	var spokes := SurfaceTool.new()
	spokes.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in 3:
		_box_in(spokes, Vector3.ZERO, Vector3(0.08, 0.57, 0.075), Basis(Vector3.BACK, index * PI / 3.0))
	_mesh(_relief_valve, spokes.commit(), _materials.iron)
	_lamp(pedestal + Vector3(-0.34, 0, -1.42), AMBER)


func _build_reflector() -> void:
	var pedestal := Vector3(-19.1, 0, -7.65)
	_block("masonry", pedestal + Vector3.UP * 0.51, Vector3(0.88, 1.03, 0.66))
	_block("coping", pedestal + Vector3.UP * 1.06, Vector3(1.01, 0.18, 0.82))
	_reflector = _disc(pedestal + Vector3.UP * 1.43, 0.41, 0.48, "bronze")
	_reflector_signal = Node3D.new()
	_reflector_signal.name = "LitSurveyRoute"
	add_child(_reflector_signal)
	var beacon := CylinderMesh.new()
	beacon.top_radius = 0.10
	beacon.bottom_radius = 0.16
	beacon.height = 0.22
	for at: Vector3 in [Vector3(-10.4, 0.68, -14.1), Vector3(-11.8, 0.68, -19.3),
		Vector3(-10.5, 0.68, -24.1), Vector3(2.1, 0.68, -28.1),
		Vector3(13.1, 0.68, -30.1), Vector3(22.7, 0.68, -30.4)]:
		_mesh(_reflector_signal, beacon, _materials.sea_light, at)
	_ferry_lock = StaticBody3D.new()
	_ferry_lock.name = "FerryLock"
	_ferry_lock.collision_mask = 0
	add_child(_ferry_lock)
	var gate := SurfaceTool.new()
	gate.begin(Mesh.PRIMITIVE_TRIANGLES)
	for post in 9:
		_box_in(gate, Vector3(13.18 + post * 0.58, 0.72, 14.14), Vector3(0.10, 1.43, 0.14))
	for rise in [0.2, 1.24]:
		_box_in(gate, Vector3(15.5, rise, 14.14), Vector3(5.04, 0.10, 0.17))
	_mesh(_ferry_lock, gate.commit(), _materials.iron)
	var collision := BoxShape3D.new()
	collision.size = Vector3(5.14, 2.1, 0.3)
	_ferry_lock_shape = CollisionShape3D.new()
	_ferry_lock_shape.shape = collision
	_ferry_lock_shape.position = Vector3(15.5, 0.95, 14.14)
	_ferry_lock.add_child(_ferry_lock_shape)


func _build_refuge_lock() -> void:
	_refuge_lock = StaticBody3D.new()
	_refuge_lock.name = "RefugeLock"
	_refuge_lock.collision_mask = 0
	_refuge_lock.position = Vector3(3.08, 0, -28.5)
	add_child(_refuge_lock)
	var lattice := SurfaceTool.new()
	lattice.begin(Mesh.PRIMITIVE_TRIANGLES)
	for upright in range(-4, 5):
		_box_in(lattice, Vector3(0, 0.94, upright * 0.57), Vector3(0.19, 1.94, 0.15))
	for rise in [0.27, 1.62]:
		_box_in(lattice, Vector3(0, rise, 0), Vector3(0.24, 0.13, 5.19))
	_mesh(_refuge_lock, lattice.commit(), _materials.iron)
	var opening := BoxShape3D.new()
	opening.size = Vector3(0.26, 2.26, 5.14)
	_refuge_lock_shape = CollisionShape3D.new()
	_refuge_lock_shape.shape = opening
	_refuge_lock_shape.position.y = 1.0
	_refuge_lock.add_child(_refuge_lock_shape)
	_walk_lights = Node3D.new()
	add_child(_walk_lights)
	var ferry := _mesh(_walk_lights, _box_mesh, _materials.lamps, Vector3(15.5, 0.025, 14.14))
	ferry.scale = Vector3(4.8, 0.05, 0.23)
	var refuge := _mesh(_walk_lights, _box_mesh, _materials.lamps, Vector3(3.08, 0.025, -28.5))
	refuge.scale = Vector3(0.23, 0.05, 4.8)


func _set_reflector(lit: bool) -> void:
	_reflector.rotation.y = -1.05 if lit else 0.1
	_reflector.material_override = _materials.sea_light if lit else _materials.bronze
	_reflector_signal.visible = lit


func _set_hush_paths(opened: bool) -> void:
	_walk_lights.visible = opened
	_ferry_lock.position.y = -2.25 if opened else 0.0
	_ferry_lock_shape.set_deferred("disabled", opened)
	_refuge_lock.position.y = -2.45 if opened else 0.0
	_refuge_lock_shape.set_deferred("disabled", opened)
	_set_hush_link("ferry_run", "east_link", opened)
	_set_hush_link("watch_platform", "reed_walk", opened)


func _set_hush_link(first: String, second: String, opened: bool) -> void:
	var names := HEADWORKS_HUSH.keys()
	var from := names.find(first)
	var to := names.find(second)
	if _route.are_points_connected(from, to) == opened: return
	if opened:
		_route.connect_points(from, to)
	else:
		_route.disconnect_points(from, to)


func _pedestal(at: Vector3, prop: String) -> void:
	_block("masonry", at + Vector3.UP * 0.48, Vector3(1.24, 0.96, 0.82))
	_block("coping", at + Vector3.UP * 0.99, Vector3(1.43, 0.13, 1.02))
	Evidence.build(self, at + Vector3.UP * 1.09, prop)


func _arch(at: Vector3, accent: String, broken := false) -> void:
	for offset in [-2.46, 2.46]:
		_block("masonry", at + Vector3(offset, 1.61, 0), Vector3(0.84, 3.22, 1.13))
		_block("coping", at + Vector3(offset, 0.14, 0), Vector3(1.22, 0.28, 1.41))
		_block(accent, at + Vector3(offset, 2.42, 0), Vector3(1.0, 0.16, 1.32))
	for index in range(1, 8):
		if broken and index in [2, 3, 4, 5, 6]: continue
		var angle := PI * index / 8.0
		var position := at + Vector3(cos(angle) * 2.52, 2.82 + sin(angle) * 1.06, 0)
		_block("masonry", position, Vector3(0.84, 0.78, 1.14))
		_block(accent, position + Vector3.UP * 0.31, Vector3(0.87, 0.23, 1.20))


func _waterwheel(at: Vector3) -> void:
	_wheel = Node3D.new()
	_wheel.name = "Millwheel"
	_wheel.position = at
	add_child(_wheel)
	var wheel := SurfaceTool.new()
	wheel.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paddles := SurfaceTool.new()
	paddles.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in 16:
		var spin := Basis(Vector3.BACK, TAU * index / 16)
		for side in [-0.56, 0.56]:
			_box_in(wheel, spin.x * 2.55 + Vector3.BACK * side, Vector3(0.24, 1.08, 0.24), spin)
			if index % 2 == 0:
				_box_in(wheel, spin.x * 1.33 + Vector3.BACK * side, Vector3(2.37, 0.19, 0.19), spin)
		_box_in(paddles, spin.x * 2.61, Vector3(0.68, 0.12, 1.34), spin)
	_mesh(_wheel, wheel.commit(), _materials.wood)
	_mesh(_wheel, paddles.commit(), _materials.bronze)
	_block("iron", at, Vector3(0.55, 0.55, 2.95))
	for side in [-1, 1]:
		var bearing := at + Vector3(0, -1.37, side * 1.32)
		_block("masonry", bearing, Vector3(0.79, 2.74, 0.77))
		_block("iron", bearing + Vector3.UP * 1.39, Vector3(0.63, 0.23, 0.72))


func _disc(at: Vector3, width: float, height: float, id: String) -> MeshInstance3D:
	var oval := SurfaceTool.new()
	oval.begin(Mesh.PRIMITIVE_TRIANGLES)
	oval.set_normal(Vector3.BACK)
	for index in 22:
		oval.set_uv(Vector2(0.5, 0.5))
		oval.add_vertex(Vector3.ZERO)
		for edge in [index + 1, index]:
			var direction := Vector2.from_angle(TAU * float(edge) / 22.0)
			oval.set_uv(Vector2(0.5, 0.5) + direction * 0.5)
			var ring := direction * Vector2(width, height)
			oval.add_vertex(Vector3(ring.x, ring.y, 0))
	return _mesh(self, oval.commit(), _materials[id], at)


func _lamp(at: Vector3, colour: Color, soft_light: bool = false) -> void:
	_detail.lamp(at, Detail.FLAME if colour == AMBER else Detail.MOON, false)
	if soft_light:
		var light := OmniLight3D.new()
		light.position = at + Vector3.UP * 1.26
		light.light_color = colour
		light.light_energy = 1.55
		light.omni_range = 6.9
		add_child(light)


func _iven(at: Vector3) -> Node3D:
	var keeper := _prop(IVEN, at, 0.78)
	keeper.name = "Iven"
	keeper.rotation.y = -0.22
	SkinnedModel.batch(keeper)
	var library := AnimationLibrary.new()
	_add_keeper_clip(library, IDLE, "Idle_A", "idle")
	if space_id == "headworks_hush": _add_keeper_clip(library, WALK, "Walking_A", "walk")
	if library.has_animation("idle"):
		_keeper_animator = AnimationPlayer.new()
		keeper.add_child(_keeper_animator)
		_keeper_animator.add_animation_library("", library)
		_keeper_animator.play("idle")
	return keeper


func _add_keeper_clip(library: AnimationLibrary, source: PackedScene, clip: String, alias: String) -> void:
	var rig := source.instantiate()
	var animator := rig.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animator != null and animator.has_animation(clip):
		var motion := animator.get_animation(clip).duplicate(true) as Animation
		for track in range(motion.get_track_count() - 1, -1, -1):
			if not str(motion.track_get_path(track)).begins_with("Rig_Medium/Skeleton3D:"):
				motion.remove_track(track)
		motion.loop_mode = Animation.LOOP_LINEAR
		library.add_animation(alias, motion)
	rig.free()


func _prop(scene: PackedScene, at: Vector3, ratio: float) -> Node3D:
	var prop := scene.instantiate() as Node3D
	prop.position = at
	prop.scale = Vector3.ONE * ratio
	add_child(prop)
	return prop


func _stone(colour: Color, texture: Texture2D = null, repeat: float = 1.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.9
	if texture != null:
		material.albedo_texture = texture
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3.ONE * repeat
	return material


func _batch(id: String) -> SurfaceTool:
	if not _batches.has(id):
		var mesh := SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batches[id] = mesh
	return _batches[id]


func _block(id: String, at: Vector3, size: Vector3, pose := Basis.IDENTITY) -> void:
	_box_in(_batch(id), at, size, pose)


func _box_in(tool: SurfaceTool, at: Vector3, size: Vector3, pose := Basis.IDENTITY) -> void:
	tool.append_from(_box_mesh, 0, Transform3D(pose * Basis.from_scale(size), at))


func _mesh(parent: Node3D, source: Mesh, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.mesh = source
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.position = at
	parent.add_child(visual)
	return visual


func _shape(shape: Shape3D, pose: Transform3D) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = pose
	_solid.add_child(collision)


func _quayside() -> void:
	# The stair is a high quay looking over the chains and cargo cranes.
	for side in [-1, 1]:
		for z in [2.5, 8.4, 14.5]:
			var x: float = 7.8 * side
			var h: float = 1.7 + z * 0.22
			_block("masonry", Vector3(x, h * 0.5 - 1, z), Vector3(2.28, h + 2, 2.4))
			_block("coping", Vector3(x, h, z), Vector3(2.64, 0.24, 2.76))
			_detail.piece("drum", Vector3(x, h + 0.43, z), Vector3(1.2, 0.68, 1.2), Detail.INK)
			_detail.piece("drum", Vector3(x, h + 0.77, z), Vector3(1.58, 0.18, 1.58), Detail.COPPER)
		_lamp(Vector3(side * 2.60, 1, -0.5), AQUA)
	var mooring := _prop(ANCHOR, Vector3(4.15, 4.04, 13.6), 2.95)
	mooring.rotation.y = -0.69
	for part: MeshInstance3D in mooring.find_children("*", "MeshInstance3D", true, false):
		part.material_override = _materials.iron
	_prop(ROPE, Vector3(4.30, 4.02, 15.7), 1.65)
	_prop(ROPE, Vector3(-8.3, 1.02, -4.5), 1.62)
	_prop(BREAKWATER, Vector3(12.6, -0.10, -12.7), 1.5).rotation.y = 0.32
	_prop(BREAKWATER, Vector3(29.8, -0.17, -21.3), 1.65).rotation.y = 2.85
	for point: Vector3 in [Vector3(3.4, 1, -9.55), Vector3(7.6, 1, -9.55),
		Vector3(4, 0, -19.4), Vector3(19.9, 0, -16.5), Vector3(19.9, 0, -19.5)]:
		_lamp(point, AQUA)
	for x in [6, 11, 16]:
		for z in [-20.25, -15.75]:
			_detail.piece("drum", Vector3(x, -0.78, z), Vector3(0.49, 3.24, 0.49), Detail.INK)
			_detail.piece("drum", Vector3(x, 0.73, z), Vector3(0.57, 0.16, 0.57), Detail.BONE)
	# Blue harbour pennants, a timber jib and suspended hooks over open water.
	for foot: Vector3 in [Vector3(-2, -1.7, -12.8), Vector3(17, -1.7, -23.8), Vector3(26.9, -1.7, -36.8)]:
		_block("wood", foot + Vector3.UP * 3.0, Vector3(0.46, 6, 0.46))
		_block("wood", foot + Vector3(-1.43, 5.50, 0), Vector3(4.4, 0.28, 0.34))
		_block("wood", foot + Vector3(-1.1, 4.39, 0), Vector3(0.24, 3.2, 0.28), Basis(Vector3.BACK, PI / 4))
		_block("iron", foot + Vector3(-3.26, 4.16, 0), Vector3(0.09, 2.75, 0.09))
		_detail.piece("ring", foot + Vector3(-3.26, 2.57, 0), Vector3.ONE * 0.65, Detail.GOLD, Basis(Vector3.RIGHT, PI / 2))
		_detail.piece("box", foot + Vector3(0.57, 4.67, 0), Vector3(0.74, 1.48, 0.05), Color("167695"))
		for y in [4.1, 4.31]:
			_detail.piece("box", foot + Vector3(0.57, y, 0.04), Vector3(0.74, 0.08, 0.05), Detail.BONE)


func _millworks() -> void:
	_detail.rose(Vector3(0, 2.4, 22.8), 2.75, Detail.COPPER)
	# The high gallery carries paired copper water mains. Bands repeat at
	# each support so the turn towards the sluice reads from the bridge.
	for side in [-1, 1]:
		for z in [2, 9, 16]:
			var foot := Vector3(side * 4.1, 2.4, z)
			_block("masonry", foot - Vector3.UP * 2.2, Vector3(1.6, 5.6, 1.68))
			_block("coping", foot + Vector3.UP * 0.55, Vector3(1.82, 0.3, 1.86))
			_lamp(foot + Vector3.UP * 0.71, AMBER)
		for z in [5.5, 12.5]:
			var pipe := Vector3(side * 4.1, 2.4, z)
			_detail.piece("drum", pipe, Vector3(1.2, 6.1, 1.2), Detail.COPPER, Basis(Vector3.RIGHT, PI / 2))
			for shift in [-2.5, 0, 2.5]:
				_detail.piece("drum", pipe + Vector3.BACK * shift, Vector3(1.37, 0.21, 1.37), Detail.GOLD, Basis(Vector3.RIGHT, PI / 2))
	for point: Vector3 in [Vector3(5.35, 2.4, -7.5), Vector3(9.65, 2.4, -7.5),
		Vector3(4.55, 2.4, -18.5), Vector3(4.55, 2.4, -22.5), Vector3(16.9, 2.4, -18.6),
		Vector3(12.6, 2.4, 0.35), Vector3(18.35, 2.4, -8.3)]:
		_lamp(point, AMBER)
	for x in [12.1, 15.6]:
		_block("masonry", Vector3(x, 0, -15.4), Vector3(1.7, 7.3, 1.8))
		_block("coping", Vector3(x, 3.65, -15.4), Vector3(2, 0.27, 2.1))
		_detail.piece("ring", Vector3(x, 3.32, -14.42), Vector3.ONE * 1.21, Detail.GOLD, Basis(Vector3.RIGHT, PI / 2))
	_detail.rose(Vector3(24, 2.4, -16.4), 2.63, Detail.GOLD)


func _drowned_quay() -> void:
	# Leave the middle open at the return point. The bright sill and two
	# broken pilasters stay below the camera's view of the arrival.
	for side in [-1, 1]:
		var pier := Vector3(2.5 * side, 0, 20.25)
		_block("masonry", pier + Vector3.UP * 0.7, Vector3(1.1, 1.4, 1.1))
		_block("coping", pier + Vector3.UP * 1.4, Vector3(1.3, 0.20, 1.3))
		_lamp(pier + Vector3.UP * 1.5, AQUA)
	_block("sea_light", Vector3(0, 0.035, 20.25), Vector3(4, 0.06, 0.26))
	_detail.rose(Vector3(0, 0, 16.25), 2.6, Detail.JADE)
	# The flooded court drains on a return visit. Keep growth on its surface.
	_marsh = Detail.new(_basin)
	for p: Vector2 in [Vector2(-8, 10), Vector2(-12, 7.6), Vector2(-21, 10.3),
		Vector2(-29.5, 5), Vector2(-16, -17), Vector2(-7, -10), Vector2(2, 10), Vector2(9, 12),
		Vector2(5, -23), Vector2(11, -33.7), Vector2(17, -16), Vector2(11, 1)]:
		_marsh.marsh(Vector3(p.x, 0.03, p.y), true)
	_marsh.finish(motion)
	for x in [-26.5, -23.3, -20.1, -16.9]:
		var pillar := Vector3(x, 0, 7.4)
		_block("masonry", pillar, Vector3(1.24, 2.1, 1.4))
		_block("coping", pillar + Vector3.UP, Vector3(1.52, 0.18, 1.69))
		_lamp(pillar + Vector3.UP * 1.1, AQUA)
	# The signal deck is the broken half of a huge celestial dial.
	var pivot := Vector3(-6.6, 0, -34.4)
	for radius in [4.3, 6.0]:
		_detail.piece("ring", pivot, Vector3(radius * 2, 1, radius * 2),
			Detail.JADE, Basis(Vector3.RIGHT, PI / 2))
	for i in 9:
		var turn := Basis(Vector3.BACK, PI * i / 8)
		var point := pivot + turn.x * 5.14
		_detail.piece("box", point, Vector3(1.48, 0.19, 0.27), Detail.BONE, turn)
		_detail.piece("glass", point + Vector3.BACK * 0.2, Vector3.ONE * 0.54, Detail.MOON)
		_detail.glow(point + Vector3.BACK * 0.3, 2.8, Color(Detail.MOON, 0.44))
	for side in [-1, 1]:
		_block("masonry", pivot + Vector3(side * 5.15, -0.42, 0), Vector3(2.4, 3.1, 2.6))
		_lamp(pivot + Vector3(side * 5.15, 1.14, 0), AQUA)
