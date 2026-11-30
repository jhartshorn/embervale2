extends SceneTree

const Fort = preload("res://src/game/fort_relief.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_check_initial()
	_check_defence()
	_check_escort()
	_check_recovery()
	for failure in failures: push_error(failure)
	print("FORT_RELIEF_CHECK %s · %d checks · %d failures"
		% ["PASSED" if failures.is_empty() else "FAILED", checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _check_initial() -> void:
	var record := {}
	_check(Fort.valid(record) and Fort.objective(record).station == Fort.GATE, "legacy campaign can start at the fort")
	_check(Fort.actions(record, Fort.GATE).keys() == ["defend", "escort", "bypass"], "gate offers two commitments and the public fallback")
	_check(Fort.actions(record, Fort.WATCHTOWER).keys() == ["bypass"], "watchtower can be approached without Nessa")
	_check(not Fort.act(record, Fort.WATCHTOWER, "escort").accepted and record.is_empty(), "wrong station cannot issue an order")
	_check(not Fort.fail(record) and not Fort.finished(record), "defeat before a commitment has no consequence")
	for station in [Fort.GATE, Fort.WATCHTOWER]:
		var bypass := {}
		_act(bypass, station, "bypass")
		_check_outcome(bypass, {"gate_watch": "fallback", "relief_crews": "missing", "support": ""},
			"bypass from " + station)


func _check_defence() -> void:
	var record := {}
	_act(record, Fort.GATE, "defend")
	_check(Fort.objective(record).station == Fort.GATE, "holding the gate has a local objective")
	_check(Fort.actions(record, Fort.GATE, false).keys() == ["withdraw"], "hostiles can postpone the gate task")
	_check(not Fort.act(record, Fort.GATE, "hold_gate", false).accepted and not record.task, "unsafe gate cannot register success")
	_check(not Fort.act(record, Fort.GATE, "resolve").accepted, "unfinished defence needs completion or withdrawal")
	_check(not Fort.act(record, Fort.WATCHTOWER, "hold_gate").accepted, "tower cannot secure the outer gate")
	_check(not Fort.act(record, Fort.GATE, "escort").accepted, "cannot switch deployments after commitment")
	_act(record, Fort.GATE, "hold_gate")
	_check(not Fort.finished(record) and Fort.effects(record).support.is_empty(), "gate task awaits confirmation")
	_act(record, Fort.GATE, "resolve")
	_check_outcome(record, {"gate_watch": "holding", "relief_crews": "missing", "support": "fort_watch"}, "successful gate defence")
	_check(Fort.summary(record).contains("The gate watch holds"), "visible gate result")


func _check_escort() -> void:
	var record := {}
	_act(record, Fort.GATE, "escort")
	_check(Fort.objective(record).station == Fort.WATCHTOWER, "escort walks to the refuge")
	_check(not Fort.act(record, Fort.GATE, "lead_crews").accepted, "garrison decision cannot teleport the crews")
	_check(not Fort.act(record, Fort.WATCHTOWER, "lead_crews", false).accepted, "crews must reach the refuge safely")
	_act(record, Fort.WATCHTOWER, "lead_crews")
	var withdrawn := record.duplicate(true)
	_act(record, Fort.WATCHTOWER, "resolve")
	var expected := {"gate_watch": "fallback", "relief_crews": "fort_refuge", "support": "relief_crews"}
	_check_outcome(record, expected, "successful escort")
	_check(Fort.summary(record).contains("their supplies reached"), "visible refuge arrival")
	_act(withdrawn, Fort.WATCHTOWER, "withdraw")
	_check_outcome(withdrawn, expected, "withdrawal preserves people already evacuated")


func _check_recovery() -> void:
	for plan in ["defend", "escort"]:
		var active := {}
		_act(active, Fort.GATE, plan)
		var withdrawn := active.duplicate(true)
		_act(withdrawn, Fort.WATCHTOWER, "withdraw")
		_check_outcome(withdrawn, {"gate_watch": "fallback", "relief_crews": "missing", "support": ""},
			"withdrawal opens fallback " + plan)
		var expected := {"gate_watch": "holding" if plan == "defend" else "fallback",
			"relief_crews": "sheltering" if plan == "escort" else "missing", "support": ""}
		_check(Fort.fail(active), "defeat resolves active " + plan)
		_check_outcome(active, expected, "defeat keeps the standing garrison order " + plan)
	var invalid := {"version": 1, "plan": "escort", "task": false, "resolution": "resolved"}
	_check(not Fort.valid(invalid), "failed task cannot claim a personal success")
	invalid.merge({"plan": "bypass", "task": true, "resolution": "bypassed"}, true)
	_check(not Fort.valid(invalid), "bypass cannot have recorded assistance")
	invalid.merge({"plan": "escort", "task": false, "resolution": "", "version": 2}, true)
	_check(not Fort.valid(invalid), "unknown record version rejected")


func _act(record: Dictionary, station: String, action: String) -> void:
	_check(Fort.act(record, station, action).accepted, "accepts " + action + " at " + station)
	_check(Fort.valid(JSON.parse_string(JSON.stringify(record))), "valid checkpoint after " + action)


func _check_outcome(record: Dictionary, expected: Dictionary, context: String) -> void:
	var resumed: Dictionary = JSON.parse_string(JSON.stringify(record))
	_check(Fort.finished(resumed) and Fort.valid(resumed), "terminal checkpoint " + context)
	_check(Fort.effects(resumed) == expected, "durable groups and help " + context)
	_check(Fort.objective(resumed).station == Fort.WATCHTOWER, "evidence remains reachable " + context)
	_check(Fort.actions(resumed, Fort.GATE).is_empty() and Fort.actions(resumed, Fort.WATCHTOWER).is_empty(),
		"no repeated interventions after " + context)
	var terminal := resumed.duplicate(true)
	_check(not Fort.fail(resumed) and resumed == terminal, "later trouble does not rewrite " + context)


func _check(pass_case: bool, context: String) -> void:
	checks += 1
	if not pass_case: failures.append(context)
