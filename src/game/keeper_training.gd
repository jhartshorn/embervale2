extends RefCounted
## Every mark comes from a durable story fact. Resuming a pre-training journey
## gives the same credit as playing it through, without another reward ledger.

const Quest := preload("res://src/game/authored_quest.gd")
const Loot := preload("res://src/game/loot.gd")
const STEPS := [0, 1, 3, 5, 8, 12]
const LESSONS := {
	Quest.RELAY_TALLY: 1, Quest.SUNKEN_FANE: 2, Quest.HUSH_KEEPER: 2, Quest.TIDEWATCH: 1,
	Quest.SEA_GATE_SPILLWAY: 1, Quest.MIRECROSS_PILOT: 2, Quest.LARCHGLASS_FEEDER: 1,
	Quest.PRESSURE_GALLERY_DELIVERY: 2,
}
const MOVES := {
	"Fighter": ["bash", "counter", "whirlwind", "guard", "spectral"],
	"Mage": ["chain", "mirror", "frost", "teleport", "guardian"],
}
const SKILLS := {
	"shove": ["Shove", 18, "Stagger foes in a cone in front of you."],
	"ward": ["Ward", 18, "Halve incoming damage for three seconds."],
	"bash": ["Shield bash", 22, "Interrupt a foe ahead with a close shield blow. Stun them for a second."],
	"counter": ["Counterattack", 24, "Parry the next hit within two seconds and strike back at its source."],
	"whirlwind": ["Whirlwind cleave", 34, "Swing in a full circle. Every foe within four metres takes a heavy cut."],
	"guard": ["Unbreakable guard", 42, "Stop all damage for two seconds, from any direction."],
	"spectral": ["Spectral strike", 38, "Send a blade of light eight metres through a line of foes."],
	"chain": ["Chain lightning", 28, "Hit a foe ahead within twelve metres. The bolt leaps to two neighbours."],
	"mirror": ["Mirror image", 25, "Leave a double to take the next hit for you within eight seconds."],
	"frost": ["Frost field", 36, "Freeze the ground underfoot for four seconds. Each pulse chills and hurts nearby foes."],
	"teleport": ["Teleport", 20, "Blink up to five metres ahead along clear ground."],
	"guardian": ["Summon Hush guardian", 44, "Call a knight for six seconds. It strikes a nearby foe once per second."],
}
const PATHS := {
	"": ["Unsworn", "Keep the original skills and costs."],
	"surge": ["High tide", "Deal 25% more damage with learned abilities."],
	"ebb": ["Low tide", "Spend 25% less Focus or Mana on abilities."],
}
const SLOTS := ["slot_1", "slot_2"]
const DEFAULTS := {"slot_1": "shove", "slot_2": "ward"}


static func valid(record: Variant, calling: String) -> bool:
	if not record is Dictionary or not MOVES.has(calling): return false
	for key in record:
		if not record[key] is String: return false
		match key:
			"slot_1", "slot_2":
				if record[key] not in ["shove", "ward"] and not MOVES[calling].has(record[key]): return false
			"path":
				if not PATHS.has(record[key]): return false
			"gear":
				if record[key] != "" and not Loot.GEAR_IDS.has(record[key]): return false
			_: return false
	return record.get("slot_1", "shove") != record.get("slot_2", "ward")


static func progress(session: RefCounted) -> Dictionary:
	var marks := 0
	for step: String in LESSONS:
		if Quest.passed(session.quest.stage, step): marks += LESSONS[step]
	var roads := 0
	var treasure := false
	var encounters: Dictionary = session.tales.get("roads", {})
	for id: String in encounters:
		if encounters[id] in ["left", "right"]:
			roads += 1
			if id == "atlas": treasure = true
	var stories := int(session.coast_story == "complete")
	for story: Dictionary in session.side_quests.values():
		if not story.get("result", "").is_empty(): stories += 1
	var discoveries: int = session.keepsakes.size() + session.tales.get("echoes", {}).size() + roads
	marks += discoveries + stories * 2
	var level := 1
	while level < STEPS.size() and marks >= STEPS[level]: level += 1
	var gear := [""]
	if discoveries + stories > 0: gear.append("waysteel")
	if discoveries >= 4 or stories > 0: gear.append("emberbound")
	if treasure or roads >= 3: gear.append("stormbound")
	return {"marks": marks, "level": level, "gear": gear, "roads": roads,
		"calling": session.data.calling, "taught": Quest.passed(session.quest.stage, Quest.HUSH_KEEPER)}


static func requirement(progress_record: Dictionary, key: String, id: String) -> String:
	if id.is_empty(): return ""
	if key == "path":
		return "" if progress_record.level >= 3 else "Reach level 3"
	if key == "gear":
		if id in progress_record.gear: return ""
		match id:
			"waysteel": return "Help at a wayside, follow an echo or finish a story"
			"emberbound": return "Make four discoveries or finish a story"
			_: return "Recover the map treasure or finish three road encounters (%d/3)" % progress_record.roads
	if id in ["shove", "ward"]: return ""
	var index: int = MOVES[progress_record.calling].find(id)
	if index < 0: return "Another calling"
	if progress_record.level < index + 2: return "Reach level %d" % (index + 2)
	if index == 2 and not progress_record.taught: return "Meet Iven in the Hush"
	return ""


static func loadout(session: RefCounted, progress_record: Dictionary) -> Dictionary:
	var active := {}
	for key: String in ["slot_1", "slot_2", "path", "gear"]:
		var id: String = session.training.get(key, DEFAULTS.get(key, ""))
		active[key] = id if requirement(progress_record, key, id).is_empty() else DEFAULTS.get(key, "")
	# Recover to two usable abilities if an old or hand-edited save references
	# a move unavailable on this journey.
	if active.slot_1 == active.slot_2:
		active.slot_2 = "shove" if active.slot_1 == "ward" else "ward"
	return active


static func changed(active: Dictionary, key: String, id: String) -> Dictionary:
	var draft := active.duplicate()
	if key in SLOTS:
		var other: String = "slot_2" if key == "slot_1" else "slot_1"
		if draft[other] == id: draft[other] = draft[key]
	draft[key] = id
	return draft


static func cost(active: Dictionary, id: String) -> int:
	var base: int = SKILLS[id][1]
	return ceili(float(base) * 0.75) if active.path == "ebb" else base


static func damage(active: Dictionary, amount: int) -> int:
	return roundi(float(amount) * 1.25) if active.path == "surge" else amount
