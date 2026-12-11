extends RefCounted

const LEGACY_VERSION = 1
const VERSION = 2
const TICKS_PER_MINUTE = 90
const DAY_TICKS = 24 * 60 * TICKS_PER_MINUTE
const DUSK_TICK = 20 * 60 * TICKS_PER_MINUTE
const DAWN_TICK = 6 * 60 * TICKS_PER_MINUTE
const DUSK_WARNING_TICKS = 20 * TICKS_PER_MINUTE
const DAWN_GRACE_TICKS = 15 * 60
const DAY_RESPAWN_TICKS = 20 * 60
const NIGHT_RESPAWN_TICKS = 8 * 60
const RETIREMENT_SCREEN_MARGIN = 0.12
const RETIREMENT_BODY_RADIUS = 0.9
const RETREAT_DISTANCE = 18.0
const MAX_RECORDS = 2048
const MAX_ENEMY_HP = 160
const MAX_COORDINATE = 1099511627776
const MAX_SLOT = 15
const FIELD = "night_encounters"
const PREFIX = "night/"
const DAY_FIELD = "day_encounters"
const DAY_PREFIX = "day/"
const DAY_PATROLS_PER_CHUNK = 2
# Travel cells and terrain chunks can share coordinates. Reserve separate
# slots so their wounds and defeat timers never overwrite one another.
const DAY_TRAVEL_SLOT = 2
const NIGHT_TRAVEL_SLOT = 6 # The pair uses 6 and 7, after the six ambient hunters.


static func is_night(tick: int) -> bool:
	var time := posmod(tick, DAY_TICKS)
	return time >= DUSK_TICK or time < DAWN_TICK

static func dusk_approaching(tick: int) -> bool:
	var time := posmod(tick, DAY_TICKS)
	return time >= DUSK_TICK - DUSK_WARNING_TICKS and time < DUSK_TICK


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


static func spawn_id(state: Dictionary, base_id: String) -> String:
	var field := _ledger_field(base_id)
	var tick := int(state.tick)
	var cycle := _ledger_epoch(tick, field)
	if not _valid_base_id(base_id, cycle, field): return ""
	return _available_id(base_id, _current_health(state, cycle, field), tick, field)


static func health(state: Dictionary, id: String, default_hp: int) -> int:
	var base_id := _base_id(id)
	var field := _ledger_field(base_id)
	var tick := int(state.tick)
	var cycle := _ledger_epoch(tick, field)
	if not _valid_base_id(base_id, cycle, field): return 0
	var entries := _current_health(state, cycle, field)
	if id != _available_id(base_id, entries, tick, field): return 0
	var slot: Variant = entries.get(base_id, default_hp)
	var saved_hp := int(slot.hp) if slot is Dictionary else int(slot)
	return saved_hp if saved_hp > 0 else default_hp


static func can_spawn(state: Dictionary, id: String) -> bool:
	return health(state, id, 1) > 0


# Keep only the current or most recently defeated occurrence for each slot.
# Reward callers must wait for this write so stale defeats cannot pay again.
static func record_health(state: Dictionary, id: String, hp: int) -> bool:
	if hp < 0 or hp > MAX_ENEMY_HP or hp >= health(state, id, MAX_ENEMY_HP + 1): return false
	_write_health(state, id, hp)
	return true


static func recover_health(state: Dictionary, id: String, hp: int, maximum_hp: int) -> bool:
	if hp <= 0 or hp > maximum_hp or maximum_hp > MAX_ENEMY_HP: return false
	var previous := health(state, id, maximum_hp)
	if previous <= 0 or hp <= previous: return false
	_write_health(state, id, hp)
	return true


static func _write_health(state: Dictionary, id: String, hp: int) -> void:
	var field := _ledger_field(id)
	var tick := int(state.tick)
	var current := _ledger_epoch(tick, field)
	var record: Dictionary = state.get(field, {})
	if record.get("epoch") != current:
		record = {"version": VERSION, "epoch": current, "hp": {}}
		state[field] = record
	var slot := {"hp": hp, "wave": id.get_slice("/", 5).to_int()}
	if hp == 0: slot.defeated_at = tick
	record.version = VERSION
	record.hp[_base_id(id)] = slot


