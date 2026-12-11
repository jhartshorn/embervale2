extends RefCounted

const HushRescue = preload("res://src/game/hush_rescue.gd")
const Festival = preload("res://src/game/festival_emergency.gd")
const CampaignStory = preload("res://src/game/campaign_story.gd")
const VERSION = 1
const RELEASE_HANDLE = "relay_release_handle"
const RELAYS = {
	"last_relay": "Last Road relay",
	"forest_relay": "Forest relay",
	"western_relay": "Western Road relay",
}
const HUSH_WATCH = HushRescue.WATCHERS
const TITLES = {
	"seal": "The Last Door Closed",
	"restore": "The Roads Restored",
	"open": "The Open Roads",
	"bargain": "The Listener’s Bargain",
}
const PASSAGES = {
	"seal": "sealed",
	"restore": "stabilised",
	"open": "guarded",
	"bargain": "listener",
}
const SURFACE_GROUPS = {
	"thornrest": "Thornrest relief crew",
	"festival": "Western market volunteers",
	"fort_watch": "Nessa’s fort watch",
	"relief_crews": "Nessa’s relief crews",
}


static func watch_name(id: String) -> String:
	var group: String = SURFACE_GROUPS[id]
	return group if id in ["fort_watch", "relief_crews"] else "the " + group


# A rescue can do the work of a relay visit. Rebuild this help from the
# journey on a surface landing, including older saves between chapters.
static func connect_allies(state: Dictionary) -> void:
	var district: Dictionary = state.district.state
	var road: Dictionary = state.get("road_story", {})
	if not CampaignStory.is_dawn_quest(district) or not _ready(district) or CampaignStory.finished(road): return
	var record: Dictionary = state.get("finale", {})
	var steps: Array = district.get("festival", {}).get("steps", [])
	if steps.size() == 2 and Festival.WITHDRAW not in steps:
		_start_record(record).western_relay = "ready"
	if state.get("thornrest_work", {}).get("outcome") == "completed":
		_start_record(record).forest_relay = "ready"
	if state.get("relay_release") == "ready":
		var facts := _start_record(record)
		facts.last_relay = "ready"
		facts.lane = true
	if not record.is_empty(): state.finale = record


static func preparation(record: Dictionary, station: String, road: Dictionary, district: Dictionary, fort_support: String = "") -> Dictionary:
	var actions := {}
	if not _ready(district) or not ending(record, road).is_empty(): return actions
	if district.get("space") != ("hush" if station == "hush_notice" else "surface"): return actions
	var facts: Dictionary = record.get("preparation", {})
	var dawn := CampaignStory.is_dawn_quest(district)
	if dawn and RELAYS.has(station):
		if station != "last_relay" and facts.get(station) != "ready":
			actions.light = "Light the stone with your lantern"
	elif RELAYS.has(station):
		match facts.get(station, ""):
			"": actions.align = "Turn the alignment wheel"
			"aligned": actions.couple = "Secure the local coupling"
	if not CampaignStory.court_procedure(road): return actions
	match station:
		"pale_court":
			if not facts.has("housing"): actions.study_housing = "Study the Crown housing’s operating instructions"
		"hush_notice":
			if hush_available(district) and not facts.has("hush_watch"):
				actions.rally_hush = "Ask Tavin and Elin to hold the far side"
		"last_relay":
			var supporters := surface_group(road, district, fort_support)
			if dawn:
				if hush_available(district) and not supporters.is_empty() and (not facts.has("hush_watch") or facts.get("surface_watch") != supporters):
					actions.signal_watch = "Call both watches through the lantern"
			else:
				if not facts.has("lane"): actions.survey_lane = "Mark the evacuation lane on both sides of the crossing"
				if not supporters.is_empty() and not facts.has("surface_watch"):
					actions.rally_surface = "Ask %s to hold the surface approach" % watch_name(supporters)
			for id: String in HushRescue.PEOPLE:
				if _trapped(district, id) and facts.get("offer") != id:
					actions["terms/" + id] = "Read the Listener’s terms for " + HushRescue.PEOPLE[id].name
	return actions


