extends Node3D
## Physical stations along the river survey. The quest checkpoint controls
## the visible position of each mechanism even after it streams out.

const Art := preload("res://src/world/authored_settlement_art.gd")
const CoastalPlan := preload("res://src/world/coastal_plan.gd")
const Evidence := preload("res://src/world/evidence_props.gd")
const Quest := preload("res://src/game/authored_quest.gd")
const SAMPLE_SPACING := float(CoastalPlan.TERRAIN_SAMPLE_SPACING)
const LOAD_DISTANCE := 92.0
const RELEASE_DISTANCE := 132.0

const WOOD := Color("534638")
const OLD_WOOD := Color("8b7352")
const STONE := Color("6c706a")
const COPING := Color("a49f89")
const IRON := Color("344143")
const BRASS := Color("c99954")
const MARK := Color("ebd1a2")
const FLOW := Color("4a8582")
const LIMIT := Color("c7644c")
const GALLERY_OFFSET := Vector2(7.25, 10.1)

# Offsets keep placements tied to the same landmarks as the atlas.
const STATIONS := {
	"relay_tally": ["river_bridge", Vector2(6.6, 2.45)],
	"causeway_staff": ["saltfen_causeway", Vector2(-8, 2)],
	"causeway_outfall": ["saltfen_causeway", Vector2(-29, 19)],
	"mirecross_pilot": ["mirecross", Vector2(-14, 12)],
	"larchglass_jam": ["larchglass_grove", Vector2(-8, -7)],
	"larchglass_feeder": ["larchglass_grove", Vector2(-26, -26)],
	"stillmere_bypass": ["stillmere_outlook", Vector2(-7, -9)],
	"stillmere_brake": ["stillmere_outlook", Vector2(4, -26)],
	"pressure_gallery_entry": ["stillmere_outlook", GALLERY_OFFSET],
	"reedharbor_sounding": ["reedharbor", Vector2(-19, -31.8)],
}
const PIER_HEAD := Vector2(-19, -18)
const PIER_TURN := Vector2(-19, -10)
const PIER_PATH_OUT := Vector2(-17.8, -5.8)
const PIER_PATH_IN := Vector2(-10, -5.7)

var geography: RefCounted
var _catalogue := {}
var _active := {}
var _mechanisms := {}
var _stage := ""
var _fourth_lamp: Node3D


func _ready() -> void:
	for landmark: Dictionary in geography.landmarks():
		_catalogue[landmark.id] = landmark.point


func site(id: String) -> String:
	return STATIONS[id][0] if STATIONS.has(id) else ""


func anchor(id: String) -> Vector3:
	if not STATIONS.has(id):
		return Vector3.INF
	return to_global(_foot(id) + Vector3.UP * 0.12)


func pin_anchor(id: String) -> Vector3:
	if not _active.has(id): return Vector3.INF
	var station: Node3D = _active[id]
	if id == Quest.RELAY_TALLY: return station.to_global(Vector3(0, 1.27, 0.31))
	if id == "pressure_gallery_entry":
		var hatch: Node3D = _mechanisms[id].moving
		return hatch.global_position + Vector3.UP * 1.15
	# The inverted lamp is already positioned over the active mechanism.
	if id == _stage and is_instance_valid(_fourth_lamp) and _fourth_lamp.visible:
		return _fourth_lamp.global_position
	return Vector3.INF


func set_quest_stage(stage: String) -> void:
	_stage = stage
	for id: String in _mechanisms:
		_apply_mechanism(id)
	_place_lamp()


