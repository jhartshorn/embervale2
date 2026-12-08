extends RefCounted

const HushRescue = preload("res://src/game/hush_rescue.gd")
const COURT_SHUTOFF := "shutoff"
const MARKET_ROLL_LEAD := "Halia has an update on the market groups. Visit her workbench in the western market, or read the roll at the market refuge."
const STOPS = ["nessa_fort", "thornrest", "pale_court", "last_relay", "wayfarers_rest"]
const CHAPTERS = ["Trouble at Nessa’s fort", "Thornrest in danger", "Catch the thief", "Free the Dawnfire", "The road home"]
const LEADS = [
	"Follow the King’s Road east. Help Captain Nessa at the fort.",
	"Warn the people at Thornrest before the tear reaches them.",
	"Find Varek and the stolen Dawnfire in the Pale Court courtyard.",
	"Free the Dawnfire at the Court relay. Decide whether to leave the crossing open.",
	"Follow the King’s Road west. Tell the innkeeper what happened.",
]
const ACTIONS = [
	{"nessa": "Ask Nessa where the thief went", "orders": "Check the route to Thornrest"},
	{"refuge": "Send the crew to lead families out", "anchor": "Send the crew to hold the road"},
	{"register": "Check Varek’s controls", "tablet": "Check the backup controls"},
	{"seal": "Free the Dawnfire and shut the arch", "restore": "Restore a safe crossing", "open": "Keep a guarded crossing open", "bargain": "Take the Listener’s offer"},
	{"report": "Tell the innkeeper how dawn came back"},
]
const BRIEFS = [
	"‘The Hollowed are at our gate.’ Nessa points to the watchtower. ‘We can hold them here or get our supply crew to shelter. I need you with us.’",
	"‘The ground is cracking.’ The crew leader grips a rope. ‘We can get the families out or hold the road for more help. Where do you need us?’",
	"Varek is using the stolen Dawnfire to reach a road that vanished. Every time he pulls the lever, another piece of the valley disappears.",
	"The stolen Dawnfire is burning through the Court relay. Stop it before the tear spreads.",
	"The innkeeper throws the shutters open. ‘I’d forgotten how warm the light feels. Tell me who made it home.’",
]
const RESULTS = {
	"nessa": "Nessa calls after you. ‘Varek took the Dawnfire. The road’s cracked open all the way to Thornrest.’",
	"orders": "From the watchtower you see a bright scar running through Thornrest. The stolen Dawnfire is still moving east.",
	"refuge": "The crew leads Thornrest’s families out. When they’re safe, they can help guard the crossing.",
	"anchor": "The crew ties down the stones and keeps the relief road open.",
	"register": "You can stop the Crown here. The Court relay controls the way back into the Hush.",
	"tablet": "The tablet explains how to stop the Crown and use the Court relay.",
	"seal": "The Dawnfire is free and the arch is shut.",
	"report": "The innkeeper listens as morning light falls across the King’s Road.",
}


static func valid(record: Variant) -> bool:
	if not record is Dictionary or record.size() > STOPS.size(): return false
	for index in record.size():
		if not _valid_action(index, record.get(STOPS[index])): return false
	return true


static func _valid_action(index: int, action: Variant) -> bool:
	return ACTIONS[index].has(action) or (index == 2 and action == COURT_SHUTOFF)


static func valid_thornrest(work: Variant, road: Dictionary) -> bool:
	if not work is Dictionary: return false
	if work.is_empty(): return true
	if work.size() != 2 or not ACTIONS[1].has(work.get("plan")) or not road.has("nessa_fort"):
		return false
	var completed: String = road.get("thornrest", "")
	match work.get("outcome"):
		"": return completed.is_empty()
		"completed": return completed == work.plan
		"failed": return completed in ["", "anchor"]
		"withdrawn": return completed == "anchor"
	return false


static func ready(district: Dictionary) -> bool:
	var hush: Dictionary = district.get("hush", {})
	if not hush.get("entered", false) or not HushRescue.survival_known(hush.evidence): return false
	if is_dawn_quest(district): return hush.people.miri.status == "returned"
	return district.get("completed", false)


static func is_dawn_quest(district: Dictionary) -> bool:
	return district.get("dawn_quest", false) == true


static func market_roll_available(district: Dictionary, road: Dictionary) -> bool:
	return is_dawn_quest(district) and district.has("festival") and road.has("wayfarers_rest")


static func finished(record: Dictionary) -> bool:
	return record.has("last_relay")


static func sealed(record: Dictionary) -> bool:
	return record.get("last_relay") == "seal"


static func court_procedure(record: Dictionary) -> bool:
	return _valid_action(2, record.get("pale_court"))


static func objective(record: Dictionary) -> Dictionary:
	var stage := record.size()
	if stage >= STOPS.size(): return {}
	return {"id": STOPS[stage], "chapter": CHAPTERS[stage], "lead": LEADS[stage],
		"brief": BRIEFS[stage], "actions": ACTIONS[stage]}


static func commit(record: Dictionary, stop: String, action: String) -> bool:
	var next := objective(record)
	if next.get("id") != stop or not _valid_action(record.size(), action): return false
	record[stop] = action
	return true


static func survivor_summary(district: Dictionary) -> String:
	var returned: Array[String] = []
	var beyond: Array[String] = []
	for person in district.get("hush", {}).get("people", {}).values():
		if person.status == "returned":
			returned.append(person.name)
		else:
			beyond.append(person.name)
	var lines: Array[String] = []
	var safe := "Back in the valley" if is_dawn_quest(district) else "At the Sunken Fane refuge"
	if not returned.is_empty(): lines.append(safe + " · " + ", ".join(returned))
	if not beyond.is_empty(): lines.append("Still in the Hush · " + ", ".join(beyond))
	return "\n".join(lines)
