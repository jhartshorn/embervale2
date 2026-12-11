extends RefCounted

const VERSION = 1
const SITE_ID = "meres_end"
const SQUARE = "mere_square"
const STOREHOUSE = "mere_storehouse"
const ENTRY = "hush_entry"
const GATHER = "hush_gather"
const REFUGE = "surface_refuge"
const THRESHOLD = "fane_threshold"
const GALLERY_GUARD = "fane/skirmisher"
const GALLERY_WRAITH = "fane/wraith"
const ARCHIVE_STAIR = Vector3(0, 0, -74)
const Festival = preload("res://src/game/festival_emergency.gd")
const PEOPLE = {
	"miri": {"name": "Miri", "anchor": SQUARE},
	"tavin": {"name": "Tavin", "anchor": STOREHOUSE},
	"elin": {"name": "Elin", "anchor": STOREHOUSE},
}
const WRITTEN_CONNECTION = ["mending_box", "miri_note", "handover"]
const SURVIVAL_RECORDS = ["roster", "witnessed_message"]
const HUSH_ANCHORS = [SQUARE, STOREHOUSE, ENTRY, GATHER]
const WATCHERS = ["tavin", "elin"]
const OBSERVATIONS = {
	"visit": "You recognise Mere’s End by its square, bell and storehouse.",
	"route_sketch": "The miller’s sketch puts the bell and storehouse on opposite sides of the square.",
	"boundary": "The road and wheel ruts end at an empty meadow. Mere’s End has been taken.",
	"lysa": "Lysa gives you Miri’s pendant. Miri entrusted it to her for mending.",
	"mending_box": "You take a pendant from Lysa’s mending box. Check Miri’s note and the carter’s log to see if it’s hers.",
	"miri_note": "Miri’s dated note describes the pendant she wore in Mere’s End.",
	"handover": "The carter’s log says Lysa took Miri’s pendant for mending before the village vanished.",
	"waystone": "The inscription points from the waystone to the old arch at the Fane.",
	"route_diagram": "The diagram shows where the old road crosses at the Fane and how to get back.",
	"read_mark": "An inscription appears in the lantern light. You can fit a second lens at the bench inside the Fane.",
	"miri_witness": "Miri tells you that several neighbours sheltered in the storehouse after the crossing.",
	"roster": "The storekeeper’s dated list names Miri and the neighbours who took shelter here.",
	"witnessed_message": "Miri’s notice names the survivors and says where to meet. A neighbour has signed it too.",
}


static func new_record() -> Dictionary:
	var people = {}
	for id in PEOPLE:
		var entry: Dictionary = PEOPLE[id]
		people[id] = {"name": entry.name, "status": "present", "space": "surface",
			"anchor": entry.anchor, "last_safe_anchor": entry.anchor, "destination": entry.anchor,
			"known_alive": true}
	return {"version": VERSION, "site_id": SITE_ID, "site": "present", "evidence": {},
		"capability": "survey", "crossing": "hidden", "entered": false, "safe_anchor": "",
		"people": people, "reward_claimed": false}


static func _answer(accepted: bool, message: String) -> Dictionary:
	return {"accepted": accepted, "message": message}


static func connection_known(evidence: Dictionary) -> bool:
	return evidence.has("lysa") or WRITTEN_CONNECTION.all(func(id): return evidence.has(id))


static func survival_known(evidence: Dictionary) -> bool:
	return evidence.has("miri_witness") or SURVIVAL_RECORDS.all(func(id): return evidence.has(id))


