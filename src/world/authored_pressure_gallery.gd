extends Node3D
## The intake forks around twin pumps, the second basin hangs from a
## balance beam, and the last splits at an island above the outfall.

const Quest = preload("res://src/game/authored_quest.gd")
const Evidence = preload("res://src/world/evidence_props.gd")
const FaneArt = preload("res://src/world/fane_art.gd")
const STONE = preload("res://assets/scenery/fane/stone_wall.png")
const TILES = preload("res://assets/scenery/fane/round_tiles.png")
const PAVERS = preload("res://assets/scenery/ground/cozy_cobblestone.png")
const WOOD = preload("res://assets/scenery/ground/stylized_wood_planks_002.png")
const WATER = preload("res://src/world/dungeon_water.gdshader")

const INTAKE := Quest.PRESSURE_GALLERY_INTAKE
const BALANCE := Quest.PRESSURE_GALLERY_BALANCE
const DELIVERY := Quest.PRESSURE_GALLERY_DELIVERY
const AXIS_Z := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)

# Rectangles describe clear floor area. The profile stores its north height
# and slope southward so bridges and ramps meet without a step.
const ROOMS := {
	"stairs": [Rect2(-5, 3, 10, 12), Vector2(1.9, 0), INTAKE],
	"intake_south": [Rect2(-21, -4, 42, 7), Vector2(1.9, 0), INTAKE],
	"intake_apron": [Rect2(-26, -11, 12, 7), Vector2(1.9, 0), INTAKE],
	"intake_west": [Rect2(-26, -24.5, 5, 13.5), Vector2(1.9, 0), INTAKE],
	"intake_turn": [Rect2(-26, -30, 12, 5.5), Vector2(1.9, 0), INTAKE],
	"intake_lip": [Rect2(-21, -44, 7, 14), Vector2(1.9, 0), INTAKE],
	"intake_east": [Rect2(14, -44, 7, 40), Vector2(1.9, 0), INTAKE],
	"intake_north": [Rect2(-14, -44, 28, 8), Vector2(1.9, 0), INTAKE],
	"intake_service_bridge": [Rect2(-14, -29.5, 28, 5.0), Vector2(1.9, 0), INTAKE],
	"intake_spur": [Rect2(-2.5, -36, 5, 6.5), Vector2(1.9, 0), INTAKE],
	"intake_ramp": [Rect2(-4, -62, 8, 18), Vector2(0.3, 1.6 / 18.0), INTAKE],
	"balance_south": [Rect2(-16, -70, 21, 8), Vector2(0.3, 0), BALANCE],
	"balance_west": [Rect2(-16, -94, 7, 24), Vector2(0.3, 0), BALANCE],
	"balance_east": [Rect2(29, -112, 7, 23.4), Vector2(0.3, 0), BALANCE],
	"balance_north": [Rect2(6, -112, 23, 8), Vector2(0.3, 0), BALANCE],
	"balance_service_bridge": [Rect2(-9, -94.0, 38, 5.4), Vector2(0.3, 0), BALANCE],
	"balance_bay": [Rect2(2, -88.6, 9, 4), Vector2(0.3, 0), BALANCE],
	"balance_ramp": [Rect2(8, -130, 8, 18), Vector2(-1.3, 1.6 / 18.0), BALANCE],
	"delivery_south": [Rect2(-36, -138, 57, 8), Vector2(-1.3, 0), DELIVERY],
	"delivery_west": [Rect2(-36, -186, 7, 48), Vector2(-1.3, 0), DELIVERY],
	"delivery_east": [Rect2(14, -186, 7, 48), Vector2(-1.3, 0), DELIVERY],
	"delivery_north": [Rect2(-29, -186, 43, 9), Vector2(-1.3, 0), DELIVERY],
	"delivery_service_bridge": [Rect2(3.25, -150, 5.5, 12), Vector2(-1.3, 0), DELIVERY],
	"delivery_island": [Rect2(0, -160, 11, 10), Vector2(-1.3, 0), DELIVERY],
	"delivery_east_link": [Rect2(11, -157, 3, 4), Vector2(-1.3, 0), DELIVERY],
	"delivery_north_bridge": [Rect2(3.25, -177, 5.5, 17), Vector2(-1.3, 0), DELIVERY],
	"delivery_west_bridge": [Rect2(-29, -157.5, 29, 5), Vector2(-1.3, 0), DELIVERY],
}
const TARGETS := {
	"entry": Vector3(0, 2.02, 11),
	INTAKE: Vector3(0, 2.02, -40.0),
	Quest.PRESSURE_GALLERY_BRIDGE: Vector3(6, 0.42, -91.3),
	BALANCE: Vector3(10, 0.42, -108.1),
	DELIVERY: Vector3(-8, -1.18, -181.9),
	"intake_checkpoint": Vector3(0, 2.02, -41.0),
	"bridge_checkpoint": Vector3(6, 0.42, -91.3),
	"balance_checkpoint": Vector3(10, 0.42, -109.2),
	"delivery_checkpoint": Vector3(-8, -1.18, -183.0),
	"service_ladder": Vector3(4, -1.18, -182.0),
}

