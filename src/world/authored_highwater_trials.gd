extends Node3D
## Highwater's keepers reused the same three devices for route lighting,
## flood calls and safe flow. Each operation leaves a physical result in the room.

const Quest = preload("res://src/game/authored_quest.gd")
const Evidence = preload("res://src/world/evidence_props.gd")
const FONT = preload("res://assets/fonts/Barlow-Regular.ttf")

const REFLECTOR := Quest.HEADWORKS_HUSH_REFLECTOR
const SIGNAL := Quest.HEADWORKS_HUSH_SIGNAL
const EXTRACTION := Quest.HEADWORKS_HUSH_EXTRACT
const RELIEF := Quest.HEADWORKS_RELIEF
const PRESSURE_TEST := Quest.HEADWORKS_SLUICE_TEST
const SIGNAL_ORDER := ["Rope", "Bell", "Lantern", "Reed", "Stone"]
const STARTING_PRESSURE := [9, 1, 2, 0]
const SAFE_PRESSURE := 3
const REPRIME := "headworks_equalizer_reset"
const MAX_RETURN_DIFFERENCE := 5
const TANKS := ["Hush", "West", "River", "Return"]

const AQUA := Color("a9efe0")
const AMBER := Color("ffcb85")
const PAPER := Color("fff1ca")
const IRON := Color("425457")
const STONE := Color("727c76")
const BRASS := Color("c48c4e")
const SIGNAL_COLOURS := {
	"Rope": Color("e6b983"), "Bell": Color("f4d276"), "Lantern": Color("b8f5e1"),
	"Reed": Color("aec38a"), "Stone": Color("bac4d4"),
}

