extends RefCounted

const WEAPONS := ["lantern", "cheese", "bell", "turnip", "thunder"]
const DASH_SPARK := "dash_spark"
const PASSIVES := ["boots", "magnet", "seconds", "gravy", DASH_SPARK]
const ENDLESS_PASSIVES := ["seconds", "gravy"]
const CATALOG := {
	"lantern": {
		"name": "Disrespectful Lantern",
		"description": "Pegs the nearest mob with a bolt of bad manners.",
		"pattern": "nearest", "damage": 24.0, "cooldown": 0.55, "range": 12.0, "radius": 0.0,
		"damage_gain": 6.0, "cooldown_gain": 0.045, "range_gain": 0.8, "radius_gain": 0.0,
	},
	"cheese": {
		"name": "Wheel of Brie",
		"description": "A wheel of suspicious cheese circles you and batters nearby mobs.",
		"pattern": "orbit", "damage": 19.0, "cooldown": 0.42, "range": 0.0, "radius": 3.2,
		"damage_gain": 5.0, "cooldown_gain": 0.022, "range_gain": 0.0, "radius_gain": 0.35,
	},
	"bell": {
		"name": "Bell of Bad Decisions",
		"description": "Rings out in all directions. The neighbours are furious.",
		"pattern": "pulse", "damage": 24.0, "cooldown": 1.65, "range": 0.0, "radius": 5.5,
		"damage_gain": 8.0, "cooldown_gain": 0.12, "range_gain": 0.0, "radius_gain": 0.7,
	},
	"turnip": {
		"name": "Turnip Trebuchet",
		"description": "Lobs explosive produce into the nearest mob and its friends.",
		"pattern": "blast", "damage": 22.0, "cooldown": 1.35, "range": 15.0, "radius": 3.2,
		"damage_gain": 8.0, "cooldown_gain": 0.10, "range_gain": 0.8, "radius_gain": 0.55,
	},
	"thunder": {
		"name": "Legal Thunder",
		"description": "Serves multiple nearby mobs with lightning and a strongly worded letter.",
		"pattern": "nearest", "damage": 22.0, "cooldown": 1.2, "range": 13.0, "radius": 0.0,
		"damage_gain": 7.0, "cooldown_gain": 0.075, "range_gain": 0.85, "radius_gain": 0.0,
	},
	"boots": {"name": "Boots of Legging It", "description": "Move faster."},
	"magnet": {"name": "Goblin Magnet", "description": "Collect drops from farther away."},
	"seconds": {"name": "Second Breakfast", "description": "Increase maximum health and heal immediately."},
	"gravy": {"name": "Forbidden Gravy", "description": "Increase damage from all weapons."},
	DASH_SPARK: {"name": "Dash Spark", "description": "A completed dash bursts with sparks."},
}
const EVOLUTIONS := {"wide_sweep": "Wide Sweep", "focused_bolt": "Focused Bolt"}
const MAX_WEAPON_RANK := 5
const MAX_UTILITY_RANK := 5
const FULL_PASSIVE_RANKS := 5
const DASH_SPARK_RANKS := [{"damage": 28.0, "radius": 2.8}, {"damage": 44.0, "radius": 3.6}]
const REROLLS_PER_RUN := 2
const PAIRING_RANK := 2
const PAIRINGS := {
	"lantern": {"perk": "magnet", "bonus": 2.0, "benefit": "+2 m reach"},
	"cheese": {"perk": "boots", "bonus": 0.88, "benefit": "12% shorter cooldown"},
	"bell": {"perk": "seconds", "bonus": 1.25, "benefit": "25% stronger knockback"},
	"turnip": {"perk": "gravy", "bonus": 0.75, "benefit": "+0.75 m radius or bolt reach"},
	"thunder": {"perk": "magnet", "bonus": 1.15, "benefit": "15% more champion damage"},
}

var level := 1
var xp := 0
var pending := 0
var rerolls_left := REROLLS_PER_RUN
var banished := ""
var spell_limit: int
var ranks: Dictionary = {}
var evolved_spell := ""
var evolution := ""
var _rng := RandomNumberGenerator.new()
var _available_weapons: Array = []
var _offers: Array[Dictionary] = []


