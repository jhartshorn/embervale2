extends Node3D
## An upper intake, a counterweight basin and a lower outlet descend under
## Stillmere. Each station requires a local solution before its bulkhead lifts.

const Quest = preload("res://src/game/authored_quest.gd")
const Evidence = preload("res://src/world/evidence_props.gd")
const STONE = preload("res://assets/scenery/fane/stone_wall.png")
const TILES = preload("res://assets/scenery/fane/round_tiles.png")
const WOOD = preload("res://assets/scenery/ground/stylized_wood_planks_002.png")
const WATER = preload("res://src/world/river_water.gdshader")
const FONT = preload("res://assets/fonts/CrimsonText-Regular.ttf")

const INTAKE := Quest.PRESSURE_GALLERY_INTAKE
const BALANCE := Quest.PRESSURE_GALLERY_BALANCE
const DELIVERY := Quest.PRESSURE_GALLERY_DELIVERY
const FEED := "gallery_feed_selector"
const FLUSH := "gallery_flush_cock"
const RINSE := "gallery_reverse_wash"
const GOVERNOR := "gallery_intake_governor"
const WEST_WEIGHT := "gallery_west_weight"
const EAST_WEIGHT := "gallery_east_weight"
const COLLAR := "gallery_surge_collar"
const LOAD_TEST := "gallery_load_test"
const VENT := "gallery_delivery_vent"
const SELECTOR := "gallery_outlet_selector"
const PACKING := "gallery_stem_packing"
const OUTLET_TEST := "gallery_pulse_test"
const NORMAL_LOAD := 5
const SURGE_LOAD := 7
const WEST_LOADS := [0, 2, 4]
const EAST_LOADS := [0, 1, 3]
const BRASS := Color("e6bd77")
const LIME := Color("c4e7ac")
const BLUE := Color("97d9eb")

# Rectangles describe clear floor area. The profile stores its north height
# and slope southward so bridges and ramps meet without a step.
const ROOMS := {
	"stairs": [Rect2(-5, 3, 10, 12), Vector2(1.9, 0), INTAKE],
	"intake_south": [Rect2(-21, -4, 42, 7), Vector2(1.9, 0), INTAKE],
	"intake_west": [Rect2(-21, -44, 7, 40), Vector2(1.9, 0), INTAKE],
	"intake_east": [Rect2(14, -44, 7, 40), Vector2(1.9, 0), INTAKE],
	"intake_north": [Rect2(-14, -44, 28, 8), Vector2(1.9, 0), INTAKE],
	"intake_service_bridge": [Rect2(-14, -29.5, 28, 5.0), Vector2(1.9, 0), INTAKE],
	"intake_ramp": [Rect2(-4, -62, 8, 18), Vector2(0.3, 1.6 / 18.0), INTAKE],
	"balance_south": [Rect2(-16, -70, 52, 8), Vector2(0.3, 0), BALANCE],
	"balance_west": [Rect2(-16, -112, 7, 42), Vector2(0.3, 0), BALANCE],
	"balance_east": [Rect2(29, -112, 7, 42), Vector2(0.3, 0), BALANCE],
	"balance_north": [Rect2(-9, -112, 38, 8), Vector2(0.3, 0), BALANCE],
	"balance_service_bridge": [Rect2(-9, -94.0, 38, 5.4), Vector2(0.3, 0), BALANCE],
	"balance_ramp": [Rect2(8, -130, 8, 18), Vector2(-1.3, 1.6 / 18.0), BALANCE],
	"delivery_south": [Rect2(-36, -138, 57, 8), Vector2(-1.3, 0), DELIVERY],
	"delivery_west": [Rect2(-36, -186, 7, 48), Vector2(-1.3, 0), DELIVERY],
	"delivery_east": [Rect2(14, -186, 7, 48), Vector2(-1.3, 0), DELIVERY],
	"delivery_north": [Rect2(-29, -186, 43, 9), Vector2(-1.3, 0), DELIVERY],
	"delivery_service_bridge": [Rect2(3.25, -177, 5.5, 39), Vector2(-1.3, 0), DELIVERY],
}
const TARGETS := {
	"entry": Vector3(0, 2.02, 11),
	INTAKE: Vector3(0, 2.02, -40.0),
	BALANCE: Vector3(10, 0.42, -108.1),
	DELIVERY: Vector3(-8, -1.18, -181.9),
	"intake_checkpoint": Vector3(0, 2.02, -41.0),
	"balance_checkpoint": Vector3(10, 0.42, -109.2),
	"delivery_checkpoint": Vector3(-8, -1.18, -183.0),
	"service_ladder": Vector3(4, -1.18, -182.0),
}
const CONTROLS := {
	FEED: [INTAKE, Vector3(-17.2, 2.02, -20.0), "Intake selector", ["Sump", "Screen"], Vector2(-1.9, 0)],
	FLUSH: [INTAKE, Vector3(17.2, 2.02, -26.0), "Flush cock", ["Open", "Closed"], Vector2(1.9, 0)],
	RINSE: [INTAKE, Vector3(-17.2, 2.02, -26.4), "Reverse-wash lever", ["Silted", "Clear"], Vector2(-1.9, 0)],
	GOVERNOR: [INTAKE, Vector3(17.45, 2.02, -32.5), "Intake governor", ["Pilot", "Delivery"], Vector2(1.9, 0)],
	WEST_WEIGHT: [BALANCE, Vector3(-12.2, 0.42, -87.0), "West counterweight", ["0", "2", "4"], Vector2(-1.9, 0)],
	EAST_WEIGHT: [BALANCE, Vector3(32.3, 0.42, -89.0), "East counterweight", ["0", "1", "3"], Vector2(1.9, 0)],
	COLLAR: [BALANCE, Vector3(18.6, 0.42, -108.4), "Surge collar", ["Idle", "West", "East"], Vector2(0, -1.9)],
	LOAD_TEST: [BALANCE, Vector3(22.8, 0.42, -108.4), "Load-test lever", ["Normal test", "Surge test", "Proved"], Vector2(0, -1.9)],
	VENT: [DELIVERY, Vector3(8.65, -1.18, -180.5), "Air vent", ["Closed", "Open"], Vector2(0, -1.9)],
	SELECTOR: [DELIVERY, Vector3(-1.85, -1.18, -180.5), "Outlet selector", ["Lake", "Relief line", "Wash pit"], Vector2(0, -1.9)],
	PACKING: [DELIVERY, Vector3(-10.2, -1.18, -177.90), "Stem packing", ["Loose", "Shoulder", "Bottomed"], Vector2(0, -1.9)],
	OUTLET_TEST: [DELIVERY, Vector3(-15.2, -1.18, -181.9), "Pulse-test lever", ["Untested", "Pulse passed"], Vector2(0, -1.9)],
}

