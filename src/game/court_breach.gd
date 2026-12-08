extends RefCounted

const VERSION = 1
const TICKS_PER_SECOND = 60
const WARNING_TICKS = 2 * TICKS_PER_SECOND
const ESCAPE_TICKS = 11 * TICKS_PER_SECOND
const VAREK_AID_TICKS = 5 * TICKS_PER_SECOND
const METHODS = {
	"persuade": "Ask Varek to stop and help you escape",
	"interrupt": "Pull the lever yourself",
}
const RESCUED_MIRI = "Tell Varek that Miri is safe"
const OUTCOMES = ["exit", "deadline", "retreat", "defeat"]
const SERVICE_LATCH = "court_service_latch"
const SERVICE_PANEL = "court_service_panel"


static func new_record() -> Dictionary:
	return {"version": VERSION, "method": "", "opened_tick": -1, "outcome": "", "resolved_tick": -1}


static func actions(record: Dictionary, road: Dictionary) -> Dictionary:
	if record.is_empty() or finished(record) or not _court_evidence(road): return {}
	if active(record): return {"retreat": "Retreat through the marked emergency passage"}
	return METHODS.duplicate()


static func act(record: Dictionary, action: String, road: Dictionary, tick: int) -> Dictionary:
	if tick < 0 or not actions(record, road).has(action):
		return _result(false)
	if action == "retreat":
		if tick < record.opened_tick: return _result(false)
		return _resolve(record, "retreat", tick)
	record.method = action
	record.opened_tick = tick
	var message := "Varek holds the gate open." if action == "persuade" else "You stop the Crown. Varek runs."
	return _result(true, message + " Run down the middle to the south gate!")


static func use_service_walk(record: Dictionary, target: String) -> String:
	if record.is_empty() or active(record) or finished(record): return ""
	var service: String = record.get("service", "")
	if target == SERVICE_LATCH and service.is_empty():
		record.service = "open"
		return "The service walk is open. Follow its floor marks to the backup controls."
	if target == SERVICE_PANEL and service == "open":
		record.service = "read"
		return "The backup instructions explain how to stop the Crown and seal the crossing. Varek is in the yard."
	return ""


static func advance(record: Dictionary, tick: int, at_exit: bool) -> Dictionary:
	if not active(record) or tick < record.opened_tick: return _result(false)
	var deadline := _deadline(record)
	if at_exit and tick <= deadline: return _resolve(record, "exit", tick)
	if tick >= deadline: return _resolve(record, "deadline", tick)
	return _result(false)


static func fail(record: Dictionary, tick: int) -> Dictionary:
	if not active(record) or tick < record.opened_tick: return _result(false)
	return _resolve(record, "defeat", tick)


static func active(record: Dictionary) -> bool:
	return not record.get("method", "").is_empty() and not finished(record)


static func finished(record: Dictionary) -> bool:
	return not record.get("outcome", "").is_empty()


static func phase(record: Dictionary, tick: int) -> String:
	if finished(record): return "escaped"
	if not active(record): return "confrontation"
	if tick < int(record.opened_tick) + WARNING_TICKS: return "warning"
	return "breach"


static func seconds_left(record: Dictionary, tick: int) -> int:
	if not active(record): return 0
	return ceili(float(maxi(0, _deadline(record) - maxi(tick, int(record.opened_tick)))) / TICKS_PER_SECOND)


static func varek(record: Dictionary) -> String:
	match record.get("method"):
		"persuade": return "cooperating"
		"interrupt": return "missing"
	return ""


static func summary(record: Dictionary) -> String:
	if record.get("method", "").is_empty(): return ""
	var lines: Array[String] = []
	if varek(record) == "cooperating":
		lines.append("Varek held the gate open.")
	else:
		lines.append("You stopped the Crown. Varek ran into a side passage.")
	match record.get("outcome"):
		"exit": lines.append("You made it through the south gate.")
		"deadline": lines.append("The gate fell. You got out through the side passage.")
		"retreat": lines.append("You took the emergency passage out.")
		"defeat": lines.append("You woke outside the Court.")
	if finished(record): lines.append("The Court relay can still close the crossing with its manual seal.")
	return " ".join(lines)


static func valid(record: Variant, road: Dictionary, tick: int) -> bool:
	if not record is Dictionary: return false
	if record.is_empty(): return true
	if record.size() != (6 if record.has("service") else 5) or record.get("version") != VERSION: return false
	if record.has("service") and record.service not in ["open", "read"]: return false
	if not _valid_tick(record.get("opened_tick"), tick) or not _valid_tick(record.get("resolved_tick"), tick):
		return false
	var method: Variant = record.get("method")
	var outcome: Variant = record.get("outcome")
	if method == "":
		return outcome == "" and record.opened_tick == -1 and record.resolved_tick == -1 and not road.has("last_relay")
	if not METHODS.has(method) or record.opened_tick < 0 or not _court_evidence(road):
		return false
	if outcome == "": return record.resolved_tick == -1 and not road.has("last_relay")
	if not outcome in OUTCOMES or record.resolved_tick < record.opened_tick: return false
	match outcome:
		"exit": return record.resolved_tick <= _deadline(record)
		"deadline": return record.resolved_tick >= _deadline(record)
	return true


static func _resolve(record: Dictionary, outcome: String, tick: int) -> Dictionary:
	record.outcome = outcome
	record.resolved_tick = tick
	return _result(true, summary(record), outcome != "exit")


static func _deadline(record: Dictionary) -> int:
	return int(record.opened_tick) + ESCAPE_TICKS + (VAREK_AID_TICKS if varek(record) == "cooperating" else 0)


static func _court_evidence(road: Dictionary) -> bool:
	return road.get("pale_court") in ["register", "tablet"]


static func _valid_tick(value: Variant, now: int) -> bool:
	return (value is int or value is float) and value >= -1 and value <= now and value == floor(value)


static func _result(accepted: bool, message: String = "", recover: bool = false) -> Dictionary:
	return {"accepted": accepted, "message": message, "recover": recover}
