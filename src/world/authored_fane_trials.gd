extends Node3D
## Interactions in the Sunken Fane and its first reflection. The floor plan is
## shared with the existing interior. Only confirmed objectives change saves.

const Evidence = preload("res://src/world/evidence_props.gd")
const Quest = preload("res://src/game/authored_quest.gd")
const FONT = preload("res://assets/fonts/Barlow-Regular.ttf")
const INK := Color("17292b")
const STONE := Color("435255")
const BRASS := Color("c48c52")
const PAPER := Color("ffe6ab")
const AQUA := Color("a6f1dc")
const AMBER := Color("ffc081")
const SLATE := Color("b0cdd3")
const DARK_PIPE := Color("735b4a")

const RECORD := "fane_archive_record"
const PRESSURE := "fane_arch_pressure"
const OPTICS := "hush_lamp_focus"
const ECHO := "hush_echo_trial"
const BEACON := "hush_watch_beacon"

const STAGE_ANCHORS := {
	RECORD: Vector3(4.5, 0.1, -13.75),
	PRESSURE: Vector3(20.4, 0.1, -17.45),
	ECHO: Vector3(-0.85, 0.1, -25.15),
	BEACON: Vector3(4.7, 0.1, -26.9),
	"hush_shadow_guard": Vector3(24.0, 0.12, -12.5),
	"hush_shadow_spawn": Vector3(24.0, 0.12, -15.0),
}
const STAMPS := {
	"fane_stamp_low": [Vector3(-1.6, 0.1, -14.65), "Low water", "LOW"],
	"fane_stamp_reverse": [Vector3(-0.2, 0.1, -17.35), "River reversed", "RISE"],
	"fane_stamp_bell": [Vector3(2.4, 0.1, -17.35), "Warning bell", "BELL"],
	"fane_stamp_jam": [Vector3(4.8, 0.1, -17.35), "Sluice jammed", "JAM"],
	"fane_stamp_dark": [Vector3(7.2, 0.1, -17.35), "Lamp went dark", "DARK"],
}
const FLOOD_ORDER := ["LOW", "RISE", "BELL", "JAM", "DARK"]
const PRESSURE_SPACING := 1.8
const PRESSURE_ORIGIN := Vector3(15.3, 0.1, -19.25)
const FACES := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
# Each valve has a grid coordinate, a name, its unturned ports and its
# initial orientation. Connections have to line up on both banks.
const PIPES := {
	"fane_pipe_corner": [Vector2i(0, 0), "Upper elbow", [1, 2], 1],
	"fane_pipe_divider": [Vector2i(1, 0), "Divider", [1, 2, 3], 2],
	"fane_pipe_bleed": [Vector2i(2, 0), "Bleed", [1, 3], 1],
	"fane_pipe_intake": [Vector2i(0, 1), "Inlet elbow", [0, 3], 3],
	"fane_pipe_drop": [Vector2i(1, 1), "Drop", [0, 2], 1],
	"fane_pipe_return_bend": [Vector2i(1, 2), "Return elbow", [0, 1], 1],
	"fane_pipe_return": [Vector2i(2, 2), "Return", [1, 3], 3],
}
const OPTICAL := {
	"hush_optical_prism": [Vector3(-22.8, 0.1, -5.7), "Cairn prism", ["Water", "Mirror", "Stone"]],
	"hush_optical_mirror": [Vector3(-15.45, 0.1, -8.25), "Ground mirror", ["Bell", "Reeds", "Bent arch"]],
	"hush_optical_iris": [Vector3(-16.25, 0.1, -3.65), "Iris", ["Scattered", "Narrow"]],
}
const PHASES := ["Still", "Low", "Middle", "High"]
const BEACON_KEYS := {
	"hush_beacon_west": [Vector3(-6, 0.1, -26.5), "West", Vector3i(1, 1, 0)],
	"hush_beacon_east": [Vector3(1.6, 0.1, -23.2), "East", Vector3i(0, 1, 1)],
	"hush_beacon_mouth": [Vector3(3.0, 0.1, -28.15), "Mouth", Vector3i(-2, 0, 1)],
}
const ECHO_NAMES := ["Standing Stone", "Ferry Step", "Lantern Post"]

