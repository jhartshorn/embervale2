extends RefCounted

const Generator = preload("res://src/world/generator.gd")
const SupplyChest = preload("res://src/world/campaign_supplies.gd")
const EvidenceProps = preload("res://src/world/evidence_props.gd")
const Rock = preload("res://assets/scenery/fane/stone_wall.png")
const Wood = preload("res://assets/scenery/ground/stylized_wood_planks_002.png")
const Dirt = preload("res://assets/scenery/ground/cozy_forest_floor.png")

const ENTRY_POSE := Vector3(0, 0.15, 3)
const ENTRY_YAW := 0.0
const CELL := 12.0
const OPENING := 3.6
const WALL_WIDTH := 0.66
const WALL_HEIGHT := 1.70
const GATE_HEIGHT := 2.55
const ROCK_COLOUR := Color("767679")
const FLOOR_COLOUR := Color("917a65")
const WOOD_COLOUR := Color("977055")
const IRON := Color("465063")
const BRASS := Color("bf915f")
const PALE := Color("bfd5d1")

const ROOM_SIZES := {
	"entry": Vector2(10, 11), "junction": Vector2(10, 9.2),
	"pump_a": Vector2(9.4, 9.2), "pump_b": Vector2(9.4, 9.2),
	"flooded": Vector2(11, 10), "terminal": Vector2(10, 8.9),
	"return": Vector2(6.8, 7.0), "return_bend": Vector2(6.8, 7.0),
}

# Columns hold the junction, both pump chambers, the drowned chamber, the
# terminal and the nearest return room. The latter two plans add a bend or
# branch off a pump chamber, so they differ in more than corridor length.
const RECIPES := {
	"crosscut": [
		Vector2i(0, -1), Vector2i(-1, -1), Vector2i(0, -2), Vector2i(2, -1),
		Vector2i(2, 0), Vector2i(1, 0),
	],
	"lower_drift": [
		Vector2i(0, -2), Vector2i(-2, -2), Vector2i(0, -3), Vector2i(2, -2),
		Vector2i(2, 0), Vector2i(1, 0),
	],
	"dogleg": [
		Vector2i(0, -2), Vector2i(-1, -2), Vector2i(0, -3), Vector2i(3, -2),
		Vector2i(3, -1), Vector2i(3, 0),
	],
	"split_level": [
		Vector2i(0, -2), Vector2i(-1, -2), Vector2i(-1, -3), Vector2i(2, -2),
		Vector2i(2, 1), Vector2i(1, 0), Vector2i(1, 1),
	],
}
const LAYOUT_COUNT := 4

static var materials: Dictionary = {}
static var wet_material: ShaderMaterial
static var rock_mesh: ArrayMesh
static var track_tie: BoxMesh


static func layout(layout_seed: String) -> Dictionary:
	var draw := Generator.draw(layout_seed, "abandoned-mine-interior-v1", "plan")
	var recipe_id: String = RECIPES.keys()[draw % LAYOUT_COUNT]
	var handedness := Vector2i(1 if (draw & 0x10000) else -1, 1)
	var stations: Array = RECIPES[recipe_id]
	var room_names := ["junction", "pump_a", "pump_b", "flooded", "terminal", "return", "return_bend"]
	var rooms := {"entry": {"center": Vector3.ZERO, "size": ROOM_SIZES.entry}}
	for index in stations.size():
		var cell: Vector2i = stations[index] * handedness
		var id: String = room_names[index]
		rooms[id] = {"center": Vector3(cell.x, 0, cell.y) * CELL, "size": ROOM_SIZES[id]}
	var route := ["entry", "junction", "flooded", "terminal"]
	var pump_a := ["junction", "pump_a"]
	var pump_b := ["junction", "pump_a", "pump_b"] if recipe_id == "split_level" else ["junction", "pump_b"]
	var return_path := ["terminal", "return", "entry"]
	if rooms.has("return_bend"): return_path.insert(1, "return_bend")
	var links := []
	for path in [route, pump_a, pump_b.slice(1) if recipe_id == "split_level" else pump_b, return_path]:
		for index in range(1, path.size()):
			links.append([path[index - 1], path[index]])

	var flood_direction := _direction(rooms.junction.center, rooms.flooded.center)
	var return_direction := _direction(rooms.entry.center, rooms["return"].center)
	var side := float(handedness.x)
	var terminal: Vector3 = rooms.terminal.center
	var targets := {
		"ascend": _socket("entry", Vector3(0, 1.12, 4.86), Vector3(0, 0, 2.35)),
		"cache": _socket("terminal", terminal + Vector3(-side * 2.58, 1.0, -2.18),
			terminal + Vector3(-side * 2.58, 0, -0.22)),
		"complete": _socket("terminal", terminal + Vector3(side * 2.6, 1.12, -2.27),
			terminal + Vector3(side * 2.6, 0, -0.24)),
	}
	var sumps := {}
	for id: String in ["pump_a", "pump_b"]:
		var pump_side := side if id == "pump_a" else -side
		var centre: Vector3 = rooms[id].center
		targets[id] = _socket(id, centre + Vector3(-pump_side * 2.42, 1.12, -2.26),
			centre + Vector3(-pump_side * 2.42, 0, -0.32))
		var pit_size := Vector2(2.78, 2.72)
		var pit_centre := Vector2(centre.x + pump_side * 2.44, centre.z - 2.43)
		sumps[id] = Rect2(pit_centre - pit_size * 0.5, pit_size)
	return {
		"recipe_id": recipe_id, "rooms": rooms, "links": links, "targets": targets, "sumps": sumps,
		"route": _centres(rooms, route),
		"pump_paths": {"a": _centres(rooms, pump_a), "b": _centres(rooms, pump_b)},
		"return_path": _centres(rooms, return_path),
		"shortcut_threshold": _edge(rooms.terminal, _direction(rooms.terminal.center, rooms[return_path[1]].center)),
		"gates": {
			"flood": _edge(rooms.flooded, -flood_direction) + Vector3.UP * GATE_HEIGHT * 0.5,
			"return": _edge(rooms.entry, return_direction) + Vector3.UP * GATE_HEIGHT * 0.5,
		},
		"gate_directions": {"flood": flood_direction, "return": return_direction},
	}


