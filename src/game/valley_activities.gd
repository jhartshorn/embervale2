extends RefCounted

const Routes = preload("res://src/world/valley_routes.gd")
const Progression = preload("res://src/game/progression.gd")
const Loot = preload("res://src/game/loot.gd")
const BRACKEN_FIELD := "bracken_lantern"
const BRACKEN_TITLE := "A light for Alderbrook"
const BRACKEN_MILESTONE := "valley_bracken_lantern"
const BRACKEN_BEACONS := "bracken_search_beacon"
const BRACKEN_SPARE_ID := "bracken_spare"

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