# The reflection in Iven’s tally hangs upside down in the air at the next
# flood control. Only one can be present, even at sites with two mechanisms.
func _place_lamp() -> void:
	if not _active.has(_stage) or _stage == Quest.RELAY_TALLY or not Quest.STAGES.has(_stage):
		if _fourth_lamp: _fourth_lamp.hide()
		return
	if not _fourth_lamp:
		_fourth_lamp = Evidence.lantern(self, Vector3.ZERO)
		_fourth_lamp.name = "FourthLamp"
		_fourth_lamp.rotation.z = PI
		var light := OmniLight3D.new()
		light.position.y = 0.38
		light.light_color = Evidence.LANTERN_LIGHT
		light.light_energy = 1.65
		light.omni_range = 4.8
		_fourth_lamp.add_child(light)
	var station: Node3D = _active[_stage]
	var offset := Vector3(0, 3.11, -1.20)
	if _stage == Quest.REEDHARBOR_SOUNDING: offset = Vector3(0.91, 3.06, -0.25)
	_fourth_lamp.position = station.position + offset
	_fourth_lamp.show()


func update_nearby(point: Vector2, immediate: bool = false) -> void:
	for id: String in _active.keys():
		var centre: Vector2 = _catalogue[site(id)] + STATIONS[id][1]
		if point.distance_squared_to(centre) < RELEASE_DISTANCE * RELEASE_DISTANCE:
			continue
		var station: Node3D = _active[id]
		remove_child(station)
		station.queue_free()
		_active.erase(id)
		_mechanisms.erase(id)
		if id == _stage: _place_lamp()
	for id: String in STATIONS:
		if _active.has(id):
			continue
		var centre: Vector2 = _catalogue[site(id)] + STATIONS[id][1]
		if point.distance_squared_to(centre) > LOAD_DISTANCE * LOAD_DISTANCE:
			continue
		_mount(id)
		if id == _stage: _place_lamp()
		if not immediate:
			break


func guidance_path(id: String, from: Vector3) -> Vector3:
	var local := to_local(from)
	var point := Vector2(local.x, local.z)
	var harbour: Vector2 = _catalogue.reedharbor
	var shore := point - harbour
	if id != "reedharbor_sounding" and _on_pier(shore):
		return to_global(_ground(harbour + PIER_TURN) + Vector3.UP * 0.25)
	if id == "reedharbor_sounding" and shore.length_squared() < 36.0 * 36.0:
		if _on_pier(shore):
			return anchor(id)
		return to_global(_ground(harbour + _approach_pier(shore)) + Vector3.UP * 0.25)
	if id == "causeway_outfall":
		var saltfen: Vector2 = _catalogue.saltfen_causeway
		var offset := point - saltfen
		if offset.length_squared() < 39.0 * 39.0:
			if offset.x > -14.5:
				return to_global(_ground(saltfen + Vector2(-16, 11)) + Vector3.UP * 0.20)
			return anchor(id)
	if id == "larchglass_feeder":
		var grove: Vector2 = _catalogue.larchglass_grove
		var offset := point - grove
		if offset.length_squared() < 39.0 * 39.0:
			if offset.x > -15.0:
				return to_global(_ground(grove + Vector2(-16.5, -12)) + Vector3.UP * 0.20)
			return anchor(id)
	if id == "mirecross_pilot":
		var mirecross: Vector2 = _catalogue.mirecross
		var offset := point - mirecross
		# Approach on the north side of the stilt dock before turning
		# toward the gate. The projected line from the road cuts its rail.
		if offset.length_squared() < 32.0 * 32.0 and offset.x > -10.0:
			var turn := Vector2(offset.x, 5.2) if offset.y > 7.0 else Vector2(-11.6, 5.2)
			return to_global(_ground(mirecross + turn) + Vector3.UP * 0.20)
	if id == "pressure_gallery_entry":
		var portal: Vector2 = _catalogue.stillmere_outlook + GALLERY_OFFSET
		var offset := point - portal
		if offset.length_squared() < 44.0 * 44.0 and offset.y < 1.6:
			# Stay on the graded side of the pad and round the west wing.
			var turn := Vector2(-3.65, 3.2)
			if offset.x > -2.8:
				turn.y = -4.3
				if offset.y > -3.2:
					turn.x = offset.x
			return to_global(_ground(portal + turn) + Vector3.UP * 0.20)
	return Vector3.INF