static func build(world: Node3D, layout_seed: String, state: Dictionary, site_name: String,
		shift_kit: bool = false) -> Node3D:
	var plan := layout(layout_seed)
	var root := Node3D.new()
	root.name = "AbandonedMineInterior"
	for id: String in plan.rooms:
		_room(root, id, plan)
	for link: Array in plan.links:
		_corridor(root, plan.rooms[link[0]], plan.rooms[link[1]])
	_build_hoist(root)
	_target(root, plan.targets.ascend.position, "ascend", "Climb out of " + site_name, 1.17)

	var flood: Vector3 = plan.gates.flood
	var return_gate: Vector3 = plan.gates["return"]
	var flood_direction: Vector3 = plan.gate_directions.flood
	var return_direction: Vector3 = plan.gate_directions["return"]
	_gate(root, "FloodGate", flood, flood_direction)
	_gate(root, "ReturnGate", return_gate, return_direction)
	_sign(root, "FloodSign", flood - flood_direction * 0.22 + Vector3.UP * 1.45, "", 23)
	_sign(root, "ReturnSign", return_gate + Vector3.UP * 1.53, "", 23)
	_sign(root, "ShortcutSign", plan.shortcut_threshold + Vector3.UP * 2.65, "SERVICE GALLERY", 24)
	_light(root, flood - flood_direction * 2.15 + Vector3.UP * 0.86, Color("b1d3d6"), 1.05, 9.0)

	var flooded: Dictionary = plan.rooms.flooded
	var wet_size: Vector2 = flooded.size - Vector2.ONE * 0.33
	var basin := _water(root, "FloodWater", flooded.center + Vector3.UP * 0.45, wet_size)
	var flooded_centre: Vector3 = flooded.center
	_track(root, flooded_centre, _direction(flooded_centre, plan.rooms.terminal.center), flooded.size.y - 1.15)
	_flood_gauge(root, flooded)
	_flood_debris(root, flooded_centre)
	_light(root, flooded_centre + Vector3(1.7, 2.4, -1.4), Color("88c7c9"), 0.85, 8.5)
	_warning_posts(root, flood, flood_direction)
	root.set_meta("flood_water", basin)
	for id: String in ["pump_a", "pump_b"]:
		_build_pump(root, id, plan.targets[id].position, plan.sumps[id])

	_build_terminal(root, plan)
	if shift_kit: _build_shift_kit(root, plan.targets.complete.position)
	refresh(root, state)
	world.add_child(root)
	return root