var space_id := "pressure_gallery"
var motion := true
var _stage := ""
var _water := {}
var _gates := {}
var _room_ids: Array
var _routes := AStar2D.new()
var _openings := {}
var _beam: Node3D
var _ladder_light: MeshInstance3D
var _materials := {}
var _batches := {}
var _solid: StaticBody3D
var _box := BoxMesh.new()
var _drum := CylinderMesh.new()
var _rim := TorusMesh.new()


func set_motion(enabled: bool) -> void:
	motion = enabled
	for surface: MeshInstance3D in _water.values():
		surface.material_override.set_shader_parameter("motion", 1.0 if enabled else 0.0)


func anchor(id: String) -> Vector3:
	if id == "pressure_gallery_exit":
		id = "service_ladder" if Quest.passed(_stage, DELIVERY) else "entry"
	elif id == "gallery_stairs_exit":
		id = "entry"
	return TARGETS.get(id, Vector3.INF)


func closed_gates() -> Array[Vector4]:
	var gates: Array[Vector4] = []
	for gate: Node3D in _gates.values():
		if gate.visible:
			var p := gate.position
			gates.append(Vector4(p.x - 4, p.z, p.x + 4, p.z))
	return gates


func map_floors() -> Dictionary:
	var floors := {}
	for id: String in ROOMS:
		var points := []
		for corner: Vector2 in _corners(ROOMS[id][0]):
			points.append([corner.x, corner.y])
		floors[id] = points
	return floors


func guidance_path(id: String, from: Vector3) -> Vector3:
	var destination := anchor(id)
	if not destination.is_finite() or _room_ids.is_empty(): return destination
	var position_2d := Vector2(from.x, from.z)
	var here := _room_at(position_2d)
	var goal := _room_at(Vector2(destination.x, destination.z))
	if here < 0 or goal < 0 or here == goal: return destination
	var path := _routes.get_id_path(here, goal)
	if path.size() < 2: return destination
	var following := path[1]
	var room: Array = ROOMS[_room_ids[following]]
	var rect: Rect2 = room[0]
	var opening: Vector2 = _openings[Vector2i(here, following)]
	var current_room: Array = ROOMS[_room_ids[here]]
	var current_rect: Rect2 = current_room[0]
	var approach := opening.clamp(current_rect.position + Vector2.ONE * 1.15, current_rect.end - Vector2.ONE * 1.15)
	var crossing := (opening - approach).normalized()
	if absf((position_2d - opening).cross(crossing)) > 0.75:
		return _point(current_room, approach) + Vector3.UP * 0.12
	var point := opening.clamp(rect.position + Vector2.ONE * 1.15, rect.end - Vector2.ONE * 1.15)
	return _point(room, point) + Vector3.UP * 0.12