static func prepare(record: Dictionary, station: String, action: String, road: Dictionary, district: Dictionary, fort_support: String = "") -> Dictionary:
	if not preparation(record, station, road, district, fort_support).has(action):
		return _answer(false, "You can’t do that here.")
	var facts := _start_record(record)
	match action:
		"light":
			facts[station] = "ready"
			return _answer(true, "Your lantern wakes the %s. The light holds." % RELAYS[station])
		"signal_watch":
			facts.surface_watch = surface_group(road, district, fort_support)
			facts.hush_watch = true
			return _answer(true, "Two flashes answer from the Hush. Tavin and Elin will keep watch with %s." % watch_name(facts.surface_watch))
		"align":
			facts[station] = "aligned"
			return _answer(true, "You align the %s. Fasten its coupling before you leave." % RELAYS[station])
		"couple":
			facts[station] = "ready"
			return _answer(true, "%s is ready." % RELAYS[station])
		"study_housing":
			facts.housing = true
			return _answer(true, "The instructions show how to use the Crown to make the old routes safe again.")
		"survey_lane":
			facts.lane = true
			return _answer(true, "You mark the route between the Hush gathering point and the Fane refuge.")
		"rally_surface":
			facts.surface_watch = surface_group(road, district, fort_support)
			return _answer(true, "%s agree to guard this side of the crossing." % SURFACE_GROUPS[facts.surface_watch])
		"rally_hush":
			facts.hush_watch = true
			return _answer(true, "Tavin and Elin agree to keep watch at the gathering point in the Hush.")
		_:
			facts.offer = action.trim_prefix("terms/")
			return _answer(true, _bargain_terms(facts.offer))


static func endings(record: Dictionary, road: Dictionary, district: Dictionary, fort_support: String = "") -> Dictionary:
	var choices := {}
	if district.get("space") != "surface" or not _ready(district) or not CampaignStory.court_procedure(road):
		return choices
	if not ending(record, road).is_empty(): return choices
	var facts: Dictionary = record.get("preparation", {})
	var dawn := CampaignStory.is_dawn_quest(district)
	var missing_relays: Array[String] = []
	for station: String in RELAYS:
		if facts.get(station) != "ready": missing_relays.append(RELAYS[station])
	var relay_task := "Finish preparing the " + ", ".join(missing_relays) + "."
	var restore_needs: Array[String] = []
	var open_needs: Array[String] = []
	if not missing_relays.is_empty():
		restore_needs.append(relay_task)
		if not dawn: open_needs.append(relay_task)
	if not facts.has("housing"):
		restore_needs.append("Study the Crown housing at the Pale Court.")
	if not facts.has("lane") or (dawn and facts.get("last_relay") != "ready"):
		open_needs.append("Catch the fire and turn the release wheel." if dawn else "Mark the evacuation lane at the Last Road relay.")
	var supporters := surface_group(road, district, fort_support)
	if supporters.is_empty():
		open_needs.append("Nobody is free to guard this side of the crossing.")
	if not hush_available(district):
		open_needs.append("Tavin and Elin must both be in the Hush to hold the far side.")
	elif dawn:
		if not supporters.is_empty() and (facts.get("surface_watch") != supporters or not facts.has("hush_watch")):
			open_needs.append("Call Tavin, Elin and %s through the lantern." % watch_name(supporters))
	else:
		if facts.get("surface_watch") != supporters and not supporters.is_empty():
			open_needs.append("Ask for help guarding this side of the crossing.")
		if not facts.has("hush_watch"): open_needs.append("Ask Tavin and Elin at the Hush gathering point.")
	var offer: String = facts.get("offer", "")
	var bargain_needs: Array[String] = []
	var bargain_cost := ""
	if _trapped(district, offer):
		bargain_cost = _bargain_terms(offer)
	elif HushRescue.PEOPLE.keys().any(func(id): return _trapped(district, id)):
		bargain_needs.append("Choose someone still in the Hush and read the Listener’s terms for bringing them back.")
	else:
		bargain_needs.append("The Listener has no one it can bring back.")
	var trapped: Array[String] = []
	for id: String in HushRescue.PEOPLE:
		if _trapped(district, id): trapped.append(HushRescue.PEOPLE[id].name)
	var seal_cost := "Close the Fane crossing. Miri, Tavin and Elin are safe."
	if not trapped.is_empty():
		seal_cost = "Close the crossing both ways. %s will stay in the Hush." % ", ".join(trapped)
	if CampaignStory.is_dawn_quest(district):
		seal_cost = "Free the Dawnfire now. " + seal_cost
		if Festival.finished(district.get("festival", {})):
			seal_cost += " People from the market are still missing."
	var later := "The three stones will hold the arch open without a watch."
	if not trapped.is_empty(): later += " You can return for %s." % " and ".join(trapped)
	var guarded := "Keep the arch open with guards on both sides. Tavin and Elin can come home later, but the Hush can reach the valley."
	if dawn:
		var warning := " The missing market groups are still beyond reach."
		later += warning
		guarded += warning
		if not bargain_cost.is_empty(): bargain_cost += warning
	choices.seal = _choice("seal", seal_cost, [])
	choices.restore = _choice("restore", later, restore_needs)
	choices.open = _choice("open", guarded, open_needs)
	choices.bargain = _choice("bargain", bargain_cost, bargain_needs)
	return choices