const CLUES := {
	"gallery_intake_plate": [INTAKE, Vector3(-5.3, 2.02, -0.5), "Read the intake diagram",
		"Use the intact screen at pilot flow with the flush cock open. Reverse-wash until the gauge clears. Shut the drain before advancing to delivery flow."],
	"gallery_balance_plate": [BALANCE, Vector3(12, 0.42, -66), "Read the counterweight plate",
		"Prove five marks on the two weights. Then use the surge collar to add two marks to the lighter side. Prove seven in all, within one mark side to side."],
	"gallery_delivery_plate": [DELIVERY, Vector3(12, -1.18, -134), "Read the outlet plate",
		"Vent to free the selector. Choose Relief line and close the vent. The stem must hold three marks on the pulse test. A leak loses a mark. A jammed stem adds one."],
}

var space_id := "pressure_gallery"
var _stage := ""
var _settings := {}
var _readings := {}
var _dials := {}
var _water := {}
var _gates := {}
var _room_ids: Array
var _routes := AStar2D.new()
var _openings := {}
var _beams := {}
var _materials := {}
var _batches := {}
var _solid: StaticBody3D
var _box := BoxMesh.new()


func anchor(id: String) -> Vector3:
	if id == "pressure_gallery_exit":
		id = "service_ladder" if Quest.passed(_stage, DELIVERY) else "entry"
	elif id == "gallery_stairs_exit":
		id = "entry"
	if CONTROLS.has(id): return CONTROLS[id][1]
	if CLUES.has(id): return CLUES[id][1]
	return TARGETS.get(id, Vector3.INF)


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
	if _settings.is_empty(): return
	if Quest.passed(stage, INTAKE):
		_settings[FEED] = 1
		_settings[FLUSH] = 1
		_settings[RINSE] = 1
		_settings[GOVERNOR] = 1
	if Quest.passed(stage, BALANCE):
		if _settings[LOAD_TEST] != 2:
			_settings[WEST_WEIGHT] = 2
			_settings[EAST_WEIGHT] = 1
			_settings[COLLAR] = 2
		_settings[LOAD_TEST] = 2
	if Quest.passed(stage, DELIVERY):
		_settings[VENT] = 0
		_settings[SELECTOR] = 1
		_settings[PACKING] = 1
		_settings[OUTLET_TEST] = 1
	_refresh_machinery()


