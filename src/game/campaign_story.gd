extends RefCounted

const HushRescue = preload("res://src/game/hush_rescue.gd")
const STOPS = ["nessa_fort", "thornrest", "pale_court", "last_relay", "wayfarers_rest"]
const CHAPTERS = ["The King’s Road", "The Empty Places", "The Pale Court", "The Last Road", "The road home"]
const LEADS = [
	"Follow the King’s Road east to Nessa’s fort. Ask how to reach the threatened settlements.",
	"Continue east to Thornrest. Choose what the relief crews should protect.",
	"Follow the eastern road to the Pale Court. Learn how to close the breaches.",
	"Follow the Court road to the final relay. Prepare the route or choose how to resolve the breach.",
	"Take the surface road west to the Wayfarer’s Rest sign. Report to the innkeeper inside.",
]
const ACTIONS = [
	{"nessa": "Read Nessa’s account", "orders": "Study the recovered road orders"},
	{"refuge": "Assign the crew to evacuate the refuge", "anchor": "Assign the crew to secure the road anchor"},
	{"register": "Read the Deep Register", "tablet": "Read the independent closure tablet"},
	{"seal": "Close the Hollow Roads", "restore": "Restore the roads", "open": "Keep the roads open", "bargain": "Accept the Listener’s bargain"},
	{"report": "Tell the innkeeper what happened"},
]
const BRIEFS = [
	"Nessa’s signed account and the recovered orders each place Varek’s tests on the King’s Road. Both point to Thornrest, where the damaged anchor has put the relief route at risk.",
	"The relief crew can escort the refuge households west or secure the damaged road anchor. The surface road remains passable either way.",
	"The Deep Register and the closure tablet each describe how to operate the final relay by hand. The Great Binding would open a breach. Your lantern can engage the closing mechanism.",
	"The relay can close the breach by hand. Other choices need prepared relays, willing help or terms from the Listener.",
	"The innkeeper has laid out the old receipt and a fresh road ledger. There is room to record the names of the people who came home.",
]
const RESULTS = {
	"nessa": "Nessa’s account describes deliberate tests by Varek and names Thornrest as the next place at risk.",
	"orders": "Varek’s test orders identify the Thornrest anchor as the next trial of the Binding.",
	"refuge": "The crew commits to escorting the refuge households west.",
	"anchor": "The crew commits to securing the Thornrest road anchor.",
	"register": "The Deep Register records the manual seal and the danger of attempting the Great Binding.",
	"tablet": "The independent closure tablet records the manual seal and the direction of the breach.",
	"seal": "The final relay closes the Hollow Roads. The surface road leads back to Wayfarer’s Rest.",
	"report": "The innkeeper records the last crossing in the road ledger.",
}


static func valid(record: Variant) -> bool:
	if not record is Dictionary or record.size() > STOPS.size(): return false
	for index in record.size():
		if not ACTIONS[index].has(record.get(STOPS[index])): return false
	return true


static func ready(district: Dictionary) -> bool:
	var hush: Dictionary = district.get("hush", {})
	return (district.get("completed", false) and hush.get("entered", false)
		and HushRescue.survival_known(hush.evidence))


static func finished(record: Dictionary) -> bool:
	return record.has("last_relay")


static func sealed(record: Dictionary) -> bool:
	return record.get("last_relay") == "seal"


static func objective(record: Dictionary) -> Dictionary:
	var stage := record.size()
	if stage >= STOPS.size(): return {}
	return {"id": STOPS[stage], "chapter": CHAPTERS[stage], "lead": LEADS[stage],
		"brief": BRIEFS[stage], "actions": ACTIONS[stage]}


static func commit(record: Dictionary, stop: String, action: String) -> bool:
	var next := objective(record)
	if next.get("id") != stop or not next.actions.has(action): return false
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
	if not returned.is_empty(): lines.append("At the Sunken Fane refuge · " + ", ".join(returned))
	if not beyond.is_empty(): lines.append("Still in the Hush · " + ", ".join(beyond))
	return "\n".join(lines)