static func refresh(root: Node3D, state: Dictionary) -> void:
	var pump_a: bool = state.get("pump_a", false)
	var pump_b: bool = state.get("pump_b", false)
	var drained := pump_a and pump_b
	_set_gate(root.get_node("FloodGate"), drained)
	var water: MeshInstance3D = root.get_meta("flood_water")
	water.position.y = 0.15 if pump_a or pump_b else 0.49
	water.visible = not drained
	var notice: Label3D = root.get_node("FloodSign")
	notice.text = "LOWER WORKINGS · DRAINED" if drained else (
		"LOW WATER · ONE PUMP LEFT" if pump_a or pump_b else "FLOODED · START BOTH PUMPS")
	notice.modulate = PALE if drained else Color("f3c395")
	_refresh_pump(root.get_node("PumpA"), pump_a)
	_refresh_pump(root.get_node("PumpB"), pump_b)

	var open_return: bool = drained and state.get("shortcut_open", false)
	_set_gate(root.get_node("ReturnGate"), open_return)
	var return_sign: Label3D = root.get_node("ReturnSign")
	return_sign.text = "SERVICE GALLERY" if open_return else "SERVICE GALLERY · BARRED"
	root.get_node("ShortcutSign").visible = open_return
	root.get_node("CompleteTarget").collision_layer = 0 if open_return else 8
	var shift_kit := root.get_node_or_null("AlderbrookShiftKit") as Node3D
	if shift_kit != null: shift_kit.visible = not open_return
	var cache: Node3D = root.get_node("MineCache")
	cache.set_opened(state.get("cache_taken", false))
	if is_instance_valid(cache.target):
		cache.target.collision_layer = 0 if cache.opened else 8
	root.get_node("CacheSign").text = "EMPTY PAY CHEST" if cache.opened else "PAY CHEST"


static func _socket(room: String, position: Vector3, approach: Vector3) -> Dictionary:
	var delta := position - approach
	return {"room": room, "position": position, "approach": approach, "yaw": atan2(-delta.x, -delta.z)}


static func _centres(rooms: Dictionary, path: Array) -> Array:
	return path.map(func(id: String) -> Vector3: return rooms[id].center)


static func _direction(from: Vector3, to: Vector3) -> Vector3:
	return (to - from).normalized()


static func _edge(room: Dictionary, direction: Vector3) -> Vector3:
	var center: Vector3 = room.center
	var size: Vector2 = room.size
	return center + direction * (size.x if direction.x != 0.0 else size.y) * 0.5


static func _room(parent: Node3D, id: String, plan: Dictionary) -> void:
	var room: Dictionary = plan.rooms[id]
	var centre: Vector3 = room.center
	var size: Vector2 = room.size
	var boundary := Rect2(Vector2(centre.x, centre.z) - size * 0.5, size)
	if plan.sumps.has(id):
		_floor_around_sump(parent, boundary, plan.sumps[id])
	else:
		_floor(parent, boundary)
	var doors: Array[Vector3] = []
	for link: Array in plan.links:
		if id in link:
			var neighbour: Dictionary = plan.rooms[link[1] if link[0] == id else link[0]]
			doors.append(_direction(centre, neighbour.center))
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var edge := _edge(room, side)
		var span := size.y + WALL_WIDTH if side.x != 0 else size.x + WALL_WIDTH
		var run := Vector3.BACK if side.x != 0 else Vector3.RIGHT
		var hoist_cutaway := id == "entry" and side == Vector3.BACK
		if side in doors or hoist_cutaway:
			var wing := (span - OPENING) * 0.5
			for sign_value: float in [-1.0, 1.0]:
				_wall(parent, edge + run * sign_value * (OPENING + wing) * 0.5, run, wing)
			if hoist_cutaway:
				_solid(parent, edge + Vector3.UP * WALL_HEIGHT * 0.5, Vector3(OPENING, WALL_HEIGHT, WALL_WIDTH))
		else:
			_wall(parent, edge, run, span)
	if id in ["junction", "return", "return_bend"]:
		_lamp(parent, centre + Vector3(2.29, 0, 2.16), Color("fac88e"), 0.86)
	if id == "junction":
		_deck(parent, centre + Vector3(-2.62, 0.045, -2.32), Vector2(1.45, 1.35))
		_box(parent, centre + Vector3(-2.6, 0.33, -2.38), Vector3(0.94, 0.61, 0.9), WOOD_COLOUR.darkened(0.22), Wood)


