extends RefCounted

const Rewards = preload("res://src/arcade/rewards.gd")
const Progression = preload("res://src/arcade/progression.gd")
const PublicationLock = preload("res://src/arcade/profile_publication_lock.gd")
const VERSION := 6
const RULES_VERSION := 5
const GOOSE_FORMS := ["war", "guardian", "treasure", "storm"]
const STANDARD := "standard"
const CROSSFIRE := "crossfire"
const DAILY := "daily"
const SPECIALIST := "specialist"
const RELAXED := "relaxed"
const MAX_SEED := 0xffffffff
const MAX_RECORDS := 24
const MAX_COUNTER := 1000000000
const UTF8_BOM := [0xef, 0xbb, 0xbf]
const COSTS := {"lantern": 0, "cheese": 12, "bell": 24, "turnip": 48, "thunder": 105}
const CODE_MODES := {STANDARD: "N", CROSSFIRE: "C", DAILY: "D", SPECIALIST: "S", RELAXED: "R"}
const MEDALS := {
	"first_crown": {"name": "Crown Collector", "description": "Defeat the Crown in any Survival Mode preset."},
	"crossfire_crown": {"name": "Through the Fire", "description": "Defeat the Crown in Crossfire before 5:45."},
	"overtime_bounty": {"name": "Last Orders", "description": "Complete the overtime bounty."},
	"daily_crowns": {"name": "Three Days Running", "description": "Defeat the Crown on three distinct Daily Trial dates."},
}
const DAILY_MEDAL_DATES := 3
const DEFAULTS := {
	"version": VERSION, "tickets": 0, "best_time": 0.0, "best_kills": 0, "runs": 0,
	"unlocked": ["lantern"], "starter": "lantern", "seed_records": [], "medals": [], "daily_crown_dates": [],
	"stage": 0, "clears": 0, "secrets": [], "forms": [], "talents": Progression.NO_TALENTS,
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
var previous_settled_record: Dictionary = {}
var settled_ticket_breakdown: Dictionary = {}
var settled_medals: Array[Dictionary] = []
var settled_unlocks: Array[String] = []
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
		"forms": _data.forms.duplicate(),
		"stage": _data.stage, "stages": Progression.stage_rows(_data), "next_goal": Progression.next_goal(_data),
		"talents": Progression.talent_rows(_data.talents, tickets),
	}


func run_setup(seed: int, challenge: String) -> Dictionary:
	return _read_setup({"seed": seed, "rules": RULES_VERSION, "challenge": challenge,
		"stage": _data.stage, "talents": _data.talents,
		"starter": starter, "pool": Rewards.eligible_weapons(unlocked)})


static func daily_setup(day: String = "") -> Dictionary:
	if day.is_empty():
		day = Time.get_date_string_from_system(true)
	if not _is_day(day):
		return {}
	# Hash the date so consecutive days produce unrelated arenas and drafts.
	var seed := ("embervale-arcade-daily/" + day).sha256_text().left(8).hex_to_int()
	return _read_setup({"seed": seed, "rules": RULES_VERSION, "challenge": DAILY, "day": day,
		"stage": seed % Progression.STAGES.size(), "talents": Progression.NO_TALENTS,
		"starter": Rewards.WEAPONS[seed % Rewards.WEAPONS.size()], "pool": Rewards.WEAPONS})


static func setup_label(setup: Dictionary) -> String:
	if setup.get("challenge") == DAILY:
		return "Daily Trial · %s UTC" % str(setup.get("day", ""))
	if setup.get("challenge") == SPECIALIST:
		return "Three-spell"
	return str(setup.get("challenge", "")).capitalize()


static func preset_help(challenge: String) -> String:
	match challenge:
		SPECIALIST:
			return "Build up to three spells. Upgrades, perks and evolution are still available."
		RELAXED:
			return "Take 65% damage and get 1.1 s to recover between hits. Earn the usual tickets."
		CROSSFIRE:
			return "From wave two, a marked lane strikes each wave. Step out when warned."
	return ""


