extends "res://src/save/store.gd"

const CampaignSession = preload("res://src/game/campaign_session.gd")
const CampaignRoute = preload("res://src/world/campaign_route.gd")
const CampaignSupplies = preload("res://src/world/campaign_supplies.gd")
const Festival = preload("res://src/game/festival_emergency.gd")
const CourtBreach = preload("res://src/game/court_breach.gd")
const Relief = preload("res://src/game/fort_relief.gd")
const Finale = preload("res://src/game/campaign_finale.gd")
const CampaignStory = preload("res://src/game/campaign_story.gd")
const DistrictStore = preload("res://src/save/store.gd")
const CoastalPlan = preload("res://src/world/coastal_plan.gd")
const CampaignGenerator = preload("res://src/world/generator.gd")
const CHUNK_SIZE = 128.0
# Global terrain samples use double precision. Local Vector2i chunk offsets
# stay small after rebasing; this limit retains sub-metre global precision.
const MAX_ORIGIN_CHUNK = 1099511627776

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
func _enemy_id_valid(id: Variant) -> bool:
	if not id is String or id.length() > 128: return false
	if id in ["nessa/gate/0", "nessa/gate/1"]: return true
	var parts = id.split("/")
	if parts.size() != 4 or parts[0] != "enemy": return false
	for index in [1, 2]:
		var coordinate: String = parts[index]
		if not coordinate.is_valid_int(): return false
		var value = int(coordinate)
		if str(value) != coordinate or value < -MAX_ORIGIN_CHUNK or value > MAX_ORIGIN_CHUNK: return false
	return parts[3] == "0"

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
	if state.get("space") != "surface" or state.get("last_safe_space") != "surface": return "Invalid saved space."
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
	for pair in [["tick", 0, 1000000000], ["coin", 0, 100000000], ["max_hearts", 1, 20],
		["hp", 0, 80], ["stamina", 0, 100], ["magicka", 0, 100], ["selected_ability", 0, 1],
		["potions", 0, 1000000], ["armour", 0, 100], ["attack_serial", 0, 1000000000],
		["last_resource_spend", 0, 1000000000]]:
		if not _integer(state.get(pair[0]), pair[1], pair[2]): return "Invalid saved field: " + pair[0]
	var night_error := _night_encounter_problem(state)
	if not night_error.is_empty(): return night_error
	if state.hp > state.max_hearts * 4: return "Invalid health."
	if not state.get("lantern") is bool or not state.get("weapon_ready") is bool: return "Invalid saved flag."
	if state.get("weapon") != "starter": return "This world needs compatible content."
	if geography == CampaignSession.PRIMARY_GEOGRAPHY:
		var problem := _validate_district(manifest, state)
		if not problem.is_empty(): return problem
		problem = _validate_road(manifest, state)
		if not problem.is_empty(): return problem
	if state.has("opened_caches"):
		var caches = state.opened_caches
		if geography != CampaignSession.PRIMARY_GEOGRAPHY or not caches is Dictionary: return "Invalid supply chest record."
		for id in caches:
			if not CampaignSupplies.SITES.has(id) or not caches[id] is bool or not caches[id]: return "Invalid supply chest record."
	var has_enemy_hp = state.has("enemy_hp")
	var has_kills = state.has("kills")
	if has_enemy_hp != has_kills: return "Incomplete enemy records."
	if has_enemy_hp:
		if not state.enemy_hp is Dictionary or not state.kills is Dictionary: return "Invalid enemy records."
		for id in state.enemy_hp:
			if not _enemy_id_valid(id) or not _integer(state.enemy_hp[id], 0, 85): return "Invalid enemy health."
			if (int(state.enemy_hp[id]) == 0) != state.kills.has(id): return "Inconsistent enemy outcome."
		for id in state.kills:
			if not _enemy_id_valid(id) or not state.kills[id] is bool or state.kills[id] != true: return "Invalid enemy outcome."
			if state.enemy_hp.has(id) and int(state.enemy_hp[id]) != 0: return "Inconsistent enemy outcome."
	return ""

func _validate_road(manifest: Dictionary, state: Dictionary) -> String:
	var record: Variant = state.get("road_story", {})
	if not CampaignStory.valid(record): return "Invalid King’s Road progress."
	if not record.is_empty() and not CampaignStory.ready(state.district.state):
		return "The Mere’s End expedition is incomplete."
	var breach: Variant = state.get("court_breach", {})
	if breach is Dictionary and _integer(breach.get("version"), CourtBreach.VERSION + 1, 1000000):
		return "This world needs a different generator catalog for the Pale Court."
	if not CourtBreach.valid(breach, record, int(state.tick)):
		return "Invalid Pale Court breach."
	var relief: Variant = state.get("fort_relief", {})
	if not Relief.valid(relief): return "Invalid fort relief record."
	if not relief.is_empty() and not CampaignStory.ready(state.district.state): return "The fort relief requires the Hush expedition."
	var finale: Variant = state.get("finale", {})
	if finale is Dictionary and _integer(finale.get("version"), Finale.VERSION + 1, 1000000):
		return "This world needs a different generator catalog for the finale."
	if not Finale.valid(finale, record, state.district.state, Relief.effects(relief).support):
		return "Invalid final relay preparation or ending."
	if CampaignStory.sealed(record) and state.district.state.space == "hush":
		return "A sealed Hollow Road cannot have an active Hush crossing."
	if not manifest.has("route"): return ""
	var route = _normalise_manifest(manifest.route)
	if not route is Dictionary or not _integer(route.get("version"), 1, 1000000): return "Invalid saved road manifest."
	if route.version != CampaignRoute.VERSION: return "This world needs a different generator catalog for the campaign roads."
	if route != CampaignRoute.make(state.district.manifest): return "The saved campaign roads do not match the district."
	return ""

func _validate_district(manifest: Dictionary, state: Dictionary) -> String:
	if state.get("campaign_space") not in ["district", "overland"]: return "Invalid campaign space."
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
			if field == "tick":
				if int(district.state.tick) != int(state.tick): return "District clock is out of sync."
			elif district.state.get(field) != state[field]: return "Inconsistent traveller field: " + field
	else:
		if not district.state.get("completed", false): return "The district opening is incomplete."
		if district.state.space != "surface": return "The overland road leaves from the district surface."
	return ""

func restore_district(session: RefCounted) -> RefCounted:
	var district: RefCounted = DistrictStore.new().restore_snapshot(session.data.district)
	district.enable_hush()
	return district

func load_session(slot: String) -> RefCounted:
	error = ""
	for record in candidates(slot):
		var payload: Dictionary = record.payload
		var problem = validate(payload)
		if not problem.is_empty():
			if problem.contains("unsupported schema") or problem.contains("compatible content") or problem.contains("different generator"):
				error = problem
				return null
			continue
		var session = CampaignSession.new(payload.manifest.seed, payload.state.calling, payload.manifest.get("geography", ""))
		session.data = payload.state
		session.manifest = _normalise_manifest(payload.manifest)
		if session.is_primary() and not session.manifest.has("route"):
			# Existing primary checkpoints keep their saved district recipe.
			session.manifest.route = CampaignRoute.make(session.data.district.manifest)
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
		_normalise_night_encounters(session.data)
		if session.is_primary(): _normalise_night_encounters(session.data.district.state)
		for key in ["tick", "coin", "hp", "max_hearts", "stamina", "magicka", "selected_ability", "potions", "armour", "attack_serial", "last_resource_spend"]:
			session.data[key] = int(session.data[key])
		return session
	error = "No complete checkpoint is available."
	return null