static func _corridor(parent: Node3D, a: Dictionary, b: Dictionary) -> void:
	var axis := _direction(a.center, b.center)
	var first := _edge(a, axis)
	var last := _edge(b, -axis)
	var distance := first.distance_to(last)
	var centre := (first + last) * 0.5
	var span := OPENING + WALL_WIDTH
	var size := Vector2(distance, span) if axis.x != 0 else Vector2(span, distance)
	_floor(parent, Rect2(Vector2(centre.x, centre.z) - size * 0.5, size))
	var across := Vector3.FORWARD if axis.x != 0 else Vector3.RIGHT
	for side: float in [-1.0, 1.0]:
		_wall(parent, centre + across * side * span * 0.5, axis, distance)
	_track(parent, centre, axis, distance)
	var count := maxi(1, floori(distance / 6.0))
	for index in count:
		var along := (float(index) + 0.5) / count - 0.5
		_support(parent, centre + axis * along * distance, axis)
	if distance > 12.0:
		_lamp(parent, centre + across * 1.45, Color("f1b676"), 0.88)


static func _floor_around_sump(parent: Node3D, floor_rect: Rect2, sump: Rect2) -> void:
	var begin := floor_rect.position
	var end := floor_rect.end
	_floor(parent, Rect2(begin, Vector2(sump.position.x - begin.x, floor_rect.size.y)))
	_floor(parent, Rect2(Vector2(sump.end.x, begin.y), Vector2(end.x - sump.end.x, floor_rect.size.y)))
	_floor(parent, Rect2(Vector2(sump.position.x, begin.y), Vector2(sump.size.x, sump.position.y - begin.y)))
	_floor(parent, Rect2(Vector2(sump.position.x, sump.end.y), Vector2(sump.size.x, end.y - sump.end.y)))
	_floor(parent, sump, -0.78)


static func _floor(parent: Node3D, rect: Rect2, height: float = 0.0) -> void:
	var mid := rect.get_center()
	var size := Vector3(rect.size.x, 0.46, rect.size.y)
	var slab := _box(parent, Vector3(mid.x, height - 0.23, mid.y), size, FLOOR_COLOUR, Dirt)
	_solid(slab, Vector3.ZERO, size)


static func _wall(parent: Node3D, centre: Vector3, axis: Vector3, length: float) -> void:
	if rock_mesh == null: rock_mesh = _build_rock_mesh()
	var cliff := MeshInstance3D.new()
	cliff.mesh = rock_mesh
	cliff.material_override = _material(ROCK_COLOUR, Rock)
	cliff.position = centre
	cliff.rotation.y = PI * 0.5 if axis.z != 0 else 0.0
	cliff.scale.x = length
	parent.add_child(cliff)
	var size := Vector3(length, WALL_HEIGHT, WALL_WIDTH) if axis.x != 0 else Vector3(WALL_WIDTH, WALL_HEIGHT, length)
	_solid(parent, centre + Vector3.UP * (WALL_HEIGHT * 0.5), size)


static func _build_rock_mesh() -> ArrayMesh:
	# The uneven extruded profile makes a broken rock lip at the cutaway.
	var profile := PackedVector2Array([
		Vector2(-0.33, -0.04), Vector2(0.33, -0.04), Vector2(0.33, 1.12),
		Vector2(0.27, 1.55), Vector2(-0.06, 1.73), Vector2(-0.29, 1.53), Vector2(-0.35, 0.92),
	])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in profile.size():
		var a := profile[index]
		var b := profile[(index + 1) % profile.size()]
		var low_a := Vector3(-0.5, a.y, a.x)
		var low_b := Vector3(-0.5, b.y, b.x)
		var high_a := Vector3(0.5, a.y, a.x)
		var high_b := Vector3(0.5, b.y, b.x)
		tool.add_vertex(low_a)
		tool.add_vertex(high_a)
		tool.add_vertex(high_b)
		tool.add_vertex(low_a)
		tool.add_vertex(high_b)
		tool.add_vertex(low_b)
	for index in range(1, profile.size() - 1):
		for x in [-0.5, 0.5]:
			var a := profile[index]
			var b := profile[index + 1]
			if x > 0:
				var swap := a
				a = b
				b = swap
			tool.add_vertex(Vector3(x, profile[0].y, profile[0].x))
			tool.add_vertex(Vector3(x, a.y, a.x))
			tool.add_vertex(Vector3(x, b.y, b.x))
	tool.generate_normals()
	return tool.commit()