static func can_retry(setup: Dictionary) -> bool:
	var parsed := _read_setup(setup)
	if parsed.is_empty() or parsed.rules != RULES_VERSION:
		return false
	if parsed.challenge == DAILY:
		return parsed == daily_setup(parsed.day)
	if not CODE_MODES.has(parsed.challenge):
		return false
	var current_pool := Rewards.eligible_weapons(parsed.pool)
	current_pool.sort()
	return parsed.pool == current_pool


static func setup_code(setup: Dictionary) -> String:
	if not can_retry(setup):
		return ""
	var pool_mask := 0
	for index in Rewards.WEAPONS.size():
		if Rewards.WEAPONS[index] in setup.pool:
			pool_mask |= 1 << index
	var settings := "%s%X%02X" % [CODE_MODES[setup.challenge], Rewards.WEAPONS.find(setup.starter), pool_mask]
	# Daily setups derive the stage from the UTC date and always start unboosted.
	if setup.challenge != DAILY:
		settings += "%X%X%X%X" % [setup.stage, setup.talents.heart, setup.talents.might, setup.talents.reach]
	var body := "EV%d-%s-%08X" % [int(setup.rules), settings, int(setup.seed)]
	if setup.challenge == DAILY:
		body += "-" + str(setup.day).replace("-", "")
	return "%s-%s" % [body, _code_checksum(body)]


static func decode_setup_code(value: String) -> Dictionary:
	var invalid := {"setup": {}, "error": "That setup code is invalid. Check the code and try again."}
	var code := value.strip_edges().to_upper()
	if code.length() > 44 or not code.begins_with("EV"):
		return invalid
	var parts := code.split("-")
	if parts.size() not in [4, 5] or parts[-1].length() != 6 or not parts[0].substr(2).is_valid_int():
		return invalid
	if _code_checksum(code.left(code.length() - 7)) != parts[-1]:
		return {"setup": {}, "error": "The setup code does not match its checksum. Copy the full code and try again."}
	var rules := parts[0].substr(2).to_int()
	if rules != RULES_VERSION:
		var message := "This code uses earlier Survival Mode rules." if rules < RULES_VERSION else "This code needs a newer game version."
		return {"setup": {}, "error": message}
	if parts.size() == 5:
		var day := parts[3]
		if day.length() != 8 or not day.is_valid_int():
			return invalid
		# Rebuild the public setup, then compare the entire code including the seed and mask.
		var daily := daily_setup("%s-%s-%s" % [day.left(4), day.substr(4, 2), day.right(2)])
		if daily.is_empty() or setup_code(daily) != code:
			return invalid
		return {"setup": daily, "error": ""}
	var settings := parts[1]
	var seed := parts[2]
	if settings.length() != 8 or seed.length() != 8 or not _is_hex(settings.substr(1)) or not _is_hex(seed):
		return invalid
	var challenge: Variant = CODE_MODES.find_key(settings.left(1))
	var starter_index := settings.substr(1, 1).hex_to_int()
	var mask := settings.substr(2, 2).hex_to_int()
	if challenge == null or challenge == DAILY or starter_index >= Rewards.WEAPONS.size() \
			or mask >= (1 << Rewards.WEAPONS.size()):
		return invalid
	var pool := []
	for index in Rewards.WEAPONS.size():
		if mask & (1 << index):
			pool.append(Rewards.WEAPONS[index])
	var setup := {"seed": seed.hex_to_int(), "rules": rules, "challenge": challenge,
		"starter": Rewards.WEAPONS[starter_index], "pool": pool, "stage": settings[4].hex_to_int(),
		"talents": {"heart": settings[5].hex_to_int(), "might": settings[6].hex_to_int(),
			"reach": settings[7].hex_to_int()}}
	var parsed := _read_setup(setup)
	if parsed.is_empty() or setup_code(parsed) != code:
		return invalid
	return {"setup": parsed, "error": ""}