func control_targets() -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	if Quest.passed(_stage, DELIVERY):
		targets.append({"id": "gallery_stairs_exit", "prompt": "Return to Stillmere",
			"position": TARGETS.entry})
	for id: String in CONTROLS:
		var control: Array = CONTROLS[id]
		if control[0] == _stage:
			targets.append({"id": id, "prompt": "Turn " + String(control[2]).to_lower(),
				"position": control[1]})
	for id: String in CLUES:
		var clue: Array = CLUES[id]
		if clue[0] == _stage:
			targets.append({"id": id, "prompt": clue[2], "position": clue[1]})
	return targets


func act_control(id: String) -> String:
	if CLUES.has(id) and CLUES[id][0] == _stage: return CLUES[id][3]
	if not CONTROLS.has(id) or CONTROLS[id][0] != _stage: return ""
	if id == RINSE: return _reverse_wash()
	if id == LOAD_TEST: return _test_load()
	if id == OUTLET_TEST: return _test_outlet()
	if id == SELECTOR and _settings[VENT] != 1:
		return "Pressure holds the selector. Open the air vent first."
	if id == GOVERNOR and _settings[GOVERNOR] == 0 and _settings[FLUSH] == 0:
		return "Delivery flow would flood the wash channel. Shut the flush cock first."
	if id == FLUSH and _settings[FLUSH] == 1 and _settings[GOVERNOR] == 1:
		return "Return the governor to pilot flow before reopening the wash channel."
	if id == FEED: _settings[RINSE] = 0
	if id in [WEST_WEIGHT, EAST_WEIGHT]: _settings[LOAD_TEST] = 0
	if id == COLLAR and _settings[LOAD_TEST] == 2: _settings[LOAD_TEST] = 1
	if id in [VENT, SELECTOR, PACKING]: _settings[OUTLET_TEST] = 0
	var control: Array = CONTROLS[id]
	_settings[id] = (int(_settings[id]) + 1) % control[3].size()
	_refresh_machinery()
	return "%s set to %s." % [control[2], control[3][_settings[id]]]


func ready_for(id: String) -> String:
	match id:
		INTAKE:
			if _settings[FEED] != 1: return "Silt clouds the glass. Set the intake selector to the screened inlet."
			if _settings[RINSE] != 1: return "Silt still coats the intake. Reverse-wash it with the drain open at pilot flow."
			if _settings[FLUSH] != 1: return "Water runs down the wash channel. Shut the flush cock."
			if _settings[GOVERNOR] != 1: return "The glass is clear at pilot flow. Set the governor to delivery."
		BALANCE:
			if _settings[LOAD_TEST] == 0:
				return "The normal load reads %d. Use the load-test lever at five marks." % _load()
			if _settings[LOAD_TEST] == 1:
				return "Normal load passed. Set the surge collar to the lighter side and test again."
		DELIVERY:
			if _settings[OUTLET_TEST] == 0: return "Prove the relief outlet at three marks with the pulse-test lever."
	return ""


func _reverse_wash() -> String:
	if _settings[FEED] != 1: return "The sump feeds more mud into the screen. Select the clear intake."
	if _settings[GOVERNOR] != 0: return "The wash needs a gentle flow. Set the governor to Pilot."
	if _settings[FLUSH] != 0: return "The flush cock is closed. Open it to clear the mud."
	_settings[RINSE] = 1
	_refresh_machinery()
	return "A slug of silt leaves through the wash. The screen runs clear."


func _test_load() -> String:
	if _settings[LOAD_TEST] == 0:
		if _load() != NORMAL_LOAD: return "The normal test reads %d of five marks." % _load()
		_settings[LOAD_TEST] = 1
		_refresh_machinery()
		return "Normal load holds. Set the surge collar to the lighter side and test the beam again."
	var loads := _surge_loads()
	if loads.x + loads.y != SURGE_LOAD:
		return "The surge test reads %d of seven marks. Engage the surge collar." % (loads.x + loads.y)
	if absi(loads.x - loads.y) > 1:
		return "West reads %d and east reads %d. Move the surge collar to the lighter side." % [loads.x, loads.y]
	_settings[LOAD_TEST] = 2
	_refresh_machinery()
	return "Both tests hold. The counterweight register is ready to release the gate."


