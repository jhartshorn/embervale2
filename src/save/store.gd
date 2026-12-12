extends RefCounted

const Session = preload("res://src/game/session.gd")
const Generator = preload("res://src/world/generator.gd")
const Loot = preload("res://src/game/loot.gd")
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
	return _decode_envelope(file.get_as_text())

func _decode_envelope(encoded: String) -> Dictionary:
	var envelope = _parse_json(encoded)
	if not envelope is Dictionary or not envelope.get("payload") is String: return {}
	if not envelope.get("sha256") is String or envelope.payload.sha256_text() != envelope.sha256: return {}
	var payload = _parse_json(envelope.payload)
	if not payload is Dictionary: return {}
	return payload

func _parse_json(text: String) -> Variant:
	var parser = JSON.new()
	return parser.data if parser.parse(text) == OK else null

func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	if not value is float and not value is int: return false
	return is_finite(float(value)) and float(value) == floor(float(value)) and value >= minimum and value <= maximum

func _pose(value: Variant) -> bool:
	if not value is Array or value.size() != 3: return false
	for coordinate in value:
		if not coordinate is float and not coordinate is int: return false
		if not is_finite(float(coordinate)) or abs(float(coordinate)) > 100000: return false
	return true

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
	return validate_district(payload, false)

func validate_district(payload: Dictionary, allow_hush: bool) -> String:
	if not payload.get("schema") is float and not payload.get("schema") is int: return "Invalid save schema."
	if payload.schema != 1: return "This save uses an unsupported schema."
	if not _counter(payload.get("revision"), 1): return "Invalid revision."
	if not payload.get("manifest") is Dictionary or not payload.get("state") is Dictionary: return "Invalid saved world."
	var manifest = _normalise_manifest(payload.manifest)
	if manifest.get("version") != 1: return "This world needs a different generator catalog."
	if not manifest.get("seed") is String or Generator.canonical_seed(manifest.seed).is_empty(): return "Invalid saved seed."
	if Generator.digest(manifest) != payload.get("manifest_hash"): return "The saved world does not match its checksum."
	if not Generator.validate(manifest).is_empty(): return "This world needs a compatible content catalog."
	var state: Dictionary = payload.state
	if state.has("loot"):
		var loot_error := Loot.validate(state.loot)
		if not loot_error.is_empty(): return loot_error
	var initial = Session.new(manifest.seed)
	var expected = initial.data
	for key in expected:
		# These fields were added after the first save schema.
		if key in ["building_layout_version", "max_hearts", "progression", "quest_tracking_version", "quest_catalog_version", "tracked_quest", "quest_unlocks", "quest_progress"] and not state.has(key): continue
		if not state.has(key): return "Missing saved field: " + key
	for key in expected:
		if expected[key] is bool and not state[key] is bool: return "Invalid flag: " + key
	for key in ["evidence", "checks", "kills", "enemy_hp", "death_cache", "cart"]:
		if not state[key] is Dictionary: return "Invalid saved record: " + key
	if state.checks.has("reeve"):
		var check: Variant = state.checks.reeve
		if not check is Dictionary or not _integer(check.get("roll"), 1, 20) or not _integer(check.get("modifier", 0), -5, 5):
			return "Invalid reeve persuasion record."
	if state.has("building_layout_version"):
		if not _integer(state.building_layout_version, 1, 1000000): return "Invalid building layout version."
		if int(state.building_layout_version) > 3: return "This world needs a different generator catalog."
	var quest_fields = ["quest_tracking_version", "quest_catalog_version", "tracked_quest", "quest_unlocks", "quest_progress"]
	var quest_field_count = 0
	for field in quest_fields:
		if state.has(field): quest_field_count += 1
	if quest_field_count != 0 and quest_field_count != quest_fields.size(): return "Incomplete quest tracking record."
	if quest_field_count != 0:
		if not _integer(state.quest_tracking_version, 1, 1000000) or not _integer(state.quest_catalog_version, 1, 1000000): return "Invalid quest catalog version."
		if int(state.quest_tracking_version) > Session.QUEST_TRACKING_VERSION or int(state.quest_catalog_version) > Session.QUEST_CATALOG_VERSION: return "This world needs a different generator catalog."
		if not state.tracked_quest is String or state.tracked_quest.length() > 128: return "Invalid tracked quest."
		if not state.quest_unlocks is Array or state.quest_unlocks.size() > 4096 or not state.quest_progress is Dictionary or state.quest_progress.size() > 4096: return "Invalid quest progress."
		for id in state.quest_unlocks:
			if not id is String or id.is_empty() or id.length() > 128: return "Invalid quest unlock."
		for id in state.quest_progress:
			if not id is String or id.is_empty() or id.length() > 128: return "Invalid quest progress ID."
	if not state.calling in ["Fighter", "Mage"]: return "Invalid calling."
	var progression_error := _progression_problem(state)
	if not progression_error.is_empty(): return progression_error
	if state.has("dawn_quest") and (not allow_hush or not state.has("hush")
		or not state.get("festival") is Dictionary or not state.dawn_quest is bool):
		return "Invalid stolen dawn quest flag."
	var spaces = ["surface", "dungeon"]
	if state.has("hush"):
		if not allow_hush: return "The Hollow Road rescue requires a campaign slot."
		var rescue_error := Session.HushRescue.validate(state)
		if not rescue_error.is_empty(): return rescue_error
		spaces.append("hush")
	if state.space not in spaces or state.last_safe_space not in spaces: return "Invalid saved space."
	if not _pose(state.position) or not _pose(state.last_safe_position): return "Invalid saved position."
	if state.has("fane_checkpoint") and not _pose(state.fane_checkpoint): return "Invalid Fane checkpoint."
	for key in ["yaw", "pitch"]:
		if not state[key] is float and not state[key] is int: return "Invalid saved look."
		if not is_finite(float(state[key])): return "Invalid saved look."
	if not state.authority in ["unsettled", "local", "hold"] or not state.cargo in ["wagon", "player", "recipient"]: return "Invalid crossing state."
	if not state.case_outcome in ["", "publish", "restitution"]: return "Invalid case outcome."
	var completed: Variant = state.get("completed", false)
	if not completed is bool or (completed and (not state.delivered or state.case_outcome.is_empty())): return "Invalid case completion."
	if not state.cart.get("status") in ["staging", "approaching", "waiting", "travelling", "arrived", "returning", "retired"]: return "Invalid cart state."
	# These optional fields were introduced after schema 1. Their absence
	# identifies a legacy journey, which must remain loadable.
	if state.cart.has("route_version"):
		if not _integer(state.cart.route_version, 1, 1000000): return "Invalid cart route version."
		if int(state.cart.route_version) != 1: return "This journey needs a different generator catalog."
	for key in ["parked_at_approach", "approach_from_parked"]:
		if state.cart.has(key) and not state.cart[key] is bool: return "Invalid cart route flag."
	if not _counter(state.tick): return "Invalid game clock."
	var encounter_error := _encounter_problem(state)
	if not encounter_error.is_empty(): return encounter_error
	for entries: Dictionary in [state.kills, state.enemy_hp]:
		for id in entries:
			if id is String and Session.NightEncounters.is_recurring_enemy(id): return "Invalid permanent enemy ID."
	for key in ["coin", "hp", "stamina", "magicka", "potions", "armour", "selected_ability", "death_serial", "attack_serial", "hints", "supply"]:
		if not _integer(state[key], 0, 100000000): return "Invalid quantity: " + key
	if state.has("max_hearts"):
		if not _integer(state.max_hearts, Session.STARTING_HEARTS, Session.MAX_HEARTS): return "Invalid heart capacity."
		if state.hp > int(state.max_hearts) * Session.QUARTERS_PER_HEART: return "Invalid character resources."
	else:
		# Old saves stored HP on different 100/75-point scales by calling.
		if state.hp > (100 if state.calling == "Fighter" else 75): return "Invalid character resources."
	if state.stamina > 100 or state.magicka > 100 or state.selected_ability > 1: return "Invalid character resources."
	for id in state.evidence:
		if not initial.case_definition.evidence.has(id): return "Unknown evidence."
	if not state.death_cache.is_empty():
		if not _pose(state.death_cache.get("position")) or not _integer(state.death_cache.get("coin"), 0, 100000000): return "Invalid fallen coin."
		if state.death_cache.get("space") not in spaces or not state.death_cache.get("id") is String: return "Invalid fallen coin location."
	if state.delivered != (state.cargo == "recipient"): return "Inconsistent delivery."
	for key in ["status", "start", "end", "trip"]:
		if not state.cart.has(key): return "Incomplete cargo record."
	for key in ["start", "end", "trip"]:
		if not _integer(state.cart[key], 0, 9007199254740991): return "Invalid cargo time."
	if not state.events is Array or not state.discovered is Array: return "Invalid event records."
	var event_ids = {}
	for event in state.events:
		if not event is Dictionary or not _counter(event.get("tick")): return "Invalid scheduled event."
		if int(event.tick) <= int(state.tick): return "A saved event is already due."
		if not event.get("kind") in ["depart", "approach", "resume", "arrive", "return", "restage"] or not event.get("id") is String: return "Invalid event kind."
		if not _integer(event.get("priority"), 10, 40): return "Invalid event priority."
		if event_ids.has(event.id): return "Duplicate scheduled event."
		event_ids[event.id] = true
	return ""