static func commit(record: Dictionary, id: String, road: Dictionary, district: Dictionary, fort_support: String = "") -> Dictionary:
	var choice: Dictionary = endings(record, road, district, fort_support).get(id, {})
	if choice.is_empty(): return _answer(false, "You can’t make that choice here.")
	if not choice.available: return _answer(false, choice.detail)
	var facts := _start_record(record)
	var returned: Array[String] = []
	if id == "bargain":
		var survivor: String = facts.offer
		_return_to_refuge(district, survivor)
		returned.append(survivor)
	elif id == "open":
		for watcher: String in HUSH_WATCH: HushRescue.assign_watch(district.hush.people[watcher])
	record.result = {"id": id, "passage": PASSAGES[id], "returned": returned}
	return _answer(true, summary(record, road))


static func ending(record: Dictionary, road: Dictionary) -> String:
	return record.get("result", {}).get("id", road.get("last_relay", ""))


static func hush_watch_departure(district: Dictionary, travellers: Array, outcome: String) -> String:
	var departing: PackedStringArray = []
	for id: String in HUSH_WATCH:
		if id in travellers and _trapped(district, id):
			departing.append(HushRescue.PEOPLE[id].name)
	if departing.is_empty(): return ""
	var names := " and ".join(departing)
	if outcome == "open":
		var remaining := hush_watchers(district).filter(func(id): return id not in travellers)
		if remaining.is_empty():
			return "Bringing %s home leaves the far side unguarded. The crossing will stay open." % names
		return "Bringing %s home leaves one neighbour on watch. The crossing will stay open." % names
	if outcome.is_empty() and hush_available(district):
		return "For the guarded crossing in The Open Roads, Tavin and Elin both need to stay in the Hush. Bringing %s home closes that option." % names
	return ""


static func hush_watchers(district: Dictionary) -> Array[String]:
	var watchers: Array[String] = []
	var people: Dictionary = district.get("hush", {}).get("people", {})
	for id: String in HUSH_WATCH:
		if _trapped(district, id) and people[id].status in ["missing", "watch"]:
			watchers.append(id)
	return watchers


static func hush_watch_summary(district: Dictionary) -> String:
	var watchers := hush_watchers(district)
	if watchers.is_empty():
		return "The crossing is open. No one is guarding the Hush side."
	if watchers.size() == 1:
		return "The crossing is open. %s is guarding the Hush side alone." % HushRescue.PEOPLE[watchers[0]].name
	return "The crossing is open. Tavin and Elin are guarding the Hush side."


static func summary(record: Dictionary, road: Dictionary) -> String:
	var id := ending(record, road)
	match id:
		"seal":
			return "The Last Door Closed · The Fane crossing is sealed. Everyone who made it back is safe. Anyone still in the Hush is stranded there."
		"restore":
			return "The Roads Restored · Three relays hold the Fane crossing steady. The way to Mere’s End is safe."
		"open":
			var facts: Dictionary = record.preparation
			return "The Open Roads · %s agreed to guard the valley side. Tavin and Elin promised to watch the gathering point in the Hush." % SURFACE_GROUPS[facts.surface_watch]
		"bargain":
			var name: String = HushRescue.PEOPLE[record.result.returned[0]].name
			return "The Listener’s Bargain · %s reached the Fane refuge. The Listener still has a way through the crossing." % name
	return ""


