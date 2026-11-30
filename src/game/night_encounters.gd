extends RefCounted

const VERSION = 1
const TICKS_PER_MINUTE = 90
const DAY_TICKS = 24 * 60 * TICKS_PER_MINUTE
const DUSK_TICK = 20 * 60 * TICKS_PER_MINUTE
const DAWN_TICK = 6 * 60 * TICKS_PER_MINUTE
const MAX_RECORDS = 2048
const MAX_COORDINATE = 1099511627776
const MAX_SLOT = 15
const FIELD = "night_encounters"
const PREFIX = "night/"


static func is_night(tick: int) -> bool:
	var time := posmod(tick, DAY_TICKS)
	return time >= DUSK_TICK or time < DAWN_TICK


# Darkness across midnight belongs to the previous evening. Keep its records
# through daylight too, so an enemy already in reach can still be defeated.
static func epoch(tick: int) -> int:
	var time := posmod(tick, DAY_TICKS)
	var day := tick / DAY_TICKS - int(tick < 0 and time != 0)
	return day - int(time < DUSK_TICK)


static func ticks_until_dusk(tick: int) -> int:
	var until := posmod(DUSK_TICK - posmod(tick, DAY_TICKS), DAY_TICKS)
	return DAY_TICKS if until == 0 else until


static func enemy_id(night: int, cell: Vector2i, slot: int) -> String:
	return enemy_id_at(night, cell.x, cell.y, slot)


static func enemy_id_at(night: int, cell_x: int, cell_z: int, slot: int) -> String:
	return "night/%d/%d/%d/%d" % [night, cell_x, cell_z, slot]


static func is_night_enemy(id: String) -> bool:
	return id.begins_with(PREFIX)


static func health(state: Dictionary, id: String, default_hp: int) -> int:
	var current := epoch(int(state.tick))
	if not _valid_id(id, current): return 0
	return int(_current_health(state, current).get(id, default_hp))


static func can_spawn(state: Dictionary, id: String) -> bool:
	var current := epoch(int(state.tick))
	if not _valid_id(id, current): return false
	var entries := _current_health(state, current)
	return int(entries[id]) > 0 if entries.has(id) else entries.size() < MAX_RECORDS


# Stored health 0 is a defeat. Any award must be conditional on this write
# so retirement, reload and repeated hit delivery cannot pay the same kill.
static func record_health(state: Dictionary, id: String, hp: int) -> bool:
	if hp < 0 or hp > 85 or not can_spawn(state, id): return false
	var current := epoch(int(state.tick))
	var record: Dictionary = state.get(FIELD, {})
	if record.get("epoch") != current:
		record = {"version": VERSION, "epoch": current, "hp": {}}
		state[FIELD] = record
	if record.hp.has(id) and hp >= int(record.hp[id]): return false
	record.hp[id] = hp
	return true


static func valid(record: Variant, tick: int) -> bool:
	if not record is Dictionary or record.size() != 3 or record.get("version") != VERSION: return false
	var night: Variant = record.get("epoch")
	var entries: Variant = record.get("hp")
	if not _integer(night, -1, epoch(tick)) or not entries is Dictionary or entries.size() > MAX_RECORDS: return false
	for id in entries:
		if not id is String or not _valid_id(id, int(night)) or not _integer(entries[id], 0, 85): return false
	return true


static func _current_health(state: Dictionary, current: int) -> Dictionary:
	var record: Dictionary = state.get(FIELD, {})
	return record.hp if record.get("epoch") == current else {}


static func _valid_id(id: String, night: int) -> bool:
	if not is_night_enemy(id) or id.length() > 80: return false
	var fields := id.split("/")
	return fields.size() == 5 and fields[1] == str(night) and (
		_canonical_integer(fields[2], -MAX_COORDINATE, MAX_COORDINATE)
		and _canonical_integer(fields[3], -MAX_COORDINATE, MAX_COORDINATE)
		and _canonical_integer(fields[4], 0, MAX_SLOT))


static func _canonical_integer(value: String, minimum: int, maximum: int) -> bool:
	if not value.is_valid_int(): return false
	var number := int(value)
	return str(number) == value and number >= minimum and number <= maximum


static func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and value >= minimum and value <= maximum and value == floor(value)