func _init(seed_value: int, unlocked: Array = [], starter: String = "lantern", max_spells: int = 0) -> void:
	_rng.seed = seed_value
	_available_weapons = eligible_weapons(unlocked)
	spell_limit = WEAPONS.size() if max_spells <= 0 else mini(max_spells, WEAPONS.size())
	if starter != "lantern" and (starter not in unlocked or starter not in _available_weapons):
		starter = "lantern"
	ranks[starter] = 1


static func eligible_weapons(unlocked: Array) -> Array:
	var pool: Array = []
	for id: String in WEAPONS:
		if id != "thunder" or id in unlocked:
			pool.append(id)
	return pool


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
	if not evolved_spell.is_empty() and evolution.is_empty():
		for id: String in EVOLUTIONS:
			_offer_evolution(id)
		return _offers.duplicate(true)
	_generate_draft(_draft_pools())
	return _offers.duplicate(true)


func can_reroll() -> bool:
	if rerolls_left <= 0 or pending == 0:
		return false
	if _offers.is_empty():
		choices()
	return not _reroll_exclusions(_draft_pools()).is_empty()


func reroll() -> bool:
	if rerolls_left <= 0 or pending == 0:
		return false
	if _offers.is_empty():
		choices()
	var pools := _draft_pools()
	var exclusions := _reroll_exclusions(pools)
	if exclusions.is_empty():
		return false
	var excluded: String = exclusions[_rng.randi_range(0, exclusions.size() - 1)]
	rerolls_left -= 1
	_offers.clear()
	_generate_draft(pools, excluded)
	return true


func can_banish(id: String) -> bool:
	if not banished.is_empty() or pending == 0 or _rank(id) > 0 or id in ENDLESS_PASSIVES:
		return false
	if _offers.is_empty():
		choices()
	for offer: Dictionary in _offers:
		if offer.id == id:
			return not offer.has("evolves")
	return false


func banish(id: String) -> bool:
	if not can_banish(id):
		return false
	banished = id
	_offers.clear()
	_generate_draft(_draft_pools())
	return true


func spell_count() -> int:
	var count := 0
	for id: String in WEAPONS:
		if _rank(id) > 0:
			count += 1
	return count


func _draft_pools() -> Dictionary:
	var acquisitions: Array[String] = []
	var upgrades: Array[String] = []
	var passives: Array[String] = []
	var can_acquire := spell_count() < spell_limit
	for id: String in _available_weapons:
		if id == banished:
			continue
		var rank := _rank(id)
		if rank == 0:
			if can_acquire:
				acquisitions.append(id)
		elif rank < MAX_WEAPON_RANK:
			upgrades.append(id)
	for id: String in PASSIVES:
		# Health and damage continue scaling after the other perks hit their caps.
		if id != banished and (id in ENDLESS_PASSIVES or _rank(id) < _utility_cap(id)):
			passives.append(id)
	return {"acquisitions": acquisitions, "upgrades": upgrades, "passives": passives}


func _reroll_exclusions(pools: Dictionary) -> Array[String]:
	var exclusions: Array[String] = []
	if _offers.is_empty() or _offers[0].has("evolves"):
		return exclusions
	if pools.acquisitions.size() + pools.upgrades.size() + pools.passives.size() <= _offers.size():
		return exclusions
	# Keep at least one entry in every represented category. Excluding one
	# current offer guarantees a changed set without repeated random draws.
	for pool: Array[String] in [pools.acquisitions, pools.upgrades, pools.passives]:
		if pool.size() <= 1:
			continue
		for offer: Dictionary in _offers:
			if offer.id in pool:
				exclusions.append(offer.id)
	return exclusions


func _generate_draft(pools: Dictionary, excluded := "") -> void:
	var acquisitions: Array[String] = pools.acquisitions
	var upgrades: Array[String] = pools.upgrades
	var passives: Array[String] = pools.passives
	if not excluded.is_empty():
		acquisitions.erase(excluded)
		upgrades.erase(excluded)
		passives.erase(excluded)
	for pool: Array[String] in [acquisitions, upgrades]:
		if not pool.is_empty():
			_offer(pool.pop_at(_rng.randi_range(0, pool.size() - 1)))
	if pending > 2:
		var endless_options := ENDLESS_PASSIVES.duplicate()
		endless_options.erase(excluded)
		var endless: String = endless_options[_rng.randi_range(0, endless_options.size() - 1)]
		passives.erase(endless)
		_offer(endless)
	else:
		_offer(passives.pop_at(_rng.randi_range(0, passives.size() - 1)))
	var remaining := acquisitions + upgrades + passives
	while _offers.size() < 3 and not remaining.is_empty():
		_offer(remaining.pop_at(_rng.randi_range(0, remaining.size() - 1)))


