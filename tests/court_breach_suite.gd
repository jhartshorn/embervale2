extends SceneTree

const Court = preload("res://src/game/court_breach.gd")
const Story = preload("res://src/game/campaign_story.gd")
const START = 125_000

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_check_entry()
	_check_service_walk()
	_check_main_diagram()
	for source in ["register", "tablet", Story.COURT_SHUTOFF]:
		for method in Court.METHODS:
			_check_route(source, method)
	_check_recovery()
	_check_invalid()
	for failure in failures: push_error(failure)
	print("COURT_BREACH_CHECK %s · %d checks · %d failures"
		% ["PASSED" if failures.is_empty() else "FAILED", checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _check_entry() -> void:
	var road := {"pale_court": "tablet"}
	var record := Court.new_record()
	_check(Court.valid({}, {"pale_court": "register", "last_relay": "seal"}, START), "legacy sealed checkpoint without a breach record")
	_check(Court.valid(record, {}, START), "new opted-in journey can load before the Court")
	_check(Court.phase(record, START) == "confrontation" and Court.actions(record, {}).is_empty(),
		"read the evidence before confronting Varek")
	_check(not Court.act(record, "interrupt", {}, START).accepted and record == Court.new_record(),
		"manual interruption cannot skip the Court evidence")
	_check(not Court.advance(record, START, true).accepted and not Court.fail(record, START).accepted,
		"exit and defeat do not start a breach")
	_check(Court.actions(record, road).keys() == ["persuade", "interrupt"], "both methods are available without allies")


func _check_service_walk() -> void:
	var record := Court.new_record()
	_check(Court.use_service_walk(record, Court.SERVICE_PANEL).is_empty(),
		"the backup controls cannot be read before the latch is lifted")
	_check(not Court.use_service_walk(record, Court.SERVICE_LATCH).is_empty() and record.service == "open",
		"the physical latch opens the service walk")
	_check(Court.valid(record, {}, START), "unlatched service stage is a valid checkpoint")
	_check(Court.use_service_walk(record, Court.SERVICE_LATCH).is_empty() and not Court.active(record),
		"reusing the latch neither restarts the stage nor starts the timed escape")
	_check(not Court.use_service_walk(record, Court.SERVICE_PANEL).is_empty() and record.service == "read",
		"the open service walk has independent backup evidence")
	var road := {"pale_court": "tablet"}
	_check(Court.act(record, "persuade", road, START).accepted and Court.valid(record, road, START),
		"the alternate approach feeds the same Varek encounter and escape")
	_check(Court.use_service_walk(record, Court.SERVICE_PANEL).is_empty() and record.service == "read",
		"service use cannot change a running breach")


func _check_main_diagram() -> void:
	var record := Court.new_record()
	var road := {"nessa_fort": "orders", "thornrest": "anchor"}
	_check(Court.procedure(record, "interrupt") == Story.COURT_SHUTOFF, "the marked shutoff remains available without evidence")
	_check(Court.read_main_diagram(record) and not Court.read_main_diagram(record), "the diagram is recorded exactly once")
	_check(Court.valid(record, road, START) and not Court.valid(record, {}, START), "a diagram checkpoint requires the Court lead")
	_check(Court.procedure(record, "interrupt") == "register", "using the lever with the diagram saves the source actually read")
	Court.use_service_walk(record, Court.SERVICE_LATCH)
	Court.use_service_walk(record, Court.SERVICE_PANEL)
	_check(Court.procedure(record, "persuade") == "register" and Court.procedure(record, "interrupt") == "tablet",
		"both notes can be read before choosing main or backup controls")
	_check(Story.commit(road, "pale_court", "register") and Court.act(record, "persuade", road, START).accepted,
		"the main and backup notes survive the same committed confrontation")
	_check(Court.valid(record, road, START) and not Court.read_main_diagram(record), "the running breach retains the recorded notes")


func _check_route(source: String, method: String) -> void:
	var road := {"pale_court": source}
	var record := Court.new_record()
	var label := "%s / %s" % [source, method]
	var aid: bool = method == "persuade"
	var seconds := 16 if aid else 11
	var deadline := START + seconds * Court.TICKS_PER_SECOND
	_check(Court.act(record, method, road, START).accepted, label + " opens a breach after evidence")
	_check(Court.varek(record) == ("cooperating" if aid else "missing"), label + " outcome reflects actual choice")
	_check(Court.phase(record, START) == "warning" and Court.seconds_left(record, START) == seconds, label + " visible warning and clock")
	_check(Court.phase(record, START + Court.WARNING_TICKS - 1) == "warning", label + " warning includes its final tick")
	_check(Court.phase(record, START + Court.WARNING_TICKS) == "breach", label + " breach follows the warning")
	var resumed: Dictionary = JSON.parse_string(JSON.stringify(record))
	_check(Court.valid(resumed, road, START + 60), label + " active escape reloads")
	for menu_frame in range(250):
		Court.advance(resumed, START + 60, false)
	_check(Court.active(resumed) and Court.seconds_left(resumed, START + 60) == seconds - 1,
		label + " paused frames do not age an active-tick deadline")
	_check(not Court.act(resumed, method, road, START + 60).accepted and resumed.opened_tick == START,
		label + " cannot refresh the escape timer")
	_check(not Court.advance(resumed, deadline - 1, false).accepted and Court.seconds_left(resumed, deadline - 1) == 1,
		label + " location has to reach the marked exit")
	var result := Court.advance(resumed, deadline, true)
	_check(result.accepted and not result.recover and resumed.outcome == "exit", label + " reach safety on final tick")
	_check(Court.finished(resumed) and Court.phase(resumed, deadline) == "escaped", label + " grants the Last Road handoff")
	_check(Court.summary(resumed).contains("manual seal") and Court.valid(resumed, road, deadline),
		label + " outcome and fallback sealing remain durable")
	_check(not Court.advance(resumed, deadline + 600, false).accepted and Court.actions(resumed, road).is_empty(),
		label + " revisiting the courtyard does not restart the event")


func _check_recovery() -> void:
	var road := {"pale_court": "tablet"}
	var record := Court.new_record()
	_check(Court.act(record, "interrupt", road, START).accepted, "start recovery fixtures")
	var retreated := record.duplicate(true)
	var retreat := Court.act(retreated, "retreat", road, START + 120)
	_check(retreat.accepted and retreat.recover and retreated.outcome == "retreat", "explicit retreat reaches the safe approach")
	var defeated := record.duplicate(true)
	var defeat := Court.fail(defeated, START + 200)
	_check(defeat.accepted and defeat.recover and defeated.outcome == "defeat", "defeat recovers on the approach")
	var deadline := START + Court.ESCAPE_TICKS
	var late := record.duplicate(true)
	var expiry := Court.advance(late, deadline + 5, true)
	_check(expiry.accepted and expiry.recover and late.outcome == "deadline", "late arrival takes the emergency passage")
	_check(Court.valid(record, road, deadline + 5), "interrupted deadline checkpoint can still resume and resolve")
	var timed := Court.advance(record, deadline, false)
	_check(timed.accepted and timed.recover and record.outcome == "deadline", "missing the exit resolves on deadline")
	road.last_relay = "seal"
	for recovery in [retreated, defeated, late, record]:
		_check(Court.valid(recovery, road, deadline + 600), "recovery branch supports solo seal after reload")
		_check(Court.varek(recovery) == "missing", "recovery preserves actual Varek outcome")
		_check(not Court.fail(recovery, deadline + 600).accepted, "later defeat cannot rewrite escape")


func _check_invalid() -> void:
	var road := {"pale_court": "register"}
	var record := Court.new_record()
	_check(not Court.valid([], road, START), "checkpoint record has a stable shape")
	_check(Court.act(record, "persuade", road, START).accepted, "start validation fixtures")
	_check(not Court.valid(record, {}, START), "a breach must follow Court evidence")
	_check(not Court.valid(record, road, START - 1), "save cannot set the breach in the future")
	_check(not Court.valid(record, {"pale_court": "register", "last_relay": "seal"}, START),
		"Last Road cannot be resolved before recovering from the Court")
	record.outcome = "deadline"
	record.resolved_tick = START + 30
	_check(not Court.valid(record, road, START + 30), "cannot time out early")
	record.outcome = "exit"
	record.resolved_tick = START + Court.ESCAPE_TICKS + Court.VAREK_AID_TICKS + 1
	_check(not Court.valid(record, road, record.resolved_tick), "cannot record an on-time arrival after expiry")
	record.version += 1
	_check(not Court.valid(record, road, record.resolved_tick), "unknown breach version rejected")


func _check(pass_case: bool, context: String) -> void:
	checks += 1
	if not pass_case: failures.append(context)
