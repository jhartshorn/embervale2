extends RefCounted

const Rewards = preload("res://src/arcade/rewards.gd")
const VERSION := 2
const RULES_VERSION := 1
const STANDARD := "standard"
const CROSSFIRE := "crossfire"
const MAX_SEED := 0xffffffff
const MAX_RECORDS := 24
const MAX_COUNTER := 1000000000
const UTF8_BOM := [0xef, 0xbb, 0xbf]
const COSTS := {"lantern": 0, "cheese": 12, "bell": 24, "turnip": 48, "thunder": 105}
const DEFAULTS := {
	"version": VERSION, "tickets": 0, "best_time": 0.0, "best_kills": 0, "runs": 0,
	"unlocked": ["lantern"], "starter": "lantern", "seed_records": [],
}

var tickets: int:
	get:
		return _data.tickets
var best_time: float:
	get:
		return _data.best_time
var best_kills: int:
	get:
		return _data.best_kills
var runs: int:
	get:
		return _data.runs
var unlocked: Array:
	get:
		return _data.unlocked.duplicate()
var starter: String:
	get:
		return _data.starter
var error := ""
var notice := ""
var _path: String
var _newer_version := false
var _read_failed := false
var _needs_recovery := false
var _source_exists := false
var _saved_source := PackedByteArray()
var _recovery_path := ""
var _data: Dictionary


func _init(path: String = "user://arcade_profile.json") -> void:
	_path = path
	_load()


func snapshot() -> Dictionary:
	return {
		"currency": tickets, "best_time": best_time, "best_kills": best_kills, "runs": runs,
		"unlocked": unlocked, "starter": starter, "last_seed_record": last_seed_record(),
	}


func run_setup(seed: int, challenge: String) -> Dictionary:
	return _read_setup({"seed": seed, "rules": RULES_VERSION, "challenge": challenge,
		"starter": starter, "pool": Rewards.eligible_weapons(unlocked)})


static func can_retry(setup: Dictionary) -> bool:
	var parsed := _read_setup(setup)
	if parsed.is_empty() or parsed.rules != RULES_VERSION or parsed.challenge not in [STANDARD, CROSSFIRE]:
		return false
	var current_pool := Rewards.eligible_weapons(parsed.pool)
	current_pool.sort()
	return parsed.pool == current_pool


func last_seed_record() -> Dictionary:
	return {} if _data.seed_records.is_empty() else _data.seed_records[0].duplicate(true)


func seed_record(setup: Dictionary) -> Dictionary:
	for entry: Dictionary in _data.seed_records:
		if entry.setup == setup:
			return entry.duplicate(true)
	return {}


func shop() -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	for id: String in Rewards.WEAPONS:
		var owned: bool = id in _data.unlocked
		var cost: int = COSTS[id]
		offers.append({
			"id": id, "name": Rewards.display_name(id), "description": Rewards.description(id),
			"cost": cost, "owned": owned, "equipped": id == starter,
			"available": id != starter and (owned or tickets >= cost),
		})
	return offers


func purchase(id: String) -> bool:
	error = ""
	_load()
	if not COSTS.has(id) or id in _data.unlocked or tickets < COSTS[id]:
		return false
	var updated := _data.duplicate(true)
	updated.tickets -= COSTS[id]
	updated.unlocked.append(id)
	updated.starter = id
	return _commit(updated)


func equip(id: String) -> bool:
	error = ""
	_load()
	if id not in _data.unlocked:
		return false
	if id == starter:
		return true
	var updated := _data.duplicate(true)
	updated.starter = id
	return _commit(updated)


func run_tickets(elapsed: float, kills: int, bosses: int, cache_tickets: int) -> int:
	var seconds := _number(elapsed)
	var earned := floori(seconds / 40.0) + floori(_counter(kills) / 65.0)
	earned += _counter(bosses) * 2 + _counter(cache_tickets)
	if seconds >= 300.0:
		earned += 5
	if seconds >= 600.0:
		earned += 7
	return mini(earned, MAX_COUNTER - tickets)