static func valid(record: Variant, tick: int, field: String = FIELD) -> bool:
	if not record is Dictionary or record.size() != 3 or not _integer(record.get("version"), LEGACY_VERSION, VERSION): return false
	var cycle: Variant = record.get("epoch")
	var entries: Variant = record.get("hp")
	if not _integer(cycle, -1, _ledger_epoch(tick, field)) or not entries is Dictionary or entries.size() > MAX_RECORDS: return false
	for id in entries:
		if not id is String or not _valid_base_id(id, int(cycle), field): return false
		var slot: Variant = entries[id]
		if _integer(slot, 0, MAX_ENEMY_HP): continue
		if record.version != VERSION or not _valid_slot(slot, tick, int(cycle), field): return false
	return true


static func _valid_slot(slot: Variant, tick: int, cycle: int, field: String) -> bool:
	if not slot is Dictionary or not _integer(slot.get("hp"), 0, MAX_ENEMY_HP): return false
	var occurrence_tick := tick
	if int(slot.hp) > 0:
		if slot.size() != 2: return false
	else:
		if slot.size() != 3 or not _integer(slot.get("defeated_at"), 0, tick): return false
		occurrence_tick = int(slot.defeated_at)
		if _ledger_epoch(occurrence_tick, field) != cycle: return false
	var boundary := DAWN_TICK if field == DAY_FIELD else DUSK_TICK
	var cycle_start := cycle * DAY_TICKS + boundary
	var first_tick := maxi(0, cycle_start)
	var cycle_duration := DAY_TICKS - (first_tick - cycle_start)
	var elapsed := mini(occurrence_tick - first_tick, cycle_duration - 1)
	# A legacy defeat has no timer, allowing one immediate reinforcement.
	return _integer(slot.get("wave"), 0, elapsed / _respawn_delay(field) + 1)


static func _available_id(base_id: String, entries: Dictionary, tick: int, field: String) -> String:
	var slot: Variant = entries.get(base_id)
	if slot == null: return base_id if entries.size() < MAX_RECORDS else ""
	# Older defeats have no clock stamp. Their first reinforcement can arrive
	# on load under a new ID, with the original defeat still consumed.
	if not slot is Dictionary: return base_id if int(slot) > 0 else _occurrence_id(base_id, 1)
	if int(slot.hp) > 0: return _occurrence_id(base_id, int(slot.wave))
	if tick - int(slot.defeated_at) < _respawn_delay(field): return ""
	return _occurrence_id(base_id, int(slot.wave) + 1)


static func _respawn_delay(field: String) -> int:
	return DAY_RESPAWN_TICKS if field == DAY_FIELD else NIGHT_RESPAWN_TICKS


static func _base_id(id: String) -> String:
	return id.left(id.rfind("/")) if id.get_slice_count("/") > 5 else id


static func _occurrence_id(base_id: String, wave: int) -> String:
	return "%s/%d" % [base_id, wave] if wave > 0 else base_id


static func _ledger_field(id: String) -> String:
	return DAY_FIELD if id.begins_with(DAY_PREFIX) else FIELD


static func _ledger_epoch(tick: int, field: String) -> int:
	return day_epoch(tick) if field == DAY_FIELD else epoch(tick)


static func _current_health(state: Dictionary, current: int, field: String) -> Dictionary:
	var record: Dictionary = state.get(field, {})
	return record.hp if record.get("epoch") == current else {}


static func _valid_base_id(id: String, cycle: int, field: String) -> bool:
	var daytime := field == DAY_FIELD
	var prefix := DAY_PREFIX if daytime else PREFIX
	if not id.begins_with(prefix) or id.length() > 80: return false
	var fields := id.split("/")
	return fields.size() == 5 and fields[1] == str(cycle) and (
		_canonical_integer(fields[2], -MAX_COORDINATE, MAX_COORDINATE)
		and _canonical_integer(fields[3], -MAX_COORDINATE, MAX_COORDINATE)
		and _canonical_integer(fields[4], 0, DAY_TRAVEL_SLOT if daytime else MAX_SLOT))


static func _canonical_integer(value: String, minimum: int, maximum: int) -> bool:
	if not value.is_valid_int(): return false
	var number := int(value)
	return str(number) == value and number >= minimum and number <= maximum


static func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and value >= minimum and value <= maximum and value == floor(value)