var space_id := "fane"
var _stage := ""
var _targets: Dictionary = {}
var _clues: Dictionary = {}
var _marks: Array[String] = []
var _rotations: Dictionary = {}
var _valves: Dictionary = {}
var _pipe_glints: Dictionary = {}
var _optical: Dictionary = {}
var _beams: Array[MeshInstance3D] = []
var _tuned_echo := 0
var _phase := Vector3i.ZERO
var _labels: Dictionary = {}
var _phase_labels: Dictionary = {}
var _lights: Dictionary = {}
var _sounds: Dictionary = {}
var _materials: Dictionary = {}
var _cube := BoxMesh.new()


func anchor(id: String) -> Vector3:
	if STAGE_ANCHORS.has(id): return STAGE_ANCHORS[id]
	return _targets.get(id, {}).get("position", Vector3.INF)


func control_targets() -> Array[Dictionary]:
	var visible: Array[Dictionary] = []
	for row: Dictionary in _targets.values():
		if row.stage == _stage: visible.append(row)
	return visible


func set_stage(stage: String) -> void:
	_stage = stage
	if space_id == "fane":
		if Quest.passed(stage, RECORD):
			_marks.assign(FLOOD_ORDER)
		if Quest.passed(stage, PRESSURE):
			for id in PIPES: _rotations[id] = 0
	else:
		if Quest.passed(stage, OPTICS):
			_optical["hush_optical_prism"] = 1
			_optical["hush_optical_mirror"] = 2
			_optical["hush_optical_iris"] = 1
		if Quest.passed(stage, ECHO): _tuned_echo = 2
		if Quest.passed(stage, BEACON): _phase = Vector3i(3, 1, 0)
	for owner_stage: String in _phase_labels:
		for label: Label3D in _phase_labels[owner_stage]:
			label.visible = owner_stage == _stage
	_refresh()


func ready_for(id: String) -> String:
	match id:
		RECORD:
			if _marks.size() < FLOOD_ORDER.size():
				return "The recorder needs five different stamps. Read the river register and keeper’s note, then enter the events from earliest to latest."
			if _marks != FLOOD_ORDER:
				return "The dates disagree with the archive. Check the notes, then use Clear the slate to try a fresh order."
		PRESSURE:
			var readings := _pipe_status()
			if not readings.leak.is_empty():
				return "Pressure escapes at %s. Align the ports along the route from the inlet." % readings.leak
			if not readings.bleed or not readings.returned:
				return "The arch stays shut until both the high bleed and low return receive pressure. The divider can feed both."
		OPTICS:
			if _optical.get("hush_optical_prism", 0) != 1:
				return "The receiver is dark. Send the prism beam toward the ground mirror."
			if _optical.get("hush_optical_mirror", 0) != 2:
				return "The reflected light misses the bent arch. Watch where the ground mirror sends it."
			if _optical.get("hush_optical_iris", 0) != 1:
				return "The beam reaches the arch but scatters. Narrow it with the iris."
		ECHO:
			if _tuned_echo != 2:
				return "The reflection breaks. Match Iven’s three notes and his account of what the river was doing."
		BEACON:
			if _phase != Vector3i(3, 1, 0):
				return "West must read High, East Low and Mouth Still. Current reading: %s." % _phase_text()
	return ""


func act_control(id: String) -> String:
	if not _targets.has(id) or _targets[id].stage != _stage:
		return ""
	if _clues.has(id):
		if _sounds.has(id): _sounds[id].play()
		return _clues[id]
	if STAMPS.has(id):
		var mark: String = STAMPS[id][2]
		if mark in _marks: return "That event is already stamped. Use Clear the slate for a new ordering."
		_marks.append(mark)
		_refresh_fane()
		return "Timeline: " + " → ".join(_marks)
	if id == "fane_clear_slate":
		_marks.clear()
		_refresh_fane()
		return "The slate is clear."
	if PIPES.has(id):
		_rotations[id] = (int(_rotations[id]) + 1) % 4
		_refresh_fane()
		return _read_pipes()
	if OPTICAL.has(id):
		var choices: Array = OPTICAL[id][2]
		var turned := (int(_optical[id]) + 1) % choices.size()
		_optical[id] = turned
		_refresh_hush()
		return "%s: %s" % [OPTICAL[id][1], choices[turned]]
	if id == "hush_echo_tuning":
		_tuned_echo = (_tuned_echo + 1) % ECHO_NAMES.size()
		_refresh_hush()
		return "Listening stone: " + ECHO_NAMES[_tuned_echo]
	if BEACON_KEYS.has(id):
		var delta: Vector3i = BEACON_KEYS[id][2]
		_phase = Vector3i(posmod(_phase.x + delta.x, 4), posmod(_phase.y + delta.y, 4), posmod(_phase.z + delta.z, 4))
		_refresh_hush()
		return _phase_text()
	return ""


