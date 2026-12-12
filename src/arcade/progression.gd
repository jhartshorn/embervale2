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


static func stage_goal(stage: int) -> String:
	if stage < STAGES.size() - 1:
		return STAGES[stage + 1].requirement
	return "Beat the Crown in the Cemetery"


static func next_goal(data: Dictionary) -> String:
	if data.clears < STAGES.size():
		if data.stage != data.clears:
			return "Select %s in Stages" % STAGES[data.clears].name
		return stage_goal(data.stage)
	if data.secrets.size() < STAGES.size():
		return "Find each stage’s secret · %d/%d" % [data.secrets.size(), STAGES.size()]
	return "All stages cleared · All secrets found"


static func stage_cleared(stage: int, elapsed: float, champions: int, crown: bool) -> bool:
	match stage:
		0: return champions > 0
		1: return elapsed >= 180.0
		2, 3: return crown
	return false


static func run_goal(snapshot: Dictionary, stage: int, elapsed: float, champions: int, crown: bool) -> String:
	# A daily, replay or shared setup can take place away from the selected stage.
	for row: Dictionary in snapshot.stages:
		if row.completed:
			continue
		if row.id != stage:
			return "Next stage goal · Play %s" % row.name
		if not stage_cleared(stage, elapsed, champions, crown):
			return stage_goal(stage)
		if stage + 1 < STAGES.size():
			return "Goal met · %s secured" % STAGES[stage + 1].name
		return "Goal met · Cemetery Crown secured"
	return snapshot.next_goal


# The stage in a shared setup may not yet be selectable on this profile.
# Record discoveries, but only advance one stage by clearing its own objective.
static func settle(data: Dictionary, stage: int, elapsed: float, champions: int,
		crown: bool, secret: bool) -> Array[String]:
	var unlocks: Array[String] = []
	if secret and stage not in data.secrets:
		data.secrets.append(stage)
	if stage != data.clears or not stage_cleared(stage, elapsed, champions, crown):
		return unlocks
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