const SOURCE := Vector2(-24.4, -9.6)
const RECEIVER := Vector2(-9.7, -9.6)
const OPTICAL_COURT := Rect2(-24.6, -12.6, 15.3, 11.1)
const MIRRORS := {
	"headworks_mirror_west": [Vector3(-21.8, 0.12, -9.6), "West high mirror"],
	"headworks_mirror_lower_west": [Vector3(-21.8, 0.12, -3.8), "West low mirror"],
	"headworks_mirror_lower_east": [Vector3(-12.2, 0.12, -3.8), "East low mirror"],
	"headworks_mirror_east": [Vector3(-12.2, 0.12, -9.6), "East high mirror"],
}
const SIGNAL_KEYS := {
	"headworks_signal_rope": [Vector3(-10.6, 0.12, -31.3), "Rope"],
	"headworks_signal_bell": [Vector3(-6.9, 0.12, -31.8), "Bell"],
	"headworks_signal_lantern": [Vector3(-3.2, 0.12, -31.8), "Lantern"],
	"headworks_signal_reed": [Vector3(-3.8, 0.12, -26.1), "Reed"],
	"headworks_signal_stone": [Vector3(-0.2, 0.12, -26.1), "Stone"],
	"headworks_signal_rewind": [Vector3(0.9, 0.12, -31.7), "Rewind"],
}
const RESCUE_KEYS := {
	"headworks_extract_baffle_west": [Vector3(16.7, 0.12, -29.3), "Pull the west shutter"],
	"headworks_extract_baffle_east": [Vector3(27, 0.12, -30.8), "Pull the east shutter"],
	"headworks_extract_ground": [Vector3(19.2, 0.12, -25.1), "Clip the earth strap into the stone shoe"],
	"headworks_extract_iron": [Vector3(25.8, 0.12, -24.5), "Clip the earth strap to the basin rail"],
}
const RELIEF_KEYS := {
	"headworks_relief_isolate": [Vector3(-12.2, -0.88, -19.2), "Intake stop"],
	"headworks_relief_bleed": [Vector3(-7.3, -0.88, -23.6), "Service bleed"],
	"headworks_relief_unlatch": [Vector3(-12.2, -0.88, -27.1), "Relief catch"],
}
const PRESSURE_KEYS := {
	REPRIME: [Vector3(-1.0, -0.88, -31.4), "Reprime the test"],
	"headworks_equalize_hush_west": [Vector3(-13.1, -0.88, -39.4), "Hush–West", Vector2i(0, 1)],
	"headworks_equalize_west_river": [Vector3(-12.0, -0.88, -34.5), "West–River", Vector2i(1, 2)],
	"headworks_equalize_river_return": [Vector3(-2.3, -0.88, -40.0), "River–Return", Vector2i(2, 3)],
	"headworks_equalize_return_hush": [Vector3(-4.1, -0.88, -33.4), "Return–Hush", Vector2i(3, 0)],
}
const CLUES := {
	"headworks_optics_plate": [REFLECTOR, Vector3(-23.3, 0.12, -1.9), "Inspect the survey diagram",
		"Follow the beam from the keeper lamp to the receiver by the east rail. High and low mirrors turn a beam through a right angle. The slant of the glass chooses the direction."],
	"headworks_watch_rules_plate": [SIGNAL, Vector3(-11.5, 0.12, -26.8), "Read the watch rules",
		"The rope sounds immediately before the bell. The reed sounds immediately before the stone. Each sign is used once."],
	"headworks_watch_echo_plate": [SIGNAL, Vector3(1.1, 0.12, -27.5), "Listen to Iven’s rehearsal",
		"Last time I put the lamp too early. The lantern comes after the bell. Stone starts or ends the call. Ring the whole call so I know it’s you."],
	"headworks_extract_plate": [EXTRACTION, Vector3(26.9, 0.12, -27.5), "Read the refuge rigging sign",
		"Lower the shutter facing the oncoming flow. Keep the rope off the wet rail. The stone shoe is bonded to bedrock and carries any Hush charge away from both of you."],
	"headworks_relief_plate": [RELIEF, Vector3(-9.0, -0.88, -19.0), "Read the relief instructions",
		"Stop the intake before opening the bleed. The bleed dumps trapped water into the service sump. Once the pressure glass falls to zero, the catch can be lifted by hand."],
	"headworks_equalizer_plate": [PRESSURE_TEST, Vector3(-15.0, -0.88, -32.1), "Read the balance instructions",
		"Balance every tank at three marks. Each valve evens the two tanks named on it. If their total is odd, the higher tank keeps the extra mark. The weak Return–Hush pipe refuses differences greater than five."],
}

var space_id := ""
var _stage := ""
var _mirrors := {}
var _mirror_faces := {}
var _beams: Array[MeshInstance3D] = []
var _receiver_glass: MeshInstance3D
var _receiver_label: Label3D
var _beam_reached := false
var _signal: Array[String] = []
var _signal_stamps := {}
var _signal_label: Label3D
var _rescue_shutter := false
var _rescue_grounded := false
var _rescue_flow: MeshInstance3D
var _rescue_strap: MeshInstance3D
var _rescue_label: Label3D
var _rescue_shutters := {}
var _rescue_markers: Array[Label3D] = []
var _relief_sealed := false
var _relief_bleeding := false
var _relief_unlatched := false
var _relief_labels := {}
var _pressure: Array[int] = []
var _columns: Array[MeshInstance3D] = []
var _pressure_labels: Array[Label3D] = []
var _pressure_pipes := {}

var _flat := {}
var _stone: StandardMaterial3D
var _iron: StandardMaterial3D
var _brass: StandardMaterial3D
var _box_mesh := BoxMesh.new()


func anchor(id: String) -> Vector3:
	if space_id == "headworks_hush":
		if MIRRORS.has(id): return MIRRORS[id][0]
		if SIGNAL_KEYS.has(id): return SIGNAL_KEYS[id][0]
		if RESCUE_KEYS.has(id): return RESCUE_KEYS[id][0]
	else:
		if RELIEF_KEYS.has(id): return RELIEF_KEYS[id][0]
		if PRESSURE_KEYS.has(id): return PRESSURE_KEYS[id][0]
	if CLUES.has(id) and _in_this_space(CLUES[id][0]):
		return CLUES[id][1]
	return Vector3.INF


