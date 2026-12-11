extends RefCounted

const Routes = preload("res://src/world/valley_routes.gd")
const Progression = preload("res://src/game/progression.gd")
const Loot = preload("res://src/game/loot.gd")
const Mine = preload("res://src/game/abandoned_mine.gd")
const BRACKEN_FIELD := "bracken_lantern"
const BRACKEN_TITLE := "A light for Alderbrook"
const BRACKEN_MILESTONE := "valley_bracken_lantern"
const BRACKEN_BEACONS := "bracken_search_beacon"
const BRACKEN_SPARE_ID := "bracken_spare"
const MINE_LEAD_FIELD := "alderbrook_mine_lead"
const MINE_LEAD_TITLE := "Alderbrook’s shift kit"
const MINE_LEAD_MILESTONE := "valley_alderbrook_gallery"
const MILLFIELD_EMBERS := "millfield_hearth_embers"

const DISPATCHES = {
	"pinewatch": {"destination": "alderbrook", "cargo": "the winter patrol roster", "coin": 14},
	"kilnward": {"destination": "millfield", "cargo": "the mill’s order for firebricks", "coin": 16},
	"lantern_hold": {"destination": "moorcross", "cargo": "a warning about the Hollowed", "coin": 18},
}
const NOTES = {
	"pinewatch": "The pines have split two of the winter patrol’s signposts. The watch has drawn up a fresh roster for the households at Alderbrook.",
	"alderbrook": "The hamlet keeps its own list of travellers overdue on the pine road. A copy of the watch roster will tell them when to light the search lanterns.",
	"kilnward": "“Our spare firebricks are already at Millfield. Take this order to the miller so they can break the fort’s seal and use them.”",
	"millfield": "“The mill still turns, but the hearth’s cracked. Kilnward sent bricks. We need their written order to open the crate.”",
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


static func millfield_hearth_ready(state: Dictionary) -> bool:
	return state.get("valley", {}).get("work", {}).get("kilnward") == "complete"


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


static func bracken_record(state: Dictionary) -> Dictionary:
	return state.get(BRACKEN_FIELD, {})


static func valid_bracken(state: Dictionary) -> bool:
	var rewarded: bool = state.get("progression", {}).get("milestones", {}).has(BRACKEN_MILESTONE)
	if not state.has(BRACKEN_FIELD): return not rewarded
	var saved: Variant = state[BRACKEN_FIELD]
	if not saved is Dictionary or saved.size() != 3: return false
	if not saved.get("approach") in Routes.BRACKEN_CLUES and saved.get("approach") != Routes.BRACKEN_FALLBACK:
		return false
	if not saved.get("stage") in ["search", "spare", "light", "complete"] or not saved.get("tracked") is bool:
		return false
	if saved.stage == "search" and saved.approach == Routes.BRACKEN_FALLBACK: return false
	return (rewarded and not saved.tracked) if saved.stage == "complete" else not rewarded


static func bracken_option(state: Dictionary, site: String, approach: String) -> Dictionary:
	var saved := bracken_record(state)
	var stage: String = saved.get("stage", "")
	if site == "alderbrook":
		if stage.is_empty():
			return {"label": "Ask about the unlit beacon", "step": "search",
				"detail": "“The search beacon at Bracken Stones went out. People still come home by its light.”"}
		return {"detail": bracken_objective(state).text}
	if site == "bracken_stones":
		match stage:
			"", "search":
				return {"label": "Read the lantern keeper’s note", "step": "spare",
					"detail": "The beacon is cold. Its keeper left a folded note in the hood."}
			"spare":
				return {"detail": bracken_objective(state).text}
			"light":
				return {"label": "Light the search beacon", "step": "complete",
					"detail": "The striker fits the catch. A note under the lamp promises the keeper’s Emberbound weapon to whoever relights it."}
			"complete":
				return {"detail": bracken_objective(state).text}
	if site == BRACKEN_SPARE_ID:
		if stage == "spare":
			return {"label": "Take the spare striker", "step": "light",
				"detail": "A spare striker lies in the dry hollow behind the standing stones."}
		return {"detail": "The keeper’s shutter has a recess for a small piece of iron."}
	if site == saved.get("approach", approach) and Routes.BRACKEN_CLUES.has(site):
		if stage in ["", "search", "spare"]:
			return {"label": "Read the patrol mark", "step": "light",
				"detail": "The patrol mark points to the keeper’s striker, wrapped in oilcloth at its foot."}
		return {"detail": "Only the patrol mark remains. You have the striker."}
	return {}


static func advance_bracken(state: Dictionary, site: String, approach: String) -> Dictionary:
	var option := bracken_option(state, site, approach)
	var step: String = option.get("step", "")
	if step.is_empty(): return {}
	var saved := bracken_record(state)
	if saved.is_empty():
		saved = {"approach": approach, "stage": "", "tracked": true}
		state[BRACKEN_FIELD] = saved
	if step == "search" and saved.approach == Routes.BRACKEN_FALLBACK:
		step = "light"
	saved.stage = step
	if step != "complete":
		var message: String = bracken_objective(state).text
		if site == "alderbrook" and saved.approach == Routes.BRACKEN_FALLBACK:
			message = "The resident hands you a spare striker. " + message
		return {"message": message}
	saved.tracked = false
	var xp := Progression.award_milestone(state.progression, BRACKEN_MILESTONE)
	var rewards := Loot.grant(state, {"item_id": "emberbound", "gold": 0})
	var message := "Bracken’s beacon is burning. Alderbrook lights its return lamp."
	if xp.xp > 0: message += " · %d XP" % xp.xp
	return {"message": message, "rewards": rewards}


static func bracken_objective(state: Dictionary) -> Dictionary:
	var saved := bracken_record(state)
	match saved.get("stage"):
		"search":
			var clue: Dictionary = Routes.BRACKEN_CLUES[saved.approach]
			return {"point": clue.position, "title": clue.title, "text": clue.hint}
		"spare":
			return {"point": Routes.BRACKEN_SPARE, "title": "Keeper’s spare",
				"text": "Find the spare striker in the recess north of the standing stones."}
		"light":
			return {"point": Routes.SITES.bracken_stones.position, "title": "Bracken search beacon",
				"text": "Take the striker to the search beacon at Bracken Stones. The signed trail from Alderbrook leads there."}
		"complete":
			return {"text": "The beacon is burning. Alderbrook’s return lamp answers it from the hamlet."}
	return {}


static func mine_lead_record(state: Dictionary) -> Dictionary:
	return state.get(MINE_LEAD_FIELD, {})


static func valid_mine_lead(state: Dictionary) -> bool:
	var rewarded: bool = state.get("progression", {}).get("milestones", {}).has(MINE_LEAD_MILESTONE)
	if not state.has(MINE_LEAD_FIELD): return not rewarded
	var saved: Variant = state[MINE_LEAD_FIELD]
	if not saved is Dictionary or saved.size() != 2 or not saved.get("tracked") is bool:
		return false
	var site_id: Variant = saved.get("site_id")
	if not site_id is String or bracken_record(state).get("stage") != "complete": return false
	var mine: Dictionary = state.get(Mine.MINES_FIELD, {}).get(site_id, {})
	return not mine.is_empty() and mine.shortcut_open == rewarded and (not rewarded or not saved.tracked)


static func mine_lead_offer(state: Dictionary) -> String:
	if bracken_record(state).get("stage") != "complete" or state.has(MINE_LEAD_FIELD): return ""
	var mines: Dictionary = state.get(Mine.MINES_FIELD, {})
	var ids := mines.keys()
	ids.sort()
	var nearest := ""
	var nearest_distance_squared := INF
	var alderbrook: Vector2 = Routes.SITES.alderbrook.position
	for id: String in ids:
		var mine: Dictionary = mines[id]
		if mine.shortcut_open: continue
		var distance_squared := Mine.surface_position(mine).distance_squared_to(alderbrook)
		if distance_squared >= nearest_distance_squared: continue
		nearest_distance_squared = distance_squared
		nearest = id
	return nearest


static func take_mine_lead(state: Dictionary, site_id: String) -> bool:
	if site_id.is_empty() or site_id != mine_lead_offer(state): return false
	state[MINE_LEAD_FIELD] = {"site_id": site_id, "tracked": true}
	return true


static func mine_lead_complete(state: Dictionary) -> bool:
	var lead := mine_lead_record(state)
	return not lead.is_empty() and state[Mine.MINES_FIELD][lead.site_id].shortcut_open


static func mine_lead_text(state: Dictionary) -> String:
	var lead := mine_lead_record(state)
	if lead.is_empty(): return ""
	var mine: Dictionary = state[Mine.MINES_FIELD][lead.site_id]
	if mine.shortcut_open:
		return "%s’s service gallery is open and the steam has stopped. You collected Alderbrook’s shift kit." % mine.name
	var route := "Take a side lane around the steam. Open the service gallery to collect the shift kit."
	if Mine.pumps_started(mine) < 2: route = "Defeat the mine guards to open the lower tracks. " + route
	return mine.name + " · " + route


static func complete_mine_lead(state: Dictionary) -> Dictionary:
	var lead := mine_lead_record(state)
	if lead.is_empty() or lead.site_id != state.get(Mine.ACTIVE_FIELD): return {}
	var mine := Mine.active_record(state)
	if mine.is_empty() or mine.shortcut_open or Mine.pumps_started(mine) != 2: return {}
	mine.shortcut_open = true
	lead.tracked = false
	var xp := Progression.award_milestone(state.progression, MINE_LEAD_MILESTONE)
	var rewards := Loot.grant(state, {"item_id": "stone_draught", "gold": 8})
	rewards.append_array(Loot.grant(state, {"item_id": "might_draught", "gold": 0}))
	var message := "Service gallery open. Steam shut off. Alderbrook’s shift kit collected."
	if xp.xp > 0: message += " · %d XP" % xp.xp
	return {"message": message, "rewards": rewards}
