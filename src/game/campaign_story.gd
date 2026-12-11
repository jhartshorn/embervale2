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
	"Free the Dawnfire at the Last Road relay. Decide whether to leave the crossing open.",
	"Follow the King’s Road west. Tell the innkeeper what happened.",
]
const ACTIONS = [
	{"nessa": "Ask Nessa where the thief went", "orders": "Look for the trail of fire"},
	{"refuge": "Lead the families to shelter", "anchor": "Mend the road with your lantern"},
	{"register": "Check Varek’s controls", "tablet": "Check the backup controls"},
	{"seal": "Free the Dawnfire and shut the arch", "restore": "Restore a safe crossing", "open": "Keep a guarded crossing open", "bargain": "Take the Listener’s offer"},
	{"report": "Tell the innkeeper how dawn came back"},
]
const BRIEFS = [
	"‘The Hollowed are at our gate.’ Nessa points to the watchtower. ‘We can hold them here or get our supply crew to shelter. I need you with us.’",
	"“Two cracks cut us off. Light the breaks so we can reach the Court, or lead our families to shelter so we can guard the arch. Either way, we’ll light the Forest relay.”",
	"Varek is using the stolen Dawnfire to reach a road that vanished. Every time he pulls the lever, another piece of the valley disappears.",
	"The stolen Dawnfire is burning through the Last Road relay. Stop it before the tear spreads.",
	"The innkeeper throws the shutters open. ‘I’d forgotten how warm the light feels. Tell me who made it home.’",
]
const RESULTS = {
	"nessa": "Nessa calls after you. ‘Varek took the Dawnfire. He went to the Pale Court. Thornrest is right in the path of the crack.’",
	"orders": "From the watchtower you see a bright scar running through Thornrest. Beyond it, the Pale Court burns gold.",
	"refuge": "The crew leads Thornrest’s families out. When they’re safe, they can help guard the crossing.",
	"anchor": "The crew crosses the mended road. They can reach the Court to help you.",
	"register": "You can stop the Crown here. The Last Road relay controls the way back into the Hush.",
	"tablet": "The tablet explains how to stop the Crown and use the Last Road relay.",
	"seal": "The Dawnfire is free and the arch is shut.",
	"report": "The innkeeper listens as morning light falls across the King’s Road.",
}


static func valid(record: Variant, dawn := false) -> bool:
	if not record is Dictionary or record.size() > STOPS.size(): return false
	if dawn:
		for stop in record:
			var index := STOPS.find(stop)
			if index < 0 or not _valid_action(index, record[stop]): return false
		if record.has("pale_court") and not has_court_lead(record): return false
		if record.has("last_relay") and not record.has("pale_court"): return false
		return not record.has("wayfarers_rest") or record.has("last_relay")
	for index in record.size():
		if not _valid_action(index, record.get(STOPS[index])): return false
	return true


static func _valid_action(index: int, action: Variant) -> bool:
	return ACTIONS[index].has(action) or (index == 2 and action == COURT_SHUTOFF)


static func valid_thornrest(work: Variant, road: Dictionary) -> bool:
	if not work is Dictionary: return false
	if work.is_empty(): return true
	if work.size() != 2 + int(work.has("progress")) + int(work.has("mended")) or not ACTIONS[1].has(work.get("plan")): return false
	if work.has("progress"):
		var progress: Variant = work.progress
		if not (progress is float or progress is int) or not is_finite(progress) or progress < 0 or progress > 1: return false
		if work.get("outcome") == "completed" and not is_equal_approx(progress, 1.0): return false
	if work.has("mended"):
		var mended: Variant = work.mended
		if work.plan != "anchor" or not (mended is int or mended is float): return false
		if not is_finite(mended) or mended != floor(mended) or mended < 0 or mended > 3: return false
		if work.get("outcome") == "completed" and mended != 3: return false
	if road.has("pale_court") and not road.has("thornrest"): return false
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


static func has_court_lead(road: Dictionary) -> bool:
	return road.has("nessa_fort") or road.has("thornrest")


# Both eastern leads exist in the world. Only the gold guide has a preferred order.
# Once a rescue starts, finish it or pull back before opening another front.
static func active_rescue(state: Dictionary) -> String:
	var road: Dictionary = state.get("road_story", {})
	if not road.has("nessa_fort") and not state.get("fort_relief", {}).is_empty(): return "nessa_fort"
	if not road.has("thornrest") and not state.get("thornrest_work", {}).is_empty(): return "thornrest"
	return ""


static func available_stops(state: Dictionary) -> Array:
	var road: Dictionary = state.get("road_story", {})
	if not is_dawn_quest(state.district.state):
		return [STOPS[road.size()]] if road.size() < STOPS.size() else []
	if road.has("wayfarers_rest"): return []
	if road.has("last_relay"): return ["wayfarers_rest"]
	if road.has("pale_court"): return ["last_relay"]
	var rescue := active_rescue(state)
	if not rescue.is_empty(): return [rescue]
	if road.has("thornrest"):
		return ["pale_court"] if road.has("nessa_fort") else ["pale_court", "nessa_fort"]
	if road.has("nessa_fort"): return ["thornrest", "pale_court"]
	return ["nessa_fort", "thornrest"]


static func current_stop(state: Dictionary) -> String:
	var options := available_stops(state)
	if options.is_empty(): return ""
	var pin: String = state.get("road_pin", "")
	if pin in options: return pin
	if state.get("court_breach", {}).has("service") and "pale_court" in options: return "pale_court"
	return options[0]


static func objective(record: Dictionary, stop: String = "") -> Dictionary:
	var stage := STOPS.find(stop) if not stop.is_empty() else record.size()
	if stage < 0 or stage >= STOPS.size(): return {}
	return {"id": STOPS[stage], "chapter": CHAPTERS[stage], "lead": LEADS[stage],
		"brief": BRIEFS[stage], "actions": ACTIONS[stage]}


static func commit(record: Dictionary, stop: String, action: String, dawn := false) -> bool:
	if record.has(stop) or not STOPS.has(stop): return false
	if dawn:
		if record.has("pale_court") and stop in ["nessa_fort", "thornrest"]: return false
		var candidate := record.duplicate()
		candidate[stop] = action
		if not valid(candidate, true): return false
	elif objective(record).get("id") != stop or not _valid_action(record.size(), action):
		return false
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