func set_quest_stage(stage: String) -> void:
	_stage = stage
	if not is_instance_valid(_beam): return
	# The quest checkpoint is the single source of truth for floodgates.
	# Retreating up either ramp stays possible after a clear.
	for id: String in _gates:
		var gate: Node3D = _gates[id]
		# Cut away the raised grating so it cannot hide the player on a ramp.
		gate.visible = not Quest.passed(stage, id)
		gate.position.y = float(gate.get_meta("base_y")) + (0.0 if gate.visible else 3.4)
	var balanced := Quest.passed(stage, BALANCE)
	var outlet_open := Quest.passed(stage, DELIVERY)
	_water[INTAKE].position.y = 1.08 if Quest.passed(stage, INTAKE) else 0.45
	_water[BALANCE].position.y = -0.65 if balanced else -1.25
	_water[DELIVERY].position.y = -2.27 if outlet_open else -2.8
	_beam.rotation.z = 0.0 if balanced else -0.08
	_ladder_light.visible = outlet_open


func extra_exits() -> Array[Dictionary]:
	var exits: Array[Dictionary] = []
	if Quest.passed(_stage, DELIVERY):
		exits.append({"id": "gallery_stairs_exit", "prompt": "Return to Stillmere", "position": TARGETS.entry})
	return exits


func _ready() -> void:
	_room_ids = ROOMS.keys()
	_drum.top_radius = 1.0
	_drum.bottom_radius = 1.0
	_drum.height = 1.0
	_drum.radial_segments = 16
	_drum.rings = 0
	_rim.inner_radius = 0.84
	_rim.outer_radius = 1.0
	_rim.rings = 24
	_rim.ring_segments = 6
	_materials = {
		"intake": FaneArt.floor_material(Color("a7beab"), PAVERS, 0.23),
		"balance": FaneArt.floor_material(Color("ae9072"), TILES, 0.27),
		"delivery": FaneArt.floor_material(Color("a1b9d6"), PAVERS, 0.17),
		"stone": _stone(Color("839391"), STONE),
		"trim": _stone(Color("bec2ac"), STONE),
		"copper": _stone(Color("cf8249")),
		"brass": _stone(Color("fbc577")),
		"iron": _stone(Color("354957")),
		"bridge": FaneArt.floor_material(Color("cbb39a"), WOOD, 0.26),
		"light": Evidence.unlit(Evidence.LANTERN_LIGHT),
		"amber": Evidence.unlit(Color("ffcd83")),
	}
	_solid = StaticBody3D.new()
	_solid.name = "GalleryStonework"
	_solid.collision_mask = 0
	add_child(_solid)
	_lighting()
	_build_floor()
	_build_stations()
	set_motion(motion)
	for id: String in _batches:
		_mesh(self, _batches[id].commit(), _materials[id], Vector3.ZERO)
	_batches.clear()
	set_quest_stage(_stage)


