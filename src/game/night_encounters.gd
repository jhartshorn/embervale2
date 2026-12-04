extends RefCounted

const VERSION = 1
const TICKS_PER_MINUTE = 90
const DAY_TICKS = 24 * 60 * TICKS_PER_MINUTE
const DUSK_TICK = 20 * 60 * TICKS_PER_MINUTE
const DAWN_TICK = 6 * 60 * TICKS_PER_MINUTE
const DAWN_GRACE_TICKS = 15 * 60
const RETIREMENT_SCREEN_MARGIN = 0.12
const RETIREMENT_BODY_RADIUS = 0.9
const RETREAT_DISTANCE = 18.0
const MAX_RECORDS = 2048
const MAX_COORDINATE = 1099511627776
const MAX_SLOT = 15
const FIELD = "night_encounters"
const PREFIX = "night/"
const DAY_FIELD = "day_encounters"
const DAY_PREFIX = "day/"
const DAY_PATROLS_PER_CHUNK = 2


static func is_night(tick: int) -> bool:
	var time := posmod(tick, DAY_TICKS)
	return time >= DUSK_TICK or time < DAWN_TICK


# Darkness across midnight belongs to the previous evening. Keep its records
# through daylight too, so an enemy already in reach can still be defeated.
static func epoch(tick: int) -> int:
	return _cycle_epoch(tick, DUSK_TICK)


static func day_epoch(tick: int) -> int:
	return _cycle_epoch(tick, DAWN_TICK)


static func dawn_grace_active(tick: int) -> bool:
	var time := posmod(tick, DAY_TICKS)
	return time >= DAWN_TICK and time < DAWN_TICK + DAWN_GRACE_TICKS


static func in_retirement_view(camera: Camera3D, feet: Vector3) -> bool:
	if not is_instance_valid(camera) or not camera.is_inside_tree(): return false
	var viewport_rect := camera.get_viewport().get_visible_rect()
	var margin := viewport_rect.size * RETIREMENT_SCREEN_MARGIN
	var buffered := viewport_rect.grow_individual(margin.x, margin.y, margin.x, margin.y)
	# Include the silhouette at the frame edge when the camera retracts near walls.
	var side := camera.global_basis.x * RETIREMENT_BODY_RADIUS
	for offset: Vector3 in [Vector3.ZERO, side, -side]:
		for height: float in [0.0, 0.9, 1.8]:
			var point := feet + offset + Vector3.UP * height
			if not camera.is_position_behind(point) and buffered.has_point(camera.unproject_position(point)):
				return true
	return false


static func retreat_destination(camera: Camera3D, position: Vector3, home: Vector3, player: Vector3) -> Vector3:
	if not in_retirement_view(camera, home): return home
	var away := Vector3(position.x - player.x, 0.0, position.z - player.z)
	if away.length_squared() < 0.01: away = Vector3.FORWARD
	return position + away.normalized() * RETREAT_DISTANCE


static func _cycle_epoch(tick: int, boundary: int) -> int:
	var time := posmod(tick, DAY_TICKS)
	var day := tick / DAY_TICKS - int(tick < 0 and time != 0)
	return day - int(time < boundary)


static func ticks_until_dusk(tick: int) -> int:
	var until := posmod(DUSK_TICK - posmod(tick, DAY_TICKS), DAY_TICKS)
	return DAY_TICKS if until == 0 else until


static func enemy_id(night: int, cell: Vector2i, slot: int) -> String:
	return enemy_id_at(night, cell.x, cell.y, slot)


static func enemy_id_at(night: int, cell_x: int, cell_z: int, slot: int) -> String:
	return "night/%d/%d/%d/%d" % [night, cell_x, cell_z, slot]


static func day_enemy_id(day: int, chunk_x: int, chunk_z: int, slot: int = 0) -> String:
	return "day/%d/%d/%d/%d" % [day, chunk_x, chunk_z, slot]


static func is_night_enemy(id: String) -> bool:
	return id.begins_with(PREFIX)


static func is_recurring_enemy(id: String) -> bool:
	return is_night_enemy(id) or id.begins_with(DAY_PREFIX)


static func health(state: Dictionary, id: String, default_hp: int) -> int:
	var field := _ledger_field(id)
	var current := _ledger_epoch(int(state.tick), field)
	if not _valid_id(id, current, field): return 0
	return int(_current_health(state, current, field).get(id, default_hp))


static func can_spawn(state: Dictionary, id: String) -> bool:
	var field := _ledger_field(id)
	var current := _ledger_epoch(int(state.tick), field)
	if not _valid_id(id, current, field): return false
	var entries := _current_health(state, current, field)
	return int(entries[id]) > 0 if entries.has(id) else entries.size() < MAX_RECORDS


# Stored health 0 is a defeat. Any award must be conditional on this write
# so retirement, reload and repeated hit delivery cannot pay the same kill.
static func record_health(state: Dictionary, id: String, hp: int) -> bool:
	if hp < 0 or hp > 85 or not can_spawn(state, id): return false
	var field := _ledger_field(id)
	var current := _ledger_epoch(int(state.tick), field)
	var record: Dictionary = state.get(field, {})
	if record.get("epoch") != current:
		record = {"version": VERSION, "epoch": current, "hp": {}}
		state[field] = record
	if record.hp.has(id) and hp >= int(record.hp[id]): return false
	record.hp[id] = hp
	return true


static func valid(record: Variant, tick: int, field: String = FIELD) -> bool:
	if not record is Dictionary or record.size() != 3 or record.get("version") != VERSION: return false
	var cycle: Variant = record.get("epoch")
	var entries: Variant = record.get("hp")
	if not _integer(cycle, -1, _ledger_epoch(tick, field)) or not entries is Dictionary or entries.size() > MAX_RECORDS: return false
	for id in entries:
		if not id is String or not _valid_id(id, int(cycle), field) or not _integer(entries[id], 0, 85): return false
	return true


static func _ledger_field(id: String) -> String:
	return DAY_FIELD if id.begins_with(DAY_PREFIX) else FIELD


static func _ledger_epoch(tick: int, field: String) -> int:
	return day_epoch(tick) if field == DAY_FIELD else epoch(tick)


static func _current_health(state: Dictionary, current: int, field: String) -> Dictionary:
	var record: Dictionary = state.get(field, {})
	return record.hp if record.get("epoch") == current else {}


static func _valid_id(id: String, cycle: int, field: String) -> bool:
	var daytime := field == DAY_FIELD
	var prefix := DAY_PREFIX if daytime else PREFIX
	if not id.begins_with(prefix) or id.length() > 80: return false
	var fields := id.split("/")
	return fields.size() == 5 and fields[1] == str(cycle) and (
		_canonical_integer(fields[2], -MAX_COORDINATE, MAX_COORDINATE)
		and _canonical_integer(fields[3], -MAX_COORDINATE, MAX_COORDINATE)
		and _canonical_integer(fields[4], 0, DAY_PATROLS_PER_CHUNK - 1 if daytime else MAX_SLOT))


static func _canonical_integer(value: String, minimum: int, maximum: int) -> bool:
	if not value.is_valid_int(): return false
	var number := int(value)
	return str(number) == value and number >= minimum and number <= maximum


static func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and value >= minimum and value <= maximum and value == floor(value)