func _progression_problem(state: Dictionary) -> String:
	if not state.has("progression"): return ""
	var record: Variant = state.progression
	if record is Dictionary and _integer(record.get("version"), Session.Progression.VERSION + 1, 1000000):
		return "This world needs a different generator catalog for character progression."
	if not Session.Progression.valid(record, state.calling):
		return "Invalid character progression."
	return ""


func _encounter_problem(state: Dictionary) -> String:
	for field: String in [Session.NightEncounters.FIELD, Session.NightEncounters.DAY_FIELD]:
		if not state.has(field): continue
		var record: Variant = state[field]
		var period := field.get_slice("_", 0)
		if record is Dictionary and _integer(record.get("version"), Session.NightEncounters.VERSION + 1, 1000000):
			return "This world needs a different generator catalog for %s encounters." % period
		if not Session.NightEncounters.valid(record, int(state.tick), field):
			return "Invalid %s encounter record." % period
	return ""


func _normalise_encounter_records(state: Dictionary) -> void:
	for field: String in [Session.NightEncounters.FIELD, Session.NightEncounters.DAY_FIELD]:
		if state.has(field): state[field] = _normalise_manifest(state[field])


func _normalise_progression(record: Dictionary) -> void:
	# Godot JSON loads numbers as floats. Restore the same types used by new journeys.
	record.version = int(record.version)
	record.xp = int(record.xp)
	for id: String in Session.Progression.ATTRIBUTES:
		record.attributes[id] = int(record.attributes[id])