func _on_pier(offset: Vector2) -> bool:
	return offset.y < PIER_HEAD.y + 0.60 and offset.y > -34.0 and absf(offset.x - PIER_HEAD.x) < 1.65


func _approach_pier(offset: Vector2) -> Vector2:
	if absf(offset.x - PIER_HEAD.x) < 0.64 and offset.y < PIER_TURN.y + 0.48:
		return PIER_HEAD - Vector2(0, 0.6)
	if offset.x <= -17.5:
		return PIER_TURN
	if offset.y < -6.0 and offset.x > -9.0:
		return PIER_PATH_IN
	return PIER_PATH_OUT


func _foot(id: String) -> Vector3:
	var position: Vector2 = _catalogue[site(id)] + STATIONS[id][1]
	if id == "relay_tally":
		return Vector3(position.x, 4.8, position.y)
	if id == "reedharbor_sounding":
		return Vector3(position.x, 53.8, position.y)
	return _ground(position)


func _ground(point: Vector2) -> Vector3:
	# The detailed terrain query and current rendered collider sample
	# different points. Match the collider’s diagonal within a height cell.
	var corner := (point / SAMPLE_SPACING).floor() * SAMPLE_SPACING
	var unit := (point - corner) / SAMPLE_SPACING
	var across := corner.x + SAMPLE_SPACING
	var along := corner.y + SAMPLE_SPACING
	var east: float = geography.height_at(across, corner.y)
	var south: float = geography.height_at(corner.x, along)
	var height: float
	if unit.x + unit.y <= 1.0:
		var northwest: float = geography.height_at(corner.x, corner.y)
		height = northwest * (1.0 - unit.x - unit.y) + east * unit.x + south * unit.y
	else:
		var southeast: float = geography.height_at(across, along)
		height = southeast * (unit.x + unit.y - 1.0) + east * (1.0 - unit.y) + south * (1.0 - unit.x)
	return Vector3(point.x, height, point.y)


func _mount(id: String) -> void:
	var station := Node3D.new()
	station.name = id.to_pascal_case()
	station.position = _foot(id)
	add_child(station)
	_active[id] = station
	var art := Art.new(station)
	match id:
		"relay_tally":
			_tally(art)
		"causeway_staff":
			_staff(art)
		"causeway_outfall":
			_gate(art, id, Color("64807a"))
		"mirecross_pilot":
			_gate(art, id, Color("627062"), true)
		"larchglass_jam":
			_jam(art)
		"larchglass_feeder":
			_flume(art)
		"stillmere_bypass":
			_gate(art, id, Color("769293"))
		"stillmere_brake":
			_brake(art)
		"pressure_gallery_entry":
			_gallery_entry(art)
		"reedharbor_sounding":
			_sounder(art)
	art.finish()
	if _mechanisms.has(id):
		_apply_mechanism(id)


func _tally(art: RefCounted) -> void:
	# Board is recessed into the bridge rail and faces traffic on the span.
	art.box(Vector3(0, 0.92, 0.42), Vector3(1.11, 0.70, 0.19), WOOD)
	art.box(Vector3(0, 0.92, 0.31), Vector3(1.01, 0.60, 0.05), OLD_WOOD)
	for notch in 5:
		var height := 0.71 + notch * 0.105
		art.box(Vector3(-0.18 + (notch % 2) * 0.09, height, 0.275), Vector3(0.52, 0.022, 0.02), MARK)
	var warning := Node3D.new()
	warning.name = "TidewatchWarningBoard"
	warning.position = Vector3(2.1, 0.04, 0.33)
	art.site.add_child(warning)
	var notice := Art.new(warning)
	notice.box(Vector3(0, 1.00, 0), Vector3(1.48, 0.68, 0.12), WOOD)
	notice.box(Vector3(0, 1.00, -0.07), Vector3(1.38, 0.57, 0.04), LIMIT.darkened(0.36))
	notice.box(Vector3(0, 0.72, -0.10), Vector3(1.37, 0.06, 0.07), MARK)
	# A painted chevron points uphill when the warning is raised.
	for side in [-1, 1]:
		notice.box(Vector3(side * 0.19, 1.00, -0.10), Vector3(0.51, 0.08, 0.04),
			MARK, Basis(Vector3.FORWARD, side * 0.69))
	notice.finish()
	_mechanisms.relay_tally = {"signal": warning, "completed_stage": Quest.TIDEWATCH}