func finish_run(elapsed: float, kills: int, bosses: int, cache_tickets: int, setup: Dictionary = {}) -> int:
	_load()
	var earned := run_tickets(elapsed, kills, bosses, cache_tickets)
	var updated := _data.duplicate(true)
	updated.tickets += earned
	updated.best_time = maxf(best_time, _number(elapsed))
	updated.best_kills = maxi(best_kills, _counter(kills))
	updated.runs = mini(runs + 1, MAX_COUNTER)
	var identity := _read_setup(setup)
	if not identity.is_empty():
		var entry := {"setup": identity, "best_time": 0.0, "best_kills": 0, "runs": 0}
		for index in updated.seed_records.size():
			if updated.seed_records[index].setup == identity:
				entry = updated.seed_records.pop_at(index)
				break
		# Keep the latest settled setup first. Each metric retains its own best
		# across comparable runs, and the least recently played setup ages out.
		entry.best_time = maxf(entry.best_time, _number(elapsed))
		entry.best_kills = maxi(entry.best_kills, _counter(kills))
		entry.runs = mini(int(entry.runs) + 1, MAX_COUNTER)
		updated.seed_records.push_front(entry)
		if updated.seed_records.size() > MAX_RECORDS:
			updated.seed_records.resize(MAX_RECORDS)
	return earned if _commit(updated) else -1


func _load() -> void:
	_data = DEFAULTS.duplicate(true)
	notice = ""
	_newer_version = false
	_read_failed = false
	_needs_recovery = false
	_saved_source.clear()
	_source_exists = FileAccess.file_exists(_path)
	if not _source_exists:
		return
	var source: Variant = _read_bytes(_path)
	if source == null:
		_read_failed = true
		notice = "The Arcade profile could not be read. Existing data will stay in place."
		return
	_saved_source = source
	var json_bytes := _saved_source.slice(3) if _saved_source.slice(0, 3) == PackedByteArray(UTF8_BOM) else _saved_source
	var decoded := json_bytes.get_string_from_utf8()
	var json := JSON.new()
	if decoded.to_utf8_buffer() != json_bytes or json.parse(decoded) != OK or not json.data is Dictionary:
		_mark_damaged()
		return
	var saved: Dictionary = json.data
	var version := _counter(saved.get("version"))
	if version > VERSION:
		_newer_version = true
		notice = "This Arcade profile needs a newer game version to save tickets and records."
		return
	if version not in [1, VERSION]:
		_mark_damaged()
		return
	_data.tickets = _counter(saved.get("tickets"))
	_data.best_time = _number(saved.get("best_time"))
	_data.best_kills = _counter(saved.get("best_kills"))
	_data.runs = _counter(saved.get("runs"))
	var owned: Variant = saved.get("unlocked")
	if owned is Array:
		for id: String in Rewards.WEAPONS:
			if id != "lantern" and id in owned:
				_data.unlocked.append(id)
	var equipped: Variant = saved.get("starter")
	if equipped in _data.unlocked:
		_data.starter = equipped
	if version == VERSION:
		_data.seed_records = _read_records(saved.get("seed_records"))


func _read_records(value: Variant) -> Array:
	var records := []
	var setups := []
	if value is Array:
		for entry: Variant in value.slice(0, MAX_RECORDS):
			if not entry is Dictionary:
				continue
			var setup := _read_setup(entry.get("setup"))
			if setup.is_empty() or setup in setups:
				continue
			records.append({"setup": setup, "best_time": _number(entry.get("best_time")),
				"best_kills": _counter(entry.get("best_kills")), "runs": _counter(entry.get("runs"))})
			setups.append(setup)
	return records


