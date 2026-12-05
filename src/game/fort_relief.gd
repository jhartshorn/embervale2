extends RefCounted

const VERSION = 1
const GATE = "nessa_fort"
const WATCHTOWER = "varek_watchtower"
const GATE_RAIDERS = ["nessa/gate/0", "nessa/gate/1"]
const PLANS = {
	"defend": {
		"station": GATE,
		"choice": "Fight the Hollowed at the gate",
		"brief": "Nessa sends the guards to the gate. Take down the two Hollowed and light the signal.",
		"lead": "Defeat both Hollowed at the gate, then light the signal.",
		"action": "hold_gate",
		"task": "Light Nessa’s signal",
		"complete": "The signal flares. Nessa’s watch can hold the gate now.",
	},
	"escort": {
		"station": WATCHTOWER,
		"choice": "Escort the supply crew to shelter",
		"brief": "The crew is inside the fort. Lead them north and stay close until they reach shelter.",
		"lead": "Walk north with the supply crew. Stay close until they reach the watchtower.",
		"action": "lead_crews",
		"task": "Check that the crew is safe",
		"complete": "The crew and their supplies are safe. They can help again later.",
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
		choices[BYPASS] = "Take the footpath to the watchtower"
		return choices
	var plan: Dictionary = PLANS[record.plan]
	if record.task:
		choices[RESOLVE] = "Confirm the fort is safe"
	elif plan.station == station and task_ready:
		choices[plan.action] = plan.task
	choices[WITHDRAW] = "Pull back to the watchtower"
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
		return {"station": WATCHTOWER, "text": "Take the footpath to the watchtower. Find a way to Thornrest."}
	if record.is_empty():
		return {"station": GATE, "text": "Find Captain Nessa at the fort. Help defend the gate or lead the crew to shelter."}
	var plan: Dictionary = PLANS[record.plan]
	var text: String = "Confirm the fort is safe." if record.task else plan.lead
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