static func _opening_condition(hush: Dictionary, has_lantern: bool, dawn_quest: bool) -> String:
	var evidence: Dictionary = hush.evidence
	if not has_lantern: return "Find the surveyor’s lantern in the Sunken Fane."
	if dawn_quest and hush.capability != "hush": return "Defeat the Bell Warden in the Sunken Fane to earn the second lens."
	if hush.capability != "hush": return "Read the wall mark with the lantern, then upgrade the lantern at the bench inside the Fane."
	if dawn_quest:
		return "" if hush.site == "taken" else "Close the rift at Wayfarer’s Rest first."
	if hush.site != "taken" or not evidence.has("boundary"):
		return "Search the meadow where Mere’s End used to be."
	if not evidence.has("waystone") and not evidence.has("route_diagram"):
		return "Read the waystone inscription or the Fane route diagram to identify the old road."
	if not connection_known(evidence):
		return "Ask Lysa about Miri’s pendant, or check her mending box, Miri’s note and the carter’s log."
	return ""


static func trial_active(hush: Dictionary) -> bool:
	return hush.get("site") == "taken" and hush.has("fane_trial")


static func trial_drained(hush: Dictionary) -> bool:
	return hush.get("fane_trial", {}).get("drained", false)


static func trial_won(hush: Dictionary) -> bool:
	return hush.get("fane_trial", {}).get("warden_defeated", false)


# The original receipt campaign still has its own investigation in these rooms.
static func uses_galleries(state: Dictionary) -> bool:
	return state.has("dawn_quest") and state.hush.has("fane_trial")


# The market can still be unresolved when someone reaches the Fane early.
# A saved victory is enough to claim the lens once the road is ready.
static func fit_earned_lens(state: Dictionary) -> bool:
	if not uses_galleries(state) or not trial_won(state.hush): return false
	if state.hush.capability == "hush" or not Festival.finished(state.get("festival", {})): return false
	state.hush.capability = "hush"
	return true


static func galleries_clear(state: Dictionary) -> bool:
	# Honour the open gate in checkpoints from the sluice version.
	return (state.mechanism and trial_drained(state.hush)) or (
		state.kills.has(GALLERY_GUARD) and state.kills.has(GALLERY_WRAITH))


static func archive_open(state: Dictionary) -> bool:
	if uses_galleries(state):
		return state.lantern and trial_active(state.hush) and galleries_clear(state)
	return state.mechanism and (not trial_active(state.get("hush", {})) or trial_drained(state.hush))


static func _trial_action(state: Dictionary, action: String) -> Dictionary:
	var hush: Dictionary = state.hush
	if state.space != "dungeon" or not trial_active(hush):
		return _answer(false, "The Fane trial is unavailable here.")
	var trial: Dictionary = hush.fane_trial
	match action:
		"drain_sluice", "release_sluice":
			if action == "drain_sluice" and not hush.evidence.has("read_mark"):
				return _answer(false, "Raise the surveyor’s lantern at the mark to find the drain setting.")
			trial.drained = true
			if action == "release_sluice": state.mechanism = true
			return _answer(true, "Water drains below the archive grate. Follow the north passage.")
		"reset_sluice":
			if trial.warden_defeated: return _answer(false, "Leave the archive drained for the return route.")
			trial.drained = false
			return _answer(true, "The archive floods. The south passage remains open.")
		"warden_victory":
			if trial.warden_defeated or not archive_open(state):
				return _answer(false, "The Warden’s seal cannot be claimed here.")
			if uses_galleries(state):
				trial.warden_defeated = true
				if not fit_earned_lens(state):
					return _answer(true, "The Bell Warden falls. Finish helping Halia at the market to light its lens.")
				return _answer(true, "The Bell Warden falls. Its lens lights your lantern. Take the north stair to the arch.")
			if not hush.evidence.has("read_mark"):
				return _answer(false, "The Warden’s seal cannot be claimed here.")
			trial.warden_defeated = true
			return _answer(true, "The Bell Warden falls. The lantern bench is just ahead.")
	return _answer(false, "That mechanism will not move.")


