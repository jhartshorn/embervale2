extends RefCounted

# Stage order and talent IDs are part of the saved profile and shared setups.
const STAGES := [
	{"name": "The Turnip Commons", "description": "Skulls, geese and soup pots",
		"requirement": "", "secret": "Golden Turnip"},
	{"name": "The Jam Orchard", "description": "Extra flocks of geese",
		"requirement": "Beat a champion in the Commons", "secret": "Gooseberry Jam"},
	{"name": "The Soup Fen", "description": "More soup pots fire at you",
		"requirement": "Survive 3 min in the Orchard", "secret": "Bottomless Crouton"},
	{"name": "The Unlicensed Cemetery", "description": "Swarms of skulls",
		"requirement": "Beat the Crown in the Fen", "secret": "Ghost Licence"},
]
const HP_PER_RANK := 8
const POWER_PER_RANK := 0.04
const REACH_PER_RANK := 0.4
const COSTS := [4, 12, 24, 48, 80]
const NO_TALENTS := {"heart": 0, "might": 0, "reach": 0}


static func stage_rows(data: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for index in STAGES.size():
		var row: Dictionary = STAGES[index].duplicate()
		row.id = index
		row.unlocked = index <= data.clears
		row.selected = index == data.stage
		row.completed = index < data.clears
		if index not in data.secrets:
			row.secret = ""
		rows.append(row)
	return rows


static func next_goal(data: Dictionary) -> String:
	if data.clears < STAGES.size() - 1:
		return STAGES[data.clears + 1].requirement
	if data.clears < STAGES.size():
		return "Beat the Crown in the Cemetery"
	if data.secrets.size() < STAGES.size():
		return "Find each stage’s secret · %d/%d" % [data.secrets.size(), STAGES.size()]
	return "All stages cleared · All secrets found"


# The stage in a shared setup may not yet be selectable on this profile.
# Record discoveries, but only advance one stage by clearing its own objective.
static func settle(data: Dictionary, stage: int, elapsed: float, champions: int,
		crown: bool, secret: bool) -> Array[String]:
	var unlocks: Array[String] = []
	if secret and stage not in data.secrets:
		data.secrets.append(stage)
	if stage != data.clears:
		return unlocks
	match stage:
		0:
			if champions <= 0: return unlocks
		1:
			if elapsed < 180.0: return unlocks
		2, 3:
			if not crown: return unlocks
	data.clears += 1
	if data.clears < STAGES.size():
		unlocks.append("Unlocked " + STAGES[data.clears].name)
	else:
		unlocks.append("Cemetery Crown won")
	return unlocks


static func talent_cost(rank: int) -> int:
	return COSTS[rank] if rank >= 0 and rank < COSTS.size() else 0


static func talent_rows(talents: Dictionary, tickets: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for id: String in NO_TALENTS:
		var rank: int = talents[id]
		var cost := talent_cost(rank)
		rows.append({"id": id, "name": id.capitalize(), "description": _bonus(id, 1),
			"rank": rank, "max_rank": COSTS.size(), "cost": cost, "available": cost > 0 and tickets >= cost})
	return rows


static func talent_summary(talents: Dictionary) -> String:
	var bonuses := PackedStringArray()
	for id: String in NO_TALENTS:
		var rank: int = talents.get(id, 0)
		if rank > 0:
			bonuses.append(_bonus(id, rank))
	return " · ".join(bonuses)


static func _bonus(id: String, rank: int) -> String:
	match id:
		"heart": return "+%d HP" % (rank * HP_PER_RANK)
		"might": return "+%d%% damage" % roundi(rank * POWER_PER_RANK * 100.0)
		"reach": return "+%.1f m pickup" % (rank * REACH_PER_RANK)
	return ""
