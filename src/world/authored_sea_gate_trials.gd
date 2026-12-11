extends "res://src/world/authored_gate_interior.gd"
## Tidewatch's three mechanical interlocks are read live. The quest commits
## each successful pressure test before the next crew station accepts input.

const Dispatch = preload("res://src/world/authored_spillway_dispatch.gd")

const PRIME := "sea_gate_prime"
const SHUTTER := "sea_gate_shutter"
const TEST := "sea_gate_test"
const FEED := "sea_feed_valve"
const RETURN := "sea_return_valve"
const HARBOUR := "sea_harbour_stop"
const SEAWARD := "sea_seaward_balance"
const LANDWARD := "sea_landward_balance"
const BRAKE := "sea_drum_brake"
const ROUTE := "sea_test_route"
const DRAIN := "sea_test_drain"
const PROOF := "sea_test_cock"
const STAIRS_EXIT := "sea_gate_stairs_exit"
const SERVICE_LADDER := Vector3(9.15, 0.12, -33.05)
const PANEL_AMBER := Color("e4c087")
const PANEL_BLUE := Color("a6e2e2")

const TRIAL_ANCHORS := {
	PRIME: Vector3(-0.15, 1.12, -6.9),
	TEST: Vector3(18, 0.12, -29.45),
}
const PANELS := {
	FEED: [PRIME, Vector3(-5.3, 1.12, -6.3), "Pump feed", ["Sump · 5, silt", "Screen · 4, clear", "Spring · 2, clear"], Vector3(0, 0, -0.75)],
	RETURN: [PRIME, Vector3(4.6, 1.12, -6.15), "Return valve", ["Shut · 0", "Reed trap · −1", "Quay drain · −2"], Vector3(0, 0, -0.75)],
	HARBOUR: [PRIME, Vector3(-3.15, 1.12, -1.65), "Harbour stop", ["Open", "Isolated"], Vector3(0, 0, -0.85)],
	SEAWARD: [SHUTTER, Vector3(20.35, 0.12, -12.1), "Sea balance", ["Hold · 7", "Bypass · 4", "Dump · 2"], Vector3(0, 0, -0.76)],
	LANDWARD: [SHUTTER, Vector3(22.7, 0.12, -5.05), "Basin balance", ["Hold · 1", "Top up · 4", "Overfill · 6"], Vector3(0, 0, -0.75)],
	BRAKE: [SHUTTER, Vector3(26.65, 0.12, -6.55), "Drum brake", ["Released", "Holding"], Vector3(0, 0, -0.76)],
	ROUTE: [TEST, Vector3(13.45, 0.12, -28.35), "Test route", ["Quay drain", "Scour pipe", "Relief line"], Vector3(0, 0, -1.03)],
	DRAIN: [TEST, Vector3(22.75, 0.12, -28.15), "Low drain", ["Open", "Shut"], Vector3(0, 0, -0.75)],
	PROOF: [TEST, Vector3(21.3, 0.12, -32.9), "Test cock", ["Sample", "Seal"], Vector3(0, 0, -0.75)],
}
const NOTICES := {
	"sea_forebay_plate": [PRIME, Vector3(-7.75, 1.12, -2.35), "Read the pump keeper’s plate",
		"Prime at exactly three marks using clear water. Isolate the harbour first. The reed trap may carry a small return. The quay drain must stay dry."],
	"sea_shutter_plate": [SHUTTER, Vector3(20.4, 0.12, -3.1), "Read the shutter safety plate",
		"Bring both sides to four marks. Equal pressure at any lower mark lifts the safety catch but cannot keep the shutter seated. Set the brake only after both sides match."],
	"sea_spillway_plate": [TEST, Vector3(25.95, 0.12, -32.0), "Read the spillway test plate",
		"The relief line carries beneath the lake. Take a sample with the low drain open to clear old water. Close the low drain and test for a held seal before signing."],
}
const FEED_HEAD := [5, 4, 2]
const RETURN_DROP := [0, 1, 2]
const SEA_HEAD := [7, 4, 2]
const BASIN_HEAD := [1, 4, 6]
const TARGET_HEAD := 4

var _trial_stage := ""
var _dispatch: Node3D
var _test_visuals := Node3D.new()
var _ladder_sign: Label3D
var _settings := {}
var _readings := {}
var _trial_wheels := {}
var _trial_panels := {}
var _sampled := false
var _seal_tested := false
var _trial_stone: StandardMaterial3D
var _trial_metal: StandardMaterial3D
var _trial_lamp: StandardMaterial3D


func _ready() -> void:
	super._ready()
	_trial_stone = _panel_material(Color("55686a"))
	_trial_metal = _panel_material(Color("b7845c"))
	_trial_lamp = _panel_material(PANEL_BLUE, true)
	_test_visuals.name = "SpillwayTestBench"
	add_child(_test_visuals)
	for id: String in PANELS:
		var spec: Array = PANELS[id]
		_settings[id] = 0
		_build_trial_panel(id, spec[1], spec[4], spec[2])
	for id: String in NOTICES:
		var spec: Array = NOTICES[id]
		var host: Node3D = _test_visuals if spec[0] == TEST else self
		_trial_notice(spec[1], spec[2].trim_prefix("Read the ").capitalize(), host)
	_build_trial_panel(PRIME, TRIAL_ANCHORS[PRIME], Vector3(0, 0, -0.82), "Priming glass")
	_build_trial_panel(TEST, TRIAL_ANCHORS[TEST], Vector3(0, 0, -0.92), "Spillway proof register")
	_dispatch = Dispatch.new()
	add_child(_dispatch)
	_build_service_ladder()
	set_quest_stage(_trial_stage)