static func _is_hex(value: String) -> bool:
	for digit in value:
		if not digit in "0123456789ABCDEF":
			return false
	return not value.is_empty()


static func _code_checksum(body: String) -> String:
	return body.sha256_text().left(6).to_upper()


func last_seed_record() -> Dictionary:
	return {} if _data.seed_records.is_empty() else _data.seed_records[0].duplicate(true)


func recent_seed_records() -> Array:
	return _data.seed_records.duplicate(true)


func seed_record(setup: Dictionary) -> Dictionary:
	for entry: Dictionary in _data.seed_records:
		if entry.setup == setup:
			return entry.duplicate(true)
	return {}


func medals() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for id: String in MEDALS:
		rows.append(_medal_row(id, _data))
	return rows


func _medal_row(id: String, data: Dictionary) -> Dictionary:
	var progress := "%d / %d dates" % [data.daily_crown_dates.size(), DAILY_MEDAL_DATES] if id == "daily_crowns" else ""
	return {"id": id, "name": MEDALS[id].name, "description": MEDALS[id].description,
		"earned": id in data.medals, "progress": progress}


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


func select_stage(id: int) -> bool:
	error = ""
	_load()
	if id < 0 or id >= Progression.STAGES.size() or id > _data.clears:
		return false
	if id == _data.stage:
		return true
	var updated := _data.duplicate(true)
	updated.stage = id
	return _commit(updated)


func buy_talent(id: String) -> bool:
	error = ""
	var rank: int = _data.talents.get(id, -1)
	_load()
	if rank < 0:
		return false
	if rank != _data.talents[id]:
		error = "This talent changed. Check the new price."
		return false
	var cost := Progression.talent_cost(rank)
	if cost == 0 or tickets < cost:
		return false
	var updated := _data.duplicate(true)
	updated.tickets -= cost
	updated.talents[id] += 1
	return _commit(updated)


func ticket_breakdown(elapsed: float, kills: int, bosses: int, cache_tickets: int, bonus: int = 0, extra: int = 0) -> Dictionary:
	var seconds := _number(elapsed)
	var parts := {"time": floori(seconds / 40.0), "kills": floori(_counter(kills) / 65.0),
		"champions": _counter(bosses) * 2, "pickups": _counter(cache_tickets),
		"milestones": (5 if seconds >= 300.0 else 0) + (7 if seconds >= 600.0 else 0), "bonus": _counter(bonus)}
	var earned := 0
	for amount: int in parts.values():
		earned += amount
	if earned == 0 and kills >= 10:
		parts.kills = 1
		earned = 1
	# Count the ten-KO minimum before multiplying gains from a cursed chest.
	if extra > 0:
		parts.curse = _counter(extra)
		earned += parts.curse
	parts.total = mini(earned, MAX_COUNTER - tickets)
	parts.capped = earned - parts.total
	return parts


func run_tickets(elapsed: float, kills: int, bosses: int, cache_tickets: int, bonus: int = 0, extra: int = 0) -> int:
	return ticket_breakdown(elapsed, kills, bosses, cache_tickets, bonus, extra).total


