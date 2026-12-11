extends "res://src/save/store.gd"

const CampaignSession = preload("res://src/game/campaign_session.gd")
const CampaignRoute = preload("res://src/world/campaign_route.gd")
const CampaignSupplies = preload("res://src/world/campaign_supplies.gd")
const Festival = preload("res://src/game/festival_emergency.gd")
const CourtBreach = preload("res://src/game/court_breach.gd")
const Relief = preload("res://src/game/fort_relief.gd")
const Finale = preload("res://src/game/campaign_finale.gd")
const CampaignStory = preload("res://src/game/campaign_story.gd")
const ValleyActivities = preload("res://src/game/valley_activities.gd")
const SplitCrown = preload("res://src/game/split_crown.gd")
const SplitCrownTrial = preload("res://src/game/split_crown_trial.gd")
const AbandonedMine = preload("res://src/game/abandoned_mine.gd")
const DistrictStore = preload("res://src/save/store.gd")
const Encounters = preload("res://src/game/night_encounters.gd")
const CoastalPlan = preload("res://src/world/coastal_plan.gd")
const CampaignGenerator = preload("res://src/world/generator.gd")
const MapExploration = preload("res://src/game/map_exploration.gd")
const CHUNK_SIZE = CampaignSession.CHUNK_SIZE
# Global terrain samples use double precision. Local Vector2i chunk offsets
# stay small after rebasing; this limit retains sub-metre global precision.
const MAX_ORIGIN_CHUNK = SplitCrown.MAX_CHUNK
const MAX_CAMPAIGN_TICK = 1000000000
const MAX_CHECKPOINT_HEADER = 1024
const MAX_CHECKPOINT_BYTES = 16777216
const CHECKPOINT_HEADER_PREFIX = "{\"metadata\":"
const RECENT_VERIFIED_CHECKPOINTS := 8
const MAX_RETAINED_CHECKPOINT_BYTES := 256 * 1024
const MAX_CACHED_EXPLORATION_CHARS := 512 * 1024

class FrozenCheckpoint extends RefCounted:
	var payload: Dictionary

	func _init(value: Dictionary) -> void:
		payload = value

	func snapshot() -> Dictionary:
		return payload

var last_checkpoint: Dictionary = {}
var _last_published_usec := 0
var _checkpoint_kind := ""
var _verified_checkpoints := {}
var _verified_route := {}
var _checkpoint_exploration := {}

func _init(root: String = "user://campaign_saves") -> void:
	directory = root

func _campaign_pose(value: Variant) -> bool:
	if not value is Array or value.size() != 3: return false
	for coordinate in value:
		if not coordinate is int and not coordinate is float: return false
		if not is_finite(float(coordinate)): return false
	return absf(float(value[0])) <= 1000000.0 and value[1] >= -100.0 and value[1] <= 100.0 and absf(float(value[2])) <= 1000000.0

# Encounter IDs are stable global chunk coordinates, independent of the
# floating origin and of the order in which chunks are loaded.
func _enemy_id_valid(id: Variant, state: Dictionary) -> bool:
	if not id is String or id.length() > 128: return false
	if id in ["nessa/gate/0", "nessa/gate/1"]: return true
	if id.begins_with("mine/"): return AbandonedMine.valid_guard(state, id)
	if id.begins_with(SplitCrownTrial.GUARDIAN_PREFIX):
		var circles: Dictionary = state.get(SplitCrown.CIRCLES_FIELD, {})
		var circle: Dictionary = circles.get(id.trim_prefix(SplitCrownTrial.GUARDIAN_PREFIX), {})
		return circle.get("trial", {}).get("kind") == SplitCrownTrial.GUARDIAN
	var parts = id.split("/")
	if parts.size() != 4 or parts[0] != "enemy": return false
	for index in [1, 2]:
		var coordinate: String = parts[index]
		if not coordinate.is_valid_int(): return false
		var value = int(coordinate)
		if str(value) != coordinate or value < -MAX_ORIGIN_CHUNK or value > MAX_ORIGIN_CHUNK: return false
	return parts[3] == "0"

func _migrate_day_patrols(state: Dictionary) -> void:
	if state.has(Encounters.DAY_FIELD): return
	var day := Encounters.day_epoch(int(state.tick))
	var hp := {}
	# Carry legacy patrol wounds and defeats into the current cycle once.
	# Their original records still describe historical progression and quest kills.
	for legacy: Dictionary in [state.enemy_hp, state.kills]:
		for id: String in legacy:
			if hp.size() >= Encounters.MAX_RECORDS: break
			if not id.begins_with("enemy/"): continue
			var coordinates := id.split("/")
			var patrol := Encounters.day_enemy_id(day, int(coordinates[1]), int(coordinates[2]))
			hp[patrol] = int(state.enemy_hp.get(id, 0))
	if not hp.is_empty():
		state[Encounters.DAY_FIELD] = {"version": Encounters.VERSION, "epoch": day, "hp": hp}