func choose(id: String) -> bool:
	for offer: Dictionary in choices():
		if offer.id == id:
			if offer.has("evolves"):
				evolution = id
			else:
				ranks[id] = offer.rank
				if id in WEAPONS and offer.rank == MAX_WEAPON_RANK and evolved_spell.is_empty():
					evolved_spell = id
					pending += 1
			pending -= offer.gain
			_offers.clear()
			return true
	return false


func weapon(id: String) -> Dictionary:
	var rank := _rank(id)
	if id not in WEAPONS or rank == 0:
		return {}
	return _weapon_stats(id, rank, evolution if id == evolved_spell else "")


func build_name(id: String) -> String:
	var name := display_name(id)
	return "%s · %s" % [name, EVOLUTIONS[evolution]] if id == evolved_spell and not evolution.is_empty() else name


func pairing_note(id: String) -> String:
	if id not in PAIRINGS:
		return ""
	return _pairing_text(id, _rank(id), _rank(PAIRINGS[id].perk), PAIRINGS[id].perk)


func _pairing_text(id: String, spell_rank: int, perk_rank: int, partner: String) -> String:
	if partner == banished:
		return "Pairing unavailable after banishing %s." % display_name(partner)
	var bonus: String = PAIRINGS[id].benefit
	if _paired(spell_rank, perk_rank):
		return "Pairing with %s grants %s." % [display_name(partner), bonus]
	return "Pair with %s, both rank %d, for %s." % [display_name(partner), PAIRING_RANK, bonus]


func _paired(spell_rank: int, perk_rank: int) -> bool:
	return spell_rank >= PAIRING_RANK and perk_rank >= PAIRING_RANK


func _weapon_stats(id: String, rank: int, effect := "") -> Dictionary:
	var stats := _weapon_at_rank(id, rank)
	if not effect.is_empty():
		_apply_evolution(stats, effect)
	var pairing: Dictionary = PAIRINGS[id]
	if not _paired(rank, _rank(pairing.perk)):
		return stats
	var bonus: float = pairing.bonus
	match id:
		"lantern", "turnip":
			if stats.radius > 0.0:
				stats.radius += bonus
			else:
				stats.range += bonus
		"cheese":
			stats.cooldown *= bonus
		"bell":
			stats.push_multiplier = bonus
		"thunder":
			stats.champion_damage_multiplier = bonus
	return stats


func _apply_evolution(stats: Dictionary, id: String) -> void:
	stats.effect = id
	match id:
		"wide_sweep":
			stats.pattern = "pulse"
			stats.radius = maxf(7.0, float(stats.radius) * 1.15)
			stats.range = 0.0
			stats.damage *= 0.72
			stats.cooldown = maxf(0.8, float(stats.cooldown) * 1.15)
		"focused_bolt":
			stats.pattern = "nearest"
			stats.targets = 1
			stats.range = maxf(22.0, float(stats.range) + 4.0)
			stats.radius = 0.0
			stats.damage *= 1.9
			stats.cooldown *= 1.05


func _offer_evolution(id: String) -> void:
	var stats := _weapon_stats(evolved_spell, MAX_WEAPON_RANK, id)
	var spell := display_name(evolved_spell)
	var targets: String
	var alternative: String
	if id == "wide_sweep":
		targets = "hits all mobs within %s m" % _stat(stats.radius)
		alternative = EVOLUTIONS.focused_bolt
	else:
		targets = "hits one nearby mob within %s m" % _stat(stats.range)
		alternative = EVOLUTIONS.wide_sweep
	var description := "%s %s for %s damage per hit. Fires every %s s. Gives up %s this run." % [
		spell, targets, _stat(stats.damage), _stat(stats.cooldown, 3), alternative]
	if stats.has("push_multiplier") or stats.has("champion_damage_multiplier"):
		description += " " + pairing_note(evolved_spell)
	_offers.append({"id": id, "name": EVOLUTIONS[id], "description": description,
		"evolves": evolved_spell, "rank": MAX_WEAPON_RANK, "gain": 1})