func _ready() -> void:
	if space_id == "fane": _build_fane()
	else: _build_hush()
	_refresh()


func _build_fane() -> void:
	_clue("fane_archive_river_clue", RECORD, Vector3(-1.6, 0.1, -23.1), "River register",
		"At the day’s lowest mark the river still ran to sea. It started backing upstream before the watch rang the warning bell.")
	_clue("fane_archive_keeper_clue", RECORD, Vector3(7.5, 0.1, -21.7), "Keeper’s slate",
		"The warning bell sounded before silt seized the sluice. When the jam set in, the keeper’s lamp still burned. It failed as the water reached the glass.")
	for id in STAMPS:
		var row: Array = STAMPS[id]
		_target(id, RECORD, row[0], "Stamp " + row[1].to_lower())
		_pedestal(row[0], row[1], BRASS, 0.72, RECORD)
		_lights[id] = _box(row[0] + Vector3.UP * 0.79, Vector3(0.38, 0.12, 0.38), STONE)
	var clear_pad := Vector3(-0.25, 0.1, -20.85)
	_target("fane_clear_slate", RECORD, clear_pad, "Clear the slate")
	_pedestal(clear_pad, "Clear the slate", SLATE, 0.64, RECORD)
	_pedestal(Vector3(4.5, 0, -12.8), "Test the timeline", PAPER, 0.91, RECORD)
	_labels[RECORD] = _label(Vector3(4.5, 1.22, -13.2), "", PAPER, RECORD)
	_build_pressure_board()


func _build_pressure_board() -> void:
	var centre := PRESSURE_ORIGIN + Vector3(PRESSURE_SPACING, -0.07, PRESSURE_SPACING)
	_box(centre, Vector3(5.5, 0.16, 5.5), STONE)
	for id in PIPES:
		var row: Array = PIPES[id]
		var point := _pipe_point(row[0])
		_target(id, PRESSURE, point, "Turn " + row[1].to_lower())
		_rotations[id] = row[3]
		_box(point + Vector3.UP * 0.09, Vector3(1.58, 0.09, 1.58), INK)
		var rotor := Node3D.new()
		rotor.position = point + Vector3.UP * 0.17
		add_child(rotor)
		_valves[id] = rotor
		var glyphs: Array[MeshInstance3D] = []
		glyphs.append(_box(Vector3.ZERO, Vector3(0.34, 0.10, 0.34), DARK_PIPE, rotor))
		for face: int in row[2]:
			var direction := _direction(FACES[face])
			glyphs.append(_beam(Vector3.ZERO, direction * 0.80, 0.16, DARK_PIPE, rotor))
		_pipe_glints[id] = glyphs
	_label(Vector3(13.95, 0.48, -17.45), "Inlet", SLATE)
	_label(Vector3(20.15, 0.52, -19.5), "High bleed", AQUA)
	_label(Vector3(20.15, 0.52, -15.45), "Low return", AQUA)
	_clue("fane_pressure_clue", PRESSURE, Vector3(14.1, 0.1, -20.25), "Pressure diagram",
		"Join the inlet to the high bleed and the low return, both on the far side. Turn each brass tile to close the route. An unmatched port spills pressure. The three-port divider can feed both outlets at once.")
	_pedestal(Vector3(21.3, 0, -17.45), "Test the circuit", PAPER, 0.73, PRESSURE)
	_labels[PRESSURE] = _label(Vector3(21.05, 1.55, -17.45), "", PAPER, PRESSURE)