func validate(payload: Dictionary) -> String:
	if payload.get("schema") != CampaignSession.SCHEMA: return "This save uses an unsupported schema."
	if payload.get("content") != "campaign-world": return "This world needs compatible content."
	if not _counter(payload.get("revision"), 1): return "Invalid revision."
	var manifest = payload.get("manifest")
	var state = payload.get("state")
	if not manifest is Dictionary or not state is Dictionary: return "Invalid saved world."
	if manifest.get("version") != CampaignSession.GENERATOR_VERSION: return "This world needs a different generator catalog."
	var geography = manifest.get("geography", "")
	if geography not in ["", CampaignSession.COASTAL_GEOGRAPHY, CampaignSession.PRIMARY_GEOGRAPHY]: return "This world needs a different generator catalog."
	if not manifest.get("seed") is String or manifest.seed.is_empty() or CampaignGenerator.canonical_seed(manifest.seed) != manifest.seed: return "Invalid saved seed."
	if state.get("calling") not in ["Fighter", "Mage"]: return "Invalid calling."
	var progression_error := _progression_problem(state)
	if not progression_error.is_empty(): return progression_error
	var in_split_crown: bool = state.get("campaign_space") == SplitCrown.ID
	var in_abandoned_mine: bool = state.get("campaign_space") == AbandonedMine.ID
	var pose_space := "dungeon" if in_split_crown or in_abandoned_mine else "surface"
	if state.get("space") != pose_space or state.get("last_safe_space") != pose_space: return "Invalid saved space."
	var circle_error := _validate_stone_circles(state, geography, in_split_crown)
	if not circle_error.is_empty(): return circle_error
	var mine_error := _validate_abandoned_mines(state, geography, in_abandoned_mine)
	if not mine_error.is_empty(): return mine_error
	if not _valid_death_gold(state, geography): return "Invalid fallen gold record."
	if not _campaign_pose(state.get("position")) or not _campaign_pose(state.get("last_safe_position")): return "Invalid saved position."
	if state.has("origin_chunk"):
		var origin = state.origin_chunk
		if not origin is Array or origin.size() != 2: return "Invalid world origin."
		for coordinate in origin:
			if not _integer(coordinate, -MAX_ORIGIN_CHUNK, MAX_ORIGIN_CHUNK): return "Invalid world origin."
	if geography == CampaignSession.COASTAL_GEOGRAPHY:
		var origin: Array = state.get("origin_chunk", [0, 0])
		for field in ["position", "last_safe_position"]:
			var x := float(state[field][0]) + int(origin[0]) * CHUNK_SIZE
			var z := float(state[field][2]) + int(origin[1]) * CHUNK_SIZE
			if not CoastalPlan.contains(x, z): return "Invalid coastal position."
	for field in ["yaw", "pitch"]:
		if not state.get(field) is int and not state.get(field) is float: return "Invalid orientation."
		if not is_finite(float(state[field])): return "Invalid orientation."
	for pair in [["tick", 0, MAX_CAMPAIGN_TICK], ["coin", 0, 100000000], ["max_hearts", 1, 20],
		["hp", 0, 80], ["stamina", 0, 100], ["magicka", 0, 100], ["selected_ability", 0, 1],
		["potions", 0, 1000000], ["armour", 0, 100], ["attack_serial", 0, 1000000000],
		["last_resource_spend", 0, 1000000000]]:
		if not _integer(state.get(pair[0]), pair[1], pair[2]): return "Invalid saved field: " + pair[0]
	var encounter_error := _encounter_problem(state)
	if not encounter_error.is_empty(): return encounter_error
	if state.hp > state.max_hearts * 4: return "Invalid health."
	if not state.get("lantern") is bool or not state.get("weapon_ready") is bool: return "Invalid saved flag."
	if state.get("weapon") != "starter": return "This world needs compatible content."
	if state.has("loot"):
		var loot_error := Loot.validate(state.loot)
		if not loot_error.is_empty(): return loot_error
	if geography == CampaignSession.PRIMARY_GEOGRAPHY:
		var problem := _validate_district(manifest, state)
		if not problem.is_empty(): return problem
		problem = _validate_road(manifest, state)
		if not problem.is_empty(): return problem
	if state.has("surface_refuge") and not _valid_surface_refuge(manifest, state):
		return "Invalid surface refuge."
	if state.has("opened_caches"):
		var caches = state.opened_caches
		if geography != CampaignSession.PRIMARY_GEOGRAPHY or not caches is Dictionary: return "Invalid supply chest record."
		for id in caches:
			if not CampaignSupplies.SITES.has(id) or not caches[id] is bool or not caches[id]: return "Invalid supply chest record."
	if state.has("valley") and (geography != CampaignSession.PRIMARY_GEOGRAPHY or not ValleyActivities.valid(state.valley)):
		return "Invalid valley activity record."
	if (state.has(ValleyActivities.BRACKEN_FIELD) and geography != CampaignSession.PRIMARY_GEOGRAPHY) \
			or not ValleyActivities.valid_bracken(state):
		return "Invalid Bracken beacon record."
	if (state.has(ValleyActivities.MINE_LEAD_FIELD) and geography != CampaignSession.PRIMARY_GEOGRAPHY) \
			or not ValleyActivities.valid_mine_lead(state):
		return "Invalid Alderbrook mine lead."
	var has_enemy_hp = state.has("enemy_hp")
	var has_kills = state.has("kills")
	if has_enemy_hp != has_kills: return "Incomplete enemy records."
	if has_enemy_hp:
		if not state.enemy_hp is Dictionary or not state.kills is Dictionary: return "Invalid enemy records."
		for id in state.enemy_hp:
			if not _enemy_id_valid(id, state) or not _integer(state.enemy_hp[id], 0, Encounters.MAX_ENEMY_HP): return "Invalid enemy health."
			if (int(state.enemy_hp[id]) == 0) != state.kills.has(id): return "Inconsistent enemy outcome."
		for id in state.kills:
			if not _enemy_id_valid(id, state) or not state.kills[id] is bool or state.kills[id] != true: return "Invalid enemy outcome."
			if state.enemy_hp.has(id) and int(state.enemy_hp[id]) != 0: return "Inconsistent enemy outcome."
	return ""

