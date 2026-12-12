extends Node3D
## A tabletop proof of the spillway route. Each pulse uses the published
## incoming flow and port limits. Rewind restores the last accepted reading.

const Evidence = preload("res://src/world/evidence_props.gd")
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

var _scenario := 0
var _settings := Vector2i.ZERO
var _history: Array[Vector3i] = []
var _levels: Array[MeshInstance3D] = []
var _gate_models: Array[MeshInstance3D]


func anchor(id: String) -> Vector3:
	return STATIONS[id][0] if STATIONS.has(id) else Vector3.INF


func control_targets() -> Array[Dictionary]:
	var controls: Array[Dictionary] = []
	if complete(): return controls
	var incoming: Vector3i = TRIALS[_scenario].forecast[_history.size()]
	for id: String in [REED, OUTFALL, RUN, UNDO, GUIDE]:
		var prompt: String = STATIONS[id][1]
		match id:
			REED: prompt += " · %d (max %d)" % [_settings.x, incoming.y]
			OUTFALL: prompt += " · %d (max %d)" % [_settings.y, incoming.z]
			RUN: prompt = "Run pulse %d · Reeds %d · Outfall %d" % [_history.size() + 1, _settings.x, _settings.y]
		controls.append({"id": id, "prompt": prompt, "position": anchor(id)})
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
			for index in trial.forecast.size():
				var row: Vector3i = trial.forecast[index]
				var mark := "  ← next" if index == _history.size() else ""
				rows.append("%d.     %d  /  %d  /  %d%s" % [index + 1, row.x, row.y, row.z, mark])
			return "%s. Keep the basin between %d and %d. Finish at %d with %d delivered to reeds and %d to outfall. Prove both tides before signing the ledger.\n%s\n\nIncoming / Reed limit / Outfall limit\n%s" % [
				trial.name, safe.x, safe.y, goal.x, goal.y, goal.z, _live_reading(), "\n".join(rows)]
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
		_levels.append(_box(base + Vector3(float(index - 1) * 1.42, 0.87, 0.13), Vector3(1.11, 1, 0.29), water))
	var plate := anchor(GUIDE) + Vector3(0, 0.34, -0.64)
	_box(plate, Vector3(1.18, 0.85, 0.7), stone)
	_box(plate + Vector3.UP * 0.47, Vector3(1.28, 0.12, 0.81), trim)
	Evidence.build(self, plate + Vector3.UP * 0.53, "ledger")
	for id: String in [REED, OUTFALL, RUN, UNDO]:
		var station := anchor(id) + Vector3(0, 0.37, 0.96)
		_box(station, Vector3(1.07, 0.90, 0.7), stone)
		var bar := _box(station + Vector3.UP * 0.76, Vector3(0.13, 0.72, 0.22), trim)
		if id in [REED, OUTFALL]:
			_gate_models.append(bar)
		else:
			# Opposed arrowheads distinguish the pulse and rewind controls.
			var direction := 1.0 if id == RUN else -1.0
			for side in [-1.0, 1.0]:
				var wing := _box(bar.position + Vector3(0, side * 0.16, 0), Vector3(0.6, 0.11, 0.25), water)
				wing.rotation.z = -side * direction * 0.59
	_refresh_board()


func _refresh_board() -> void:
	for index in _gate_models.size():
		_gate_models[index].rotation.z = float(_settings[index]) * -0.42
	# Water columns show the basin level and cumulative deliveries.
	var trial: Dictionary = TRIALS[mini(_scenario, TRIALS.size() - 1)]
	var goal: Vector3i = trial.goal
	var level := goal if complete() else _reading()
	for index in _levels.size():
		var capacity: int = trial.limits.y if index == 0 else goal[index]
		var height := 0.03 + 0.84 * float(level[index]) / float(capacity)
		_levels[index].scale.y = height
		_levels[index].position.y = anchor(STAGE).y + 0.845 + height * 0.5


func _material(colour: Color) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = colour
	finish.roughness = 0.8
	return finish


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
