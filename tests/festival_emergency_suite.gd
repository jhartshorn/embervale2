extends SceneTree

const Festival = preload("res://src/game/festival_emergency.gd")
const AUTHORITIES = ["unsettled", "local", "hold"]

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_check(not Festival.ready({}), "before the receipt case")
	_check(not Festival.ready({"completed": true, "hush": {"site": "taken", "evidence": {}}}), "visible boundary must be investigated")
	_check(Festival.ready({"completed": true, "hush": {"site": "taken", "evidence": {"boundary": true}}}), "workbench lead opens after the empty meadow")
	for authority in AUTHORITIES:
		for source in ["halia", "workbench"]:
			_run_choices(authority, source)
		_run_escort(authority)
		_run_volunteers(authority)
	_reject_invalid()
	for failure in failures: push_error(failure)
	print("FESTIVAL_EMERGENCY_CHECK %s · %d checks · %d failures"
		% ["PASSED" if failures.is_empty() else "FAILED", checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _run_choices(authority: String, source: String) -> void:
	var context := "%s / %s" % [authority, source]
	var record := {}
	_check(Festival.valid(record, authority), context + " legacy record")
	_check(Festival.choices(record, authority).has(source), context + " accessible briefing")
	_check(Festival.station(record) == "festival_workbench", context + " start guidance points to the workbench")
	_check(not Festival.act(record, "workers", authority).accepted and record.is_empty(), context + " rejects skipping the briefing")
	_check(Festival.act(record, source, authority).accepted, context + " independent briefing starts the crisis")
	_check(Festival.outcomes(record).arcade.status == "missing", context + " the east arcade goes missing at the first bell")
	_check(Festival.station(record) == "festival_refuge", context + " crisis guidance points to the refuge")
	var choices := Festival.choices(record, authority)
	_check(choices.has("family_foot"), context + " foot evacuation remains available")
	_check(choices.has("family_local") == (authority == "local"), context + " repair provides a local wagon")
	_check(choices.has("family_hold") == (authority == "hold"), context + " hold agreement provides a request to the officer")
	for first in choices:
		var current := record.duplicate(true)
		_check(Festival.act(current, first, authority).accepted, context + " first commitment " + first)
		var restored: Dictionary = JSON.parse_string(JSON.stringify(current))
		_check(Festival.valid(restored, authority), context + " first intervention reload " + first)
		_check(Festival.outcomes(restored) == Festival.outcomes(current), context + " locations survive reload " + first)
		if first == Festival.WITHDRAW:
			_check_resolved(restored, authority, 0, context)
			continue
		var first_group: String = Festival.TASKS[first].group
		_check(Festival.outcomes(restored)[first_group].status == "safe", context + " first group reaches refuge " + first)
		_check(Festival.outcomes(restored)[first_group].destination == Festival.REFUGE, context + " refuge destination " + first)
		_check(Festival.station(restored) == "festival_refuge", context + " second priority remains playable " + first)
		var second_choices := Festival.choices(restored, authority)
		for retry in Festival.TASKS:
			if Festival.TASKS[retry].group != first_group: continue
			_check(not second_choices.has(retry), context + " cannot rescue the same group twice " + retry)
			_check(not Festival.act(restored, retry, authority).accepted and restored.steps.size() == 1,
				context + " rejected retry leaves prior result " + retry)
		for second in second_choices:
			var last := restored.duplicate(true)
			_check(Festival.act(last, second, authority).accepted, context + " second commitment " + second)
			_check_resolved(last, authority, 1 if second == Festival.WITHDRAW else 2, context)


func _check_resolved(record: Dictionary, authority: String, expected_safe: int, context: String) -> void:
	var groups := Festival.outcomes(record)
	var safe := groups.values().filter(func(group): return group.status == "safe").size()
	_check(safe == expected_safe, context + " commits actual survivors only")
	_check(groups.values().all(func(group): return group.status in ["safe", "missing"]), context + " second bell resolves remaining outcomes")
	_check(Festival.finished(record) and Festival.station(record) == "fane", context + " Sunken Fane available at every outcome")
	_check(Festival.summary(record).contains("East arcade occupants"), context + " summary includes the east arcade")
	_check(Festival.valid(record, authority), context + " terminal record validates")
	_check(Festival.choices(record, authority).is_empty(), context + " terminal record has no further interventions")
	var previous := record.duplicate(true)
	_check(not Festival.act(record, "workers", authority).accepted and record == previous, context + " duplicate commitment keeps terminal outcomes")


func _reject_invalid() -> void:
	_check(not Festival.valid([], "local"), "record must be a dictionary")
	_check(not Festival.valid({"version": 2, "briefing": "halia", "steps": []}, "local"), "reject future record")
	_check(not Festival.valid({"version": 1, "briefing": "unknown", "steps": []}, "local"), "reject unknown evidence source")
	_check(not Festival.valid({"version": 1, "briefing": "halia", "steps": ["family_hold"]}, "local"), "reject wrong wagon agreement")
	_check(not Festival.valid({"version": 1, "briefing": "halia", "steps": ["family_foot", "family_local"]}, "local"), "reject duplicate family rescue")
	_check(not Festival.valid({"version": 1, "briefing": "halia", "steps": ["withdraw", "workers"]}, "local"), "reject commitment after withdrawal")


func _run_escort(authority: String) -> void:
	var record := {}
	Festival.act(record, "halia", authority)
	var action: String = {"local": "family_local", "hold": "family_hold"}.get(authority, "family_foot")
	_check(Festival.begin_escort(record, action, authority).accepted, authority + " reserves the available family approach")
	_check(Festival.escort_group(record) == "family" and Festival.outcomes(record).family.status == "present",
		authority + " the reservation does not mark a group safe")
	var restored: Dictionary = JSON.parse_string(JSON.stringify(record))
	_check(Festival.valid(restored, authority), authority + " the reserved escort survives serialization")
	_check(not Festival.begin_escort(restored, "workers", authority).accepted,
		authority + " a pending group prevents a second reservation")
	var before_arrival := restored.duplicate(true)
	_check(not Festival.complete_escort(restored, authority, false).accepted and restored == before_arrival,
		authority + " an escort cannot finish before it arrives")
	var withdrew := restored.duplicate(true)
	_check(Festival.act(withdrew, Festival.WITHDRAW, authority).accepted and not withdrew.has("escort"),
		authority + " withdrawal releases the pending group")
	_check_resolved(withdrew, authority, 0, authority + " pending withdrawal")
	_check(Festival.complete_escort(restored, authority, true).accepted and not restored.has("escort")
		and Festival.outcomes(restored).family.status == "safe", authority + " arrival credits the group once")
	_check(not Festival.complete_escort(restored, authority, true).accepted and restored.steps.size() == 1,
		authority + " duplicate arrival cannot spend another rescue")
	restored.escort = action
	_check(not Festival.valid(restored, authority), authority + " a save cannot reserve an already rescued group")


func _run_volunteers(authority: String) -> void:
	var record := {}
	Festival.act(record, "halia", authority)
	Festival.begin_escort(record, "volunteers", authority)
	_check(not Festival.send_volunteers(record, "workers").accepted,
		authority + " volunteers must arrive before helping")
	Festival.complete_escort(record, authority, true)
	var restored: Dictionary = JSON.parse_string(JSON.stringify(record))
	_check(Festival.volunteer_choices(restored).size() == 2 and Festival.valid(restored, authority),
		authority + " reloading at the refuge retains both volunteer destinations")
	var before := restored.duplicate(true)
	_check(not Festival.send_volunteers(restored, "volunteers").accepted and restored == before,
		authority + " volunteers cannot rescue themselves")
	for action: String in Festival.volunteer_choices(restored):
		var outcome := restored.duplicate(true)
		var group: String = Festival.TASKS[action].group
		var left := "workers" if group == "family" else "family"
		_check(Festival.at_risk(outcome, group) == Festival.GROUPS[left].name,
			authority + " preview identifies who would stay outside")
		_check(Festival.send_volunteers(outcome, action).accepted and Festival.outcomes(outcome)[group].status == "safe"
			and Festival.outcomes(outcome)[left].status == "missing", authority + " volunteers save the chosen group")
		_check_resolved(outcome, authority, 2, authority + " delegated rescue")
		_check(not Festival.send_volunteers(outcome, action).accepted, authority + " rescue is final")
	_check(Festival.begin_escort(restored, "workers", authority).accepted and
		not Festival.send_volunteers(restored, "family_foot").accepted, authority + " a personal trip still works and reserves the last place")


func _check(pass_case: bool, context: String) -> void:
	checks += 1
	if not pass_case: failures.append(context)
