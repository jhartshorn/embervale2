extends RefCounted

const VERSION = 2
const LEGACY_VERSION = 1
const MAX_LEVEL = 12
const MAX_SCORE = 20
const ATTRIBUTES = {
	"str": "Strength", "dex": "Dexterity", "con": "Constitution",
	"int": "Intelligence", "wis": "Wisdom", "cha": "Charisma",
}
const STARTING = {
	"Fighter": {"str": 15, "dex": 11, "con": 14, "int": 9, "wis": 10, "cha": 10},
	"Mage": {"str": 8, "dex": 12, "con": 11, "int": 15, "wis": 12, "cha": 11},
}
const MILESTONES = {
	"grain_delivery": 45,
	"receipt_case": 80,
	"inn_defence": 90,
	"ferry_story": 30,
	"festival": 80,
	"bell_warden": 60,
	"hush_expedition": 75,
	"hush_rescue": 45,
	"nessa_fort": 100,
	"thornrest": 110,
	"pale_court": 130,
	"last_road": 145,
	"road_home": 65,
	"valley_pinewatch": 22,
	"valley_kilnward": 22,
	"valley_lantern_hold": 22,
	"valley_bracken_stones": 18,
	"valley_bracken_lantern": 35,
	"valley_alderbrook_gallery": 30,
	"valley_bell_cairn": 18,
}
const COMBAT = {"skirmisher": 12, "charger": 18, "goblin": 12, "wraith": 16, "ogre": 28, "troll": 24}
const DESCRIPTIONS = {
	"str": "Improves sword damage and lets Shove reach farther.",
	"dex": "Reduces the Focus or Mana spent on a successful frontal guard.",
	"con": "Adds one filled maximum heart when its modifier rises.",
	"int": "Improves bolt damage and makes Ward last longer.",
	"wis": "Refills Focus or Mana faster.",
	"cha": "Helps persuade the reeve and lowers healing draught prices.",
}
const TECHNIQUES = {"Fighter": "driving_shove", "Mage": "quick_ward"}


static func new_record(calling: String) -> Dictionary:
	return {"version": VERSION, "xp": 0, "attributes": STARTING.get(calling, {}).duplicate(),
		"milestones": {}}


static func xp_for_level(target: int) -> int:
	var capped := clampi(target, 1, MAX_LEVEL)
	return 75 * (capped - 1) * capped


static func level(record: Dictionary) -> int:
	var xp := int(record.get("xp", 0))
	for target in range(MAX_LEVEL, 1, -1):
		if xp >= xp_for_level(target): return target
	return 1


static func score(record: Dictionary, id: String) -> int:
	return int(record.get("attributes", {}).get(id, 10))


static func modifier(value: int) -> int:
	return floori(float(value - 10) / 2.0)


static func attribute_modifier(record: Dictionary, id: String) -> int:
	return modifier(score(record, id))


static func gained_modifier(record: Dictionary, calling: String, id: String) -> int:
	if record.is_empty() or not STARTING.has(calling) or not ATTRIBUTES.has(id): return 0
	return attribute_modifier(record, id) - modifier(STARTING[calling][id])


static func unspent(record: Dictionary, calling: String) -> int:
	if not STARTING.has(calling): return 0
	return maxi(0, level(record) - 1 - _spent(record, STARTING[calling]))


static func spend(record: Dictionary, calling: String, id: String) -> bool:
	if not ATTRIBUTES.has(id) or not record.has("attributes") or unspent(record, calling) == 0:
		return false
	var current := score(record, id)
	if current >= MAX_SCORE: return false
	record.attributes[id] = current + 1
	return true


static func award_milestone(record: Dictionary, id: String) -> Dictionary:
	if not MILESTONES.has(id) or record.is_empty() or record.milestones.has(id):
		return _reward(0, 0)
	record.milestones[id] = true
	return _award(record, MILESTONES[id])


# Call only after recording a new defeat in the existing persistent kill state.
static func award_combat(record: Dictionary, kind: String) -> Dictionary:
	if record.is_empty() or not COMBAT.has(kind): return _reward(0, 0)
	return _award(record, COMBAT[kind])


static func describe_attribute(id: String) -> String:
	return DESCRIPTIONS.get(id, "")

static func technique_available(record: Dictionary, calling: String) -> bool:
	return TECHNIQUES.has(calling) and record.get("milestones", {}).has("inn_defence")

static func choose_technique(record: Dictionary, calling: String, alternate: bool) -> bool:
	if not technique_available(record, calling): return false
	record.version = VERSION
	if alternate: record.technique = TECHNIQUES[calling]
	else: record.erase("technique")
	return true


static func progress_text(record: Dictionary, calling: String) -> String:
	var current := level(record)
	var points := unspent(record, calling)
	var available := "1 attribute point available" if points == 1 else "%d attribute points available" % points
	if current == MAX_LEVEL:
		return "Level %d · %d XP · %s" % [current, record.xp, available]
	return "Level %d · %d/%d XP · %s" % [current, record.get("xp", 0), xp_for_level(current + 1), available]


static func valid(record: Variant, calling: String) -> bool:
	if not record is Dictionary or not STARTING.has(calling): return false
	var version: Variant = record.get("version")
	if (version != LEGACY_VERSION and version != VERSION) or record.size() != (5 if record.has("technique") else 4):
		return false
	if not _whole_in_range(record.get("xp"), 0, xp_for_level(MAX_LEVEL)):
		return false
	var scores: Variant = record.get("attributes")
	var milestones: Variant = record.get("milestones")
	var starting: Dictionary = STARTING[calling]
	if not scores is Dictionary or scores.size() != ATTRIBUTES.size() or not milestones is Dictionary:
		return false
	for id: String in ATTRIBUTES:
		if not _whole_in_range(scores.get(id), starting[id], MAX_SCORE): return false
	if _spent(record, starting) > level(record) - 1: return false
	var earned_from_milestones := 0
	for id in milestones:
		if not MILESTONES.has(id) or not milestones[id] is bool or not milestones[id]: return false
		earned_from_milestones += int(MILESTONES[id])
	if record.has("technique") and (record.version != VERSION or not technique_available(record, calling)
			or record.technique != TECHNIQUES[calling]):
		return false
	return earned_from_milestones <= record.xp


static func _spent(record: Dictionary, starting: Dictionary) -> int:
	var total := 0
	var scores: Dictionary = record.get("attributes", {})
	for id: String in ATTRIBUTES:
		total += int(scores.get(id, starting[id])) - int(starting[id])
	return total


static func _award(record: Dictionary, amount: int) -> Dictionary:
	var previous_xp := int(record.xp)
	var previous_level := level(record)
	record.xp = mini(previous_xp + amount, xp_for_level(MAX_LEVEL))
	return _reward(int(record.xp) - previous_xp, level(record) - previous_level)


static func _reward(xp: int, levels: int) -> Dictionary:
	return {"xp": xp, "levels": levels, "points": levels}


static func _whole_in_range(value: Variant, lower: int, upper: int) -> bool:
	return (value is int or value is float) and value >= lower and value <= upper and value == floor(value)