func _valid_surface_refuge(manifest: Dictionary, state: Dictionary) -> bool:
	if not state.surface_refuge is String: return false
	var district: Dictionary = state.district.manifest if manifest.get("geography") == CampaignSession.PRIMARY_GEOGRAPHY else {}
	var camps := CampaignSession.refuges_for_world(manifest, district)
	return not CampaignSession.RespawnRefuges.find(camps, state.surface_refuge).is_empty()

func _valid_death_gold(state: Dictionary, geography: String) -> bool:
	var cache: Variant = state.get("death_cache", {})
	if not cache is Dictionary: return false
	if cache.is_empty(): return true
	if not _integer(cache.get("coin"), 1, Loot.MAX_GOLD): return false
	var space: Variant = cache.get("space")
	if not space is String: return false
	var pose: Variant = cache.get("position")
	if space == "surface":
		var origin: Variant = cache.get("origin_chunk")
		if not origin is Array or origin.size() != 2 or not _pose(pose): return false
		for coordinate in origin:
			if not _integer(coordinate, -MAX_ORIGIN_CHUNK, MAX_ORIGIN_CHUNK): return false
		if geography == CampaignSession.COASTAL_GEOGRAPHY:
			return CoastalPlan.contains(float(pose[0]) + int(origin[0]) * CHUNK_SIZE,
				float(pose[2]) + int(origin[1]) * CHUNK_SIZE)
		return true
	if geography != CampaignSession.PRIMARY_GEOGRAPHY or cache.has("origin_chunk"): return false
	if space in ["dungeon", "hush"]: return _pose(pose)
	return _campaign_pose(pose) and (state.get(SplitCrown.CIRCLES_FIELD, {}).has(space)
		or state.get(AbandonedMine.MINES_FIELD, {}).has(space))

func _validate_stone_circles(state: Dictionary, geography: String, indoors: bool) -> String:
	var legacy := state.has(SplitCrown.ID)
	var has_circles := state.has(SplitCrown.CIRCLES_FIELD)
	var has_active := state.has(SplitCrown.ACTIVE_FIELD)
	if not legacy and not has_circles and not has_active and not indoors: return ""
	if geography != CampaignSession.PRIMARY_GEOGRAPHY or (legacy and (has_circles or has_active)):
		return "Invalid stone-circle dungeon record."
	var circles: Variant = {SplitCrown.ID: state[SplitCrown.ID]} if legacy else state.get(SplitCrown.CIRCLES_FIELD, {})
	if not circles is Dictionary: return "Invalid stone-circle dungeon record."
	for id in circles:
		var circle: Variant = circles[id]
		if circle is Dictionary and _integer(circle.get("version"), SplitCrown.VERSION + 1, 1000000):
			return "This world needs a different generator catalog for its stone-circle dungeon."
		var valid := SplitCrown.valid_legacy(circle) if legacy else id is String and SplitCrown.valid(circle, id)
		if not valid: return "Invalid stone-circle dungeon record."
		if circle.has("trial"):
			var trial: Variant = circle.trial
			if trial is Dictionary and _integer(trial.get("version"), SplitCrownTrial.VERSION + 1, 1000000):
				return "This world needs a different generator catalog for its stone-circle trial."
			if legacy or not SplitCrownTrial.valid(trial, circle.layout_seed):
				return "Invalid stone-circle trial."
			var defeated := SplitCrownTrial.guardian_defeated(state, id)
			if circle.shortcut_open and not SplitCrownTrial.cleared(trial, defeated):
				return "The stone-circle trial is incomplete."
	if indoors:
		var active: Variant = SplitCrown.ID if legacy else state.get(SplitCrown.ACTIVE_FIELD)
		if not active is String or not circles.has(active): return "Invalid active stone-circle dungeon."
		if not state.has("origin_chunk"): return "Missing stone-circle surface origin."
	elif has_active:
		return "Unexpected active stone-circle dungeon."
	return ""


func _validate_abandoned_mines(state: Dictionary, geography: String, indoors: bool) -> String:
	var has_active := state.has(AbandonedMine.ACTIVE_FIELD)
	if not state.has(AbandonedMine.MINES_FIELD) and not has_active and not indoors: return ""
	if geography != CampaignSession.PRIMARY_GEOGRAPHY: return "Invalid abandoned mine record."
	var mines: Variant = state.get(AbandonedMine.MINES_FIELD, {})
	if not mines is Dictionary: return "Invalid abandoned mine record."
	for id in mines:
		var mine: Variant = mines[id]
		if mine is Dictionary and _integer(mine.get("version"), AbandonedMine.VERSION + 1, 1000000):
			return "This world needs a different generator catalog for its abandoned mine."
		if not AbandonedMine.valid(mine, id): return "Invalid abandoned mine record."
	if indoors:
		var active: Variant = state.get(AbandonedMine.ACTIVE_FIELD)
		if not active is String or not mines.has(active): return "Invalid active abandoned mine."
		if not state.has("origin_chunk"): return "Missing mine surface origin."
	elif has_active:
		return "Unexpected active abandoned mine."
	return ""