static func act(state: Dictionary, action: String, person: String) -> Dictionary:
	var hush: Dictionary = state.hush
	var evidence: Dictionary = hush.evidence
	match action:
		"dawn_rift":
			if state.space != "surface" or not state.get("dawn_quest", false) or hush.site != "present" \
					or not state.get("kills", {}).has("dawn/raider"):
				return _answer(false, "The ward is still under attack.")
			_take_site(hush)
			return _answer(true, "The rift closes here. A second flash comes from the market.")
		"take_village":
			if hush.site == "taken": return _answer(true, "Mere’s End has already been taken.")
			if state.space != "surface" or not state.get("completed", false) or not evidence.has("visit"):
				return _answer(false, "Visit Mere’s End and finish the receipt case before leaving the village behind.")
			_take_site(hush)
			return _answer(true, "The bell falls silent. Go back to see what happened to Mere’s End.")
		"drain_sluice", "release_sluice", "reset_sluice", "warden_victory":
			return _trial_action(state, action)
		"upgrade":
			if state.space != "dungeon": return _answer(false, "Use the mechanism inside the Fane.")
			if not state.lantern: return _answer(false, "The mechanism needs the surveyor’s lantern.")
			if not evidence.has("read_mark"): return _answer(false, "Use the lantern to read the inscribed mark first.")
			if trial_active(hush) and not trial_won(hush):
				return _answer(false, "Read the mark, drain the archive and overcome the Bell Warden first.")
			hush.capability = "hush"
			return _answer(true, "The new lens lets the lantern reveal a crossing into the Hollow Road.")
		"reveal":
			if state.space != "surface": return _answer(false, "Use the lantern at the outer Fane threshold.")
			var missing := _opening_condition(hush, state.lantern, state.get("dawn_quest", false))
			if not missing.is_empty(): return _answer(false, missing)
			hush.crossing = "revealed"
			return _answer(true, "The arch lights up. Step through to find the missing scout." if state.get("dawn_quest", false) else "The old Mere’s End sign appears in the lantern light. Interact with the arch to cross.")
		"follow", "wait", "watch":
			return _order(hush, state.space, person, action)
	if not OBSERVATIONS.has(action): return _answer(false, "There is nothing here to record.")
	match action:
		"visit":
			if state.space != "surface" or hush.site != "present": return _answer(false, "The original village is no longer here.")
		"boundary":
			if state.space != "surface" or hush.site != "taken": return _answer(false, "Mere’s End is still here.")
		"read_mark":
			if state.space != "dungeon" or not state.lantern: return _answer(false, "Use the surveyor’s lantern on the mark inside the Fane.")
		"route_diagram":
			if state.space == "hush": return _answer(false, "Find the route diagram at the Fane.")
		"miri_witness", "roster", "witnessed_message":
			if state.space != "hush": return _answer(false, "Find the survivors across the Hollow Road.")
			if action == "miri_witness" and hush.people.miri.status == "returned":
				return _answer(false, "Miri is already safe at the surface refuge.")
		_:
			if state.space != "surface": return _answer(false, "Return to the surface to follow this lead.")
	evidence[action] = true
	if survival_known(evidence):
		for survivor in hush.people.values(): survivor.known_alive = true
	if action == "read_mark" and state.get("dawn_quest", false):
		return _answer(true, "Dawnfire ash glows on the wall. The trail leads through the flooded gate.")
	if action == "miri_witness" and state.get("dawn_quest", false):
		return _answer(true, "Miri is alive. She saw others take shelter by the storehouse.")
	return _answer(true, OBSERVATIONS[action])


static func _take_site(hush: Dictionary) -> void:
	hush.site = "taken"
	for entry in hush.people.values():
		entry.status = "missing"
		entry.space = "hush"
		entry.known_alive = false


static func _order(hush: Dictionary, space: String, id: String, command: String) -> Dictionary:
	if space != "hush" or not hush.people.has(id): return _answer(false, "Find the person in the Hush first.")
	var person: Dictionary = hush.people[id]
	if person.status == "returned": return _answer(false, person.name + " is already at the surface refuge.")
	if not survival_known(hush.evidence): return _answer(false, "Speak to Miri, or read her notice and the storekeeper’s list before leading anyone out.")
	if command == "watch":
		if id not in WATCHERS: return _answer(false, person.name + " has no post here.")
		assign_watch(person)
		return _answer(true, "%s is back on watch at the gathering point." % person.name)
	person.status = command
	person.known_alive = true
	person.destination = ENTRY if command == "follow" else person.anchor
	var message := "%s will follow you to the arch." if command == "follow" else "%s will wait here."
	return _answer(true, message % person.name)