static func _track(parent: Node3D, centre: Vector3, axis: Vector3, length: float) -> void:
	var holder := Node3D.new()
	holder.position = centre
	holder.rotation.y = PI * 0.5 if axis.x != 0 else 0.0
	parent.add_child(holder)
	if track_tie == null:
		track_tie = BoxMesh.new()
		track_tie.size = Vector3(1.46, 0.065, 0.20)
		track_tie.material = _material(WOOD_COLOUR.darkened(0.22), Wood)
	var ties := MultiMesh.new()
	ties.transform_format = MultiMesh.TRANSFORM_3D
	ties.mesh = track_tie
	ties.instance_count = maxi(1, floori(length / 0.75))
	for index in ties.instance_count:
		var z := ((float(index) + 0.5) / ties.instance_count - 0.5) * length
		ties.set_instance_transform(index, Transform3D(Basis.IDENTITY, Vector3(0, 0.038, z)))
	var sleepers := MultiMeshInstance3D.new()
	sleepers.multimesh = ties
	holder.add_child(sleepers)
	for x in [-0.45, 0.45]:
		_box(holder, Vector3(x, 0.093, 0), Vector3(0.10, 0.076, length), IRON.lightened(0.12))


static func _support(parent: Node3D, centre: Vector3, axis: Vector3) -> void:
	var timber := Node3D.new()
	timber.position = centre
	timber.rotation.y = PI * 0.5 if axis.x != 0 else 0.0
	parent.add_child(timber)
	for side: float in [-1.0, 1.0]:
		var x := side * 1.88
		_box(timber, Vector3(x, 1.24, 0), Vector3(0.28, 2.48, 0.32), WOOD_COLOUR, Wood)
		_box(timber, Vector3(x, 0.20, 0), Vector3(0.38, 0.4, 0.41), IRON)
		var brace := _box(timber, Vector3(side * 1.54, 2.20, 0),
			Vector3(0.27, 0.94, 0.25), WOOD_COLOUR.darkened(0.06), Wood)
		brace.rotation.z = side * PI * 0.25
	_box(timber, Vector3.UP * 2.49, Vector3(4.26, 0.30, 0.33), WOOD_COLOUR, Wood)


static func _gate(parent: Node3D, id: String, point: Vector3, axis: Vector3) -> void:
	var frame := Node3D.new()
	frame.name = id
	frame.position = Vector3(point.x, 0, point.z)
	frame.rotation.y = PI * 0.5 if axis.x != 0 else 0.0
	parent.add_child(frame)
	for side: float in [-1.0, 1.0]:
		_box(frame, Vector3(side * OPENING * 0.5, 1.25, 0), Vector3(0.29, 2.55, 0.48), IRON)
	_box(frame, Vector3.UP * 2.57, Vector3(OPENING + 0.52, 0.26, 0.51), WOOD_COLOUR, Wood)
	var bars := Node3D.new()
	bars.name = "Bars"
	frame.add_child(bars)
	for index in 7:
		_box(bars, Vector3((index - 3) * 0.51, 1.18, 0), Vector3(0.16, 2.36, 0.18), IRON)
	for height in [0.24, 1.17, 2.21]:
		_box(bars, Vector3(0, height, 0), Vector3(OPENING, 0.14, 0.22), IRON.darkened(0.15))
	var body := _solid(bars, Vector3.UP * GATE_HEIGHT * 0.5, Vector3(OPENING, GATE_HEIGHT, 0.32))
	body.name = "Barrier"


static func _set_gate(frame: Node3D, open: bool) -> void:
	var bars := frame.get_node("Bars") as Node3D
	bars.visible = not open
	var collision := bars.get_node("Barrier/Shape") as CollisionShape3D
	if collision.is_inside_tree():
		collision.set_deferred("disabled", open)
	else:
		collision.disabled = open


static func _warning_posts(parent: Node3D, point: Vector3, axis: Vector3) -> void:
	var across := axis.cross(Vector3.UP)
	var edge := Vector3(point.x, 0, point.z) - axis * 1.55
	for side: float in [-1.0, 1.0]:
		_lamp(parent, edge + across * side * 1.48, Color("ecaa71"), 0.58)


static func _flood_gauge(parent: Node3D, room: Dictionary) -> void:
	var centre: Vector3 = room.center
	var size: Vector2 = room.size
	# The broad mark lines up with the pre-drain water level.
	var foot := centre + Vector3(size.x * 0.5 - 0.58, 0, size.y * 0.5 - 0.70)
	_box(parent, foot + Vector3.UP * 0.44, Vector3(0.34, 0.88, 0.20), WOOD_COLOUR, Wood)
	for height: float in [0.15, 0.32, 0.49, 0.66, 0.83]:
		var width := 0.33 if height == 0.49 else 0.22
		var mark := _box(parent, foot + Vector3(0, height, 0.12), Vector3(width, 0.037, 0.042), PALE)
		mark.material_override = _material(PALE if height != 0.49 else BRASS.lightened(0.35), null, true)