func _weapon_at_rank(id: String, rank: int) -> Dictionary:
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


func dash_spark() -> Dictionary:
	var rank := _rank(DASH_SPARK)
	return _dash_spark_at_rank(rank).duplicate() if rank > 0 else {}


func _dash_spark_at_rank(rank: int) -> Dictionary:
	return DASH_SPARK_RANKS[rank - 1]


func max_health() -> int:
	return 100 + _endless_bonus(_rank("seconds"))


func damage_multiplier() -> float:
	return 1.0 + _endless_bonus(_rank("gravy")) * 0.01


func _rank(id: String) -> int:
	return ranks.get(id, 0)


func _utility_cap(id: String) -> int:
	return DASH_SPARK_RANKS.size() if id == DASH_SPARK else MAX_UTILITY_RANK


func _offer(id: String) -> void:
	var current := _rank(id)
	var gain := pending if pending > 2 else 1
	if id in WEAPONS:
		gain = mini(gain, MAX_WEAPON_RANK - current)
	elif id not in ENDLESS_PASSIVES:
		gain = mini(gain, _utility_cap(id) - current)
	var rank := current + gain
	var description := _benefit(id, current, rank)
	if id in PAIRINGS:
		var perk: String = PAIRINGS[id].perk
		description += " " + _pairing_text(id, rank, _rank(perk), perk)
	else:
		for spell: String in PAIRINGS:
			if PAIRINGS[spell].perk == id and _rank(spell) > 0:
				description += " " + _pairing_text(spell, _rank(spell), rank, spell)
	_offers.append({"id": id, "name": display_name(id), "description": description,
		"rank": rank, "gain": gain})


func _benefit(id: String, current: int, rank: int) -> String:
	var gain := rank - current
	match id:
		"boots":
			return "+%d%% base movement speed." % (gain * 8)
		"magnet":
			return "+%d m XP crystal pickup range. Treats come from farther away too." % gain
		"seconds":
			var health := _endless_bonus(rank) - _endless_bonus(current)
			return "+%d maximum health. Heals %d HP now." % [health, health]
		"gravy":
			return "+%d%% base damage for every weapon." % (_endless_bonus(rank) - _endless_bonus(current))
		DASH_SPARK:
			var spark := _dash_spark_at_rank(rank)
			return "Dash landing hits nearby mobs for %s damage within %s m." % [_stat(spark.damage), _stat(spark.radius)]
	var stats := _weapon_stats(id, rank)
	var cadence := "%s s between attacks." % _stat(stats.cooldown, 3)
	if current > 0:
		return _weapon_upgrade_text(stats, _weapon_stats(id, current), cadence)
	var damage := "%s damage per hit." % _stat(stats.damage)
	var targets := "the nearest mob" if stats.targets == 1 else "up to %d mobs" % stats.targets
	var range_m := _stat(stats.range)
	var radius_m := _stat(stats.radius)
	match id:
		"cheese":
			return "Orbiting cheese hits %s within %s m. %s %s" % [targets, radius_m, damage, cadence]
		"bell":
			return "Rings out and hits all mobs within %s m. %s %s" % [radius_m, damage, cadence]
		"turnip":
			return "Throws up to %s m with a %s m blast radius. %s %s" % [range_m, radius_m, damage, cadence]
		"thunder":
			return "Lightning hits %s within %s m. %s %s" % [targets, range_m, damage, cadence]
	return "Fires bolts at %s within %s m. %s %s" % [targets, range_m, damage, cadence]


func _weapon_upgrade_text(stats: Dictionary, before: Dictionary, cadence: String) -> String:
	var benefits: Array[String] = ["+%s damage per hit" % _stat(stats.damage - before.damage)]
	if stats.targets > before.targets:
		benefits.append("hits up to %d mobs" % stats.targets)
	if stats.range > before.range:
		benefits.append("+%s m range" % _stat(stats.range - before.range))
	if stats.radius > before.radius:
		benefits.append("+%s m radius" % _stat(stats.radius - before.radius))
	return ", ".join(benefits) + ". " + cadence


func _stat(value: float, precision := 2) -> String:
	return String.num(value, precision).trim_suffix(".0")


func _endless_bonus(rank: int) -> int:
	return mini(rank, FULL_PASSIVE_RANKS) * 12 + maxi(0, rank - FULL_PASSIVE_RANKS) * 4