func _build_stations() -> void:
	_basin(INTAKE, Rect2(-58, -52, 126, 90), 0.45, Color("397960"))
	_basin(BALANCE, Rect2(-58, -122, 126, 70), -1.25, Color("316d73"))
	_basin(DELIVERY, Rect2(-58, -218, 126, 96), -2.8, Color("315676"))
	_gate(INTAKE, Vector3(0, 1.58, -47.6))
	_gate(BALANCE, Vector3(12, 0.02, -115.0))
	for side in [-1, 1]:
		_lantern(Vector3(side * 2.1, 1.9, 13.1))
		_pier(Vector3(side * 6.4, 1.9, 12), 1.7)
		_pier(Vector3(side * 6.4, 1.9, 4.5), 2.9)
		_cylinder("copper", Vector3(side * 6.4, 2.4, 8.3), 0.45, 6.6, AXIS_Z)
	_block("copper", Vector3(0, 1.925, 13.1), Vector3(4.0, 0.05, 0.25))
	for rung in range(10):
		_block("iron", Vector3(4.0, -0.92 + rung * 0.28, -185.4), Vector3(0.86, 0.08, 0.20))
	for x in [3.53, 4.47]:
		_block("copper", Vector3(x, 0.42, -185.4), Vector3(0.10, 3.10, 0.18))
	_ladder_light = _mesh(self, _box, _materials.light, Vector3(4, 2.02, -185.4))
	_ladder_light.scale = Vector3(1.09, 0.18, 0.2)
	# The paired lamps frame the passages and mark the cross-basin turns.
	for x in [-3.25, 3.25]:
		_lantern(Vector3(x, 1.9, -43.6))
		_lantern(Vector3(12 + x, 0.3, -111.6))
	for z in [-93.6, -89.0]:
		_lantern(Vector3(-9, 0.3, z))
	for x in [3.6, 8.4]:
		_lantern(Vector3(x, -1.3, -138))
		_lantern(Vector3(x, -1.3, -177))
	# The wraith is visible to the north, but the bridge turns east.
	# Follow the paired lights around the balance rather than into its pit.
	for x in [12.8, 20.5, 28.6]:
		for z in [-93.55, -89.1]:
			_lantern(Vector3(x, 0.3, z))
	for z in [-96, -102]:
		_lantern(Vector3(29.5, 0.3, z))
	_build_landmarks()


func _build_landmarks() -> void:
	# Behind each ramp a weir hides the step between two independent
	# water levels. Both wings stop short of the playable floor.
	for drop: Vector3 in [Vector3(0, 1.2, -52), Vector3(12, -0.59, -122)]:
		for side in [-1, 1]:
			_block("stone", drop + Vector3(side * 36, -1.18, 0), Vector3(64, 3.5, 1.6))
			_block("trim", drop + Vector3(side * 36, 0.65, 0), Vector3(64, 0.22, 1.8))
			for offset in [5, 11, 17, 23]:
				_pier(drop + Vector3(side * offset, 0, 0), 1.5)
	# The silt screens funnel water to the two large intake rotors.
	for side in [-1, 1]:
		var pump := Vector3(side * 7.8, 2.12, -11.2)
		_rotor(pump, 3.8)
		_cylinder("copper", pump + Vector3(0, -0.35, -6), 0.72, 7, AXIS_Z)
		for z in [-4.5, -6.8, -9.2]:
			_cylinder("brass", pump + Vector3(0, -0.35, z), 0.85, 0.24, AXIS_Z)
		_pier(pump + Vector3(0, -0.3, -10), 1.4)
	for x in range(-4, 5):
		_block("iron", Vector3(x, 1.15, -11.2), Vector3(0.15, 2.7, 0.24))
	for y in [1.2, 2.2]:
		_block("copper", Vector3(0, y, -11.2), Vector3(9, 0.16, 0.36))
	_balance()
	# Three arched outfalls on the deep side of the island. No structure
	# spans the route, including when the camera looks back over a fight.
	for x in [-27, -17.7, -8.4, 0.9]:
		_pier(Vector3(x, -1.3, -168), 2.2)
	for x in [-22.35, -13.05, -3.75]:
		var center := Vector3(x, -3.1, -168)
		for i in 11:
			var pose := Basis(Vector3.BACK, (i - 5) * PI / 11.0)
			_block("trim" if i == 5 else "stone", center + pose.y * 4.32, Vector3(1.29, 0.87, 1.33), pose)
		for i in range(-3, 4):
			_block("iron", center + Vector3(i * 0.86, 1.6, 0), Vector3(0.18, 3.45 - abs(i) * 0.46, 0.18))
		_block("copper", center + Vector3.UP * 1.6, Vector3(7.8, 0.21, 0.35))
		_block("light", center + Vector3(0, 4.3, 0.70), Vector3(0.36, 0.56, 0.08))
	for x in range(-32, 21, 6):
		_pier(Vector3(x, -1.3, -188), 3.4 if x != 4 else 5.0)
	_block("stone", Vector3(-7.5, -1.1, -188), Vector3(58, 4.4, 1.4))
	_block("trim", Vector3(-7.5, 1.15, -188), Vector3(58, 0.26, 1.65))
	_block("iron", Vector3(4, 0.1, -186.7), Vector3(2.1, 4.4, 1.3))
	# Flank the two stairheads, the balance pivot and the outlet approaches.
	for point: Vector3 in [Vector3(-15, 1.9, -4.6), Vector3(15, 1.9, -4.6),
		Vector3(-21.5, 1.9, -23.5), Vector3(19.2, 1.9, -32), Vector3(-2, 1.9, -35),
		Vector3(2, 1.9, -35), Vector3(-10, 0.3, -70.6), Vector3(34, 0.3, -101),
		Vector3(2.6, 0.3, -85.2), Vector3(10.4, 0.3, -85.2), Vector3(-34, -1.3, -149),
		Vector3(0.65, -1.3, -159.4), Vector3(10.35, -1.3, -159.4),
		Vector3(19.1, -1.3, -176), Vector3(6, -1.3, -183.5)]:
		_lantern(point)
	for mark: Vector3 in [Vector3(0, 1.9, -0.6), Vector3(6.5, 0.3, -86.8), Vector3(5.5, -1.3, -155)]:
		_compass(mark)


