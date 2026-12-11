extends RefCounted

const Almanac := preload("res://src/game/authored_almanac.gd")
const Encounters := preload("res://src/game/night_encounters.gd")
const DAY_TICKS := Almanac.DAY * Almanac.TICKS_PER_MINUTE
const DAWN := 6 * 60 * Almanac.TICKS_PER_MINUTE
const DUSK := 20 * 60 * Almanac.TICKS_PER_MINUTE
const MAX_CELL := 128 # Covers the valley and the approaches beyond its outermost 64 m cells.

var _sites := {}
var _last_prune := -1


static func is_night(ticks: int) -> bool:
	var time := ticks % DAY_TICKS
	return time >= DUSK or time < DAWN


# Each roster renews at its own boundary. A wounded hunter can still be
# defeated after dawn, and midnight never changes a running cooldown.
static func _start(id: String, ticks: int) -> int:
	var boundary := DUSK if id.begins_with("night/") else DAWN
	return ticks - posmod(ticks - boundary, DAY_TICKS)


static func _current(id: String, site: Dictionary, ticks: int) -> bool:
	var stamp := int(site.tick)
	if stamp < _start(id, ticks): return false
	if site.hp > 0: return true
	var delay := Encounters.NIGHT_RESPAWN_TICKS if id.begins_with("night/") else Encounters.DAY_RESPAWN_TICKS
	return ticks - stamp < delay


func health(id: String, maximum: int, ticks: int) -> int:
	if not _valid_id(id): return 0
	if _sites.has(id):
		var site: Dictionary = _sites[id]
		return mini(maximum, int(site.hp)) if _current(id, site, ticks) else maximum
	if _sites.size() >= Encounters.MAX_RECORDS and _last_prune != ticks:
		_last_prune = ticks
		_sites = snapshot(ticks)
	return maximum if _sites.size() < Encounters.MAX_RECORDS else 0


func record(id: String, hp: int, ticks: int) -> bool:
	if hp < 0 or hp > Encounters.MAX_ENEMY_HP or health(id, Encounters.MAX_ENEMY_HP, ticks) <= 0: return false
	_sites[id] = {"hp": hp, "tick": ticks}
	return true


# Waiting writes a checkpoint before committing the new time. Filtering
# a copy keeps the old patrols intact if the save fails and time rolls back.
func snapshot(ticks: int) -> Dictionary:
	var result := {}
	for id: String in _sites:
		if _current(id, _sites[id], ticks): result[id] = _sites[id].duplicate()
	return result


func restore(sites: Dictionary) -> void:
	_last_prune = -1
	_sites.clear()
	for id: String in sites:
		_sites[id] = {"hp": int(sites[id].hp), "tick": int(sites[id].tick)}


static func valid(sites: Variant, ticks: int) -> bool:
	if not sites is Dictionary or sites.size() > Encounters.MAX_RECORDS: return false
	for id in sites:
		if not id is String or not _valid_id(id): return false
		var site: Variant = sites[id]
		if not site is Dictionary or site.size() != 2: return false
		if not _integer(site.get("hp"), Encounters.MAX_ENEMY_HP) or not _integer(site.get("tick"), ticks): return false
		if not _current(id, site, ticks): return false
	return true


static func _integer(value: Variant, limit: int) -> bool:
	return (value is int or value is float) and value >= 0 and value <= limit and value == floor(value)


static func _valid_id(id: String) -> bool:
	if id.length() > 24: return false
	var parts := id.split("/")
	if parts.size() != 4 or parts[0] not in ["day", "night"]: return false
	for index in [1, 2, 3]:
		var value := int(parts[index])
		if str(value) != parts[index] or value < -MAX_CELL or value > MAX_CELL: return false
	var slot := int(parts[3])
	return slot >= 0 and slot <= (7 if parts[0] == "night" else 2)