func _validate_road(manifest: Dictionary, state: Dictionary) -> String:
	var record: Variant = state.get("road_story", {})
	var dawn := CampaignStory.is_dawn_quest(state.district.state)
	if not CampaignStory.valid(record, dawn): return "Invalid King’s Road progress."
	var thornrest: Variant = state.get("thornrest_work", {})
	if not CampaignStory.valid_thornrest(thornrest, record) \
			or (not thornrest.is_empty() and not CampaignStory.is_dawn_quest(state.district.state)):
		return "Invalid Thornrest relief record."
	if (not record.is_empty() or not thornrest.is_empty()) and not CampaignStory.ready(state.district.state):
		return "The Mere’s End expedition is incomplete."
	var breach: Variant = state.get("court_breach", {})
	if breach is Dictionary and _integer(breach.get("version"), CourtBreach.VERSION + 1, 1000000):
		return "This world needs a different generator catalog for the Pale Court."
	if not CourtBreach.valid(breach, record, int(state.tick)):
		return "Invalid Pale Court breach."
	if breach.has("service") and (not CampaignStory.has_court_lead(record) or not dawn):
		return "The Court service walk requires a lead from the east."
	if state.has("road_pin") and (not dawn or state.road_pin not in ["nessa_fort", "thornrest", "pale_court"]):
		return "Invalid eastern destination."
	if state.has("relay_release") and (state.relay_release not in ["primed", "ready"]
			or not CampaignStory.is_dawn_quest(state.district.state) or not CourtBreach.finished(breach)
			or (record.has("last_relay") and state.relay_release != "ready")):
		return "Invalid Dawnfire release stage."
	var relief: Variant = state.get("fort_relief", {})
	if not Relief.valid(relief): return "Invalid fort relief record."
	if not relief.is_empty() and not CampaignStory.ready(state.district.state): return "The fort relief requires the Hush expedition."
	if dawn and not relief.is_empty() and not record.has("nessa_fort") and (record.has("pale_court") \
			or (not thornrest.is_empty() and not record.has("thornrest"))):
		return "Unfinished relief at Nessa’s fort."
	var finale: Variant = state.get("finale", {})
	if finale is Dictionary and _integer(finale.get("version"), Finale.VERSION + 1, 1000000):
		return "This world needs a different generator catalog for the finale."
	if not Finale.valid(finale, record, state.district.state, Relief.effects(relief).support):
		return "Invalid final relay preparation or ending."
	if CampaignStory.sealed(record) and state.district.state.space == "hush":
		return "A sealed Hollow Road cannot have an active Hush crossing."
	if not manifest.has("route"): return ""
	if not _verified_route.is_empty() and manifest.route is Dictionary and manifest.route == _verified_route.route \
			and state.district.manifest == _verified_route.district:
		return ""
	var route = _normalise_manifest(manifest.route)
	if not route is Dictionary or not _integer(route.get("version"), 1, 1000000): return "Invalid saved road manifest."
	if route.version not in [CampaignRoute.LEGACY_VERSION, CampaignRoute.VERSION]:
		return "This world needs a different generator catalog for the campaign roads."
	if route != CampaignRoute.make(state.district.manifest, route.version == CampaignRoute.VERSION):
		return "The saved campaign roads do not match the district."
	_verified_route = {"route": manifest.route.duplicate(true), "district": state.district.manifest.duplicate(true)}
	return ""

func _validate_district(manifest: Dictionary, state: Dictionary) -> String:
	if state.get("campaign_space") not in ["district", "overland", SplitCrown.ID, AbandonedMine.ID]:
		return "Invalid campaign space."
	if not state.get("district") is Dictionary: return "Missing district checkpoint."
	var district: Dictionary = state.district.duplicate(false)
	district.revision = "1"
	var problem: String = DistrictStore.new().validate_district(district, true)
	if not problem.is_empty(): return "District checkpoint: " + problem
	if district.state.has("festival"):
		var festival: Variant = district.state.festival
		if not Festival.valid(festival, district.state.authority): return "Invalid market festival record."
		if not festival.is_empty() and not Festival.ready(district.state): return "The market crisis is not available yet."
		var hush: Dictionary = district.state.get("hush", {})
		if hush.get("capability") == "hush" and not Festival.finished(festival):
			return "The lantern upgrade requires the market lead."
	if district.manifest.seed != manifest.seed or district.state.calling != state.calling: return "District belongs to a different journey."
	if int(district.state.tick) > int(state.tick): return "District checkpoint is ahead of the campaign clock."
	if state.has("progression") != district.state.has("progression"):
		return "Incomplete traveller progression."
	if state.campaign_space == "district":
		if state.get("progression") != district.state.get("progression"): return "Traveller progression is out of sync."
		for field in CampaignSession.TRAVELLER_FIELDS:
			if field == "last_resource_spend" and not district.state.has(field): continue
			if field == "loot":
				var defaults := Loot.new_record()
				if _normalise_manifest(district.state.get(field, defaults)) != _normalise_manifest(state.get(field, defaults)):
					return "Inconsistent traveller field: " + field
				continue
			if field == "tick":
				if int(district.state.tick) != int(state.tick): return "District clock is out of sync."
			elif district.state.get(field) != state[field]: return "Inconsistent traveller field: " + field
	else:
		if district.state.space != "surface": return "The overland road leaves from the district surface."
	return ""