static func _flood_debris(parent: Node3D, centre: Vector3) -> void:
	# A toolbox left beside the track emerges as the water falls. Keep the
	# walking lane open between debris and the marked pressure vent.
	var tool_box := Node3D.new()
	tool_box.name = "FloodedToolbox"
	tool_box.position = centre + Vector3(-2.74, 0, 2.12)
	tool_box.rotation.y = -0.27
	parent.add_child(tool_box)
	var timber := WOOD_COLOUR.darkened(0.30)
	_box(tool_box, Vector3(0, 0.064, 0), Vector3(1.31, 0.13, 0.67), timber, Wood)
	for side in [-1.0, 1.0]:
		_box(tool_box, Vector3(0, 0.132, side * 0.31), Vector3(1.35, 0.18, 0.08), timber, Wood)
		_box(tool_box, Vector3(side * 0.63, 0.132, 0), Vector3(0.09, 0.18, 0.66), timber, Wood)
	_box(tool_box, Vector3(0.0, 0.146, -0.09), Vector3(0.89, 0.05, 0.11), BRASS.darkened(0.27)).rotation.y = -0.21
	_box(tool_box, Vector3(-0.25, 0.181, 0.09), Vector3(0.18, 0.09, 0.38), IRON.lightened(0.13)).rotation.y = 0.24
	var lid := _box(tool_box, Vector3(-0.11, 0.158, -0.64), Vector3(1.27, 0.09, 0.63), timber, Wood)
	lid.rotation.z = -0.19


static func _build_hoist(parent: Node3D) -> void:
	_deck(parent, Vector3(0, 0.045, 4.37), Vector2(3.15, 2.0))
	for side: float in [-1.0, 1.0]:
		var x := side * 1.58
		_box(parent, Vector3(x, 1.21, 5.08), Vector3(0.29, 2.42, 0.37), WOOD_COLOUR, Wood)
		_box(parent, Vector3(-0.41 * side, 0.39, 4.97), Vector3(0.10, 0.79, 0.13), BRASS)
	for index in 4:
		_box(parent, Vector3(0, 0.15 + index * 0.19, 4.99), Vector3(0.91, 0.08, 0.10), BRASS)
	_box(parent, Vector3(0, 2.48, 5.08), Vector3(3.56, 0.24, 0.38), WOOD_COLOUR, Wood)
	_sign(parent, "HoistSign", Vector3(0, 1.65, 4.84), "SURFACE HOIST", 23)
	_light(parent, Vector3(0, 2.36, 4.65), Color("ffdbac"), 1.62, 8.0)


static func _build_pump(parent: Node3D, id: String, point: Vector3, sump: Rect2) -> void:
	var room := Node3D.new()
	room.name = id.to_pascal_case()
	parent.add_child(room)
	var middle := sump.get_center()
	var pump := Vector3(point.x, 0, point.z)
	_deck(room, pump + Vector3.UP * 0.045, Vector2(1.55, 1.37))
	_box(room, pump + Vector3.UP * 0.29, Vector3(1.16, 0.54, 0.74), IRON)
	_box(room, pump + Vector3.UP * 0.57, Vector3(0.70, 0.30, 0.57), BRASS.darkened(0.16))
	_box(room, pump + Vector3(0.0, 0.36, -0.38), Vector3(0.49, 0.49, 0.29), IRON.lightened(0.13))
	var wheel := EvidenceProps._torus(room, pump + Vector3(0, 0.87, 0.11), 0.17, 0.24, BRASS.lightened(0.13))
	wheel.rotation.x = PI * 0.5
	for turn in [-PI / 4, PI / 4]:
		_box(room, pump + Vector3(0, 0.87, 0.11), Vector3(0.37, 0.045, 0.055), BRASS).rotation.z = turn
	var indicator := _box(room, pump + Vector3(0.39, 0.72, 0.1), Vector3(0.13, 0.13, 0.16), BRASS)
	indicator.name = "Indicator"
	var reach := absf(middle.x - pump.x)
	_box(room, Vector3((pump.x + middle.x) * 0.5, 0.13, pump.z), Vector3(reach, 0.17, 0.17), IRON)
	_box(room, Vector3(middle.x, -0.32, pump.z), Vector3(0.18, 0.89, 0.21), IRON)
	_sump_rails(room, sump)
	_water(room, "SumpWater", Vector3(middle.x, -0.08, middle.y), sump.size - Vector2.ONE * 0.15)
	_lamp(room, Vector3(pump.x, 0, pump.z + 0.80), Color("f1bc7d"), 0.86)
	_target(room, point, id, "Start pump " + id.right(1).to_upper()).name = "PumpTarget"
	_sign(room, "PumpSign", pump + Vector3.UP * 1.43, "", 24)