static func assign_watch(person: Dictionary) -> void:
	person.merge({"status": "watch", "anchor": GATHER, "last_safe_anchor": GATHER, "destination": GATHER}, true)


static func gather(state: Dictionary, id: String, anchor: String) -> bool:
	var hush: Dictionary = state.hush
	if state.space != "hush" or not hush.people.has(id) or anchor not in [ENTRY, GATHER]: return false
	var person: Dictionary = hush.people[id]
	if person.status != "follow" or person.anchor == anchor: return false
	person.anchor = anchor
	person.last_safe_anchor = anchor
	return true


static func checkpoint(state: Dictionary, anchor: String, position: Vector3) -> bool:
	var space: String = state.space
	if not state.hush.entered or not position.is_finite(): return false
	if space == "hush":
		if anchor not in [ENTRY, GATHER]: return false
	elif space != "surface" or anchor != REFUGE:
		return false
	state.hush.safe_anchor = anchor
	state.last_safe_space = space
	state.last_safe_position = [position.x, position.y, position.z]
	return true


static func transfer(state: Dictionary, to_space: String, position: Vector3, brought: Array) -> Dictionary:
	var hush: Dictionary = state.hush
	var result := {"accepted": false, "message": "", "returned": [], "reward": false}
	if not position.is_finite() or hush.crossing != "revealed":
		result.message = "The crossing needs a revealed route and safe footing on the far side."
		return result
	var crossing_in: bool = state.space == "surface" and to_space == "hush"
	var crossing_out: bool = state.space == "hush" and to_space == "surface"
	if not crossing_in and not crossing_out or crossing_in and not brought.is_empty():
		result.message = "The crossing does not lead there from this side."
		return result
	var arriving := {}
	for id in brought:
		if not id is String or not hush.people.has(id):
			result.message = "A member of the group could not be identified at the return."
			return result
		var person: Dictionary = hush.people[id]
		if person.status == "returned": continue
		if person.status != "follow" or person.anchor != ENTRY:
			result.message = "%s still needs to reach the arch." % person.name
			return result
		arriving[id] = true
	for id in hush.people:
		var person: Dictionary = hush.people[id]
		if arriving.has(id):
			person.status = "returned"
			person.space = "surface"
			person.anchor = REFUGE
			person.last_safe_anchor = REFUGE
			person.destination = REFUGE
		elif crossing_out and person.status == "follow":
			person.status = "wait"
			person.destination = person.last_safe_anchor
	hush.entered = true
	state.space = to_space
	state.position = [position.x, position.y, position.z]
	state.yaw = 0.0
	state.pitch = 0.0
	checkpoint(state, ENTRY if crossing_in else REFUGE, position)
	result.accepted = true
	result.returned = arriving.keys()
	if crossing_in:
		result.message = "You can see the bell at Mere’s End ahead. The arch behind you leads back to the Fane."
	elif arriving.is_empty():
		result.message = "You’re back at the Fane refuge. You can cross again for anyone still in the Hush."
	else:
		var names := []
		for id in arriving: names.append(hush.people[id].name)
		result.message = "%s reached the refuge at the Fane." % ", ".join(names)
		if state.get("dawn_quest", false) and arriving.has("miri"):
			result.message += " Head east to Nessa or Thornrest, or open the Journal for Miri’s trail."
			var remaining: PackedStringArray = []
			for person in hush.people.values():
				if person.status != "returned": remaining.append(person.name)
			if not remaining.is_empty():
				result.message += " You can cross back for " + " and ".join(remaining) + "."
		if not hush.reward_claimed and _all_returned(hush.people):
			hush.reward_claimed = true
			state.potions += 1
			result.reward = true
			result.message += " The group shares a healing draught."
	return result


