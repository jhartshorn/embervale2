extends RefCounted

const WEAPONS := ["lantern", "cheese", "bell", "turnip", "thunder"]
const PASSIVES := ["boots", "magnet", "seconds", "gravy"]
const ENDLESS_PASSIVES := ["seconds", "gravy"]
const CATALOG := {
	"lantern": {
		"name": "Disrespectful Lantern",
		"description": "Pegs the nearest mob with a bolt of bad manners.",
		"upgrade": "Deals more damage, fires faster and reaches farther.",
		"pattern": "nearest", "damage": 24.0, "cooldown": 0.55, "range": 12.0, "radius": 0.0,
		"damage_gain": 6.0, "cooldown_gain": 0.045, "range_gain": 0.8, "radius_gain": 0.0,
	},
	"cheese": {
		"name": "Wheel of Brie",
		"description": "A wheel of suspicious cheese circles you and batters nearby mobs.",
		"upgrade": "Adds more orbiting cheese and gives each hit extra bite.",
		"pattern": "orbit", "damage": 19.0, "cooldown": 0.42, "range": 0.0, "radius": 3.2,
		"damage_gain": 5.0, "cooldown_gain": 0.022, "range_gain": 0.0, "radius_gain": 0.35,
	},
	"bell": {
		"name": "Bell of Bad Decisions",
		"description": "Rings out in all directions. The neighbours are furious.",
		"upgrade": "Rings louder, farther and more often.",
		"pattern": "pulse", "damage": 24.0, "cooldown": 1.65, "range": 0.0, "radius": 5.5,
		"damage_gain": 8.0, "cooldown_gain": 0.12, "range_gain": 0.0, "radius_gain": 0.7,
	},
	"turnip": {
		"name": "Turnip Trebuchet",
		"description": "Lobs explosive produce into the nearest mob and its friends.",
		"upgrade": "Throws bigger turnips with a wider blast and a shorter fuse.",
		"pattern": "blast", "damage": 22.0, "cooldown": 1.35, "range": 15.0, "radius": 3.2,
		"damage_gain": 8.0, "cooldown_gain": 0.10, "range_gain": 0.8, "radius_gain": 0.55,
	},
	"thunder": {
		"name": "Legal Thunder",
		"description": "Serves multiple nearby mobs with lightning and a strongly worded letter.",
		"upgrade": "Subpoenas more mobs at once, from farther away.",
		"pattern": "nearest", "damage": 22.0, "cooldown": 1.2, "range": 13.0, "radius": 0.0,
		"damage_gain": 7.0, "cooldown_gain": 0.075, "range_gain": 0.85, "radius_gain": 0.0,
	},
	"boots": {"name": "Boots of Legging It", "description": "Move faster."},
	"magnet": {"name": "Goblin Magnet", "description": "Collect drops from farther away."},
	"seconds": {"name": "Second Breakfast", "description": "Increase maximum health and heal immediately."},
	"gravy": {"name": "Forbidden Gravy", "description": "Increase damage from all weapons."},
}
const MAX_WEAPON_RANK := 5
const MAX_UTILITY_RANK := 5
const FULL_PASSIVE_RANKS := 5

var level := 1
var xp := 0
var pending := 0
var ranks: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _available_weapons: Array = []
var _offers: Array[Dictionary] = []


func _init(seed_value: int, unlocked: Array = [], starter: String = "lantern") -> void:
	_rng.seed = seed_value
	for id: String in WEAPONS:
		if id != "thunder" or id in unlocked:
			_available_weapons.append(id)
	if starter != "lantern" and (starter not in unlocked or starter not in _available_weapons):
		starter = "lantern"
	ranks[starter] = 1


static func display_name(id: String) -> String:
	return CATALOG.get(id, {}).get("name", id)


static func description(id: String) -> String:
	return CATALOG.get(id, {}).get("description", "")


func xp_goal() -> int:
	return 5 + (level - 1) * 3 + maxi(0, level - 7) * 4 + maxi(0, level - 16) * 5


func add_xp(amount: int) -> void:
	xp += maxi(amount, 0)
	while xp >= xp_goal():
		xp -= xp_goal()
		level += 1
		add_choice()