static func _sump_rails(parent: Node3D, sump: Rect2) -> void:
	var centre := sump.get_center()
	for side: float in [-1.0, 1.0]:
		var x := centre.x + side * sump.size.x * 0.5
		var z := centre.y + side * sump.size.y * 0.5
		var rail_x := Vector3(x, 0.72, centre.y)
		var rail_z := Vector3(centre.x, 0.72, z)
		_box(parent, rail_x, Vector3(0.12, 0.14, sump.size.y + 0.12), WOOD_COLOUR, Wood)
		_box(parent, rail_z, Vector3(sump.size.x + 0.12, 0.14, 0.12), WOOD_COLOUR, Wood)
		_solid(parent, rail_x, Vector3(0.12, 1.45, sump.size.y + 0.12))
		_solid(parent, rail_z, Vector3(sump.size.x + 0.12, 1.45, 0.12))
		for height in [-0.45, 0.32]:
			var x_colour := ROCK_COLOUR.darkened(0.10) if height < 0 else IRON
			_box(parent, Vector3(x, height, centre.y), Vector3(0.13, 0.64 if height < 0 else 0.10, sump.size.y), x_colour, Rock if height < 0 else null)
			_box(parent, Vector3(centre.x, height, z), Vector3(sump.size.x, 0.64 if height < 0 else 0.10, 0.13), x_colour, Rock if height < 0 else null)
	for x in [sump.position.x, sump.end.x]:
		for z in [sump.position.y, sump.end.y]:
			_box(parent, Vector3(x, 0.47, z), Vector3(0.16, 0.95, 0.16), IRON)


static func _refresh_pump(pump: Node3D, active: bool) -> void:
	var water: MeshInstance3D = pump.get_node("SumpWater")
	water.position.y = -0.66 if active else -0.08
	var lamp: MeshInstance3D = pump.get_node("Indicator")
	lamp.material_override = _material(Color("8ce2c5") if active else Color("cc7953"), null, true)
	var target: Area3D = pump.get_node("PumpTarget")
	target.collision_layer = 0 if active else 8
	var sign_label: Label3D = pump.get_node("PumpSign")
	var letter := "A" if pump.name == &"PumpA" else "B"
	sign_label.text = "PUMP %s · %s" % [letter, "RUNNING" if active else "IDLE"]
	sign_label.modulate = Color("b6eed9") if active else Color("efc895")


static func _build_terminal(parent: Node3D, plan: Dictionary) -> void:
	var cache := SupplyChest.new()
	var cache_position: Vector3 = plan.targets.cache.position
	cache.position = Vector3(cache_position.x, 0, cache_position.z)
	cache.configure("abandoned_mine/cache", false, "the pay chest", "abandoned_mine")
	cache.name = "MineCache"
	cache.ready.connect(func(): cache.target.collision_layer = 0 if cache.opened else 8, CONNECT_ONE_SHOT)
	parent.add_child(cache)
	_sign(parent, "CacheSign", cache_position + Vector3.UP * 0.64, "PAY CHEST", 23)
	_lamp(parent, cache.position + Vector3(0.91, 0, 0.1), Color("ffd3a1"), 0.85)
	var point: Vector3 = plan.targets.complete.position
	var latch := Vector3(point.x, 0.0, point.z)
	_deck(parent, latch + Vector3.UP * 0.045, Vector2(1.56, 1.43))
	_box(parent, latch + Vector3.UP * 0.51, Vector3(0.74, 1.02, 0.57), WOOD_COLOUR, Wood)
	_box(parent, latch + Vector3(0.0, 0.83, 0.32), Vector3(0.50, 0.33, 0.11), IRON)
	var handle := _box(parent, latch + Vector3(0.0, 1.02, 0.41), Vector3(0.086, 0.45, 0.11), BRASS.lightened(0.16))
	handle.rotation.z = -0.42
	_box(parent, latch + Vector3(0, 1.25, 0.41), Vector3(0.32, 0.09, 0.10), BRASS.lightened(0.16))
	_lamp(parent, latch + Vector3(-0.71, 0, -0.49), Color("f1bc79"), 0.87)
	_target(parent, point, "complete", "Open the service gallery").name = "CompleteTarget"