func control_targets() -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	var keys := _controls()
	for id: String in keys:
		var action := "Turn "
		if _stage == SIGNAL: action = "Sound "
		elif _stage == PRESSURE_TEST: action = "Equalize "
		var prompt: String = action + keys[id][1]
		if id == "headworks_signal_rewind": prompt = "Rewind the last mark"
		elif id == REPRIME: prompt = "Reprime the test tanks"
		elif _stage == EXTRACTION: prompt = keys[id][1]
		targets.append({"id": id, "prompt": prompt, "position": anchor(id)})
	for id: String in CLUES:
		var clue: Array = CLUES[id]
		if clue[0] == _stage and _in_this_space(clue[0]):
			var target := {"id": id, "prompt": clue[2], "position": clue[1]}
			if id == "headworks_watch_echo_plate": target.speaker = "Iven’s echo"
			targets.append(target)
	return targets


func act_control(id: String) -> String:
	if CLUES.has(id) and CLUES[id][0] == _stage and _in_this_space(_stage):
		return CLUES[id][3]
	if not _controls().has(id): return ""
	match _stage:
		REFLECTOR:
			_mirrors[id] = not _mirrors[id]
			_refresh_optics()
			return "%s turned. %s" % [MIRRORS[id][1],
				"The receiver is lit." if _beam_reached else "Follow the beam to the dark receiver."]
		SIGNAL: return _sound_signal(id)
		EXTRACTION: return _prepare_extraction(id)
		RELIEF: return _set_relief(id)
		PRESSURE_TEST:
			if id == REPRIME:
				_pressure.assign(STARTING_PRESSURE)
				_refresh_pressure()
				return "The original head returns to all four glasses."
			return _equalize(id)
	return ""


func ready_for(id: String) -> String:
	if not _in_this_space(id): return ""
	match id:
		REFLECTOR:
			if not _beam_reached: return "The east receiver is dark. Follow the keeper lamp’s beam and turn the mirrors that send it away."
		SIGNAL:
			if _signal.size() < SIGNAL_ORDER.size():
				return "The watch call needs five different marks. Read the watch rules and listen to Iven’s rehearsal."
			for index in SIGNAL_ORDER.size():
				if _signal[index] != SIGNAL_ORDER[index]:
					return "The refuge does not answer. Check mark %d against the two plates. Rewind to correct it." % (index + 1)
		EXTRACTION:
			if not _rescue_shutter: return "The current pushes in from the west. Lower the shutter on that side."
			if not _rescue_grounded: return "The sluice shivers in the Hush. Bond the earth strap to the stone shoe before you move Iven."
		RELIEF:
			if not _relief_unlatched:
				return "The catch is seated. Isolate the intake, bleed the pressure, then lift the catch."
		PRESSURE_TEST:
			if not _balanced():
				if not _can_redistribute():
					return "The tank levels differ by too little for the valves to move water. Use Reprime to restart the test."
				return "Pressure is uneven. Equalize the paired tanks until every sight glass shows three marks."
	return ""


func set_quest_stage(stage: String) -> void:
	_stage = stage
	if space_id == "headworks_hush":
		if Quest.passed(stage, REFLECTOR):
			_mirrors["headworks_mirror_west"] = true
			_mirrors["headworks_mirror_lower_west"] = true
			_mirrors["headworks_mirror_lower_east"] = false
			_mirrors["headworks_mirror_east"] = false
		if Quest.passed(stage, SIGNAL):
			_signal.assign(SIGNAL_ORDER)
		if Quest.passed(stage, EXTRACTION):
			_rescue_shutter = true
			_rescue_grounded = true
		_refresh_optics()
		_refresh_signal()
		_refresh_rescue()
	else:
		if Quest.passed(stage, RELIEF):
			_relief_sealed = true
			_relief_bleeding = true
			_relief_unlatched = true
		if Quest.passed(stage, PRESSURE_TEST):
			_pressure.fill(SAFE_PRESSURE)
		_refresh_relief()
		_refresh_pressure()