func _cylinder(id: String, at: Vector3, radius: float, height: float, pose := Basis.IDENTITY) -> void:
	var size := Basis.from_scale(Vector3(radius, height, radius))
	_batch(id).append_from(_drum, 0, Transform3D(pose * size, at))


func _ring(id: String, at: Vector3, radius: float, pose := Basis.IDENTITY) -> void:
	_batch(id).append_from(_rim, 0, Transform3D(pose.scaled(Vector3.ONE * radius), at))


func _pier(at: Vector3, height: float) -> void:
	_block("stone", at + Vector3.UP * (height - 3.8) * 0.5, Vector3(1.85, height + 3.8, 1.8))
	var crown := at + Vector3.UP * height
	_block("trim", crown, Vector3(2.15, 0.24, 2.05))
	_block("copper", crown - Vector3.UP * 0.32, Vector3(1.97, 0.18, 1.94))
	_cylinder("iron", crown + Vector3.UP * 0.24, 0.66, 0.25)
	_ring("brass", crown + Vector3.UP * 0.36, 0.53)


func _rotor(at: Vector3, radius: float) -> void:
	_cylinder("iron", at - Vector3.UP * 1.36, radius, 2.7)
	_ring("copper", at, radius)
	_ring("light", at, radius * 0.72)
	for i in 12:
		var turn := Basis(Vector3.UP, i * TAU / 12.0)
		_block("brass", at + turn.x * radius * 0.93 + Vector3.UP * 0.29,
			Vector3(0.7, 0.18, 0.24), turn)
		_block("copper", at + turn.x * radius * 0.46 + Vector3.UP * 0.15,
			Vector3(radius * 0.65, 0.23, 0.45), turn * Basis(Vector3.UP, 0.41))
	_cylinder("iron", at + Vector3.UP * 0.22, 1.05, 0.46)
	_ring("brass", at + Vector3.UP * 0.49, 0.91)
	_cylinder("light", at + Vector3.UP * 0.49, 0.36, 0.11)