func _build_hush() -> void:
	_clue("hush_optical_clue", OPTICS, Vector3(-19.9, 0.1, -3.4), "Iven’s optical notes",
		"The bell and broken spar both cast shadows across the direct route. Turn the cairn prism toward the ground mirror. Only the bent arch catches that reflected beam. Use the iris when the edges of the light fray.")
	for id in OPTICAL:
		var row: Array = OPTICAL[id]
		_target(id, OPTICS, row[0], "Turn " + row[1].to_lower())
		_pedestal(row[0], "", AQUA)
		_labels[id] = _label(Vector3(row[0]) + Vector3.UP * 1.37, "", PAPER, OPTICS)
		_optical[id] = 0
	for index in 3:
		_beams.append(_box(Vector3.ZERO, Vector3.ONE, AQUA))
	# Raised mirror and arch receivers make the possible beam destinations readable.
	_pedestal(Vector3(-12.2, 0.1, -9.0), "Bent arch", AQUA, 0.8, OPTICS)
	_box(Vector3(-12.2, 1.25, -9.0), Vector3(0.75, 0.74, 0.20), BRASS)
	_box(Vector3(-12.2, 1.25, -9.0), Vector3(0.49, 0.51, 0.24), STONE)
	_lights["arch_receiver"] = _box(Vector3(-12.2, 1.25, -9.0), Vector3(0.26, 0.29, 0.28), INK)
	_build_echoes()
	_build_beacon()


func _build_echoes() -> void:
	_clue("hush_echo_rule_clue", ECHO, Vector3(-3.0, 0.1, -24.0), "Ear-stone",
		"Iven recorded three notes, low, high, low. A reflection can copy that sound without understanding the flood. Trust the one that also recalls what really happened to the river and the Hush.")
	_clue("hush_echo_stone_clue", ECHO, Vector3(-5, 0.1, -28.3), ECHO_NAMES[0],
		"High, high, low. I saw the river fall while the Hush rose, so I sounded the bell on the far bank.")
	_clue("hush_echo_stairs_clue", ECHO, Vector3(-0.4, 0.1, -28), ECHO_NAMES[1],
		"Low, high, low. The river rose, and the water in the Hush drew away as the arch warmed.")
	_clue("hush_echo_post_clue", ECHO, Vector3(3.85, 0.1, -29.35), ECHO_NAMES[2],
		"Low, high, low. Out on Alder Bridge the river fell. On this side the Hush was still climbing. I followed its rise to my shelter.")
	_echo_sound("hush_echo_stone_clue", [439.0, 439.0, 293.0])
	_echo_sound("hush_echo_stairs_clue", [293.0, 439.0, 293.0])
	_echo_sound("hush_echo_post_clue", [293.0, 439.0, 293.0])
	var tuning := Vector3(6.65, 0.1, -26.55)
	_target("hush_echo_tuning", ECHO, tuning, "Tune the listening stone")
	_pedestal(tuning, "", AQUA)
	_labels[ECHO] = _label(tuning + Vector3.UP * 1.37, "", PAPER, ECHO)


func _build_beacon() -> void:
	_clue("hush_beacon_clue", BEACON, Vector3(-3.6, 0.1, -27.9), "Keeper’s tuning plate",
		"West raises West and East.\nEast raises East and Mouth.\nMouth rises but drops West by two notes.\nThe notes loop Still, Low, Middle, High.\nSet West High, East Low and Mouth Still.")
	for id in BEACON_KEYS:
		var row: Array = BEACON_KEYS[id]
		var point: Vector3 = row[0]
		_target(id, BEACON, point, "Tune " + row[1].to_lower())
		_pedestal(point, "", AQUA)
		_labels[id] = _label(point + Vector3.UP * 1.37, "", PAPER, BEACON)
		_lights[id] = _box(point + Vector3.UP * 0.95, Vector3(0.24, 0.36, 0.24), INK)
	_pedestal(Vector3(4.7, 0, -25.7), "Keeper’s beacon", AQUA, 0.83, BEACON)
	_lights[BEACON] = _box(Vector3(4.7, 1.12, -25.7), Vector3(0.32, 0.49, 0.32), INK)


func _refresh() -> void:
	if space_id == "fane": _refresh_fane()
	else: _refresh_hush()