static func _all_returned(people: Dictionary) -> bool:
	return people.values().all(func(person): return person.status == "returned")


static func campaign_guidance(state: Dictionary) -> Dictionary:
	if not state.get("dawn_quest", false) or state.get("hush", {}).get("site") != "taken": return {}
	var hush: Dictionary = state.hush
	var evidence: Dictionary = hush.evidence
	if state.space == "hush":
		match hush.people.miri.status:
			"returned": return _guide("return_threshold", "hush", "Return arch", "Cross back to the Fane")
			"follow": return _guide("return_threshold", "hush", "Return arch", "Lead Miri to the glowing arch")
			_: return _guide("hush_person/miri", "hush", "Miri", "Ask Miri to follow you")
	if state.space == "dungeon" and trial_won(hush) and float(state.position[2]) < -35.0:
		return _guide("archive_stair", "dungeon", "North stair", "Climb to the Fane arch")
	if not Festival.finished(state.festival):
		if state.space == "dungeon":
			return _guide("fane_exit", "dungeon", "Fane stairs", "Take the stairs back outside")
		if state.festival.is_empty():
			return _guide("festival_workbench", "surface", "Market", "Find Halia at the market")
		if state.festival.has("escort"):
			return _guide("festival_refuge", "surface", "Market refuge", "Lead the group to the refuge")
		var group := Festival.next_group(state.festival)
		var action := "Help any two groups" if state.festival.steps.is_empty() else "One group safe. Help one more."
		if not Festival.volunteer_choices(state.festival).is_empty():
			action = "Lead one group or ask at the refuge"
		return _guide("festival_" + group, "surface", Festival.GROUPS[group].name, action)
	if state.space == "dungeon":
		if not state.lantern:
			return _guide("room/lantern", "dungeon", "Lantern", "Take the lantern")
		if trial_active(hush):
			if not galleries_clear(state):
				var on_flank := absf(state.position[0]) > 7.0
				if not state.kills.has(GALLERY_WRAITH) and (on_flank or state.kills.has(GALLERY_GUARD)):
					return _guide(GALLERY_WRAITH, "dungeon", "Side gallery", "Dodge the wraith’s bolts and strike", "primary")
				return _guide(GALLERY_GUARD, "dungeon", "Main passage", "Defeat the Hollowed guard", "primary")
			if not trial_won(hush):
				if not state.has("fane_checkpoint") and float(state.position[2]) > -46.0:
					return _guide("fane_prep", "dungeon", "Archive landing", "Rest here or go north to the Warden")
				return _guide("fane_warden", "dungeon", "Bell Warden", "Dodge its bell slam, then strike", "")
		elif not evidence.has("read_mark"):
			return _guide("fane_mark", "dungeon", "Wall mark", "Raise the lantern at the wall mark", "lantern")
		elif hush.capability != "hush":
			return _guide("fane_upgrade", "dungeon", "Lantern bench", "Fit the new lens")
		return _guide("fane_exit", "dungeon", "Fane stairs", "Take the stairs back outside")
	if hush.capability != "hush":
		return _guide("fane", "surface", "Sunken Fane", "Enter the Sunken Fane")
	if hush.crossing == "hidden":
		return _guide(THRESHOLD, "surface", "Stone arch", "Raise the lantern at the arch", "lantern")
	if hush.people.miri.status != "returned":
		return _guide(THRESHOLD, "surface", "Open arch", "Cross the arch to find Miri")
	return {}


static func _guide(id: String, space: String, title: String, action: String, input: String = "interact") -> Dictionary:
	var guide := {"id": id, "space": space, "name": title, "action": action}
	if not input.is_empty(): guide.input = input
	return guide