func _balance() -> void:
	# Frame the beam in the view from the bridge. The north deck remains
	# far enough behind it to keep the wraith and its attacks visible.
	var pivot := Vector3(10.5, 2.25, -98.8)
	_pier(pivot - Vector3.UP * 2.0, 1.64)
	_beam = Node3D.new()
	_beam.name = "BalanceBeam"
	_beam.position = pivot
	add_child(_beam)
	# The beam, truss, rods and counterweights pivot together when the
	# wraith falls. Commit them separately from the fixed gallery.
	var fixed := _batches
	_batches = {}
	for y in [0.0, 0.81]:
		_block("copper", Vector3.UP * y, Vector3(31, 0.24, 1.1))
	for i in range(-15, 15):
		_block("iron", Vector3(i + 0.5, 0.4, 0), Vector3(0.16, 1.12, 0.69),
			Basis(Vector3.BACK, 0.88 if i % 2 else -0.88))
	for side in [-1, 1]:
		var foot := Vector3(side * 14.4, 0, 0)
		_cylinder("brass", foot + Vector3.UP * 0.47, 0.85, 1.55, AXIS_Z)
		for z in [-0.77, 0.77]:
			_cylinder("iron", foot + Vector3(0, -0.56, z), 0.15, 2.34)
		_cylinder("iron", foot - Vector3.UP * 2.45, 1.45, 1.59)
		for y in [-1.72, -2.33, -3.16]:
			_cylinder("copper", foot + Vector3.UP * y, 1.56, 0.19)
		_ring("amber", foot - Vector3.UP * 1.66, 1.22)
	for id: String in _batches:
		_mesh(_beam, _batches[id].commit(), _materials[id], Vector3.ZERO)
	_batches = fixed
	_cylinder("iron", pivot + Vector3.UP * 0.36, 1.26, 2.58, AXIS_Z)
	_ring("brass", pivot + Vector3(0, 0.36, 1.29), 1.12, AXIS_Z)
	_cylinder("light", pivot + Vector3(0, 0.36, 1.29), 0.39, 0.09, AXIS_Z)


func _compass(at: Vector3) -> void:
	# Flat dial, inlaid flush with the floor beneath the player's feet.
	_cylinder("iron", at + Vector3.UP * 0.012, 1.65, 0.023)
	_ring("copper", at + Vector3.UP * 0.025, 1.61, Basis.from_scale(Vector3(1, 0.12, 1)))
	for i in 12:
		var turn := Basis(Vector3.UP, i * TAU / 12.0)
		_block("brass", at + turn.x * 1.12 + Vector3.UP * 0.035,
			Vector3(0.56 if i % 3 == 0 else 0.25, 0.02, 0.1), turn)
	_ring("brass", at + Vector3.UP * 0.035, 0.72, Basis.from_scale(Vector3(1, 0.2, 1)))
	_cylinder("copper", at + Vector3.UP * 0.04, 0.27, 0.03)


func _lantern(at: Vector3) -> void:
	_cylinder("iron", at + Vector3.UP * 0.26, 0.29, 0.52)
	_cylinder("amber", at + Vector3.UP * 0.86, 0.21, 0.55)
	for height in [0.09, 0.54, 1.18]:
		_cylinder("brass", at + Vector3.UP * height, 0.34, 0.12)
	for side in [-1, 1]:
		_block("iron", at + Vector3(side * 0.22, 0.84, 0), Vector3(0.07, 0.61, 0.09))
	_ring("copper", at + Vector3.UP * 1.39, 0.18, AXIS_Z)
	var lamp := OmniLight3D.new()
	lamp.position = at + Vector3.UP * 1.35
	lamp.light_energy = 1.85
	lamp.omni_range = 5.5
	lamp.light_color = Color("ffaf62")
	add_child(lamp)


func _gate(stage: String, point: Vector3) -> void:
	var gate := StaticBody3D.new()
	gate.name = "IntakeBulkhead" if stage == INTAKE else "BalanceBulkhead"
	gate.collision_mask = 0
	gate.position = point
	gate.set_meta("base_y", point.y)
	add_child(gate)
	var bars := SurfaceTool.new()
	bars.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in range(-9, 10):
		bars.append_from(_box, 0, Transform3D(Basis.from_scale(Vector3(0.14, 2.83, 0.21)),
			Vector3(x * 0.42, 1.36, 0)))
	_mesh(gate, bars.commit(), _materials.iron, Vector3.ZERO)
	for y in [0.26, 1.4, 2.59]:
		var rib := _mesh(gate, _box, _materials.copper, Vector3(0, y, 0.08))
		rib.scale = Vector3(7.96, 0.19, 0.28)
	_collider(gate, Vector3(0, 1.35, 0), Vector3(8.15, 2.85, 0.24))
	for side in [-1, 1]:
		var base := point + Vector3(side * 5.09, 0, 0)
		_pier(base, 3.8)
		_block("iron", base + Vector3(-side * 1.05, 1.9, 0), Vector3(0.26, 3.78, 0.45))
		_ring("brass", base + Vector3(0, 2.52, 0.96), 0.71, AXIS_Z)
		for tick in 3:
			_block("light", base + Vector3(0, 0.55 + tick * 0.3, 0.92), Vector3(0.66, 0.1, 0.09))
	_gates[stage] = gate