func add_choice() -> void:
	pending += 1


func choices() -> Array[Dictionary]:
	if pending == 0:
		return []
	if not _offers.is_empty():
		return _offers.duplicate(true)
	var acquisitions: Array[String] = []
	var upgrades: Array[String] = []
	var passives: Array[String] = []
	for id: String in _available_weapons:
		var rank := _rank(id)
		if rank == 0:
			acquisitions.append(id)
		elif rank < MAX_WEAPON_RANK:
			upgrades.append(id)
	for id: String in PASSIVES:
		# Health and damage continue scaling after the other perks hit their caps.
		if id in ENDLESS_PASSIVES or _rank(id) < MAX_UTILITY_RANK:
			passives.append(id)
	for pool: Array[String] in [acquisitions, upgrades]:
		if not pool.is_empty():
			_offer(pool.pop_at(_rng.randi_range(0, pool.size() - 1)))
	if pending > 2:
		var endless: String = ENDLESS_PASSIVES[_rng.randi_range(0, ENDLESS_PASSIVES.size() - 1)]
		passives.erase(endless)
		_offer(endless)
	else:
		_offer(passives.pop_at(_rng.randi_range(0, passives.size() - 1)))
	var remaining := acquisitions + upgrades + passives
	while _offers.size() < 3 and not remaining.is_empty():
		_offer(remaining.pop_at(_rng.randi_range(0, remaining.size() - 1)))
	return _offers.duplicate(true)


func choose(id: String) -> bool:
	for offer: Dictionary in choices():
		if offer.id == id:
			ranks[id] = offer.rank
			pending -= offer.gain
			_offers.clear()
			return true
	return false


func weapon(id: String) -> Dictionary:
	var rank := _rank(id)
	if id not in WEAPONS or rank == 0:
		return {}
	var data: Dictionary = CATALOG[id]
	var bonus := rank - 1
	var targets := 1
	match id:
		"lantern":
			targets += floori(bonus / 2.0)
		"cheese":
			targets += bonus
		"thunder":
			targets += rank
	return {
		"pattern": data.pattern,
		"damage": (data.damage + data.damage_gain * bonus) * damage_multiplier(),
		"cooldown": data.cooldown - data.cooldown_gain * bonus,
		"range": data.range + data.range_gain * bonus,
		"radius": data.radius + data.radius_gain * bonus,
		"targets": targets,
	}


func speed_multiplier() -> float:
	return 1.0 + _rank("boots") * 0.08


func pickup_radius() -> float:
	return 2.25 + _rank("magnet")


func max_health() -> int:
	return 100 + _endless_bonus(_rank("seconds"))


func damage_multiplier() -> float:
	return 1.0 + _endless_bonus(_rank("gravy")) * 0.01


func _rank(id: String) -> int:
	return ranks.get(id, 0)


func _offer(id: String) -> void:
	var current := _rank(id)
	var gain := pending if pending > 2 else 1
	if id in WEAPONS:
		gain = mini(gain, MAX_WEAPON_RANK - current)
	elif id not in ENDLESS_PASSIVES:
		gain = mini(gain, MAX_UTILITY_RANK - current)
	var rank := current + gain
	_offers.append({"id": id, "name": display_name(id), "description": _benefit(id, current, rank),
		"rank": rank, "gain": gain})


func _benefit(id: String, current: int, rank: int) -> String:
	var gain := rank - current
	match id:
		"boots":
			return "+%d%% movement speed." % (gain * 8)
		"magnet":
			return "+%d m pickup reach." % gain
		"seconds":
			return "+%d maximum health and up to that much health restored." % (
				_endless_bonus(rank) - _endless_bonus(current))
		"gravy":
			return "+%d%% of base weapon damage." % (_endless_bonus(rank) - _endless_bonus(current))
	return description(id) if current == 0 else CATALOG[id].upgrade


func _endless_bonus(rank: int) -> int:
	return mini(rank, FULL_PASSIVE_RANKS) * 12 + maxi(0, rank - FULL_PASSIVE_RANKS) * 4