func _refresh_fane() -> void:
	if _labels.is_empty(): return
	_labels[RECORD].text = "Slate clear" if _marks.is_empty() else " · ".join(_marks)
	for id in STAMPS:
		_glow(_lights[id], AQUA if STAMPS[id][2] in _marks else STONE)
	var status := _pipe_status()
	for id in PIPES:
		var rotor: Node3D = _valves[id]
		rotor.rotation.y = -float(_rotations[id]) * PI * 0.5
		for glyph: MeshInstance3D in _pipe_glints[id]:
			_glow(glyph, AQUA if PIPES[id][0] in status.visited else DARK_PIPE)
	_labels[PRESSURE].text = "Bleed: %s\nReturn: %s" % [
		"flows" if status.bleed else "dry", "flows" if status.returned else "dry"]
	if not status.leak.is_empty(): _labels[PRESSURE].text += "\nOpen port"


func _refresh_hush() -> void:
	if _labels.is_empty(): return
	for id in OPTICAL:
		_labels[id].text = "%s\n%s" % [OPTICAL[id][1], OPTICAL[id][2][_optical[id]]]
	var source := Vector3(-22.8, 1.25, -5.7)
	var mirror := Vector3(-15.45, 1.25, -8.25)
	var receiver := Vector3(-12.2, 1.25, -9.0)
	var first: int = _optical["hush_optical_prism"]
	var second: int = _optical["hush_optical_mirror"]
	var narrowed: bool = _optical["hush_optical_iris"] == 1
	var lens_ends := [Vector3(-22.8, 0.26, -10.6), mirror, Vector3(-19.1, 0.58, -8.65)]
	var mirror_ends := [Vector3(-10.2, 0.45, -11.2), Vector3(-15.1, 0.23, -10.52), receiver]
	_line(_beams[0], source, lens_ends[first], AQUA if first == 1 else AMBER, 0.08)
	_beams[1].visible = first == 1
	_line(_beams[1], mirror, mirror_ends[second], AQUA if second == 2 else AMBER, 0.06 if narrowed else 0.17)
	_beams[2].visible = first == 1 and second == 2 and not narrowed
	_line(_beams[2], mirror, receiver + Vector3(0.3, 0, 0.6), AMBER, 0.12)
	_glow(_lights["arch_receiver"], AQUA if ready_for(OPTICS).is_empty() else STONE)
	_labels[ECHO].text = "Listening stone\n" + ECHO_NAMES[_tuned_echo]
	var index := 0
	for id in BEACON_KEYS:
		_labels[id].text = "%s\n%s" % [BEACON_KEYS[id][1], PHASES[_phase[index]]]
		_glow(_lights[id], [INK, SLATE, BRASS, AQUA][_phase[index]])
		index += 1
	_glow(_lights[BEACON], AQUA if _phase == Vector3i(3, 1, 0) else INK)


func _read_pipes() -> String:
	var status := _pipe_status()
	if not status.leak.is_empty():
		return "Open port at %s." % status.leak
	if status.bleed and status.returned:
		return "Both outlets flow. The circuit is ready to test."
	if status.bleed or status.returned:
		return "The %s is flowing. The other outlet is dry." % ("bleed" if status.bleed else "return")
	return "The outlets are dry. Check the valve at the inlet."


func _pipe_status() -> Dictionary:
	var ids: Dictionary = {}
	for id in PIPES:
		ids[PIPES[id][0]] = id
	var inlet := Vector2i(0, 1)
	var visited := {}
	var pending: Array[Vector2i] = []
	var status := {"bleed": false, "returned": false, "leak": "", "visited": visited}
	if 3 not in _ports(ids[inlet]): return status
	pending.append(inlet)
	while not pending.is_empty():
		var tile: Vector2i = pending.pop_back()
		if visited.has(tile): continue
		visited[tile] = true
		var id: String = ids[tile]
		for face: int in _ports(id):
			if tile == inlet and face == 3: continue
			if tile == Vector2i(2, 0) and face == 1:
				status.bleed = true
				continue
			if tile == Vector2i(2, 2) and face == 1:
				status.returned = true
				continue
			var neighbour: Vector2i = tile + FACES[face]
			if ids.has(neighbour) and ((face + 2) % 4) in _ports(ids[neighbour]):
				pending.append(neighbour)
			elif status.leak.is_empty():
				status.leak = PIPES[id][1].to_lower()
	return status


func _ports(id: String) -> Array[int]:
	var result: Array[int] = []
	for face: int in PIPES[id][2]:
		result.append((face + int(_rotations[id])) % 4)
	return result