func _test_outlet() -> String:
	if _settings[SELECTOR] != 1: return "The pulse is not going to the relief line. Open the vent to select it."
	if _settings[VENT] != 0: return "The open air vent loses the pulse. Close the vent."
	match _settings[PACKING]:
		0: return "The needle holds at two. Water escapes around the stem. Tighten the packing one stop."
		2: return "The needle jumps to four. The stem jams against the packing. Ease it back to the shoulder."
	_settings[OUTLET_TEST] = 1
	_refresh_machinery()
	return "The needle holds at three marks. The relief line is ready for delivery."


func _base_loads() -> Vector2i:
	return Vector2i(WEST_LOADS[_settings[WEST_WEIGHT]], EAST_LOADS[_settings[EAST_WEIGHT]])


func _load() -> int:
	var loads := _base_loads()
	return loads.x + loads.y


func _surge_loads() -> Vector2i:
	var loads := _base_loads()
	match _settings[COLLAR]:
		1: loads.x += 2
		2: loads.y += 2
	return loads


func _ready() -> void:
	_room_ids = ROOMS.keys()
	_materials = {
		"intake": _stone(Color("95a494"), TILES),
		"balance": _stone(Color("b2a28a"), TILES),
		"delivery": _stone(Color("829aab"), TILES),
		"stone": _stone(Color("6e7980"), STONE),
		"trim": _stone(Color("9eae9d"), STONE),
		"copper": _stone(Color("ad7a47")),
		"iron": _stone(Color("465459")),
		"bridge": _stone(Color("b3a184"), WOOD),
	}
	_solid = StaticBody3D.new()
	_solid.name = "GalleryStonework"
	_solid.collision_mask = 0
	add_child(_solid)
	_lighting()
	_build_floor()
	_build_stations()
	for id: String in _batches:
		_mesh(self, _batches[id].commit(), _materials[id], Vector3.ZERO)
	_batches.clear()
	set_quest_stage(_stage)


func _build_stations() -> void:
	_basin(INTAKE, Rect2(-14, -36, 28, 32), 0.45, Color("7c7d54"))
	_basin(BALANCE, Rect2(-9, -104, 38, 34), -1.25, Color("4a776f"))
	_basin(DELIVERY, Rect2(-29, -177, 43, 39), -2.80, Color("41677c"))
	_gate(INTAKE, Vector3(0, 1.58, -47.6))
	_gate(BALANCE, Vector3(12, 0.02, -115.0))
	_sign(Vector3(0, 4.12, 13.1), "Return to Stillmere", BRASS)
	_sign(Vector3(0, 4.0, 1.0), "Intake hall", BRASS)
	_sign(Vector3(-16.1, 3.40, -7.0), "Screened inlet ↖", BRASS)
	_sign(Vector3(15.9, 3.40, -7.0), "Flush drain ↗", BRASS)
	_sign(Vector3(-12.2, 3.86, -27.0), "Flush drain across the bridge →", BRASS)
	_sign(Vector3(12, 2.45, -64.0), "Counterweight basin", LIME)
	_sign(Vector3(-10.8, 1.85, -73.3), "West weight ↖", LIME)
	_sign(Vector3(30.9, 1.85, -73.3), "East weight ↗", LIME)
	_sign(Vector3(-8.3, 2.32, -91.3), "East counterweight across the bridge →", LIME)
	_sign(Vector3(12, 0.95, -132.0), "Relief outlet", BLUE)
	_sign(Vector3(6, 0.32, -140), "Delivery bench across the bridge ↑", BLUE)
	_sign(Vector3(9.2, 0.30, -184), "Air vent and selector", BLUE)
	_sign(Vector3(4, 0.48, -185.1), "Service ladder", BLUE)
	for rung in range(10):
		_block("iron", Vector3(4.0, -0.92 + rung * 0.28, -185.4), Vector3(0.86, 0.08, 0.20))
	for x in [3.53, 4.47]:
		_block("copper", Vector3(x, 0.42, -185.4), Vector3(0.10, 3.10, 0.18))
	for id: String in CLUES:
		var clue: Array = CLUES[id]
		_pedestal(clue[1], Vector3(0, -0.12, -1.9), "ledger")
		_sign(Vector3(clue[1]) + Vector3.UP * 1.44, String(clue[2]).trim_prefix("Read the ").capitalize(), BRASS)
	for id: String in TARGETS:
		if id not in [INTAKE, BALANCE, DELIVERY]: continue
		_pedestal(TARGETS[id], Vector3(3.2, -0.12, -2.95), "register")
		_readings[id] = _sign(Vector3(TARGETS[id]) + Vector3.UP * 1.59, "", BRASS)
	for id: String in CONTROLS:
		var control: Array = CONTROLS[id]
		_settings[id] = 0
		var fixture: Vector2 = control[4]
		_dials[id] = _pedestal(control[1], Vector3(fixture.x, -0.12, fixture.y), "mechanism")
		_readings[id] = _sign(Vector3(control[1]) + Vector3.UP * 1.82, "", BRASS)
	_build_landmarks()