func finish_run(elapsed: float, kills: int, bosses: int, cache_tickets: int, setup: Dictionary = {},
		bonus: int = 0, outcome: Dictionary = {}) -> int:
	_load()
	settled_medals.clear()
	settled_unlocks.clear()
	var parts := ticket_breakdown(elapsed, kills, bosses, cache_tickets, bonus, _counter(outcome.get("extra_tickets")))
	var earned: int = parts.total
	var updated := _data.duplicate(true)
	updated.tickets += earned
	updated.best_time = maxf(best_time, _number(elapsed))
	updated.best_kills = maxi(best_kills, _counter(kills))
	updated.runs = mini(runs + 1, MAX_COUNTER)
	var identity := _read_setup(setup)
	var previous := seed_record(identity)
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
	var new_medals: Array[Dictionary] = []
	var new_unlocks: Array[String] = []
	if can_retry(identity):
		var crown: Variant = outcome.get("crown_time")
		var won: bool = (crown is int or crown is float) and is_finite(float(crown)) \
			and crown >= 300.0 and crown <= _number(elapsed)
		new_medals = _award_medals(updated, identity, outcome, won)
		new_unlocks = Progression.settle(updated, identity.stage, _number(elapsed), bosses,
			won, outcome.get("secret", false) == true)
		var form: Variant = outcome.get("form")
		if outcome.get("secret", false) == true and form in GOOSE_FORMS and form not in updated.forms:
			updated.forms.append(form)
	if not _commit(updated):
		return -1
	previous_settled_record = previous
	settled_ticket_breakdown = parts
	settled_medals = new_medals
	settled_unlocks = new_unlocks
	return earned


func _award_medals(updated: Dictionary, setup: Dictionary, outcome: Dictionary, won: bool) -> Array[Dictionary]:
	var new_medals: Array[Dictionary] = []
	var qualified: Array[String] = []
	if won:
		qualified.append("first_crown")
		if setup.challenge == CROSSFIRE and outcome.crown_time < 345.0:
			qualified.append("crossfire_crown")
		if setup.challenge == DAILY and updated.daily_crown_dates.size() < DAILY_MEDAL_DATES \
				and setup.day not in updated.daily_crown_dates:
			updated.daily_crown_dates.append(setup.day)
			if updated.daily_crown_dates.size() == DAILY_MEDAL_DATES:
				qualified.append("daily_crowns")
	if outcome.get("bounty_completed", false) == true:
		qualified.append("overtime_bounty")
	for id in qualified:
		if id not in updated.medals:
			updated.medals.append(id)
			new_medals.append(_medal_row(id, updated))
	return new_medals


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
		notice = "The Survival Mode profile could not be read. Existing data will stay in place."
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
		notice = "This Survival Mode profile needs a newer game version to save tickets and records."
		return
	if version not in [1, 2, 3, 4, 5, VERSION]:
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
	if version >= 2:
		_data.seed_records = _read_records(saved.get("seed_records"))
	if version >= 4:
		var earned: Variant = saved.get("medals")
		if earned is Array:
			for id in MEDALS:
				if id in earned:
					_data.medals.append(id)
		var dates: Variant = saved.get("daily_crown_dates")
		if dates is Array:
			for day: Variant in dates.slice(0, DAILY_MEDAL_DATES):
				if _is_day(day) and day not in _data.daily_crown_dates:
					_data.daily_crown_dates.append(day)
	if version >= 6 and saved.get("forms") is Array:
		for form in GOOSE_FORMS:
			if form in saved.forms:
				_data.forms.append(form)
	if version >= 5:
		var count := Progression.STAGES.size()
		if _whole_number(saved.get("clears"), 0, count):
			_data.clears = int(saved.clears)
		if _whole_number(saved.get("stage"), 0, mini(count - 1, _data.clears)):
			_data.stage = int(saved.stage)
		if saved.get("secrets") is Array:
			for stage: Variant in saved.secrets.slice(0, count):
				if _whole_number(stage, 0, count - 1) and int(stage) not in _data.secrets:
					_data.secrets.append(int(stage))
		if saved.get("talents") is Dictionary:
			for id: String in Progression.NO_TALENTS:
				if _whole_number(saved.talents.get(id), 0, Progression.COSTS.size()):
					_data.talents[id] = int(saved.talents[id])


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
	var parsed := {"seed": int(seed), "rules": int(rules), "challenge": challenge, "starter": starter_id, "pool": sorted}
	# Preserve pre-expansion history without inventing a comparable stage or loadout.
	if rules == RULES_VERSION or value.has("stage") or value.has("talents"):
		var ranks: Variant = value.get("talents")
		if not _whole_number(value.get("stage"), 0, Progression.STAGES.size() - 1) or not ranks is Dictionary \
				or ranks.size() != Progression.NO_TALENTS.size():
			return {}
		parsed.stage = int(value.stage)
		parsed.talents = {}
		for id: String in Progression.NO_TALENTS:
			if not _whole_number(ranks.get(id), 0, Progression.COSTS.size()):
				return {}
			parsed.talents[id] = int(ranks[id])
	if challenge == DAILY:
		var day: Variant = value.get("day")
		if not _is_day(day):
			return {}
		parsed.day = day
	return parsed