func _phase_text() -> String:
	return "West %s · East %s · Mouth %s" % [PHASES[_phase.x], PHASES[_phase.y], PHASES[_phase.z]]


func _target(id: String, stage: String, point: Vector3, prompt: String) -> void:
	_targets[id] = {"id": id, "prompt": prompt, "position": point, "stage": stage}


func _clue(id: String, stage: String, point: Vector3, title: String, reading: String) -> void:
	_target(id, stage, point, "Read " + title.to_lower())
	_targets[id].speaker = title
	_clues[id] = reading
	_pedestal(point, title, PAPER, 0.80, stage)
	Evidence.build(self, point + Vector3.UP * 0.75, "ledger")


func _pedestal(point: Vector3, title: String, colour: Color, width := 0.91, stage := "") -> void:
	_box(point + Vector3.UP * 0.27, Vector3(width, 0.55, width * 0.88), STONE)
	_box(point + Vector3.UP * 0.55, Vector3(width * 1.17, 0.14, width), BRASS)
	if not title.is_empty(): _label(point + Vector3.UP * 1.26, title, colour, stage)


func _pipe_point(tile: Vector2i) -> Vector3:
	return PRESSURE_ORIGIN + _direction(tile) * PRESSURE_SPACING


func _direction(grid: Vector2i) -> Vector3:
	return Vector3(grid.x, 0, grid.y)


func _beam(from: Vector3, to: Vector3, thickness: float, colour: Color, parent: Node3D) -> MeshInstance3D:
	var mesh := _box(Vector3.ZERO, Vector3.ONE, colour, parent)
	_line(mesh, from, to, colour, thickness)
	return mesh


func _line(mesh: MeshInstance3D, from: Vector3, to: Vector3, colour: Color, thickness: float) -> void:
	var delta := to - from
	mesh.position = (from + to) * 0.5
	mesh.rotation.y = atan2(-delta.z, delta.x)
	mesh.rotation.z = atan2(delta.y, Vector2(delta.x, delta.z).length())
	mesh.scale = Vector3(delta.length(), thickness, thickness)
	_glow(mesh, colour)


func _box(point: Vector3, dimensions: Vector3, colour: Color, parent: Node3D = self) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = _cube
	mesh.position = point
	mesh.scale = dimensions
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow(mesh, colour)
	parent.add_child(mesh)
	return mesh


func _glow(mesh: MeshInstance3D, colour: Color) -> void:
	if not _materials.has(colour):
		var material := StandardMaterial3D.new()
		material.albedo_color = colour
		material.roughness = 0.84
		if colour in [AQUA, AMBER, SLATE]:
			material.emission_enabled = true
			material.emission = colour
			material.emission_energy_multiplier = 0.22
		_materials[colour] = material
	mesh.material_override = _materials[colour]


func _label(point: Vector3, content: String, colour: Color, stage := "") -> Label3D:
	var label := Label3D.new()
	label.position = point
	label.text = content
	label.font = FONT
	label.font_size = 30
	label.pixel_size = 0.015
	label.modulate = colour
	label.outline_modulate = INK
	label.outline_size = 6
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)
	if not stage.is_empty():
		if not _phase_labels.has(stage): _phase_labels[stage] = []
		_phase_labels[stage].append(label)
	return label


func _echo_sound(id: String, notes: Array[float]) -> void:
	const RATE := 16000
	const STEP := 0.28
	var samples := PackedByteArray()
	samples.resize(int(RATE * STEP) * notes.size() * 2)
	for index in samples.size() / 2:
		var time := float(index) / RATE
		var note := mini(floori(time / STEP), notes.size() - 1)
		var phase := fmod(time, STEP)
		var envelope := minf(phase * 82.0, 1.0) * maxf(0.0, 1.0 - phase / 0.21)
		var frequency: float = notes[note]
		var bell := sin(TAU * frequency * phase) + sin(TAU * frequency * 2.71 * phase) * 0.28
		samples.encode_s16(index * 2, roundi(bell * envelope * 11900.0))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = samples
	var speaker := AudioStreamPlayer.new()
	speaker.process_mode = Node.PROCESS_MODE_ALWAYS
	speaker.volume_db = -11.5
	speaker.stream = wave
	add_child(speaker)
	_sounds[id] = speaker
