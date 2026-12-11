extends Node3D
## A tabletop proof of the spillway route. Each pulse uses the published
## incoming flow and port limits. Rewind restores the last accepted reading.

const FONT = preload("res://assets/fonts/CrimsonText-Regular.ttf")
const STAGE := "sea_gate_dispatch"
const REED := "sea_dispatch_reed"
const OUTFALL := "sea_dispatch_outfall"
const RUN := "sea_dispatch_pulse"
const UNDO := "sea_dispatch_rewind"
const GUIDE := "sea_dispatch_forecast_plate"

# Forecast rows are incoming water, reed limit and outfall limit. End readings
# are the reservoir level followed by total deliveries at each port.
const TRIALS := [
	{"name": "First tide", "start": 4, "limits": Vector2i(2, 6), "goal": Vector3i(3, 7, 4),
		"forecast": [Vector3i(3, 3, 3), Vector3i(1, 1, 1), Vector3i(6, 1, 1), Vector3i(0, 3, 2)]},
	{"name": "Storm tide", "start": 2, "limits": Vector2i(2, 5), "goal": Vector3i(2, 7, 9),
		"forecast": [Vector3i(4, 3, 3), Vector3i(6, 3, 1), Vector3i(0, 2, 3), Vector3i(5, 2, 0), Vector3i(1, 2, 2)]},
]
const STATIONS := {
	STAGE: [Vector3(17.2, 0.12, -33.2), ""],
	REED: [Vector3(13.35, 0.12, -31.9), "Adjust the reed gate"],
	OUTFALL: [Vector3(13.35, 0.12, -28), "Adjust the outfall"],
	RUN: [Vector3(17.7, 0.12, -28), "Run the next pulse"],
	UNDO: [Vector3(22.1, 0.12, -28), "Rewind one pulse"],
	GUIDE: [Vector3(25.15, 0.12, -31.1), "Read the forecast"],
}
const AMBER := Color("ecd09f")
const LIME := Color("c6e7ab")

var _scenario := 0
var _settings := Vector2i.ZERO
var _history: Array[Vector3i] = []
var _ledger: Label3D
var _forecast: Label3D
var _gate_labels: Dictionary
var _gate_models: Array[MeshInstance3D]


func anchor(id: String) -> Vector3:
	return STATIONS[id][0] if STATIONS.has(id) else Vector3.INF


func control_targets() -> Array[Dictionary]:
	var controls: Array[Dictionary] = []
	if complete(): return controls
	for id: String in [REED, OUTFALL, RUN, UNDO, GUIDE]:
		controls.append({"id": id, "prompt": STATIONS[id][1], "position": anchor(id)})
	return controls


func complete() -> bool:
	return _scenario >= TRIALS.size()


func act_control(id: String) -> String:
	if complete(): return ""
	match id:
		GUIDE:
			var trial: Dictionary = TRIALS[_scenario]
			var safe: Vector2i = trial.limits
			var goal: Vector3i = trial.goal
			var rows := PackedStringArray()
			for row: Vector3i in trial.forecast:
				rows.append("%d/%d/%d" % [row.x, row.y, row.z])
			return "%s. Basin %d–%d, finish at %d. Deliver %d to reeds and %d to outfall. Forecast (incoming/reed limit/outfall limit): %s. Sign both tides to save." % [
				trial.name, safe.x, safe.y, goal.x, goal.y, goal.z, ", ".join(rows)]
		REED, OUTFALL:
			var axis := 0 if id == REED else 1
			_settings[axis] = (_settings[axis] + 1) % 4
			_refresh_board()
			return "%s set to %d." % ["Reed gate" if id == REED else "Outfall", _settings[axis]]
		RUN:
			return _pulse()
		UNDO:
			if _history.is_empty(): return "This tide is at its starting reading."
			_history.pop_back()
			_refresh_board()
			return "Pulse rewound. " + _live_reading()
	return ""


func pending() -> String:
	if complete(): return ""
	return "Prove both tides at the dispatcher. " + _live_reading()


