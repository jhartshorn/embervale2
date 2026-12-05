extends RefCounted

const VERSION = 1
const GATE = "nessa_fort"
const WATCHTOWER = "varek_watchtower"
const GATE_RAIDERS = ["nessa/gate/0", "nessa/gate/1"]
const PLANS = {
	"defend": {
		"station": GATE,
		"choice": "Commit the garrison to defending the gate",
		"brief": "The garrison holds the outer gate. The relief crews will have no escort to the watchtower refuge.",
		"lead": "Secure the outer gate and light the signal at Nessa’s deployment board.",
		"action": "hold_gate",
		"task": "Secure the gate and light the signal",
		"complete": "The signal is lit. The gate watch has a clear approach and can spare a patrol after relief is confirmed.",
	},
	"escort": {
		"station": WATCHTOWER,
		"choice": "Commit the garrison to escorting the relief crews",
		"brief": "Meet the relief crews by the watchtower refuge. The outer gate falls back to a skeleton watch while the garrison escorts them.",
		"lead": "Meet the relief crews at Varek’s watchtower and see them into the marked refuge.",
		"action": "lead_crews",
		"task": "Bring the relief crews into the watchtower refuge",
		"complete": "The crews reach the watchtower refuge with their supplies. Their volunteers can assist later.",
	},
}
const BYPASS = "bypass"
const RESOLVE = "resolve"
const WITHDRAW = "withdraw"


static func actions(record: Dictionary, station: String, task_ready: bool = true) -> Dictionary:
	var choices := {}
	if station not in [GATE, WATCHTOWER] or finished(record): return choices
	if record.is_empty():
		if station == GATE:
			for id: String in PLANS: choices[id] = PLANS[id].choice
		choices[BYPASS] = ("Leave the garrison uncommitted and take the watchtower foot route"
			if station == GATE else "Inspect the watchtower without committing the garrison")
		return choices
	var plan: Dictionary = PLANS[record.plan]
	if record.task:
		choices[RESOLVE] = "Record the result and end the emergency orders"
	elif plan.station == station and task_ready:
		choices[plan.action] = plan.task
	choices[WITHDRAW] = "Recall the garrison and withdraw from the defence"
	return choices


static func act(record: Dictionary, station: String, action: String, task_ready: bool = true) -> Dictionary:
	if not actions(record, station, task_ready).has(action):
		return _answer(false, "That order is unavailable here.")
	if record.is_empty():
		record.merge({"version": VERSION, "plan": action, "task": false, "resolution": ""})
		if action == BYPASS:
			record.resolution = "bypassed"
			return _answer(true, summary(record))
		return _answer(true, PLANS[action].brief)
	match action:
		RESOLVE:
			record.resolution = "resolved"
			return _answer(true, summary(record))
		WITHDRAW:
			record.resolution = "withdrawn"
			return _answer(true, summary(record))
		_:
			record.task = true
			return _answer(true, PLANS[record.plan].complete)


static func fail(record: Dictionary) -> bool:
	if record.is_empty() or finished(record): return false
	record.resolution = "failed"
	return true


static func finished(record: Dictionary) -> bool:
	return not record.get("resolution", "").is_empty()


static func objective(record: Dictionary) -> Dictionary:
	if finished(record):
		return {"station": WATCHTOWER, "text": "Follow the marked foot route to Varek’s watchtower and inspect the test records."}
	if record.is_empty():
		return {"station": GATE, "text": "Read the deployment board at Nessa’s fort. Choose one garrison assignment or take the watchtower foot route."}
	var plan: Dictionary = PLANS[record.plan]
	var text: String = "Record the outcome to close the commitment, or withdraw." if record.task else plan.lead
	return {"station": plan.station, "text": text}


static func effects(record: Dictionary) -> Dictionary:
	if not finished(record):
		return {"gate_watch": "pending", "relief_crews": "pending", "support": ""}
	var gate := "fallback"
	var relief := "missing"
	var support := ""
	match record.plan:
		"defend":
			if record.task or record.resolution == "failed": gate = "holding"
			if record.resolution == "resolved": support = "fort_watch"
		"escort":
			if record.task:
				relief = "fort_refuge"
				support = "relief_crews"
			elif record.resolution == "failed":
				relief = "sheltering"
	return {"gate_watch": gate, "relief_crews": relief, "support": support}


static func summary(record: Dictionary) -> String:
	if not finished(record): return objective(record).text
	var outcome := effects(record)
	var lines: Array[String] = []
	match record.resolution:
		"bypassed": lines.append("The garrison remained uncommitted.")
		"withdrawn": lines.append("You recalled the garrison.")
		"failed": lines.append("The personal attempt ended in defeat.")
	if outcome.gate_watch == "holding":
		lines.append("The gate watch holds the approach.")
	else:
		lines.append("The gate watch has fallen back to its shelter.")
	match outcome.relief_crews:
		"fort_refuge": lines.append("The relief crews and their supplies reached the watchtower refuge.")
		"sheltering": lines.append("The garrison covered the crews’ retreat. They are sheltering short of the refuge.")
		_: lines.append("The relief crews’ route went quiet. Their whereabouts are unknown.")
	lines.append("The marked foot route to the watchtower remains open.")
	return " ".join(lines)


static func valid(record: Variant) -> bool:
	if not record is Dictionary: return false
	if record.is_empty(): return true
	if record.size() != (5 if record.has("escort_progress") else 4) or record.get("version") != VERSION or not record.get("task") is bool: return false
	var plan: Variant = record.get("plan")
	var resolution: Variant = record.get("resolution")
	if record.has("escort_progress"):
		var progress: Variant = record.escort_progress
		if plan != "escort" or (not progress is float and not progress is int): return false
		if not is_finite(float(progress)) or progress < 0.0 or progress > 1.0: return false
		if record.task and not is_equal_approx(progress, 1.0): return false
	if plan == BYPASS: return resolution == "bypassed" and not record.task
	if not PLANS.has(plan) or resolution not in ["", "resolved", "withdrawn", "failed"]: return false
	return resolution != "resolved" or record.task


static func _answer(accepted: bool, message: String) -> Dictionary:
	return {"accepted": accepted, "message": message}