func _build_landmarks() -> void:
	# Silt caught in the sump and a separate, intact intake cage.
	for x in range(-10, 11, 2):
		_block("iron", Vector3(x, 0.4, -13.1), Vector3(0.17, 3.9, 0.37))
	for y in [-0.6, 0.73, 1.75]:
		_block("copper", Vector3(0, y, -13.1), Vector3(20.3, 0.16, 0.36))
	for x in [7.6, 9.3, 10.1]:
		_block("stone", Vector3(x, 0.32, -11.4), Vector3(2.4, 1.55, 2.6))
	# Both counterweights read against a single pivot over the middle basin.
	_block("stone", Vector3(10, -0.1, -87), Vector3(2.45, 4.1, 3.3))
	_beams[BALANCE] = _mesh(self, _box, _materials.copper, Vector3(10, 2.1, -87))
	_beams[BALANCE].scale = Vector3(32, 0.32, 1.20)
	for x in [-4.3, 24.3]:
		_block("iron", Vector3(x, -0.8, -87), Vector3(2.3, 2.2, 2.3))
	# The outlet presents three masonry mouths below a deep retaining wall.
	for x in [-26, -13, 0, 11]:
		_block("stone", Vector3(x, -1.5, -168), Vector3(2.6, 5.05, 2.15))
	_block("trim", Vector3(-7.5, 1.13, -168), Vector3(39.5, 0.36, 2.42))
	for x in [-19.5, -6.5, 5.5]:
		_block("iron", Vector3(x, -2.18, -168.15), Vector3(7.5, 0.18, 2.55))
	for point: Vector3 in [Vector3(-19.1, 1.9, -16), Vector3(19.2, 1.9, -32),
		Vector3(-13.5, 0.3, -74), Vector3(34, 0.3, -101), Vector3(-34, -1.3, -149),
		Vector3(19.1, -1.3, -176), Vector3(6, -1.3, -183.5)]:
		Evidence.lantern(self, point)


func _refresh_machinery() -> void:
	for id: String in CONTROLS:
		var control: Array = CONTROLS[id]
		var step: int = _settings[id]
		_readings[id].text = "%s · %s" % [control[2], control[3][step]]
		_dials[id].rotation.y = step * TAU / control[3].size()
	for id: String in _gates:
		var gate: Node3D = _gates[id]
		gate.position.y = float(gate.get_meta("base_y")) + (3.4 if Quest.passed(_stage, id) else 0.0)
	var intake_ready := ready_for(INTAKE).is_empty()
	var balance_ready := ready_for(BALANCE).is_empty()
	var outlet_ready := ready_for(DELIVERY).is_empty()
	_readings[INTAKE].text = "Intake glass · Delivery" if intake_ready else (
		"Intake glass · Clear" if _settings[RINSE] else "Intake glass · Silt")
	var loads := _surge_loads() if _settings[LOAD_TEST] > 0 else _base_loads()
	_readings[BALANCE].text = "Counterweights · %d west / %d east" % [loads.x, loads.y]
	_readings[DELIVERY].text = "Outlet test · Three marks" if outlet_ready else "Outlet test · Unproved"
	_water[INTAKE].position.y = 1.08 if intake_ready else (0.72 if _settings[RINSE] else 0.45)
	_water[BALANCE].position.y = -0.65 if balance_ready else -1.25
	_water[DELIVERY].position.y = -2.27 if outlet_ready else -2.8
	_beams[BALANCE].rotation.z = clampf(float(loads.y - loads.x) * 0.037, -0.18, 0.18)