func anchor(id: String) -> Vector3:
	if id == STAIRS_EXIT: return super.anchor("entry")
	if id == "sea_gate_exit" and _ladder_open(): return SERVICE_LADDER
	if PANELS.has(id): return PANELS[id][1]
	if NOTICES.has(id): return NOTICES[id][1]
	if TRIAL_ANCHORS.has(id): return TRIAL_ANCHORS[id]
	if is_instance_valid(_dispatch):
		var board_anchor: Vector3 = _dispatch.anchor(id)
		if board_anchor.is_finite(): return board_anchor
	return super.anchor(id)


func set_quest_stage(stage: String) -> void:
	_trial_stage = stage
	super.set_quest_stage(stage)
	if _settings.is_empty(): return
	if is_instance_valid(_dispatch):
		_dispatch.visible = stage == Dispatch.STAGE
		_test_visuals.visible = stage != Dispatch.STAGE
	if Quest.passed(stage, PRIME):
		_settings[FEED] = 1
		_settings[RETURN] = 1
		_settings[HARBOUR] = 1
	if Quest.passed(stage, SHUTTER):
		_settings[SEAWARD] = 1
		_settings[LANDWARD] = 1
		_settings[BRAKE] = 1
	if is_instance_valid(_ladder_sign):
		_ladder_sign.text = "Service ladder · Tidewatch" if _ladder_open() else "Service ladder · Survey latch"
	if Quest.passed(stage, TEST):
		_settings[ROUTE] = 2
		_settings[DRAIN] = 1
		_sampled = true
		_seal_tested = true
	_refresh_trials()


func control_targets() -> Array[Dictionary]:
	if _trial_stage == Dispatch.STAGE: return _dispatch.control_targets()
	var controls: Array[Dictionary] = []
	for id: String in PANELS:
		if PANELS[id][0] != _trial_stage: continue
		var verb := "Set"
		if id == PROOF: verb = "Use"
		controls.append({"id": id, "prompt": "%s %s" % [verb, String(PANELS[id][2]).to_lower()],
			"position": anchor(id)})
	for id: String in NOTICES:
		if NOTICES[id][0] != _trial_stage: continue
		controls.append({"id": id, "prompt": NOTICES[id][2], "position": anchor(id)})
	if _ladder_open():
		controls.append({"id": STAIRS_EXIT, "prompt": "Return by the Tidewatch stairs", "position": anchor(STAIRS_EXIT)})
	return controls


func act_control(id: String) -> String:
	if _trial_stage == Dispatch.STAGE: return _dispatch.act_control(id)
	if NOTICES.has(id) and NOTICES[id][0] == _trial_stage: return NOTICES[id][3]
	if not PANELS.has(id) or PANELS[id][0] != _trial_stage: return ""
	if id == PROOF: return _take_test()
	if id == BRAKE and _settings[BRAKE] == 0 and not _balanced():
		return "The brake refuses the drum. Bring the sea and basin to four marks before setting it."
	if id in [SEAWARD, LANDWARD] and _settings[BRAKE] == 1:
		return "Release the drum brake before changing either balance valve."
	if id == ROUTE:
		if _settings[DRAIN] == 1: return "Open the low drain to unload the test-route lever."
		_sampled = false
		_seal_tested = false
	elif id == DRAIN:
		_seal_tested = false
	var options: Array = PANELS[id][3]
	_settings[id] = (int(_settings[id]) + 1) % options.size()
	_refresh_trials()
	return "%s set to %s." % [PANELS[id][2], options[_settings[id]]]


func ready_for(id: String) -> String:
	if id == Dispatch.STAGE: return _dispatch.pending()
	match id:
		PRIME:
			if _settings[HARBOUR] == 0: return "The harbour stop is open. Isolate the quay before priming."
			if _settings[FEED] == 0: return "The priming glass is cloudy with silt. Look for a clear feed."
			if _settings[RETURN] == 2: return "The return points at the quay. Choose a safe return before priming."
			if _prime_head() != 3: return "The glass reads %d marks. The priming mark is three." % _prime_head()
		SHUTTER:
			if not _balanced(): return "The sea dial reads %d and the basin %d. Bring both to four marks." % [
				SEA_HEAD[_settings[SEAWARD]], BASIN_HEAD[_settings[LANDWARD]]]
			if _settings[BRAKE] != 1: return "Both sides match. Set the drum brake before letting the shutter fall."
		TEST:
			if not _sampled: return "Use the test cock with the relief line selected and the low drain open."
			if not _seal_tested: return "Close the low drain and use the test cock again to prove the seal."
	return ""