func _counter(value: Variant, minimum: int = 0) -> bool:
	if not value is String or value.length() > 19 or not value.is_valid_int(): return false
	var parsed = int(value)
	return parsed >= minimum and str(parsed) == value

func candidates(slot: String) -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	if not valid_slot(slot): return records
	for suffix in ["a", "b"]:
		var payload = _read(directory.path_join(slot + "/" + suffix + ".json"))
		if not payload.is_empty() and _counter(payload.get("revision"), 1):
			records.append({"copy": suffix, "payload": payload, "revision": int(payload.revision)})
	records.sort_custom(func(a, b): return a.revision > b.revision)
	return records

func _incompatible(problem: String) -> bool:
	return problem.contains("unsupported schema") or problem.contains("compatible content") or problem.contains("different generator")

# A damaged copy can be replaced. An incompatible one must be preserved,
# even if the other copy is readable.
func _writable_checkpoint(records: Array[Dictionary]) -> Dictionary:
	var active = {}
	for record in records:
		var problem = validate(record.payload)
		if _incompatible(problem): return {"active": {}, "problem": problem}
		if problem.is_empty() and active.is_empty(): active = record
	return {"active": active, "problem": ""}

func save_session(session: RefCounted, slot: String) -> bool:
	error = ""
	if not valid_slot(slot):
		error = "Invalid save slot."
		return false
	var records = candidates(slot)
	var checkpoint := _writable_checkpoint(records)
	error = checkpoint.problem
	if not error.is_empty(): return false
	var active: Dictionary = checkpoint.active
	var revision = 1 if records.is_empty() else int(records[0].revision) + 1
	var suffix = "a" if active.is_empty() or active.copy == "b" else "b"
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
	if write_error != OK or verified.is_empty() or verified.get("revision") != str(revision) or not validate(verified).is_empty():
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
			if _incompatible(validation):
				return null
			continue
		return restore_snapshot(payload)
	error = "No complete checkpoint is available."
	return null

func restore_snapshot(payload: Dictionary) -> RefCounted:
	var session = Session.new(payload.manifest.seed, payload.state.calling)
	session.manifest = _normalise_manifest(payload.manifest)
	session.data = payload.state.duplicate(true)
	_migrate_quests(session)
	_migrate_health(session)
	_migrate_building_layout(session)
	if session.data.last_safe_space == "dungeon" and not session.data.has("fane_checkpoint"):
		session.data.fane_checkpoint = session.data.last_safe_position.duplicate()
	if not session.data.has("progression"):
		session.data.progression = Session.legacy_district_progression(session.data)
	else:
		_normalise_progression(session.data.progression)
	session.data.tick = int(session.data.tick)
	_normalise_encounter_records(session.data)
	if session.data.has("loot"): Loot.normalise(session.data.loot)
	for event in session.data.events: event.tick = int(event.tick)
	return session