func _staff(art: RefCounted) -> void:
	art.box(Vector3(0, 0.08, -0.75), Vector3(0.94, 0.28, 0.94), STONE)
	art.box(Vector3(0, 0.93, -0.75), Vector3(0.22, 1.86, 0.20), BRASS)
	for notch in 5:
		var end := 0.17 if notch % 2 == 0 else 0.05
		var height := 0.48 + notch * 0.23
		var tint := IRON
		if notch == 4:
			tint = LIMIT
			# Double notch at the limit, with the float resting on the waterline.
			art.box(Vector3(end, height + 0.10, -0.635), Vector3(0.52, 0.054, 0.055), tint)
		elif notch == 2:
			tint = FLOW.lightened(0.49)
			art.box(Vector3(-0.47, height, -0.75), Vector3(0.29, 0.14, 0.26), tint)
		art.box(Vector3(end, height, -0.635), Vector3(0.52, 0.054, 0.055), tint)
	art.box(Vector3(-0.47, 0.48, -0.75), Vector3(0.12, 0.94, 0.15), IRON)
	art.box(Vector3(-0.47, 0.57, -0.66), Vector3(0.071, 0.74, 0.056), FLOW.lightened(0.36))
	art.box(Vector3(-0.26, 0.10, -0.75), Vector3(0.50, 0.13, 0.13), IRON)


func _gate(art: RefCounted, id: String, trim: Color, channel := false) -> void:
	var head := Vector3(0, 1.24, -0.94)
	for side in [-1.0, 1.0]:
		var pier := Vector3(side * 1.24, 0.59, -1.32)
		art.box(pier, Vector3(0.52, 1.77, 1.32), STONE)
		art.box(pier + Vector3.UP * 0.88, Vector3(0.64, 0.14, 1.47), trim)
	art.box(Vector3(0, -0.06, -1.30), Vector3(2.93, 0.23, 1.25), COPING)
	art.box(Vector3(0, 1.56, -1.31), Vector3(3.08, 0.30, 0.40), WOOD if channel else IRON)
	var gate := Node3D.new()
	gate.position = Vector3(0, 0.49, -1.23)
	art.site.add_child(gate)
	var slats := Art.new(gate)
	for blade in 7:
		var x := (blade - 3) * 0.27
		slats.box(Vector3(x, 0.02, 0), Vector3(0.24, 1.38, 0.16), WOOD if channel else IRON)
		slats.box(Vector3(x, -0.51, 0.11), Vector3(0.19, 0.11, 0.11), trim)
	slats.finish()
	var wheel := _wheel(art.site, head, 0.38, BRASS)
	_mechanisms[id] = {"moving": gate, "rise": 0.79, "wheel": wheel}


func _jam(art: RefCounted) -> void:
	var start := Vector3(-0.34, 0.32, -1.30)
	var jam := Node3D.new()
	jam.position = start
	art.site.add_child(jam)
	var beams := Art.new(jam)
	for row in 3:
		var lean := Basis(Vector3.FORWARD, 0.14 - row * 0.18)
		beams.box(Vector3(-0.15 + row * 0.11, row * 0.24, 0), Vector3(2.95, 0.24, 0.36),
			WOOD.lightened(0.14 * row), lean)
	beams.finish()
	art.box(start + Vector3(0, -0.36, 0), Vector3(3.58, 0.24, 1.20), STONE)
	_mechanisms.larchglass_jam = {"moving": jam, "closed": start,
		"open": start + Vector3(-1.11, -0.19, -0.60), "yaw": -0.94}