func _ready() -> void:
	_stone = _material(STONE)
	_iron = _material(IRON)
	_brass = _material(BRASS)
	if space_id == "headworks_hush":
		_build_optics()
		_build_signal()
		_build_rescue()
	else:
		_pressure.assign(STARTING_PRESSURE)
		_build_relief()
		_build_equalizer()
	for id: String in CLUES:
		var row: Array = CLUES[id]
		if _in_this_space(row[0]):
			var at: Vector3 = row[1]
			var slab := at + Vector3(0, -0.12, -0.44)
			_box(slab + Vector3.UP * 0.38, Vector3(0.72, 0.77, 0.55), _stone)
			_box(slab + Vector3.UP * 0.82, Vector3(0.89, 0.12, 0.68), _brass)
			Evidence.build(self, slab + Vector3.UP * 0.89, "ledger")
			_sign(slab + Vector3.UP * 1.43, row[2].trim_prefix("Read the ").capitalize(), PAPER, 0.013)
	set_quest_stage(_stage)


func _in_this_space(stage: String) -> bool:
	if space_id == "headworks_hush":
		return stage in [REFLECTOR, SIGNAL, EXTRACTION]
	return stage in [RELIEF, PRESSURE_TEST]


func _controls() -> Dictionary:
	if not _in_this_space(_stage): return {}
	match _stage:
		REFLECTOR: return MIRRORS
		SIGNAL: return SIGNAL_KEYS
		EXTRACTION: return RESCUE_KEYS
		RELIEF: return RELIEF_KEYS
		PRESSURE_TEST: return PRESSURE_KEYS
	return {}


func _build_optics() -> void:
	var beacon := _as_beam(SOURCE)
	var receiver := _as_beam(RECEIVER)
	_box(beacon - Vector3.UP * 0.47, Vector3(0.29, 1.43, 0.3), _brass)
	_box(beacon, Vector3(0.45, 0.25, 0.43), _glow(AMBER))
	_sign(beacon + Vector3.UP * 0.89, "Keeper lamp", AMBER, 0.017)
	_box(receiver - Vector3.UP * 0.46, Vector3(0.23, 1.45, 0.43), _stone)
	_receiver_glass = _box(receiver, Vector3(0.25, 0.48, 0.51), _iron)
	_receiver_label = _sign(receiver + Vector3.UP * 0.89, "East receiver", PAPER, 0.017)
	for id: String in MIRRORS:
		_mirrors[id] = false
		var point: Vector3 = MIRRORS[id][0]
		_box(point + Vector3.UP * 0.41, Vector3(0.48, 0.83, 0.49), _stone)
		_box(point + Vector3.UP * 0.82, Vector3(0.57, 0.15, 0.58), _brass)
		_mirror_faces[id] = _box(point + Vector3.UP * 1.04, Vector3(0.73, 0.53, 0.14), _glow(AQUA.darkened(0.22)))
	for _index in MIRRORS.size() + 2:
		_beams.append(_box(Vector3.ZERO, Vector3.ONE, _glow(AMBER)))
		_beams.back().hide()