func _basin(id: String, rect: Rect2, y: float, tint: Color) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	tool.set_color(tint)
	var corners := _corners(rect)
	for index in [0, 1, 2, 0, 2, 3]:
		var point: Vector2 = corners[index]
		tool.add_vertex(Vector3(point.x, 0, point.y))
	var material := ShaderMaterial.new()
	material.shader = WATER
	_water[id] = _mesh(self, tool.commit(), material, Vector3(0, y, 0))


func _build_floor() -> void:
	var ground := PackedVector3Array()
	for index in _room_ids.size():
		var id: String = _room_ids[index]
		var room: Array = ROOMS[id]
		var corners := _corners(room[0])
		_routes.add_point(index, room[0].get_center())
		var finish: String = {INTAKE: "intake", BALANCE: "balance", DELIVERY: "delivery"}[room[2]]
		var bridge := id.ends_with("_bridge")
		var tool := _batch("bridge" if bridge else finish)
		for corner in [0, 1, 2, 0, 2, 3]:
			var point := _point(room, corners[corner])
			tool.set_normal(Vector3(0, 1, -room[1].y).normalized())
			var uv := corners[corner]
			tool.set_uv(Vector2(uv.y, -uv.x) if bridge and room[0].size.y > room[0].size.x else uv)
			tool.add_vertex(point)
			ground.append(point)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(ground)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	_solid.add_child(collision)
	for index in _room_ids.size():
		var corners := _corners(ROOMS[_room_ids[index]][0])
		for side in 4:
			_build_edge(index, corners[side], corners[(side + 1) % 4])


func _build_edge(index: int, from: Vector2, to: Vector2) -> void:
	var edge := to - from
	var vertical := is_zero_approx(edge.x)
	var axis := 1 if vertical else 0
	var cross := 1 - axis
	var overlaps: Array[Vector2] = []
	var room: Array = ROOMS[_room_ids[index]]
	for other in _room_ids.size():
		if other == index: continue
		var candidate: Array = ROOMS[_room_ids[other]]
		var rect: Rect2 = candidate[0]
		if not (is_equal_approx(from[cross], rect.position[cross]) or is_equal_approx(from[cross], rect.end[cross])):
			continue
		var low := maxf(minf(from[axis], to[axis]), rect.position[axis])
		var high := minf(maxf(from[axis], to[axis]), rect.end[axis])
		if high - low <= 0.10: continue
		var limits := Vector2((low - from[axis]) / edge[axis], (high - from[axis]) / edge[axis])
		var segment := Vector2(minf(limits.x, limits.y), maxf(limits.x, limits.y))
		var a := from.lerp(to, segment.x)
		var b := from.lerp(to, segment.y)
		if _point(room, a).distance_to(_point(candidate, a)) > 0.02 or _point(room, b).distance_to(_point(candidate, b)) > 0.02:
			continue
		overlaps.append(segment)
		_openings[Vector2i(index, other)] = (a + b) * 0.5
		_routes.connect_points(index, other)
	overlaps.sort_custom(func(a, b): return a.x < b.x)
	var start := 0.0
	for opening in overlaps:
		if opening.x - start > 0.001: _parapet(index, from.lerp(to, start), from.lerp(to, opening.x))
		start = maxf(start, opening.y)
	if start < 0.999: _parapet(index, from.lerp(to, start), to)


