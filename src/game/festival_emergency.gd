extends RefCounted

const VERSION = 1
const BRIEFINGS = {
	"halia": "Speak to Halia at the market workbench",
	"workbench": "Inspect the public survey and workbench",
}
const GROUPS = {
	"family": {"name": "North-stall families", "anchor": "north_stalls"},
	"workers": {"name": "Injured workers", "anchor": "fountain"},
	"volunteers": {"name": "Waystone volunteers", "anchor": "waystone"},
	"arcade": {"name": "East arcade occupants", "anchor": "east_arcade"},
}
const TASKS = {
	"family_foot": {
		"group": "family",
		"label": "Lead the families along the marked foot lane",
		"message": "The families follow you to the refuge on foot.",
	},
	"family_local": {
		"group": "family", "authority": "local",
		"label": "Use the local wagon to evacuate the families",
		"message": "The repaired span freed a local wagon. It carries the families to the refuge.",
	},
	"family_hold": {
		"group": "family", "authority": "hold",
		"label": "Request the hold wagon to evacuate the families",
		"message": "The officer releases the hold wagon under the crossing agreement. The families reach the refuge.",
	},
	"workers": {
		"group": "workers",
		"label": "Stabilise the injured workers and bring them to refuge",
		"message": "You stabilise the injured workers and lead them out by the fountain.",
	},
	"volunteers": {
		"group": "volunteers",
		"label": "Free the loose waystone and evacuate the volunteers",
		"message": "The volunteers recover the loose waystone and reach the refuge.",
	},
}
const REFUGE = "market_refuge"
const WITHDRAW = "withdraw"


static func ready(state: Dictionary) -> bool:
	var hush: Dictionary = state.get("hush", {})
	return (state.get("completed", false) and hush.get("site") == "taken"
		and hush.get("evidence", {}).has("boundary"))


static func finished(record: Dictionary) -> bool:
	var steps: Array = record.get("steps", [])
	return steps.size() == 2 or WITHDRAW in steps


static func station(record: Dictionary) -> String:
	if record.is_empty(): return "festival_workbench"
	if finished(record): return "fane"
	return "festival_refuge"


static func objective(record: Dictionary) -> String:
	if record.is_empty():
		return "Find Halia at the western market workbench. The public survey and her notes remain there if she is away."
	if finished(record):
		return "Follow the waystone maker’s mark to the Sunken Fane."
	if record.steps.is_empty():
		return "The first bell took the east arcade. At the marked refuge, choose which group to help first."
	return "One group reached the refuge. Choose one more intervention before the second bell, or withdraw."


static func choices(record: Dictionary, authority: String) -> Dictionary:
	if record.is_empty(): return BRIEFINGS.duplicate()
	if finished(record): return {}
	var decisions := {}
	for id: String in TASKS:
		if _available(record.steps, id, authority): decisions[id] = TASKS[id].label
	decisions[WITHDRAW] = "Withdraw and leave the remaining groups to seek shelter"
	return decisions


static func act(record: Dictionary, action: String, authority: String) -> Dictionary:
	if record.is_empty():
		if not BRIEFINGS.has(action): return _answer(false, "Find Halia or read the public survey before entering the market crisis.")
		record.merge({"version": VERSION, "briefing": action, "steps": []})
		if action == "halia":
			return _answer(true, "The bell sounds and the east arcade vanishes. Halia marks its interrupted paving and points to a Fane maker’s mark on the surviving stone. The marked refuge remains open.")
		return _answer(true, "The public survey places an arcade where the bell left bare ground. A mould and the former keeper’s route notes connect the surviving mark to the Sunken Fane. The marked refuge remains open.")
	if finished(record):
		return _answer(false, "The second bell has sounded. The Sunken Fane lead is recorded.")
	if not choices(record, authority).has(action):
		return _answer(false, "That group or evacuation lane is unavailable.")
	record.steps.append(action)
	var message: String = "You withdraw to the marked refuge." if action == WITHDRAW else TASKS[action].message
	if finished(record):
		message += " The second bell takes the remaining groups. The waystone mark points to the Sunken Fane."
	return _answer(true, message)


static func outcomes(record: Dictionary) -> Dictionary:
	var groups := {}
	for id: String in GROUPS:
		groups[id] = {"status": "present", "destination": GROUPS[id].anchor}
	if record.is_empty(): return groups
	groups.arcade = {"status": "missing", "destination": "hush_arcade"}
	for step in record.steps:
		if step != WITHDRAW: groups[TASKS[step].group] = {"status": "safe", "destination": REFUGE}
	if finished(record):
		for id in ["family", "workers", "volunteers"]:
			if groups[id].status == "present":
				groups[id] = {"status": "missing", "destination": "hush_market"}
	return groups


static func summary(record: Dictionary) -> String:
	if record.is_empty(): return ""
	var groups := outcomes(record)
	var safe: Array[String] = []
	var missing: Array[String] = []
	for id: String in GROUPS:
		match groups[id].status:
			"safe": safe.append(GROUPS[id].name)
			"missing": missing.append(GROUPS[id].name)
	var refuge := "No group reached the refuge." if safe.is_empty() else "At the refuge · " + ", ".join(safe) + "."
	return refuge + " Missing · " + ", ".join(missing) + "."


static func valid(record: Variant, authority: String) -> bool:
	if not record is Dictionary: return false
	if record.is_empty(): return true
	if record.size() != 3 or record.get("version") != VERSION or not BRIEFINGS.has(record.get("briefing")):
		return false
	var steps: Variant = record.get("steps")
	if not steps is Array or steps.size() > 2: return false
	var completed: Array = []
	for step in steps:
		if not step is String or WITHDRAW in completed: return false
		if step != WITHDRAW and not _available(completed, step, authority): return false
		completed.append(step)
	return true


static func _available(previous: Array, action: String, authority: String) -> bool:
	if not TASKS.has(action): return false
	var task: Dictionary = TASKS[action]
	if task.has("authority") and task.authority != authority: return false
	for step in previous:
		if TASKS.has(step) and TASKS[step].group == task.group: return false
	return true


static func _answer(accepted: bool, message: String) -> Dictionary:
	return {"accepted": accepted, "message": message}