func _pedestal(point: Vector3, offset: Vector3, detail: String) -> Node3D:
	# Keep the approach clear on both sides of the target pad.
	var base := point + offset
	_block("stone", base + Vector3.UP * 0.39, Vector3(1.26, 0.78, 0.82))
	_block("trim", base + Vector3.UP * 0.82, Vector3(1.37, 0.12, 0.94))
	_collider(_solid, base + Vector3.UP * 0.40, Vector3(1.27, 0.81, 0.88))
	return Evidence.build(self, base + Vector3.UP * 0.88, detail)


func _gate(stage: String, point: Vector3) -> void:
	var gate := StaticBody3D.new()
	gate.name = "IntakeBulkhead" if stage == INTAKE else "BalanceBulkhead"
	gate.collision_mask = 0
	gate.position = point
	gate.set_meta("base_y", point.y)
	add_child(gate)
	for x in range(-9, 10):
		var bar := _mesh(gate, _box, _materials.iron, Vector3(x * 0.42, 1.36, 0))
		bar.scale = Vector3(0.14, 2.83, 0.21)
	for y in [0.26, 1.4, 2.59]:
		var rib := _mesh(gate, _box, _materials.copper, Vector3(0, y, 0.08))
		rib.scale = Vector3(7.96, 0.19, 0.28)
	_collider(gate, Vector3(0, 1.35, 0), Vector3(8.15, 2.85, 0.24))
	_block("stone", point + Vector3(0, 3.18, 0), Vector3(9.8, 0.45, 1.04))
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
	material.set_shader_parameter("motion", 0.3)
	_water[id] = _mesh(self, tool.commit(), material, Vector3(0, y, 0))


func _build_floor() -> void:
	var ground := PackedVector3Array()
	for index in _room_ids.size():
		var id: String = _room_ids[index]
		var room: Array = ROOMS[id]
		var corners := _corners(room[0])
		_routes.add_point(index, room[0].get_center())
		var finish: String = {INTAKE: "intake", BALANCE: "balance", DELIVERY: "delivery"}[room[2]]
		var tool := _batch("bridge" if id.ends_with("_bridge") else finish)
		for corner in [0, 1, 2, 0, 2, 3]:
			var point := _point(room, corners[corner])
			tool.set_normal(Vector3(0, 1, -room[1].y).normalized())
			tool.set_uv(corners[corner] * 0.37)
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
		if opening.x - start > 0.001: _parapet(room, from.lerp(to, start), from.lerp(to, opening.x))
		start = maxf(start, opening.y)
	if start < 0.999: _parapet(room, from.lerp(to, start), to)


func _parapet(room: Array, from: Vector2, to: Vector2) -> void:
	var a := _point(room, from)
	var b := _point(room, to)
	var direction := (b - a).normalized()
	var inside := Vector3(-direction.z, 0, direction.x).normalized()
	var basis := Basis(direction, inside.cross(direction), inside)
	var center := (a + b) * 0.5 - inside * 0.20
	var span := a.distance_to(b)
	_collider(_solid, center + Vector3.UP * 1.1, Vector3(span + 0.12, 2.8, 0.45), basis)
	_block("stone", center + Vector3.UP * 0.19, Vector3(span + 0.12, 0.75, 0.43), basis)
	_block("trim", center + Vector3.UP * 0.57, Vector3(span + 0.14, 0.13, 0.58), basis)
	var support_count := maxi(1, floori(span / 13.0))
	for index in support_count:
		var foot := a.lerp(b, (index + 0.5) / support_count) - inside * 0.26
		_block("iron", foot + Vector3.UP * 0.63, Vector3(0.24, 1.17, 0.45), basis)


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
	air.background_color = Color("293941")
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color("caddd7")
	air.ambient_light_energy = 0.68
	air.fog_enabled = true
	air.fog_light_color = air.background_color
	air.fog_density = 0.016
	var world := WorldEnvironment.new()
	world.environment = air
	add_child(world)
	var wash := DirectionalLight3D.new()
	wash.rotation_degrees = Vector3(-59, -35, 0)
	wash.light_color = Color("a6c8d7")
	wash.light_energy = 0.47
	add_child(wash)


func _sign(point: Vector3, content: String, colour: Color) -> Label3D:
	var label := Label3D.new()
	label.position = point
	label.font = FONT
	label.font_size = 34
	label.pixel_size = 0.013
	label.modulate = colour
	label.outline_modulate = Color("1c292a")
	label.outline_size = 5
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.text = content
	add_child(label)
	return label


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