func _parapet(index: int, from: Vector2, to: Vector2) -> void:
	var id: String = _room_ids[index]
	var room: Array = ROOMS[id]
	var a := _point(room, from)
	var b := _point(room, to)
	var direction := (b - a).normalized()
	var inside := Vector3(-direction.z, 0, direction.x).normalized()
	var basis := Basis(direction, inside.cross(direction), inside)
	var center := (a + b) * 0.5 - inside * 0.20
	var span := a.distance_to(b)
	_collider(_solid, center + Vector3.UP * 1.1, Vector3(span + 0.12, 2.8, 0.45), basis)
	var bridge := id.ends_with("_bridge")
	if bridge:
		_block("iron", center - Vector3.UP * 0.21, Vector3(span + 0.12, 0.56, 0.48), basis)
		_block("copper", center + Vector3.UP * 0.72, Vector3(span + 0.15, 0.12, 0.18), basis)
	else:
		# On a slope, lower the sill along world Y so that its top still
		# meets the ramp. The foundation reaches below either waterline.
		_block("stone", center - Vector3.UP * 1.19, Vector3(span + 0.28, 3.38, 0.45), basis)
		_block("trim", center + Vector3.UP * 0.55, Vector3(span + 0.14, 0.16, 0.58), basis)
	if span < 1.2: return
	var border := center + inside * 0.51 + Vector3.UP * 0.014
	_block("iron", border, Vector3(span - 0.6, 0.027, 0.36), basis)
	_block("copper", border + Vector3.UP * 0.021, Vector3(span - 0.6, 0.02, 0.095), basis)
	var supports := maxi(1, ceili(span / (2.65 if bridge else 5.2)))
	for i in supports:
		var foot := a.lerp(b, (i + 0.5) / supports) - inside * 0.23
		var width := 0.23 if bridge else 0.55
		_block("iron", foot, Vector3(width, 1.82, width), basis)
		_block("brass", foot + Vector3.UP * 0.94, Vector3(width + 0.10, 0.10, width + 0.10), basis)


func _room_at(point: Vector2) -> int:
	for index in _room_ids.size():
		var rect: Rect2 = ROOMS[_room_ids[index]][0]
		if rect.grow(0.035).has_point(point): return index
	return -1


func _point(room: Array, point: Vector2) -> Vector3:
	var rect: Rect2 = room[0]
	var profile: Vector2 = room[1]
	return Vector3(point.x, profile.x + profile.y * (point.y - rect.position.y), point.y)


func _corners(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])


func _lighting() -> void:
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color("132638")
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color("caddd7")
	air.ambient_light_energy = 0.49
	air.fog_enabled = true
	air.fog_light_color = air.background_color
	air.fog_density = 0.016
	var world := WorldEnvironment.new()
	world.environment = air
	add_child(world)
	var wash := DirectionalLight3D.new()
	wash.rotation_degrees = Vector3(-59, -35, 0)
	wash.light_color = Color("a6c8d7")
	wash.light_energy = 0.56
	add_child(wash)


func _stone(colour: Color, texture: Texture2D = null) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.85
	if texture != null:
		material.albedo_texture = texture
		material.uv1_triplanar = true
		material.uv1_triplanar_sharpness = 4
		material.uv1_scale = Vector3.ONE * 0.35
	return material


func _batch(id: String) -> SurfaceTool:
	if not _batches.has(id):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batches[id] = tool
	return _batches[id]


func _block(id: String, point: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	_batch(id).append_from(_box, 0, Transform3D(basis * Basis.from_scale(size), point))


func _mesh(parent: Node3D, model: Mesh, material: Material, point: Vector3) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.position = point
	visual.mesh = model
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return visual


func _collider(body: StaticBody3D, point: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.transform = Transform3D(basis, point)
	body.add_child(shape)
