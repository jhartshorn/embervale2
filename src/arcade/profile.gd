extends RefCounted

const Rewards = preload("res://src/arcade/rewards.gd")
const VERSION := 1
const MAX_COUNTER := 1000000000
const COSTS := {"lantern": 0, "cheese": 12, "bell": 24, "turnip": 48, "thunder": 105}
const DEFAULTS := {
	"version": VERSION, "tickets": 0, "best_time": 0.0, "best_kills": 0, "runs": 0,
	"unlocked": ["lantern"], "starter": "lantern",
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
var _path: String
var _newer_version := false
var _saved_source := ""
var _data: Dictionary


func _init(path: String = "user://arcade_profile.json") -> void:
	_path = path
	_load()


func snapshot() -> Dictionary:
	return {
		"currency": tickets, "best_time": best_time, "best_kills": best_kills, "runs": runs,
		"unlocked": unlocked, "starter": starter,
	}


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


func finish_run(elapsed: float, kills: int, bosses: int, cache_tickets: int) -> int:
	_load()
	var earned := run_tickets(elapsed, kills, bosses, cache_tickets)
	var updated := _data.duplicate(true)
	updated.tickets += earned
	updated.best_time = maxf(best_time, _number(elapsed))
	updated.best_kills = maxi(best_kills, _counter(kills))
	updated.runs = mini(runs + 1, MAX_COUNTER)
	return earned if _commit(updated) else -1


func _load() -> void:
	_data = DEFAULTS.duplicate(true)
	_newer_version = false
	_saved_source = FileAccess.get_file_as_string(_path)
	if _saved_source.is_empty():
		return
	var json := JSON.new()
	if json.parse(_saved_source) != OK or not json.data is Dictionary:
		return
	var saved: Dictionary = json.data
	var version := _counter(saved.get("version"))
	if version != VERSION:
		_newer_version = version > VERSION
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


func _commit(updated: Dictionary) -> bool:
	error = ""
	if _newer_version:
		error = "This arcade profile needs a newer game version."
		return false
	if DirAccess.make_dir_recursive_absolute(_path.get_base_dir()) != OK:
		error = "Could not create the arcade save directory."
		return false
	var temporary := _path + "." + Crypto.new().generate_random_bytes(8).hex_encode() + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		error = "Could not write the arcade profile."
		return false
	var encoded := JSON.stringify(updated)
	file.store_string(encoded)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK or FileAccess.get_file_as_string(temporary) != encoded:
		DirAccess.remove_absolute(temporary)
		error = "Could not verify the arcade profile."
		return false
	if FileAccess.get_file_as_string(_path) != _saved_source:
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
	return true


func _counter(value: Variant) -> int:
	return int(_number(value))


func _number(value: Variant) -> float:
	if (value is int or value is float) and is_finite(float(value)):
		return clampf(float(value), 0.0, float(MAX_COUNTER))
	return 0.0