static func valid(record: Variant, road: Dictionary, district: Dictionary, fort_support: String = "") -> bool:
	if not record is Dictionary: return false
	var committed: String = road.get("last_relay", "")
	var people: Dictionary = district.get("hush", {}).get("people", {})
	if committed != "open" and HUSH_WATCH.any(func(id): return people.get(id, {}).get("status") == "watch"):
		return false
	if record.is_empty(): return committed in ["", "seal"]
	if record.size() != 3 or record.get("version") != VERSION or not _ready(district):
		return false
	var facts: Variant = record.get("preparation")
	var result: Variant = record.get("result")
	if not facts is Dictionary or not result is Dictionary: return false
	for id in facts:
		if RELAYS.has(id):
			if facts[id] not in ["aligned", "ready"]: return false
		else:
			if not CampaignStory.court_procedure(road) or not _valid_preparation(id, facts[id], road, district, fort_support):
				return false
	if result.is_empty(): return committed.is_empty() and not facts.is_empty()
	if result.size() != 3 or not CampaignStory.court_procedure(road) or not PASSAGES.has(committed):
		return false
	if result.get("id") != committed or result.get("passage") != PASSAGES[committed] or not result.get("returned") is Array:
		return false
	if committed == "bargain":
		var survivor: String = facts.get("offer", "")
		return (survivor in HushRescue.PEOPLE and result.returned == [survivor]
			and district.hush.people[survivor].status == "returned")
	if not result.returned.is_empty(): return false
	match committed:
		"restore":
			return _all_relays(facts) and facts.has("housing")
		"open":
			var powered: bool = facts.get("last_relay") == "ready" if CampaignStory.is_dawn_quest(district) else _all_relays(facts)
			return powered and facts.has("lane") and facts.has("surface_watch") and facts.has("hush_watch")
	return true


static func _valid_preparation(id: Variant, value: Variant, road: Dictionary, district: Dictionary, fort_support: String) -> bool:
	match id:
		"housing", "lane": return value is bool and value
		"hush_watch":
			var people: Dictionary = district.hush.people
			return value is bool and value and HUSH_WATCH.all(func(person): return people[person].known_alive)
		"surface_watch": return SURFACE_GROUPS.has(value) and value == surface_group(road, district, fort_support)
		"offer": return HushRescue.PEOPLE.has(value) and district.hush.people[value].known_alive
	return false


static func _all_relays(facts: Dictionary) -> bool:
	return RELAYS.keys().all(func(id): return facts.get(id) == "ready")


static func _ready(district: Dictionary) -> bool:
	return CampaignStory.ready(district)


static func hush_available(district: Dictionary) -> bool:
	return HUSH_WATCH.all(func(id): return _trapped(district, id))


static func _trapped(district: Dictionary, id: String) -> bool:
	var hush: Dictionary = district.get("hush", {})
	var person: Dictionary = hush.get("people", {}).get(id, {})
	return (hush.get("crossing") == "revealed" and person.get("known_alive", false)
		and person.get("space") == "hush" and person.get("status") in ["missing", "follow", "wait", "watch"])


static func surface_group(road: Dictionary, district: Dictionary, fort_support: String) -> String:
	if road.get("thornrest") == "refuge": return "thornrest"
	if fort_support in ["fort_watch", "relief_crews"]: return fort_support
	var fest: Dictionary = district.get("festival", {})
	if not fest.is_empty() and Festival.outcomes(fest).volunteers.status == "safe": return "festival"
	return ""


static func _bargain_terms(id: String) -> String:
	var name: String = HushRescue.PEOPLE[id].name
	return "The Listener will bring only %s to the Sunken Fane refuge. The crossing stays open to the Listener and its voices." % name


static func _return_to_refuge(district: Dictionary, id: String) -> void:
	var hush: Dictionary = district.hush
	var person: Dictionary = hush.people[id]
	person.merge({"status": "returned", "space": "surface", "anchor": HushRescue.REFUGE,
		"last_safe_anchor": HushRescue.REFUGE, "destination": HushRescue.REFUGE}, true)
	if not hush.reward_claimed and hush.people.values().all(func(neighbour): return neighbour.status == "returned"):
		hush.reward_claimed = true
		district.potions += 1


static func _start_record(record: Dictionary) -> Dictionary:
	if record.is_empty(): record.merge({"version": VERSION, "preparation": {}, "result": {}})
	return record.preparation


static func _choice(id: String, cost: String, needs: Array[String]) -> Dictionary:
	return {"title": TITLES[id], "detail": cost if needs.is_empty() else " ".join(needs), "available": needs.is_empty()}


static func _answer(accepted: bool, message: String) -> Dictionary:
	return {"accepted": accepted, "message": message}
