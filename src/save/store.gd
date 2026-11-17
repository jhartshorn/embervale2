extends RefCounted

const Session = preload("res://src/game/session.gd")
const Generator = preload("res://src/world/generator.gd")
var directory = "user://saves"
var error = ""

func _init(root: String = "user://saves") -> void:
	directory = root

func new_slot() -> String:
	return "slot_" + Crypto.new().generate_random_bytes(8).hex_encode()

func valid_slot(slot: String) -> bool:
	if slot.length() < 1 or slot.length() > 48: return false
	for character in slot:
		if not character in "abcdefghijklmnopqrstuvwxyz0123456789_-": return false
	return true

func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 16777216: return {}
	var envelope = JSON.parse_string(file.get_as_text())
	if not envelope is Dictionary or not envelope.get("payload") is String: return {}
	if not envelope.get("sha256") is String or envelope.payload.sha256_text() != envelope.sha256: return {}
	var payload = JSON.parse_string(envelope.payload)
	if not payload is Dictionary: return {}
	return payload

func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	if not value is float and not value is int: return false
	return is_finite(float(value)) and float(value) == floor(float(value)) and value >= minimum and value <= maximum

func _normalise_manifest(value: Variant) -> Variant:
	if value is Dictionary:
		var result = {}
		for key in value: result[key] = _normalise_manifest(value[key])
		return result
	if value is Array:
		var result = []
		for item in value: result.append(_normalise_manifest(item))
		return result
	if value is float and is_finite(value) and value == floor(value): return int(value)
	return value

func validate(payload: Dictionary) -> String:
	if not payload.get("schema") is float and not payload.get("schema") is int: return "Invalid save schema."
	if payload.schema != 1: return "This save uses an unsupported schema."
	if not payload.get("revision") is String or not payload.revision.is_valid_int(): return "Invalid revision."
	if not payload.get("manifest") is Dictionary or not payload.get("state") is Dictionary: return "Invalid saved world."
	var manifest = _normalise_manifest(payload.manifest)
	if manifest.get("version") != 1: return "This world needs a different generator catalog."
	if not manifest.get("seed") is String or Generator.canonical_seed(manifest.seed).is_empty(): return "Invalid saved seed."
	if Generator.digest(manifest) != payload.get("manifest_hash"): return "The saved world does not match its checksum."
	var generated = Generator.make(manifest.seed, bool(manifest.get("fallback", false)))
	if Generator.digest(generated) != Generator.digest(manifest): return "This world needs a compatible content catalog."
	var state: Dictionary = payload.state
	var expected = Session.new(manifest.seed).data
	for key in expected:
		if not state.has(key): return "Missing saved field: " + key
	if not state.tick is String or not state.tick.is_valid_int() or int(state.tick) < 0: return "Invalid game clock."
	for key in ["coin", "hp", "stamina", "magicka", "potions", "armour", "selected_ability", "death_serial", "attack_serial", "hints", "supply"]:
		if not _integer(state[key], 0, 100000000): return "Invalid quantity: " + key
	if not state.calling in ["Fighter", "Mage"] or not state.space in ["surface", "dungeon"]: return "Unknown character or space."
	if not state.authority in ["unsettled", "local", "hold"] or not state.cargo in ["wagon", "player", "recipient"]: return "Invalid road or cargo state."
	if state.delivered != (state.cargo == "recipient"): return "Inconsistent delivery."
	for key in ["position", "last_safe_position"]:
		if not state[key] is Array or state[key].size() != 3: return "Invalid saved position."
		for number in state[key]:
			if not (number is float or number is int) or not is_finite(number) or abs(number) > 10000: return "Invalid saved coordinate."
	for key in ["evidence", "kills", "enemy_hp", "checks", "death_cache", "cart"]:
		if not state[key] is Dictionary: return "Invalid saved records."
	if not state.events is Array or not state.discovered is Array: return "Invalid event records."
	for event in state.events:
		if not event is Dictionary or not event.get("tick") is String or not event.tick.is_valid_int(): return "Invalid scheduled event."
		if int(event.tick) <= int(state.tick): return "A saved event is already due."
	return ""

func candidates(slot: String) -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	if not valid_slot(slot): return records
	for suffix in ["a", "b"]:
		var payload = _read(directory.path_join(slot + "/" + suffix + ".json"))
		if not payload.is_empty() and payload.get("revision") is String and payload.revision.is_valid_int():
			records.append({"copy": suffix, "payload": payload, "revision": int(payload.revision)})
	records.sort_custom(func(a, b): return a.revision > b.revision)
	return records

func save_session(session: RefCounted, slot: String) -> bool:
	error = ""
	if not valid_slot(slot):
		error = "Invalid save slot."
		return false
	var records = candidates(slot)
	var revision = 1 if records.is_empty() else int(records[0].revision) + 1
	var suffix = "a" if records.is_empty() or records[0].copy == "b" else "b"
	var payload = session.snapshot()
	payload.revision = str(revision)
	var validation = validate(payload)
	if not validation.is_empty():
		error = validation
		return false
	var path = directory.path_join(slot)
	if DirAccess.make_dir_recursive_absolute(path) != OK:
		error = "Cannot create the save directory."
		return false
	var encoded = JSON.stringify(payload)
	var envelope = JSON.stringify({"payload": encoded, "sha256": encoded.sha256_text()})
	var target = path.path_join(suffix + ".json")
	var file = FileAccess.open(target, FileAccess.WRITE)
	if file == null:
		error = "Cannot write the checkpoint."
		return false
	file.store_string(envelope)
	file.flush()
	var write_error = file.get_error()
	file.close()
	var verified = _read(target)
	if write_error != OK or verified.is_empty() or verified.get("revision") != str(revision):
		error = "Checkpoint verification failed. The previous copy remains available."
		return false
	return true

func load_session(slot: String) -> RefCounted:
	error = ""
	var records = candidates(slot)
	for record in records:
		var payload: Dictionary = record.payload
		var validation = validate(payload)
		if not validation.is_empty():
			error = validation
			return null
		var session = Session.new(payload.manifest.seed, payload.state.calling)
		session.manifest = _normalise_manifest(payload.manifest)
		session.data = payload.state
		session.data.tick = int(session.data.tick)
		for event in session.data.events: event.tick = int(event.tick)
		return session
	error = "No complete checkpoint is available."
	return null

func slots() -> Array[String]:
	var result: Array[String] = []
	if not DirAccess.dir_exists_absolute(directory): return result
	for name in DirAccess.get_directories_at(directory):
		if valid_slot(name) and not candidates(name).is_empty(): result.append(name)
	return result