func _pulse() -> String:
	var trial: Dictionary = TRIALS[_scenario]
	var turn := _history.size()
	var row: Vector3i = trial.forecast[turn]
	var before := _reading()
	if _settings.x > row.y or _settings.y > row.z:
		return "The current pulse can take reeds %d and outfall %d. Reduce the gate above its limit." % [row.y, row.z]
	var after := before + Vector3i(row.x - _settings.x - _settings.y, _settings.x, _settings.y)
	var safe: Vector2i = trial.limits
	var goal: Vector3i = trial.goal
	if after.x < safe.x or after.x > safe.y:
		return "The basin would land at %d. Keep it between %d and %d marks." % [after.x, safe.x, safe.y]
	if after.y > goal.y or after.z > goal.z:
		return "That pulse would oversupply a gate. Keep reed delivery at or below %d and outfall at or below %d." % [goal.y, goal.z]
	var final: bool = turn == trial.forecast.size() - 1
	if final:
		if after != goal:
			return "Final reading would be basin %d, reeds %d, outfall %d. Compare the targets and rewind if needed." % [
				after.x, after.y, after.z]
		_scenario += 1
		_history.clear()
		_settings = Vector2i.ZERO
		_refresh_board()
		return "Both tides held. Sign the dispatch proof." if complete() else "First tide proved. Now run the storm forecast."
	_history.append(after)
	_settings = Vector2i.ZERO
	_refresh_board()
	return "Pulse accepted. " + _live_reading()


func _live_reading() -> String:
	var trial: Dictionary = TRIALS[_scenario]
	var row: Vector3i = trial.forecast[_history.size()]
	var reading := _reading()
	return "Basin %d, delivered reeds %d and outfall %d. Incoming %d." % [reading.x, reading.y, reading.z, row.x]


func _reading() -> Vector3i:
	return Vector3i(TRIALS[_scenario].start, 0, 0) if _history.is_empty() else _history.back()


func _ready() -> void:
	var stone := _material(Color("596d71"))
	var trim := _material(Color("b5895a"))
	var water := _material(Color("74b4b8"))
	var base := anchor(STAGE) + Vector3(0, 0, -0.92)
	_box(base + Vector3.UP * 0.34, Vector3(4.5, 0.82, 0.74), stone)
	_box(base + Vector3.UP * 0.76, Vector3(4.6, 0.17, 0.81), trim)
	for index in 3:
		_box(base + Vector3(float(index - 1) * 1.42, 0.87, 0.13), Vector3(1.11, 0.20, 0.29), water)
	_ledger = _label(anchor(STAGE) + Vector3.UP * 2.0, LIME)
	_forecast = _label(anchor(GUIDE) + Vector3.UP * 2.3, AMBER)
	_forecast.font_size = 34
	_forecast.pixel_size = 0.014
	for id: String in [REED, OUTFALL, RUN, UNDO]:
		var station := anchor(id) + Vector3(0, 0.37, 0.96)
		_box(station, Vector3(1.07, 0.90, 0.7), stone)
		var bar := _box(station + Vector3.UP * 0.76, Vector3(0.13, 0.72, 0.22), trim)
		var label := _label(anchor(id) + Vector3.UP * 1.53, AMBER)
		if id in [REED, OUTFALL]:
			_gate_models.append(bar)
			_gate_labels[id] = label
		else:
			label.text = "Run pulse" if id == RUN else "Rewind pulse"
	_refresh_board()


func _refresh_board() -> void:
	if not is_instance_valid(_ledger): return
	_gate_labels[REED].text = "Reed gate · %d" % _settings.x
	_gate_labels[OUTFALL].text = "Outfall · %d" % _settings.y
	for index in _gate_models.size():
		_gate_models[index].rotation.z = float(_settings[index]) * -0.42
	if complete():
		_ledger.text = "Both tides proved"
		_forecast.text = "Forecast complete"
		return
	var trial: Dictionary = TRIALS[_scenario]
	var forecast: Array = trial.forecast
	var goal: Vector3i = trial.goal
	var level := _reading()
	var turn := _history.size()
	_ledger.text = "%s · Pulse %d / %d\nBasin %d  ·  Reeds %d/%d  ·  Outfall %d/%d" % [
		trial.name, turn + 1, forecast.size(), level.x, level.y, goal.y, level.z, goal.z]
	var safe: Vector2i = trial.limits
	var rows := PackedStringArray(["In  /  Reed limit  /  Outfall limit", "Basin %d–%d · Finish at %d" % [safe.x, safe.y, goal.x]])
	for index in forecast.size():
		var row: Vector3i = forecast[index]
		rows.append("%s%d.     %d  /  %d  /  %d" % ["› " if index == turn else "   ", index + 1, row.x, row.y, row.z])
	_forecast.text = "\n".join(rows)


func _material(colour: Color) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = colour
	finish.roughness = 0.8
	return finish


func _label(at: Vector3, colour: Color) -> Label3D:
	var sign := Label3D.new()
	sign.position = at
	sign.font = FONT
	sign.font_size = 36
	sign.pixel_size = 0.012
	sign.modulate = colour
	sign.outline_size = 6
	sign.outline_modulate = Color("23383a")
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(sign)
	return sign


func _box(at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var visual := MeshInstance3D.new()
	visual.position = at
	visual.mesh = box
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)
	return visual