func restore_district(session: RefCounted) -> RefCounted:
	var district: RefCounted = DistrictStore.new().restore_snapshot(session.data.district)
	district.enable_hush()
	return district

func save_checkpoint(session: RefCounted, slot: String, kind: String = "auto") -> bool:
	if kind not in ["auto", "manual"]:
		error = "Invalid checkpoint type."
		return false
	# Keep the save_session entry point for callers that customise writes.
	_checkpoint_kind = kind
	var saved := save_session(session, slot)
	_checkpoint_kind = ""
	return saved

func write_frozen_checkpoint(snapshot: Dictionary, slot: String) -> Dictionary:
	var started := Time.get_ticks_usec()
	var saved := save_checkpoint(FrozenCheckpoint.new(snapshot), slot)
	var finished := Time.get_ticks_usec()
	return {"saved": saved, "error": error, "started_usec": started, "finished_usec": finished,
		"published_usec": _last_published_usec if saved else 0,
		"write_ms": (finished - started) / 1000.0, "checkpoint": last_checkpoint.duplicate() if saved else {}}

func save_session(session: RefCounted, slot: String) -> bool:
	error = ""
	if not valid_slot(slot):
		error = "Invalid save slot."
		return false
	var history := _history_ids(slot)
	if _checkpoint_kind.is_empty() and history.is_empty():
		return super.save_session(session, slot)
	var revision := _history_revision(history[0]) if not history.is_empty() else 0
	for record in _recent_candidates(slot, history, true):
		var problem := _candidate_problem(record)
		if _incompatible(problem):
			error = problem
			return false
		revision = maxi(revision, record.revision)
	if revision == 9223372036854775807:
		error = "The checkpoint revision limit has been reached."
		return false
	revision += 1
	var payload: Dictionary = session.snapshot()
	var kind := "auto" if _checkpoint_kind.is_empty() else _checkpoint_kind
	var timestamp := Time.get_unix_time_from_system()
	payload.revision = str(revision)
	payload.checkpoint = {"kind": kind, "timestamp": timestamp}
	error = validate(payload)
	if not error.is_empty(): return false

	var folder := directory.path_join(slot)
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		error = "Cannot create the save directory."
		return false
	var id := "checkpoint_%019d_%s" % [revision, Crypto.new().generate_random_bytes(8).hex_encode()]
	var target := folder.path_join(id + ".json")
	var temporary := folder.path_join(id + ".tmp")
	var metadata := _checkpoint_metadata(payload, kind, timestamp)
	var parts := _encode_checkpoint(payload)
	if parts.is_empty():
		error = "Checkpoint verification failed. Previous saves remain available."
		return false
	var encoded: String = parts.encoded
	var envelope := JSON.stringify({"payload": encoded, "sha256": encoded.sha256_text()})
	# Keep the envelope valid JSON and its metadata independently readable.
	var checkpoint := (CHECKPOINT_HEADER_PREFIX + JSON.stringify(metadata) + ",\n" + envelope.substr(1)).to_utf8_buffer()
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		error = "Cannot write the checkpoint."
		return false
	file.store_buffer(checkpoint)
	file.flush()
	var write_error := file.get_error()
	file.close()
	var verified := _verify_staged_checkpoint(temporary, checkpoint, parts)
	if write_error != OK or verified.is_empty() or verified.revision != payload.revision or not validate(verified).is_empty():
		DirAccess.remove_absolute(temporary)
		error = "Checkpoint verification failed. Previous saves remain available."
		return false
	# Publish the verified file in one rename. Existing snapshots are immutable.
	if DirAccess.rename_absolute(temporary, target) != OK:
		DirAccess.remove_absolute(temporary)
		error = "Cannot publish the checkpoint."
		return false
	_last_published_usec = Time.get_ticks_usec()
	last_checkpoint = _checkpoint_entry(metadata, slot, id, revision)
	var known := {"size": checkpoint.size(),
		"record": {"copy": id, "revision": revision, "problem": "", "timestamp": verified.checkpoint.timestamp}}
	if checkpoint.size() <= MAX_RETAINED_CHECKPOINT_BYTES:
		known.bytes = checkpoint
	else:
		known.digest = _checkpoint_digest(checkpoint)
	_verified_checkpoints[target] = known
	if _verified_checkpoints.size() > RECENT_VERIFIED_CHECKPOINTS:
		_verified_checkpoints.erase(_verified_checkpoints.keys()[0])
	return true

func _encode_checkpoint(payload: Dictionary) -> Dictionary:
	var exploration: Variant = payload.state.get(MapExploration.FIELD)
	if not exploration is Dictionary or exploration.is_empty():
		var encoded := JSON.stringify(payload, "", false)
		return {"encoded": encoded, "core": encoded}
	# The save snapshot is detached from the live map. Only reuse fog JSON
	# when the new nested dictionary still equals that snapshot exactly.
	if _checkpoint_exploration.is_empty() or _checkpoint_exploration.source != exploration:
		var encoded := JSON.stringify(exploration, "", false)
		# JSON preserves string keys and boolean leaves without numeric or
		# object coercion. Other legacy fields still use a full JSON round trip.
		var decoded: Variant = exploration if _string_boolean_exploration(exploration) else _parse_json(encoded)
		if not decoded is Dictionary: return {}
		_checkpoint_exploration = {"source": exploration, "encoded": encoded, "decoded": decoded}
	var fog := _checkpoint_exploration
	if fog.encoded.length() > MAX_CACHED_EXPLORATION_CHARS: _checkpoint_exploration = {}
	var fields := payload.duplicate()
	var state: Dictionary = fields.state.duplicate()
	fields.erase("state")
	state.erase(MapExploration.FIELD)
	# Compose the same JSON object from two independent JSON fragments.
	var prefix := JSON.stringify(fields, "", false).trim_suffix("}") + ',"state":' \
		+ JSON.stringify(state, "", false).trim_suffix("}")
	return {"encoded": prefix + ',"' + MapExploration.FIELD + '":' + fog.encoded + "}}",
		"core": prefix + "}}", "exploration": fog.decoded}