func _migrate_quests(session: RefCounted) -> void:
	if not session.data.has("quest_tracking_version"):
		session.data.quest_tracking_version = Session.QUEST_TRACKING_VERSION
		session.data.quest_catalog_version = Session.QUEST_CATALOG_VERSION
		session.data.tracked_quest = "main/receipt"
		session.data.quest_unlocks = []
		session.data.quest_progress = {}
	# Old saves can have completed the optional story without an unlock record.
	if session.data.get("ferry_done", false) and not "side/ferry" in session.data.quest_unlocks:
		session.data.quest_unlocks.append("side/ferry")
	session._reconcile_completed_tracking()

func _migrate_health(session: RefCounted) -> void:
	if session.data.has("max_hearts"): return
	# Preserve the proportion of life remaining, rounding surviving players up
	# to the next quarter heart; zero stays zero. Do this exactly once on load.
	var legacy_max = 100 if session.data.calling == "Fighter" else 75
	var previous = int(session.data.hp)
	session.data.max_hearts = Session.STARTING_HEARTS
	session.data.hp = 0 if previous == 0 else ceili(float(previous * session.max_hp()) / legacy_max)

func _migrate_building_layout(session: RefCounted) -> void:
	# The old inn had a 12×14 m floor; the new inn is smaller. A checkpoint
	# within the old interior may now intersect a wall or lie outside the new
	# room. Move those old poses to the established safe approach once, without
	# changing the saved manifest, quest state or positions in other spaces.
	var version = int(session.data.get("building_layout_version", 0))
	if version == 0:
		var inn = Generator.position(session.manifest, "inn")
		var old_center = inn + Vector3(0, 0, -8)
		var safe = [inn.x, 0.15, inn.z + 6.0]
		if session.data.space == "surface" and _inside_old_inn(session.data.position, old_center):
			session.data.position = safe.duplicate()
		if session.data.last_safe_space == "surface" and _inside_old_inn(session.data.last_safe_position, old_center):
			session.data.last_safe_position = safe.duplicate()
		var old_cache: Dictionary = session.data.death_cache
		if not old_cache.is_empty() and old_cache.space == "surface" and _inside_old_inn(old_cache.position, old_center):
			old_cache.position = safe.duplicate()
	if version < 2:
		if session.data.space == "surface": session.data.position = _relocate_castle_pose(session.data.position)
		if session.data.last_safe_space == "surface": session.data.last_safe_position = _relocate_castle_pose(session.data.last_safe_position)
		var cache: Dictionary = session.data.death_cache
		if not cache.is_empty() and cache.space == "surface": cache.position = _relocate_castle_pose(cache.position)
	if version == 2:
		if session.data.space == "surface": session.data.position = _relocate_old_fort_pose(session.data.position)
		if session.data.last_safe_space == "surface": session.data.last_safe_position = _relocate_old_fort_pose(session.data.last_safe_position)
		var cache: Dictionary = session.data.death_cache
		if not cache.is_empty() and cache.space == "surface": cache.position = _relocate_old_fort_pose(cache.position)
	session.data.building_layout_version = 3

func _relocate_old_fort_pose(pose: Array) -> Array:
	# A new perimeter may intersect any pose near or inside the previous fort.
	# Relocate once, including the capsule margin around the old outer walls.
	var x = float(pose[0])
	var z = float(pose[2])
	if x >= 121.5 and x <= 178.5 and z >= 71.5 and z <= 128.5:
		return [150.0, 0.15, 135.0]
	return pose

func _relocate_castle_pose(pose: Array) -> Array:
	var x = float(pose[0])
	var z = float(pose[2])
	# Conservative fort envelope avoids placing a legacy actor inside new walls.
	if x >= 121.5 and x <= 178.5 and z >= 71.5 and z <= 128.5:
		return [150.0, 0.15, 140.0]
	for tower in [Vector2(-165, 20), Vector2(120, -5)]:
		if absf(x - tower.x) <= 2.1 and absf(z - tower.y) <= 2.1:
			return [tower.x, 0.15, tower.y + 6.0]
	return pose

func _inside_old_inn(pose: Array, center: Vector3) -> bool:
	return absf(float(pose[0]) - center.x) < 6.0 and absf(float(pose[2]) - center.z) < 7.0

func slots() -> Array[String]:
	var result: Array[String] = []
	if not DirAccess.dir_exists_absolute(directory): return result
	for name in DirAccess.get_directories_at(directory):
		if valid_slot(name) and not candidates(name).is_empty(): result.append(name)
	return result