func _refresh_optics() -> void:
	var start := SOURCE
	var direction := Vector2.RIGHT
	_beam_reached = false
	for beam in _beams: beam.hide()
	for index in _beams.size():
		var length := _court_limit(start, direction)
		var next_mirror := ""
		for id: String in MIRRORS:
			var at: Vector3 = MIRRORS[id][0]
			var delta := Vector2(at.x, at.z) - start
			if absf(delta.cross(direction)) > 0.02: continue
			var ahead := delta.dot(direction)
			if ahead > 0.05 and ahead < length:
				next_mirror = id
				length = ahead
		var receiver_delta := RECEIVER - start
		var hits_receiver := absf(receiver_delta.cross(direction)) < 0.02 and receiver_delta.dot(direction) > 0.05 and receiver_delta.length() < length
		if hits_receiver:
			length = receiver_delta.length()
			_beam_reached = true
		var finish := start + direction * length
		var segment := _beams[index]
		segment.position = _as_beam((start + finish) * 0.5)
		segment.rotation.y = -direction.angle()
		segment.scale = Vector3(length, 0.048, 0.052)
		segment.show()
		if hits_receiver or next_mirror.is_empty(): break
		start = finish
		var slant := 1.0 if _mirrors[next_mirror] else -1.0
		direction = Vector2(direction.y, direction.x) * slant
	for id: String in _mirror_faces:
		_mirror_faces[id].rotation.y = -PI * 0.25 if _mirrors[id] else PI * 0.25
	_receiver_glass.material_override = _glow(AQUA) if _beam_reached else _iron
	_receiver_label.text = "East receiver · Lit" if _beam_reached else "East receiver · Dark"


func _court_limit(start: Vector2, direction: Vector2) -> float:
	if direction.x > 0: return OPTICAL_COURT.end.x - start.x
	if direction.x < 0: return start.x - OPTICAL_COURT.position.x
	if direction.y > 0: return OPTICAL_COURT.end.y - start.y
	return start.y - OPTICAL_COURT.position.y


func _as_beam(point: Vector2) -> Vector3:
	return Vector3(point.x, 1.16, point.y)


func _build_signal() -> void:
	for id: String in SIGNAL_KEYS:
		var key: Array = SIGNAL_KEYS[id]
		var at: Vector3 = key[0]
		var name: String = key[1]
		var tint: Color = SIGNAL_COLOURS.get(name, PAPER)
		_box(at + Vector3.UP * 0.32, Vector3(0.64, 0.69, 0.66), _stone)
		_box(at + Vector3.UP * 0.70, Vector3(0.78, 0.12, 0.77), _brass)
		_signal_stamps[name] = _stamp(at + Vector3.UP * 0.87, name, tint)
		_sign(at + Vector3.UP * 1.50, name, tint, 0.019)
	var tray := Vector3(-6.6, 0.38, -29.8)
	_box(tray, Vector3(2.87, 0.73, 0.45), _stone)
	_box(tray + Vector3.UP * 0.42, Vector3(3.05, 0.12, 0.65), _iron)
	_signal_label = _sign(tray + Vector3.UP * 1.43, "Call register", AQUA, 0.018)


func _stamp(at: Vector3, name: String, tint: Color) -> MeshInstance3D:
	if name == "Rope" or name == "Bell":
		var ring := TorusMesh.new()
		ring.inner_radius = 0.19
		ring.outer_radius = 0.29
		ring.rings = 12
		ring.ring_segments = 8
		var model := _mesh(ring, at, _glow(tint))
		if name == "Bell": model.rotation.x = PI * 0.5
		return model
	var size := Vector3(0.17, 0.49, 0.17) if name == "Reed" else Vector3(0.34, 0.33, 0.30)
	var block := _box(at, size, _glow(tint))
	if name == "Stone": block.rotation.y = PI * 0.25
	return block


func _sound_signal(id: String) -> String:
	var name: String = SIGNAL_KEYS[id][1]
	if id == "headworks_signal_rewind":
		if _signal.is_empty(): return "The register is already clear."
		var removed: String = _signal.pop_back()
		_refresh_signal()
		return "Rewound %s. %s" % [removed, _written_signal()]
	if _signal.has(name): return "%s is already in the call. Each mark is used once." % name
	_signal.append(name)
	_refresh_signal()
	return "Recorded %s. %s" % [name, _written_signal()]


func _refresh_signal() -> void:
	_signal_label.text = "Call register\n" + _written_signal()
	for name: String in _signal_stamps:
		var stamp: MeshInstance3D = _signal_stamps[name]
		var tint: Color = SIGNAL_COLOURS.get(name, PAPER)
		stamp.material_override = _glow(tint) if _signal.has(name) else _material_for(tint)