func _balanced() -> bool:
	return SEA_HEAD[_settings[SEAWARD]] == TARGET_HEAD and BASIN_HEAD[_settings[LANDWARD]] == TARGET_HEAD


func _prime_head() -> int:
	return maxi(0, FEED_HEAD[_settings[FEED]] - RETURN_DROP[_settings[RETURN]])


func _take_test() -> String:
	if _settings[ROUTE] != 2:
		return ["Quay bells answer under the quay. Switch away from the harbour before proving the outlet.",
			"Grit spits through the scour pipe. It clears mud, but does not carry the relief flow."][_settings[ROUTE]]
	if _settings[DRAIN] == 0:
		_sampled = true
		_seal_tested = false
		_refresh_trials()
		return "Fresh sheet flow reaches the sample glass. Shut the low drain to test the seal."
	if not _sampled:
		return "Old water clouds the closed test circuit. Open the low drain and take a running sample first."
	_seal_tested = true
	_refresh_trials()
	return "The closed circuit holds. The proof register can now be signed."


func _refresh_trials() -> void:
	if _trial_panels.is_empty(): return
	for id: String in PANELS:
		var index: int = _settings[id]
		_trial_wheels[id].rotation.z = float(index) * TAU / PANELS[id][3].size()
		_readings[id].text = "%s · %s" % [PANELS[id][2], PANELS[id][3][index]]
	_readings[PROOF].text = "Test cock · " + ("Seal holds" if _seal_tested else ("Sample clear" if _sampled else "Untested"))
	var contents := "Turbid" if _settings[FEED] == 0 else "Clear"
	_readings[PRIME].text = "Priming glass · %d marks · %s" % [_prime_head(), contents]
	_readings[TEST].text = "Proof register · " + ("Seal holds" if _seal_tested else "Test pending")
	_trial_panels[PRIME].visible = ready_for(PRIME).is_empty()
	_trial_panels[TEST].visible = _seal_tested


func _ladder_open() -> bool:
	return Quest.passed(_trial_stage, Quest.SEA_GATE_SPILLWAY)


func _build_service_ladder() -> void:
	var shaft := SERVICE_LADDER + Vector3(0, 0, -1.45)
	_panel_box(shaft + Vector3.UP * 1.7, Vector3(1.77, 3.6, 0.23), _trial_stone)
	for side: float in [-0.52, 0.52]:
		_panel_box(shaft + Vector3(side, 1.66, 0.22), Vector3(0.10, 3.33, 0.18), _trial_metal)
	for rung in 11:
		_panel_box(shaft + Vector3(0, 0.36 + rung * 0.28, 0.22), Vector3(1.10, 0.09, 0.16), _trial_metal)
	_ladder_sign = _panel_sign(SERVICE_LADDER + Vector3(0, 2.32, 0), "", PANEL_AMBER, self)


func _trial_notice(at: Vector3, title: String, host: Node3D) -> void:
	_panel_box(at + Vector3(0, 0.42, -0.9), Vector3(1.37, 0.91, 0.62), _trial_stone, host)
	_panel_box(at + Vector3(0, 0.95, -0.89), Vector3(1.52, 0.15, 0.70), _trial_metal, host)
	_panel_sign(at + Vector3(0, 1.45, 0), title, PANEL_AMBER, host)


func _build_trial_panel(id: String, at: Vector3, shift: Vector3, title: String) -> void:
	var base := at + shift
	var host: Node3D = _test_visuals if id == TEST or PANELS.get(id, [""])[0] == TEST else self
	_panel_box(base + Vector3.UP * 0.34, Vector3(1.10, 0.76, 0.67), _trial_stone, host)
	_panel_box(base + Vector3.UP * 0.75, Vector3(1.23, 0.14, 0.75), _trial_metal, host)
	var wheel := Node3D.new()
	wheel.position = base + Vector3.UP * 1.13
	host.add_child(wheel)
	for index in 4:
		var spoke := _panel_box(Vector3.ZERO, Vector3(0.135, 0.75, 0.125), _trial_metal, wheel)
		spoke.rotation.z = float(index) * TAU / 8.0
	_panel_box(Vector3.ZERO, Vector3(0.24, 0.24, 0.23), _trial_stone, wheel)
	_trial_wheels[id] = wheel
	_trial_panels[id] = _panel_box(base + Vector3(0.49, 0.48, 0.39), Vector3(0.19, 0.24, 0.12), _trial_lamp, host)
	_readings[id] = _panel_sign(at + Vector3(0, 1.66, 0), title, PANEL_BLUE, host)


func _panel_box(at: Vector3, size: Vector3, material: Material, parent: Node3D = self) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = material
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.position = at
	parent.add_child(item)
	return item


func _panel_sign(at: Vector3, message: String, colour: Color, host: Node3D) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.text = message
	label.font = FONT
	label.font_size = 34
	label.pixel_size = 0.013
	label.modulate = colour
	label.outline_size = 6
	label.outline_modulate = Color("23383a")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	host.add_child(label)
	return label


func _panel_material(colour: Color, glow := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.85
	if glow:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material