func _flume(art: RefCounted) -> void:
	# The control drives a visible drop gate under a timber flume.
	_gate(art, "larchglass_feeder", Color("77917d"), true)
	for x in [-2.7, -0.5, 1.7]:
		for z in [-3.58, -5.65]:
			art.box(Vector3(x, 0.41, z), Vector3(0.22, 1.89, 0.23), WOOD)
	for z in [-3.58, -5.65]:
		art.box(Vector3(-0.5, 0.89, z), Vector3(5.03, 0.21, 0.26), OLD_WOOD)
	art.box(Vector3(-0.5, 1.0, -4.7), Vector3(5.09, 0.15, 2.25), WOOD)
	art.box(Vector3(-0.5, 1.09, -4.7), Vector3(4.97, 0.028, 1.00), IRON)
	var flow := BoxMesh.new()
	flow.size = Vector3(4.97, 0.04, 0.98)
	_mechanisms.larchglass_feeder.flow = _visual(art.site, flow, Vector3(-0.5, 1.14, -4.7), FLOW)


func _brake(art: RefCounted) -> void:
	var drum := Vector3(0, 1.12, -1.21)
	for side in [-1.0, 1.0]:
		var offset := Vector3(side * 1.06, 0, -1.34)
		art.box(offset + Vector3.UP * 0.56, Vector3(0.41, 1.29, 0.79), STONE)
		art.box(offset + Vector3.UP * 1.16, Vector3(0.49, 0.16, 0.85), COPING)
	art.box(Vector3(0, 0.07, -1.34), Vector3(2.62, 0.26, 1.15), STONE)
	var body := CylinderMesh.new()
	body.top_radius = 0.46
	body.bottom_radius = 0.46
	body.height = 1.82
	var axle := _visual(art.site, body, drum, IRON)
	axle.rotation.z = PI / 2.0
	var wheel := _wheel(art.site, Vector3(0, 1.24, -0.42), 0.48, BRASS)
	var counterweight := BoxMesh.new()
	counterweight.size = Vector3(0.49, 0.65, 0.42)
	var mass := _visual(art.site, counterweight, Vector3(0, 0.41, -2.02), STONE)
	_mechanisms.stillmere_brake = {"moving": mass, "rise": 0.66, "wheel": wheel}


func _sounder(art: RefCounted) -> void:
	var foot := Vector3(0.91, 0, -0.25)
	art.box(foot + Vector3.UP * 0.78, Vector3(0.14, 1.62, 0.15), WOOD)
	art.box(foot + Vector3(0.35, 1.61, 0), Vector3(0.80, 0.10, 0.14), OLD_WOOD)
	art.box(foot + Vector3(-0.11, 0.91, 0), Vector3(0.10, 0.77, 0.31), BRASS)
	for tick in 5:
		art.box(foot + Vector3(-0.17, 0.59 + tick * 0.15, 0), Vector3(0.03, 0.034, 0.26), IRON)
	var cord := CylinderMesh.new()
	cord.top_radius = 0.021
	cord.bottom_radius = 0.021
	cord.height = 1.86
	var line := Node3D.new()
	line.position = foot + Vector3(0.66, 0.67, 0)
	art.site.add_child(line)
	_visual(line, cord, Vector3.ZERO, OLD_WOOD)
	var plummet := PrismMesh.new()
	plummet.size = Vector3(0.19, 0.30, 0.18)
	var weight := _visual(line, plummet, Vector3(0, -0.93, 0), BRASS)
	weight.rotation.z = PI
	var wheel := _wheel(art.site, foot + Vector3(-0.20, 1.18, 0.10), 0.24, COPING)
	_mechanisms.reedharbor_sounding = {"moving": line, "rise": -1.82, "wheel": wheel}