func _written_signal() -> String:
	var marks := _signal.duplicate()
	while marks.size() < SIGNAL_ORDER.size(): marks.append("—")
	return "  ·  ".join(marks)


func keeper_position() -> Vector3:
	if _rescue_grounded: return Vector3(21.4, 0, -23.8)
	if _rescue_shutter: return Vector3(21.6, 0, -26.0)
	return Vector3(23.3, 0, -28.4)


func _build_rescue() -> void:
	for id: String in ["headworks_extract_baffle_west", "headworks_extract_baffle_east"]:
		var at: Vector3 = RESCUE_KEYS[id][0]
		var side := -1.0 if id.ends_with("west") else 1.0
		var centre := at + Vector3(side * 0.75, 0, 0)
		for edge in [-0.76, 0.76]:
			_box(centre + Vector3(0, 0.92, edge), Vector3(0.20, 1.97, 0.20), _stone)
		_box(centre + Vector3.UP * 1.96, Vector3(0.28, 0.17, 1.79), _stone)
		_rescue_shutters[id] = _box(centre + Vector3.UP * 2.1, Vector3(0.25, 1.42, 1.39), _iron)
		_rescue_markers.append(_sign(at + Vector3.UP * 1.60,
			"West shutter" if side < 0 else "East shutter", PAPER, 0.018))
	var shoe: Vector3 = RESCUE_KEYS["headworks_extract_ground"][0]
	var rail: Vector3 = RESCUE_KEYS["headworks_extract_iron"][0]
	_box(shoe + Vector3.UP * 0.12, Vector3(0.79, 0.39, 0.72), _stone)
	_box(shoe + Vector3.UP * 0.39, Vector3(0.24, 0.12, 0.26), _brass)
	_box(rail + Vector3.UP * 0.47, Vector3(0.26, 0.95, 1.67), _iron)
	_rescue_markers.append(_sign(shoe + Vector3.UP * 1.48, "Stone shoe", PAPER, 0.018))
	_rescue_markers.append(_sign(rail + Vector3.UP * 1.48, "Wet rail", PAPER, 0.018))
	_rescue_flow = _box(Vector3(20, 0.43, -30.32), Vector3(8.42, 0.04, 0.22), _glow(AQUA))
	_rescue_strap = _box(Vector3(20.3, 0.70, -26.12), Vector3(2.90, 0.047, 0.047), _glow(AMBER))
	_rescue_strap.rotation.y = -0.55
	_rescue_label = _sign(Vector3(23.2, 1.96, -22.52), "Refuge tether", AQUA, 0.018)


func _prepare_extraction(id: String) -> String:
	match id:
		"headworks_extract_baffle_east":
			return "Mist is striking the west frame. Lower the west shutter to shelter Iven."
		"headworks_extract_baffle_west":
			if _rescue_shutter: return "The west shutter is already shielding the rope."
			_rescue_shutter = true
			_refresh_rescue()
			return "The current breaks against the shutter. Iven reaches the first tie. Ground the strap for the second."
		"headworks_extract_iron":
			return "The wet rail flashes. It runs into the basin. Use the shoe bonded to the stone."
		"headworks_extract_ground":
			if not _rescue_shutter: return "The flow is shaking the rope. Set the windward shutter before clipping the strap."
			if _rescue_grounded: return "The earth strap is already bonded to the rock."
			_rescue_grounded = true
			_refresh_rescue()
			return "The light drains into the rock. Iven makes it to the dry end of the tether."
	return ""


func _refresh_rescue() -> void:
	_rescue_shutters["headworks_extract_baffle_west"].position.y = 0.78 if _rescue_shutter else 2.22
	for label in _rescue_markers: label.visible = _stage == EXTRACTION
	_rescue_flow.visible = _stage == EXTRACTION and not _rescue_shutter
	_rescue_strap.visible = _stage == EXTRACTION or _rescue_grounded
	_rescue_strap.material_override = _glow(AQUA) if _rescue_grounded else _glow(AMBER)
	_rescue_label.visible = _stage == EXTRACTION or _rescue_grounded
	_rescue_label.text = "Refuge tether · Clear" if _rescue_grounded else (
		"Refuge tether · Ground the line" if _rescue_shutter else "Crossflow · From west")