static func _build_shift_kit(parent: Node3D, lever: Vector3) -> void:
	var kit := Node3D.new()
	kit.name = "AlderbrookShiftKit"
	kit.position = Vector3(lever.x + 0.58, 0.0, lever.z)
	parent.add_child(kit)
	_box(kit, Vector3.UP * 0.23, Vector3(0.47, 0.46, 0.66), Color("746f55"))
	for strap: float in [-0.20, 0.20]:
		_box(kit, Vector3(0.0, 0.24, strap), Vector3(0.49, 0.47, 0.065), WOOD_COLOUR)
	_sign(kit, "KitSign", Vector3.UP * 0.85, "ALDERBROOK SHIFT KIT", 20)


static func _deck(parent: Node3D, centre: Vector3, size: Vector2) -> void:
	_box(parent, centre, Vector3(size.x, 0.095, size.y), WOOD_COLOUR, Wood)
	for side: float in [-1.0, 1.0]:
		_box(parent, centre + Vector3(0, 0.047, side * size.y * 0.42),
			Vector3(size.x, 0.05, 0.12), IRON)


static func _lamp(parent: Node3D, point: Vector3, tint: Color, energy: float) -> void:
	_box(parent, point + Vector3.UP * 0.17, Vector3(0.36, 0.34, 0.36), IRON)
	var glass := _box(parent, point + Vector3.UP * 0.37, Vector3(0.20, 0.18, 0.20), tint)
	glass.material_override = _material(tint, null, true)
	_light(parent, point + Vector3.UP * 2.0, tint, energy, 8.5)


static func _light(parent: Node3D, point: Vector3, tint: Color, energy: float, radius: float) -> void:
	var light := OmniLight3D.new()
	light.position = point
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = radius
	light.omni_attenuation = 1.54
	parent.add_child(light)


static func _water(parent: Node3D, id: String, point: Vector3, size: Vector2) -> MeshInstance3D:
	if wet_material == null:
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;
varying vec2 pool_pos;
void vertex() {
	pool_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
void fragment() {
	float wave = sin(pool_pos.x * 4.7 + pool_pos.y * 2.5 - TIME * 1.3);
	float rib = sin(pool_pos.y * 7.3 - pool_pos.x * 1.6 + TIME * 1.0);
	float ripple = smoothstep(0.81, 1.0, wave * 0.70 + rib * 0.30);
	ALBEDO = mix(vec3(0.091, 0.211, 0.230), vec3(0.218, 0.408, 0.416), ripple * 0.65);
	ALPHA = 0.82;
}
"""
		wet_material = ShaderMaterial.new()
		wet_material.shader = shader
	var mesh := PlaneMesh.new()
	mesh.size = size
	var water := MeshInstance3D.new()
	water.name = id
	water.position = point
	water.mesh = mesh
	water.material_override = wet_material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(water)
	return water


static func _sign(parent: Node3D, id: String, point: Vector3, caption: String, font_size: int) -> Label3D:
	var label := Label3D.new()
	label.name = id
	label.position = point
	label.text = caption
	label.font_size = font_size
	label.pixel_size = 0.012
	label.outline_size = 6
	label.modulate = Color("efd7aa")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = 25.0
	parent.add_child(label)
	return label


static func _target(parent: Node3D, point: Vector3, id: String, title: String, radius: float = 0.85) -> Area3D:
	var area := Area3D.new()
	area.name = id.to_pascal_case() + "Target"
	area.position = point
	area.collision_layer = 8
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("interaction", {"kind": "abandoned_mine", "id": "abandoned_mine/" + id, "title": title})
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	var shape := CollisionShape3D.new()
	shape.shape = sphere
	area.add_child(shape)
	parent.add_child(area)
	return area


static func _box(parent: Node3D, point: Vector3, size: Vector3, tint: Color, texture: Texture2D = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = point
	visual.material_override = _material(tint, texture)
	parent.add_child(visual)
	return visual


static func _material(tint: Color, texture: Texture2D = null, unlit: bool = false) -> StandardMaterial3D:
	var key := [tint, texture, unlit]
	if not materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		material.albedo_texture = texture
		material.roughness = 0.89
		material.uv1_triplanar = texture != null
		material.uv1_scale = Vector3.ONE * 0.61
		if unlit: material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		materials[key] = material
	return materials[key]


static func _solid(parent: Node3D, point: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = point
	body.collision_layer = 1
	body.collision_mask = 0
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	return body