func _gallery_entry(art: RefCounted) -> void:
	# The lakeward pressure gallery sits beneath a pitched slate cap. The
	# entry threshold is on the south face, in front of the metalwork.
	for side in [-1.0, 1.0]:
		var base := Vector3(side * 1.89, 0, -1.33)
		art.box(base + Vector3.UP * 1.05, Vector3(0.82, 2.24, 2.66), STONE)
		art.solid(base + Vector3.UP * 1.05, Vector3(0.78, 2.17, 2.59))
		art.box(base + Vector3(0, 1.55, 1.36), Vector3(0.90, 0.13, 0.18), COPING)
		art.box(base + Vector3(0, 0.33, 1.35), Vector3(0.91, 0.18, 0.20), COPING)
		art.box(base + Vector3(0, 1.42, 1.40), Vector3(0.15, 0.24, 0.16), BRASS)
	art.solid(Vector3(0, 1.04, -2.08), Vector3(3.34, 2.10, 0.40))
	art.box(Vector3(0, 1.05, -2.04), Vector3(3.41, 2.12, 0.40), IRON.darkened(0.37))
	art.box(Vector3(0, 2.27, -1.44), Vector3(4.53, 0.28, 2.88), COPING)
	art.pitch_roof(Vector3(0, 2.39, -1.45), 4.65, 3.05, 0.70, Color("4c6267"))
	art.box(Vector3(0, 0.035, -0.02), Vector3(3.09, 0.055, 0.92), COPING)
	var hatch := Node3D.new()
	hatch.position = Vector3(0, 1.04, -1.52)
	art.site.add_child(hatch)
	var grate := Art.new(hatch)
	for bar in range(-5, 6):
		grate.box(Vector3(bar * 0.255, 0, 0), Vector3(0.10, 2.04, 0.15), IRON)
	for rise in [-0.78, 0.38, 0.85]:
		grate.box(Vector3(0, rise, 0.09), Vector3(2.84, 0.12, 0.09), IRON)
	grate.finish()
	_mechanisms.pressure_gallery_entry = {"moving": hatch, "rise": 2.12,
		"completed_stage": Quest.STILLMERE_BRAKE}


func _wheel(parent: Node3D, at: Vector3, radius: float, colour: Color) -> Node3D:
	var hub := Node3D.new()
	hub.position = at
	parent.add_child(hub)
	var radius_step := 0.056
	var rim := TorusMesh.new()
	rim.inner_radius = radius - radius_step
	rim.outer_radius = radius + radius_step
	rim.rings = 12
	rim.ring_segments = 8
	var ring := _visual(hub, rim, Vector3.ZERO, colour)
	ring.rotation.x = PI * 0.5
	var art := Art.new(hub)
	for index in 3:
		var angle := index * PI / 3.0
		art.box(Vector3.ZERO, Vector3(0.054, radius * 2.0, 0.075), colour, Basis(Vector3.BACK, angle))
	art.finish()
	return hub


func _visual(parent: Node3D, mesh: Mesh, position: Vector3, colour: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.90
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = position
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _apply_mechanism(id: String) -> void:
	var state: Dictionary = _mechanisms[id]
	var moved := Quest.passed(_stage, state.get("completed_stage", id))
	if state.has("signal"):
		state.signal.visible = moved
		return
	var node: Node3D = state.moving
	if state.has("rise"):
		if not state.has("closed_y"):
			state.closed_y = node.position.y
		node.position.y = state.closed_y + (state.rise if moved else 0.0)
	else:
		node.position = state.open if moved else state.closed
		node.rotation.y = state.yaw if moved else 0.0
	if state.has("wheel"):
		state.wheel.rotation.z = PI / 4.0 if moved else 0.0
	if state.has("flow"):
		state.flow.visible = moved