func _string_boolean_exploration(exploration: Dictionary) -> bool:
	for area in exploration:
		if not area is String or not exploration[area] is Dictionary: return false
		if not MapExploration.string_boolean_cells(exploration[area]): return false
	return true


func _verify_staged_checkpoint(path: String, expected: PackedByteArray, parts: Dictionary) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	var header := _read_checkpoint_header(file)
	if header.is_empty() or file.get_length() != expected.size(): return {}
	file.seek(0)
	# Verify the staged bytes exactly. The regular reader still checks the
	# envelope checksum and the entire JSON payload for any published file.
	if file.get_buffer(expected.size()) != expected: return {}
	var payload: Variant = _parse_json(parts.core)
	if not payload is Dictionary or not payload.get("state") is Dictionary: return {}
	if parts.has("exploration"): payload.state[MapExploration.FIELD] = parts.exploration
	return _match_checkpoint_header(payload, header)

func _history_revision(id: String) -> int:
	if not valid_slot(id): return 0
	var parts := id.split("_")
	if parts.size() != 3 or parts[0] != "checkpoint" or parts[2].length() != 16: return 0
	if not parts[1].is_valid_int(): return 0
	var revision := int(parts[1])
	return revision if revision > 0 and ("%019d" % revision) == parts[1] else 0

func _history_ids(slot: String) -> Array[String]:
	var ids: Array[String] = []
	if not valid_slot(slot): return ids
	var folder := directory.path_join(slot)
	if not DirAccess.dir_exists_absolute(folder): return ids
	for file in DirAccess.get_files_at(folder):
		var id := file.get_basename()
		if file.get_extension() == "json" and _history_revision(id) > 0:
			ids.append(id)
	ids.sort()
	ids.reverse()
	return ids

func _checkpoint_metadata(payload: Dictionary, kind: String, timestamp: float) -> Dictionary:
	var manifest: Variant = payload.get("manifest")
	var state: Variant = payload.get("state")
	if not manifest is Dictionary or not state is Dictionary: return {}
	return {"kind": kind, "timestamp": timestamp, "seed": manifest.get("seed"),
		"geography": manifest.get("geography", ""), "calling": state.get("calling"),
		"tick": state.get("tick")}

func _checkpoint_entry(metadata: Dictionary, slot: String, id: String, revision: int) -> Dictionary:
	var entry := metadata.duplicate()
	entry.merge({"slot": slot, "id": id, "revision": revision})
	return entry

func _read_checkpoint_header(file: FileAccess) -> Dictionary:
	if file == null or file.get_length() > MAX_CHECKPOINT_BYTES: return {}
	var prefix := file.get_buffer(MAX_CHECKPOINT_HEADER)
	var newline := prefix.find(10)
	if newline < 0: return {}
	var line := prefix.slice(0, newline).get_string_from_utf8()
	if not line.begins_with(CHECKPOINT_HEADER_PREFIX) or not line.ends_with(","): return {}
	var header: Variant = _parse_json(line.trim_prefix(CHECKPOINT_HEADER_PREFIX).trim_suffix(","))
	if not header is Dictionary or header.get("kind") not in ["auto", "manual"]: return {}
	if not header.get("seed") is String or not header.get("calling") is String or not header.get("geography") is String: return {}
	if not header.get("timestamp") is float or not is_finite(header.timestamp) or header.timestamp < 0.0: return {}
	if not _integer(header.get("tick"), 0, MAX_CAMPAIGN_TICK): return {}
	return header