func _build_relief() -> void:
	for id: String in RELIEF_KEYS:
		var row: Array = RELIEF_KEYS[id]
		var point: Vector3 = row[0]
		_wheel(point, _brass)
		_relief_labels[id] = _sign(point + Vector3.UP * 1.66, row[1], PAPER, 0.016)
	var port := Vector3(-15.15, -0.68, -25.35)
	_box(port + Vector3.UP * 0.43, Vector3(0.55, 1.19, 0.26), _iron)
	_relief_labels["glass"] = _sign(port + Vector3.UP * 1.74, "Relief pressure", AMBER, 0.016)


func _set_relief(id: String) -> String:
	match id:
		"headworks_relief_isolate":
			if _relief_unlatched: return "The catch is up. Keep the intake stopped for the lower test."
			if _relief_bleeding: return "The bleed is open. Close it before reopening the intake."
			_relief_sealed = not _relief_sealed
			_refresh_relief()
			return "Intake stopped. Open the service bleed next." if _relief_sealed else "Intake open. The vault is under pressure."
		"headworks_relief_bleed":
			if not _relief_sealed: return "Water is still entering. Stop the intake before opening the service bleed."
			if _relief_unlatched: return "The catch is up. Keep the bleed open until the test."
			_relief_bleeding = not _relief_bleeding
			_refresh_relief()
			return "Trapped water drains into the sump. The glass falls to zero." if _relief_bleeding else "The bleed is closed. Open it again to keep the catch depressurized."
		"headworks_relief_unlatch":
			if not _relief_bleeding: return "Pressure holds the catch down. The service bleed must be open."
			_relief_unlatched = true
			_refresh_relief()
			return "The relief catch lifts. The pressure valve is ready to turn."
	return ""


func _refresh_relief() -> void:
	_relief_labels["headworks_relief_isolate"].text = "Intake stop · %s" % ("Stopped" if _relief_sealed else "Open")
	_relief_labels["headworks_relief_bleed"].text = "Service bleed · %s" % ("Open" if _relief_bleeding else "Shut")
	_relief_labels["headworks_relief_unlatch"].text = "Relief catch · %s" % ("Up" if _relief_unlatched else "Seated")
	_relief_labels["glass"].text = "Relief pressure · %s" % ("Zero" if _relief_bleeding else "Six marks")


func _build_equalizer() -> void:
	for id: String in PRESSURE_KEYS:
		var row: Array = PRESSURE_KEYS[id]
		var point: Vector3 = row[0]
		_wheel(point, _brass)
		_sign(point + Vector3.UP * 1.74, row[1], PAPER, 0.019)
	var positions := [Vector3(-10.2, -1, -40.65), Vector3(-7.7, -1, -40.65),
		Vector3(-5.2, -1, -40.65), Vector3(0.7, -1, -40.65)]
	for index in TANKS.size():
		var point: Vector3 = positions[index]
		_box(point + Vector3.UP * 0.12, Vector3(1.23, 0.28, 1.04), _stone)
		_box(point + Vector3.UP * 0.88, Vector3(0.49, 1.52, 0.23), _iron)
		for height in range(1, 10):
			_box(point + Vector3(0.19, 0.20 + height * 0.13, 0.19), Vector3(0.29, 0.025, 0.04), _brass)
		_columns.append(_box(point + Vector3(0, 0.20, 0.16), Vector3(0.28, 1, 0.11), _glow(AQUA)))
		_pressure_labels.append(_sign(point + Vector3.UP * 1.96, TANKS[index], AQUA, 0.017))
	for id: String in PRESSURE_KEYS:
		if id == REPRIME: continue
		var pair: Vector2i = PRESSURE_KEYS[id][2]
		_pressure_pipes[id] = _join_pipe(positions[pair.x], positions[pair.y], id == "headworks_equalize_return_hush")


