extends RefCounted

const VERSION = 1
const BRIEFINGS = {
	"halia": "Talk to Halia",
	"workbench": "Look for Halia at her workbench",
}
const GROUPS = {
	"family": {"name": "Families at the stalls", "anchor": "north_stalls"},
	"workers": {"name": "Workers at the fountain", "anchor": "fountain"},
	"volunteers": {"name": "Volunteers at the stones", "anchor": "waystone"},
	"arcade": {"name": "East arcade occupants", "anchor": "east_arcade"},
}
const RESCUE_GOALS = {
	"family": "Help the families",
	"workers": "Help the injured workers",
	"volunteers": "Help the trapped volunteers",
}
const TASKS = {
	"family_foot": {
		"group": "family",
		"label": "Take the families to shelter",
		"message": "The families reach shelter on foot.",
	},
	"family_local": {
		"group": "family", "authority": "local",
		"label": "Bring the local wagon",
		"message": "The wagon carries the families to safety.",
	},
	"family_hold": {
		"group": "family", "authority": "hold",
		"label": "Ask the officer for a wagon",
		"message": "The officer’s wagon carries the families to safety.",
	},
	"workers": {
		"group": "workers",
		"label": "Help the workers to shelter",
		"message": "The injured workers are safe.",
	},
	"volunteers": {
		"group": "volunteers",
		"label": "Free the volunteers",
		"message": "The volunteers are free and reach shelter.",
	},
}
const REFUGE = "market_refuge"
const WITHDRAW = "withdraw"


static func ready(state: Dictionary) -> bool:
	var hush: Dictionary = state.get("hush", {})
	if state.get("dawn_quest", false): return hush.get("site") == "taken"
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
		return "Find Halia at the market."
	if finished(record):
		return "Follow the rift to the Sunken Fane."
	if record.has("escort"):
		return "Lead the group to the market refuge. Stay close so they can follow."
	if record.steps.is_empty():
		return "The rift took the arcade. Help two groups reach shelter."
	return "One group is safe. Help one more."


static func choices(record: Dictionary, authority: String) -> Dictionary:
	if record.is_empty(): return BRIEFINGS.duplicate()
	if finished(record): return {}
	if record.has("escort"): return {WITHDRAW: "Get yourself to safety"}
	var decisions := {}
	for id: String in TASKS:
		if _available(record.steps, id, authority): decisions[id] = TASKS[id].label
	decisions[WITHDRAW] = "Get yourself to safety"
	return decisions


static func group_choices(record: Dictionary, authority: String, group: String) -> Dictionary:
	var active := {}
	if record.is_empty() or finished(record) or record.has("escort"): return active
	for id: String in TASKS:
		if TASKS[id].group == group and _available(record.steps, id, authority):
			active[id] = TASKS[id].label
	return active


static func next_group(record: Dictionary) -> String:
	var groups := outcomes(record)
	for group: String in RESCUE_GOALS:
		if groups[group].status == "present": return group
	return ""


static func at_risk(record: Dictionary, rescuing: String = "") -> String:
	var groups := outcomes(record)
	var names: PackedStringArray = []
	for group: String in RESCUE_GOALS:
		if group != rescuing and groups[group].status == "present": names.append(GROUPS[group].name)
	return ", ".join(names)


static func volunteer_choices(record: Dictionary) -> Dictionary:
	if record.has("escort") or record.get("steps", []) != ["volunteers"]: return {}
	return {"family_foot": "Send volunteers for the families", "workers": "Send volunteers for the workers"}


static func send_volunteers(record: Dictionary, action: String) -> Dictionary:
	if not volunteer_choices(record).has(action):
		return _answer(false, "The volunteers can’t make that trip.")
	# Keep the same saved rescue outcome, regardless of who led the group.
	return _resolve(record, action)


static func act(record: Dictionary, action: String, authority: String) -> Dictionary:
	if record.is_empty():
		if not BRIEFINGS.has(action): return _answer(false, "Find Halia or read the public survey before entering the market crisis.")
		record.merge({"version": VERSION, "briefing": action, "steps": []})
		return _answer(true, "The arcade vanishes. Help two groups reach shelter!")
	if finished(record):
		return _answer(false, "The second bell has sounded. The Sunken Fane lead is recorded.")
	if not choices(record, authority).has(action):
		return _answer(false, "That group or evacuation lane is unavailable.")
	return _resolve(record, action)


static func begin_escort(record: Dictionary, action: String, authority: String) -> Dictionary:
	if not TASKS.has(action) or not group_choices(record, authority, TASKS[action].group).has(action):
		return _answer(false, "That group is unavailable for escort.")
	record.escort = action
	return _answer(true, "Stay close and lead them to the marked market refuge.")


static func escort_group(record: Dictionary) -> String:
	return TASKS.get(record.get("escort", ""), {}).get("group", "")


static func complete_escort(record: Dictionary, authority: String, at_refuge: bool) -> Dictionary:
	if not at_refuge or not _available(record.get("steps", []), record.get("escort", ""), authority) or finished(record):
		return _answer(false, "Wait for the group to reach the refuge.")
	return _resolve(record, record.escort)


static func _resolve(record: Dictionary, action: String) -> Dictionary:
	record.erase("escort")
	record.steps.append(action)
	var message: String = "You withdraw to the marked refuge." if action == WITHDRAW else TASKS[action].message
	if finished(record):
		message += " The rift spreads. It leads to the Sunken Fane."
	else:
		message += " You can help one more group."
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
	if record.size() != (4 if record.has("escort") else 3) or record.get("version") != VERSION or not BRIEFINGS.has(record.get("briefing")):
		return false
	var steps: Variant = record.get("steps")
	if not steps is Array or steps.size() > 2: return false
	var completed: Array = []
	for step in steps:
		if not step is String or WITHDRAW in completed: return false
		if step != WITHDRAW and not _available(completed, step, authority): return false
		completed.append(step)
	if record.has("escort"):
		return record.escort is String and not finished(record) and _available(steps, record.escort, authority)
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