static func objective(state: Dictionary) -> Dictionary:
	var hush: Dictionary = state.hush
	var evidence: Dictionary = hush.evidence
	if not state.get("completed", false): return {}
	if _all_returned(hush.people):
		if state.space == "hush": return _lead("Take the arch back to the Fane refuge.", "hush", ENTRY)
		if state.space == "dungeon":
			return _lead("Take the entrance stair to the surface. Miri, Tavin and Elin are safe at the Fane refuge.", "surface", REFUGE)
		return _lead("Miri, Tavin and Elin are safe at the Fane refuge.", "surface", REFUGE)
	if state.space == "hush":
		if not survival_known(evidence): return _lead("Talk to Miri in the square, or read her notice there and the storekeeper’s list outside the storehouse.", "hush", SQUARE)
		var followers: Array = hush.people.values().filter(func(person): return person.status == "follow")
		if not followers.is_empty():
			return _lead("Lead the group past the gathering point to the arch. Check who’s with you before you cross.", "hush", ENTRY)
		for person in hush.people.values():
			if person.status != "returned":
				return _lead("Ask the others to follow you. The arch leads back to the Fane.", "hush", person.anchor)
	if hush.site == "present":
		if evidence.has("visit"):
			return _lead("Leave the village by the west road after your visit.", "surface", "village_exit")
		return _lead("Visit the square at Mere’s End. Its bell and storehouse mark the village.", "surface", SQUARE)
	if not evidence.has("boundary"):
		return _lead("Go back to Mere’s End and search the meadow where the village stood.", "surface", "meadow_boundary")
	if not connection_known(evidence):
		return _lead("Ask Lysa about Miri’s pendant, or check her mending box, Miri’s note and the carter’s log.", "surface", "lysa")
	if not state.lantern:
		return _lead("Find the surveyor’s lantern inside the Sunken Fane.", "dungeon", "room/lantern")
	if hush.capability != "hush":
		if not evidence.has("read_mark"):
			return _lead("Raise the lantern at the surveyor’s mark to read its inscription.", "dungeon", "fane_mark")
		if trial_active(hush) and not trial_drained(hush):
			return _lead("Turn the marked sluice wheel to drain the north archive.", "dungeon", "fane_sluice")
		if trial_active(hush) and not trial_won(hush):
			if not state.mechanism:
				return _lead("Turn the lantern mechanism to open the drained archive gate.", "dungeon", "room/mechanism")
			return _lead("Rest at the archive landing, then face the Bell Warden.", "dungeon", "fane_warden")
		return _lead("Fit the second lens at the lantern bench.", "dungeon", "fane_upgrade")
	if not evidence.has("waystone") and not evidence.has("route_diagram"):
		return _lead("Read the waystone inscription or the Fane route diagram to identify the crossing.", "surface", "stone")
	return _lead("Step through the arch to Mere’s End." if hush.crossing == "revealed" else "Raise the lantern at the stone arch outside the Fane.", "surface", THRESHOLD)


static func _lead(text: String, space: String, anchor: String) -> Dictionary:
	return {"text": text, "space": space, "anchor": anchor}