func _join_pipe(a: Vector3, b: Vector3, weak: bool) -> MeshInstance3D:
	var centre := (a + b) * 0.5 + Vector3(0, 0.26 if not weak else 0.36, 0.12 if not weak else -0.15)
	return _box(centre, Vector3(a.distance_to(b), 0.09, 0.14), _brass if not weak else _iron)


func _equalize(id: String) -> String:
	var pair: Vector2i = PRESSURE_KEYS[id][2]
	var label: String = PRESSURE_KEYS[id][1]
	var difference := absi(_pressure[pair.x] - _pressure[pair.y])
	if id == "headworks_equalize_return_hush" and difference > MAX_RETURN_DIFFERENCE:
		return "The Return–Hush interlock holds. The difference is %d marks. Bring it to five or below using the other valves." % difference
	if difference < 2:
		return "%s is already as even as it can get." % label
	var higher := pair.x if _pressure[pair.x] > _pressure[pair.y] else pair.y
	var lower := pair.y if higher == pair.x else pair.x
	@warning_ignore("integer_division")
	var transfer := difference / 2
	_pressure[higher] -= transfer
	_pressure[lower] += transfer
	_refresh_pressure()
	_pressure_pipes[id].material_override = _glow(AQUA)
	return "%s equalized to %d and %d marks." % [label, _pressure[pair.x], _pressure[pair.y]]


func _balanced() -> bool:
	return _pressure.count(SAFE_PRESSURE) == TANKS.size()


func _can_redistribute() -> bool:
	for id: String in _pressure_pipes:
		var pair: Vector2i = PRESSURE_KEYS[id][2]
		var difference := absi(_pressure[pair.x] - _pressure[pair.y])
		if difference < 2: continue
		if id == "headworks_equalize_return_hush" and difference > MAX_RETURN_DIFFERENCE: continue
		return true
	return false


func _refresh_pressure() -> void:
	for id: String in _pressure_pipes:
		_pressure_pipes[id].material_override = _iron if id == "headworks_equalize_return_hush" else _brass
	for index in TANKS.size():
		var column := _columns[index]
		var height := maxf(_pressure[index] * 0.13, 0.01)
		column.scale.y = height
		# The fixed tank base remains at -1.00. Only the fill moves.
		column.position.y = -0.80 + height * 0.5
		column.material_override = _glow(AQUA) if _pressure[index] == SAFE_PRESSURE else _glow(AMBER)
		_pressure_labels[index].text = "%s · %d" % [TANKS[index], _pressure[index]]


func _wheel(at: Vector3, material: StandardMaterial3D) -> void:
	_box(at + Vector3.UP * 0.46, Vector3(0.59, 0.95, 0.53), _stone)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.20
	torus.outer_radius = 0.29
	torus.rings = 12
	torus.ring_segments = 8
	var wheel := _mesh(torus, at + Vector3.UP * 1.02, material)
	wheel.rotation.x = PI * 0.5
	for turn in 3:
		var spoke := _box(wheel.position, Vector3(0.09, 0.54, 0.075), _iron)
		spoke.rotation.z = PI / 3.0 * turn


func _box(at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var block := _mesh(_box_mesh, at, material)
	block.scale = size
	return block


func _mesh(mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance


func _sign(at: Vector3, message: String, colour: Color, size: float) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.font = FONT
	label.text = message
	label.font_size = 34
	label.pixel_size = size
	label.modulate = colour
	label.outline_modulate = Color("19222a")
	label.outline_size = 7
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)
	return label


func _material(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.87
	return material


func _material_for(colour: Color) -> StandardMaterial3D:
	var key := colour.darkened(0.57)
	if not _flat.has(key): _flat[key] = _material(key)
	return _flat[key]


func _glow(colour: Color) -> StandardMaterial3D:
	if not _flat.has(colour): _flat[colour] = Evidence.unlit(colour)
	return _flat[colour]
