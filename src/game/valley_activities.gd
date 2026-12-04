extends RefCounted

const Routes = preload("res://src/world/valley_routes.gd")
const Progression = preload("res://src/game/progression.gd")

const DISPATCHES = {
	"pinewatch": {"destination": "alderbrook", "cargo": "the winter patrol roster", "coin": 14},
	"kilnward": {"destination": "millfield", "cargo": "the mill’s order for firebricks", "coin": 16},
	"lantern_hold": {"destination": "moorcross", "cargo": "a warning about the Hollowed", "coin": 18},
}
const NOTES = {
	"pinewatch": "The pines have split two of the winter patrol’s signposts. The watch has drawn up a fresh roster for the households at Alderbrook.",
	"alderbrook": "The hamlet keeps its own list of travellers overdue on the pine road. A copy of the watch roster will tell them when to light the search lanterns.",
	"kilnward": "Kilnward still stamps its firebricks with the old fort seal. The watch has tallied what it can spare for the mill’s drying hearth.",
	"millfield": "The mill can turn in wet weather, but its cracked hearth can’t dry the grain. The miller is waiting for the brick tally from Kilnward.",
	"lantern_hold": "The watch found Hollowed tracks where the road turns towards the moor. Its warning includes the names of the farms still keeping lamps after dark.",
	"moorcross": "The crofters take turns walking the moor road to make sure everyone gets home. They keep warnings from the hold beside the roadside lantern.",
	"dunridge": "A ridge-road family keeps a supply box out for travellers. A painted board asks anyone who can spare a little to stock it again in winter.",
	"flint_kiln": "A shallow niche in the old firing wall shelters a chest. The soot on the stones has outlasted the potters’ roof.",
	"bracken_stones": "The seams in the stone point towards the western ridge. Knife marks on their sheltered faces stop at seven, one for each farm that once shared the grazing.",
	"bell_cairn": "The bell is gone. Its hanging groove and the worn steps show where watchkeepers once rang across the moor to guide shepherds home.",
}


static func record(state: Dictionary) -> Dictionary:
	if not state.has("valley"): state.valley = {"known": {}, "work": {}}
	return state.valley


static func valid(value: Variant) -> bool:
	if not value is Dictionary or value.size() != 2: return false
	var known: Variant = value.get("known")
	var work: Variant = value.get("work")
	if not known is Dictionary or not work is Dictionary: return false
	for id in known:
		if not Routes.SITES.has(id) or not known[id] is bool or not known[id]: return false
	for id in work:
		if not known.has(id): return false
		if DISPATCHES.has(id):
			if work[id] == "complete" and known.has(DISPATCHES[id].destination): continue
			if work[id] != "active": return false
		elif Routes.SITES[id].activity not in ["cache", "survey"] or work[id] != "complete":
			return false
	return true


static func discover_nearby(state: Dictionary, point: Vector2) -> Array[String]:
	var known: Dictionary = state.get("valley", {}).get("known", {})
	var discovered: Array[String] = []
	for id: String in Routes.SITES:
		if known.has(id): continue
		var site: Dictionary = Routes.SITES[id]
		var radius := 21.0 if site.kind == "ruin" else 35.0
		if point.distance_squared_to(site.position) > radius * radius: continue
		record(state).known[id] = true
		discovered.append(id)
	return discovered


static func action(state: Dictionary, site_id: String) -> Dictionary:
	if not Routes.SITES.has(site_id): return {}
	var work: Dictionary = state.get("valley", {}).get("work", {})
	if DISPATCHES.has(site_id):
		var job: Dictionary = DISPATCHES[site_id]
		return {"id": site_id, "status": work.get(site_id, ""), "verb": "take", "label": "Take the dispatch",
			"details": "Carry %s to %s for %d gold." % [job.cargo, Routes.SITES[job.destination].title, job.coin]}
	for start: String in DISPATCHES:
		if DISPATCHES[start].destination != site_id: continue
		return {"id": start, "status": work.get(start, ""), "verb": "deliver", "label": "Deliver the dispatch",
			"details": "A dispatch is waiting at %s." % Routes.SITES[start].title}
	match Routes.SITES[site_id].activity:
		"cache": return {"id": site_id, "status": work.get(site_id, ""), "verb": "cache", "label": "Open the cache", "details": ""}
		"survey": return {"id": site_id, "status": work.get(site_id, ""), "verb": "survey", "label": "Record the site", "details": ""}
	return {}


static func can_act(option: Dictionary) -> bool:
	if option.is_empty(): return false
	return option.status == ("active" if option.verb == "deliver" else "")


static func advance(state: Dictionary, site_id: String) -> String:
	var option := action(state, site_id)
	if not can_act(option) or option.verb == "cache": return ""
	var valley := record(state)
	valley.known[site_id] = true
	if option.verb == "take":
		valley.work[option.id] = "active"
		return "Dispatch taken. Destination marked on the world map."
	valley.work[option.id] = "complete"
	var result := Progression.award_milestone(state.progression, "valley_" + option.id)
	var xp := " · %d XP" % result.xp if result.xp > 0 else ""
	if option.verb == "deliver":
		var coin: int = DISPATCHES[option.id].coin
		state.coin += coin
		return "Dispatch delivered · %d gold%s" % [coin, xp]
	return "Site recorded in your valley notes" + xp


static func open_cache(state: Dictionary, site_id: String) -> void:
	var valley := record(state)
	valley.known[site_id] = true
	valley.work[site_id] = "complete"