static func _read_setup(value: Variant) -> Dictionary:
	if not value is Dictionary:
		return {}
	var seed: Variant = value.get("seed")
	var rules: Variant = value.get("rules")
	var challenge: Variant = value.get("challenge")
	var starter_id: Variant = value.get("starter")
	var pool: Variant = value.get("pool")
	if not _whole_number(seed, 0, MAX_SEED) or not _whole_number(rules, 1, MAX_COUNTER):
		return {}
	if not _is_setup_id(challenge) or not _is_setup_id(starter_id) or not pool is Array:
		return {}
	if pool.is_empty() or pool.size() > 12 or starter_id not in pool:
		return {}
	var sorted: Array[String] = []
	for id: Variant in pool:
		if not _is_setup_id(id) or id in sorted:
			return {}
		sorted.append(id)
	sorted.sort()
	return {"seed": int(seed), "rules": int(rules), "challenge": challenge, "starter": starter_id, "pool": sorted}


static func _whole_number(value: Variant, lower: int, upper: int) -> bool:
	return (value is int or value is float) and value >= lower and value <= upper and value == floorf(value)


static func _is_setup_id(value: Variant) -> bool:
	return value is String and value.length() <= 24 and value.is_valid_ascii_identifier()


func _mark_damaged() -> void:
	_needs_recovery = true
	notice = "Arcade profile damaged. The next save starts fresh and keeps the original."


func _commit(updated: Dictionary) -> bool:
	error = ""
	if _newer_version:
		error = "This arcade profile needs a newer game version."
		return false
	if _read_failed:
		error = notice
		return false
	if DirAccess.make_dir_recursive_absolute(_path.get_base_dir()) != OK:
		error = "Could not create the arcade save directory."
		return false
	var temporary := _path + "." + Crypto.new().generate_random_bytes(8).hex_encode() + ".tmp"
	var encoded := JSON.stringify(updated).to_utf8_buffer()
	var write_error := _write_verified(temporary, encoded)
	if write_error == ERR_CANT_OPEN:
		error = "Could not write the arcade profile."
		return false
	if write_error != OK:
		error = "Could not verify the arcade profile."
		return false
	if _needs_recovery and not _archive_damaged_profile():
		DirAccess.remove_absolute(temporary)
		error = "Could not preserve the damaged arcade profile. The original is still in place."
		return false
	if FileAccess.file_exists(_path) != _source_exists or (_source_exists and _read_bytes(_path) != _saved_source):
		DirAccess.remove_absolute(temporary)
		_load()
		error = "The arcade profile changed while saving. Please retry."
		return false
	if DirAccess.rename_absolute(temporary, _path) != OK:
		DirAccess.remove_absolute(temporary)
		error = "Could not publish the arcade profile."
		return false
	_data = updated
	_saved_source = encoded
	_source_exists = true
	if _needs_recovery:
		_needs_recovery = false
		notice = "Started a fresh profile. The original is in a .recovery file."
	return true


func _archive_damaged_profile() -> bool:
	if not _recovery_path.is_empty() and _read_bytes(_recovery_path) == _saved_source:
		return true
	var recovery := _path + "." + Crypto.new().generate_random_bytes(16).hex_encode() + ".recovery"
	if _write_verified(recovery, _saved_source) != OK:
		return false
	_recovery_path = recovery
	return true


func _read_bytes(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var length := file.get_length()
	var bytes := file.get_buffer(length)
	return bytes if bytes.size() == length and file.get_error() == OK else null


func _write_verified(path: String, bytes: PackedByteArray) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ERR_CANT_OPEN
	file.store_buffer(bytes)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error == OK and _read_bytes(path) == bytes:
		return OK
	DirAccess.remove_absolute(path)
	return ERR_FILE_CORRUPT


func _counter(value: Variant) -> int:
	return int(_number(value))


func _number(value: Variant) -> float:
	if (value is int or value is float) and is_finite(float(value)):
		return clampf(float(value), 0.0, float(MAX_COUNTER))
	return 0.0