static func _is_day(value: Variant) -> bool:
	if not value is String or value.length() != 10 or value[4] != "-" or value[7] != "-":
		return false
	var year_text: String = value.left(4)
	var month_text: String = value.substr(5, 2)
	var day_text: String = value.right(2)
	if not year_text.is_valid_int() or not month_text.is_valid_int() or not day_text.is_valid_int():
		return false
	var year := year_text.to_int()
	var month := month_text.to_int()
	var day := day_text.to_int()
	if value != "%04d-%02d-%02d" % [year, month, day] or year <= 0 or month < 1 or month > 12:
		return false
	var month_lengths := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	var leap := year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)
	var last_day: int = month_lengths[month - 1] + int(month == 2 and leap)
	return day >= 1 and day <= last_day


static func _whole_number(value: Variant, lower: int, upper: int) -> bool:
	return (value is int or value is float) and value >= lower and value <= upper and value == floorf(value)


static func _is_setup_id(value: Variant) -> bool:
	return value is String and value.length() <= 24 and value.is_valid_ascii_identifier()


func _mark_damaged() -> void:
	_needs_recovery = true
	notice = "Survival Mode profile damaged. The next save starts fresh and keeps the original."


func _commit(updated: Dictionary) -> bool:
	error = ""
	if _newer_version:
		error = "This Survival Mode profile needs a newer game version."
		return false
	if _read_failed:
		error = notice
		return false
	if DirAccess.make_dir_recursive_absolute(_path.get_base_dir()) != OK:
		error = "Could not create the Survival Mode save directory."
		return false
	var temporary := _path + "." + Crypto.new().generate_random_bytes(8).hex_encode() + ".tmp"
	var encoded := JSON.stringify(updated).to_utf8_buffer()
	var write_error := _write_verified(temporary, encoded)
	if write_error == ERR_CANT_OPEN:
		error = "Could not write the Survival Mode profile."
		return false
	if write_error != OK:
		error = "Could not verify the Survival Mode profile."
		return false
	var owner := ""
	if OS.get_name() == "macOS":
		owner = PublicationLock.acquire(_path)
		if owner.is_empty():
			DirAccess.remove_absolute(temporary)
			error = "The Survival Mode profile is busy. Please retry."
			return false
	var published := _publish(temporary)
	if not owner.is_empty(): PublicationLock.release(_path, owner)
	if not published:
		DirAccess.remove_absolute(temporary)
		return false
	_data = updated
	_saved_source = encoded
	_source_exists = true
	if _needs_recovery:
		_needs_recovery = false
		notice = "Started a fresh profile. The original is in a .recovery file."
	return true


func _publish(temporary: String) -> bool:
	if _needs_recovery and not _archive_damaged_profile():
		error = "Could not preserve the damaged Survival Mode profile. The original is still in place."
		return false
	if FileAccess.file_exists(_path) != _source_exists or (_source_exists and _read_bytes(_path) != _saved_source):
		_load()
		error = "The Survival Mode profile changed while saving. Please retry."
		return false
	if _replace_profile(temporary) != OK:
		error = "Could not publish the Survival Mode profile."
		return false
	return true


func _replace_profile(temporary: String) -> Error:
	return DirAccess.rename_absolute(temporary, _path)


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