func _read_history(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	var header := _read_checkpoint_header(file)
	if header.is_empty(): return {}
	file.seek(0)
	return _match_checkpoint_header(_decode_envelope(file.get_as_text()), header)

func _match_checkpoint_header(payload: Dictionary, header: Dictionary) -> Dictionary:
	var saved: Variant = payload.get("checkpoint")
	if not saved is Dictionary or saved.get("kind") != header.kind or saved.get("timestamp") != header.timestamp: return {}
	if _checkpoint_metadata(payload, header.kind, header.timestamp) != header: return {}
	return payload

func candidates(slot: String) -> Array[Dictionary]:
	return _recent_candidates(slot, _history_ids(slot))

func _checkpoint_digest(bytes: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish()

func _verified_write_record(path: String) -> Dictionary:
	var cached: Dictionary = _verified_checkpoints.get(path, {})
	if cached.is_empty(): return {}
	# Immutable checkpoint names let a matching file reuse compatibility checks.
	# Reading the bytes catches changes even when size and mtime are unchanged.
	var file := FileAccess.open(path, FileAccess.READ)
	if file != null and file.get_length() == cached.size:
		var bytes := file.get_buffer(cached.size)
		var matches: bool = bytes == cached.bytes if cached.has("bytes") else _checkpoint_digest(bytes) == cached.digest
		if bytes.size() == cached.size and matches:
			return cached.record
	_verified_checkpoints.erase(path)
	return {}

func _recent_candidates(slot: String, history: Array[String], for_write := false) -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	var folder := directory.path_join(slot)
	for id in history:
		var revision := _history_revision(id)
		if records.size() >= 2 and revision < records.back().revision: break
		var path := folder.path_join(id + ".json")
		if for_write:
			var cached := _verified_write_record(path)
			if not cached.is_empty():
				records.append(cached)
				continue
		var payload := _read_history(path)
		if payload.get("revision") != str(revision): continue
		var problem := validate(payload)
		if not problem.is_empty() and not _incompatible(problem): continue
		records.append({"copy": id, "payload": payload, "revision": revision, "problem": problem,
			"timestamp": payload.checkpoint.timestamp})
	records.append_array(super.candidates(slot))
	records.sort_custom(func(a, b):
		if a.revision != b.revision: return a.revision > b.revision
		var a_time: float = a.get("timestamp", 0.0)
		var b_time: float = b.get("timestamp", 0.0)
		if a_time != b_time: return a_time > b_time
		return a.copy < b.copy)
	return records

func _candidate_problem(record: Dictionary) -> String:
	return record.problem if record.has("problem") else validate(record.payload)

func list_checkpoints() -> Array[Dictionary]:
	return checkpoint_library().entries


func checkpoint_library() -> Dictionary:
	var entries: Array[Dictionary] = []
	var unavailable: Array[String] = []
	var library := {"entries": entries, "unavailable": unavailable}
	if not DirAccess.dir_exists_absolute(directory): return library
	for slot in DirAccess.get_directories_at(directory):
		if not valid_slot(slot): continue
		var folder := directory.path_join(slot)
		var history := _history_ids(slot)
		var prior_size := entries.size()
		for id in history:
			var path := folder.path_join(id + ".json")
			var metadata := _read_checkpoint_header(FileAccess.open(path, FileAccess.READ))
			if not metadata.is_empty():
				entries.append(_checkpoint_entry(metadata, slot, id, _history_revision(id)))
		for record in super.candidates(slot):
			var timestamp := FileAccess.get_modified_time(folder.path_join(record.copy + ".json"))
			var metadata := _checkpoint_metadata(record.payload, "legacy", timestamp)
			if not metadata.is_empty():
				entries.append(_checkpoint_entry(metadata, slot, record.copy, record.revision))
		if prior_size == entries.size() and (not history.is_empty()
				or FileAccess.file_exists(folder.path_join("a.json")) or FileAccess.file_exists(folder.path_join("b.json"))):
			unavailable.append(slot)
	entries.sort_custom(func(a, b):
		if a.timestamp != b.timestamp: return a.timestamp > b.timestamp
		if a.slot != b.slot: return a.slot < b.slot
		if a.revision != b.revision: return a.revision > b.revision
		return a.id < b.id)
	unavailable.sort()
	return library


func load_checkpoint(slot: String, id: String) -> RefCounted:
	error = "No complete checkpoint is available."
	if not valid_slot(slot): return null
	var revision := _history_revision(id)
	if revision == 0 and id not in ["a", "b"]: return null
	var path := directory.path_join(slot).path_join(id + ".json")
	var payload := _read_history(path) if revision > 0 else _read(path)
	if payload.is_empty() or (revision > 0 and payload.get("revision") != str(revision)): return null
	error = validate(payload)
	if not error.is_empty(): return null
	return restore_snapshot(payload)

func _incompatible(problem: String) -> bool:
	return problem.contains("unsupported schema") or problem.contains("compatible content") or problem.contains("different generator")

func load_session(slot: String) -> RefCounted:
	var record := _loadable_checkpoint(candidates(slot))
	return null if record.is_empty() else restore_snapshot(record.payload)

func _loadable_checkpoint(records: Array[Dictionary]) -> Dictionary:
	error = ""
	for record in records:
		var problem := _candidate_problem(record)
		if not problem.is_empty():
			if _incompatible(problem):
				error = problem
				return {}
			continue
		return record
	error = "No complete checkpoint is available."
	return {}

func load_latest_journey() -> Dictionary:
	var tried := {}
	error = "No complete checkpoint is available."
	var library := checkpoint_library()
	for entry: Dictionary in library.entries:
		var slot: String = entry.slot
		if tried.has(slot): continue
		tried[slot] = true
		var history := _history_ids(slot)
		var record := _loadable_checkpoint(_recent_candidates(slot, history))
		if not record.is_empty():
			var recovered := ""
			var latest_revision: int = entry.revision
			if not history.is_empty(): latest_revision = maxi(latest_revision, _history_revision(history[0]))
			if tried.size() > 1: recovered = "journey"
			elif record.revision < latest_revision or (record.copy != entry.id and record.revision == entry.revision):
				recovered = "checkpoint"
			return {"session": restore_snapshot(record.payload), "slot": slot, "recovered": recovered,
				"unavailable": not library.unavailable.is_empty()}
		if _incompatible(error): break
	return {}

func restore_snapshot(payload: Dictionary) -> RefCounted:
	var session = CampaignSession.new(payload.manifest.seed, payload.state.calling, payload.manifest.get("geography", ""))
	session.data = payload.state.duplicate(true)
	if not session.data.has("surface_refuge"):
		session.data.surface_refuge = CampaignSession.default_surface_refuge(payload.manifest.get("geography", ""))
	if session.data.has("loot"): Loot.normalise(session.data.loot)
	else: session.data.loot = Loot.new_record()
	session.manifest = _normalise_manifest(payload.manifest)
	if session.is_primary() and session.manifest.get("route", {}).get("version") != CampaignRoute.VERSION:
		session.manifest.route = CampaignRoute.make(session.data.district.manifest, true)
	# Checkpoints created before encounter state was introduced are valid.
	if not session.data.has("enemy_hp"):
		session.data.enemy_hp = {}
		session.data.kills = {}
	if not session.data.has("origin_chunk"):
		# Earlier campaign checkpoints used absolute positions. Convert
		# both poses into the same local frame without changing the world.
		var old_position: Array = session.data.position
		var chunk_x = floori(float(old_position[0]) / CHUNK_SIZE)
		var chunk_z = floori(float(old_position[2]) / CHUNK_SIZE)
		session.data.origin_chunk = [chunk_x, chunk_z]
		for field in ["position", "last_safe_position"]:
			var pose: Array = session.data[field]
			pose[0] = float(pose[0]) - chunk_x * CHUNK_SIZE
			pose[2] = float(pose[2]) - chunk_z * CHUNK_SIZE
	else:
		session.data.origin_chunk = [int(session.data.origin_chunk[0]), int(session.data.origin_chunk[1])]
	_restore_stone_circles(session.data)
	for mine: Dictionary in session.data.get(AbandonedMine.MINES_FIELD, {}).values():
		mine.version = int(mine.version)
		mine.chunk = [int(mine.chunk[0]), int(mine.chunk[1])]
	if not session.data.has("progression"):
		var progress: Dictionary = CampaignSession.DistrictSession.Progression.new_record(session.data.calling)
		if session.is_primary():
			var district := restore_district(session)
			progress = district.data.progression.duplicate(true)
			session.data.district = district.snapshot()
		CampaignSession.legacy_overland_progression(session.manifest, session.data, progress)
		session.data.progression = progress
		if session.data.get("campaign_space") == "district":
			session.data.district.state.progression = progress.duplicate(true)
	else:
		_normalise_progression(session.data.progression)
		if session.is_primary(): _normalise_progression(session.data.district.state.progression)
	_normalise_encounter_records(session.data)
	if session.is_primary():
		_normalise_encounter_records(session.data.district.state)
		if session.data.district.state.has("loot"): Loot.normalise(session.data.district.state.loot)
		_migrate_day_patrols(session.data)
	for key in ["tick", "coin", "hp", "max_hearts", "stamina", "magicka", "selected_ability", "potions", "armour", "attack_serial", "last_resource_spend"]:
		session.data[key] = int(session.data[key])
	if session.is_primary() and session.data.campaign_space == "district" and session.data.district.state.space == "surface":
		# Older checkpoints wrote the live pose in the district frame and left the
		# campaign pose at the road sign. Retain their geography and translate once.
		var district := restore_district(session)
		session.place_surface_from_district(district)
	_restore_death_gold(session)
	return session


func _restore_death_gold(session: RefCounted) -> void:
	if not session.data.has("death_cache"):
		session.data.death_cache = {}
		if session.is_primary() and not session.data.district.state.death_cache.is_empty():
			session.migrate_district_death_gold(restore_district(session))
	if not session.data.death_cache.is_empty():
		session.data.death_cache.coin = int(session.data.death_cache.coin)
		if session.data.death_cache.has("origin_chunk"):
			var origin: Array = session.data.death_cache.origin_chunk
			session.data.death_cache.origin_chunk = [int(origin[0]), int(origin[1])]
	if session.is_primary(): session.data.district.state.death_cache = {}


func _restore_stone_circles(state: Dictionary) -> void:
	if state.has(SplitCrown.ID):
		var old: Dictionary = state[SplitCrown.ID]
		var chunk_x := floori(float(old.position[0]) / CHUNK_SIZE)
		var chunk_z := floori(float(old.position[1]) / CHUNK_SIZE)
		var offset_x := chunk_x * CHUNK_SIZE
		var offset_z := chunk_z * CHUNK_SIZE
		old.chunk = [chunk_x, chunk_z]
		for field in ["position", "trail"]:
			old[field] = [float(old[field][0]) - offset_x, float(old[field][1]) - offset_z]
		var landing: Array = old.return_position
		old.return_position = [float(landing[0]) - offset_x, landing[1], float(landing[2]) - offset_z]
		state[SplitCrown.CIRCLES_FIELD] = {SplitCrown.ID: old}
		state.erase(SplitCrown.ID)
		if state.get("campaign_space") == SplitCrown.ID: state[SplitCrown.ACTIVE_FIELD] = SplitCrown.ID
	for circle: Dictionary in state.get(SplitCrown.CIRCLES_FIELD, {}).values():
		circle.version = int(circle.version)
		circle.chunk = [int(circle.chunk[0]), int(circle.chunk[1])]
		# The old practice gate is gone. Keep the field for the original save format.
		circle.practice_open = true
		if circle.has("trial"):
			circle.trial.version = int(circle.trial.version)
			if circle.trial.version == 1:
				circle.trial.seal_progress = int(circle.trial.seal_progress)