static func validate(state: Dictionary) -> String:
	var hush: Variant = state.get("hush")
	if not hush is Dictionary: return "Invalid Hush rescue record."
	if hush.get("version") != VERSION: return "The rescue needs a different generator catalog."
	if hush.get("site_id") != SITE_ID or hush.get("site") not in ["present", "taken"]:
		return "Invalid Mere’s End placement."
	if not hush.get("evidence") is Dictionary: return "Invalid Hush evidence."
	var evidence: Dictionary = hush.evidence
	for id in evidence:
		if not OBSERVATIONS.has(id) or not evidence[id] is bool or not evidence[id]: return "Invalid Hush observation."
	var dawn_quest: bool = state.get("dawn_quest", false)
	if hush.site == "taken" and dawn_quest and not state.get("kills", {}).has("dawn/raider"):
		return "The ward cannot be closed before the raider is defeated."
	if hush.site == "taken" and not dawn_quest and (not evidence.has("visit") or not state.get("completed", false)):
		return "The village has no recorded surface visit."
	if evidence.has("boundary") and hush.site != "taken": return "The meadow cannot be empty before the village is taken."
	if hush.get("capability") not in ["survey", "hush"]: return "Invalid lantern capability."
	if (hush.capability == "hush" or evidence.has("read_mark")) and not state.get("lantern", false):
		return "The surveyor’s lantern has not been acquired."
	if hush.capability == "hush" and not evidence.has("read_mark") and not uses_galleries(state):
		return "The lantern mark must be recorded before attunement."
	if hush.has("fane_trial"):
		var trial: Variant = hush.fane_trial
		if not trial is Dictionary or trial.size() != 2 or not trial.get("drained") is bool or not trial.get("warden_defeated") is bool:
			return "Invalid Sunken Fane trial."
		if trial.drained and not trial_active(hush): return "The Fane trial is not active."
		if trial.warden_defeated and (not archive_open(state) or (not uses_galleries(state) and not evidence.has("read_mark"))):
			return "The Bell Warden record is missing a prerequisite."
		if hush.capability == "hush" and not trial.warden_defeated:
			return "The Fane lens requires the Warden’s seal."
	if hush.get("crossing") not in ["hidden", "revealed"] or not hush.get("entered") is bool:
		return "Invalid Hush crossing record."
	if hush.crossing == "revealed" and not _opening_condition(hush, state.lantern, dawn_quest).is_empty():
		return "The revealed crossing is missing a prerequisite."
	if hush.crossing == "hidden" and (hush.entered or state.space == "hush" or state.last_safe_space == "hush"):
		return "The saved realm needs a known crossing."
	if hush.get("safe_anchor") not in ["", ENTRY, GATHER, REFUGE]:
		return "Unknown rescue recovery anchor."
	if state.last_safe_space == "hush" and hush.safe_anchor not in [ENTRY, GATHER]:
		return "Missing Hush recovery anchor."
	if state.space == "hush" and (not hush.entered or state.last_safe_space != "hush"):
		return "Incomplete Hush arrival."
	if not hush.entered and (not hush.safe_anchor.is_empty() or SURVIVAL_RECORDS.any(func(id): return evidence.has(id)) or evidence.has("miri_witness")):
		return "Hush evidence or recovery recorded before arrival."
	var people: Variant = hush.get("people")
	if not people is Dictionary or people.size() != PEOPLE.size():
		return "Invalid rescue group."
	var confirmed := survival_known(evidence)
	for id in PEOPLE:
		var person: Variant = people.get(id)
		if not _person_valid(id, person, hush.site, hush.entered):
			return "Invalid survivor state for " + id + "."
		if person.status in ["follow", "wait", "watch", "returned"] and not confirmed:
			return "Survivor orders require discovery evidence."
		if person.status == "missing" and person.known_alive != confirmed:
			return "The survivor record does not match the evidence."
	if not hush.get("reward_claimed") is bool or hush.reward_claimed != _all_returned(people):
		return "Invalid rescue reward state."
	return ""


static func _person_valid(id: String, person: Variant, placement: String, entered: bool) -> bool:
	if not person is Dictionary or person.get("name") != PEOPLE[id].name or not person.get("known_alive") is bool:
		return false
	var anchor: Variant = person.get("anchor")
	if person.get("last_safe_anchor") != anchor: return false
	var destination: Variant = person.get("destination")
	var space: Variant = person.get("space")
	var status: Variant = person.get("status")
	if placement == "present":
		return status == "present" and space == "surface" and anchor == PEOPLE[id].anchor and destination == anchor and person.known_alive
	if status == "missing":
		return space == "hush" and anchor == PEOPLE[id].anchor and destination == anchor
	if not entered or not person.known_alive: return false
	match status:
		"follow": return space == "hush" and anchor in HUSH_ANCHORS and destination == ENTRY
		"wait": return space == "hush" and anchor in HUSH_ANCHORS and destination == anchor
		"watch": return id in WATCHERS and space == "hush" and anchor == GATHER and destination == GATHER
		"returned": return space == "surface" and anchor == REFUGE and destination == REFUGE
	return false
