extends RefCounted

const Generator = preload("res://src/world/generator.gd")
const DistrictSession = preload("res://src/game/session.gd")
const HushRescue = preload("res://src/game/hush_rescue.gd")
const Festival = preload("res://src/game/festival_emergency.gd")
const CampaignStory = preload("res://src/game/campaign_story.gd")
const CourtBreach = preload("res://src/game/court_breach.gd")
const Finale = preload("res://src/game/campaign_finale.gd")
const Relief = preload("res://src/game/fort_relief.gd")
const CampaignRoute = preload("res://src/world/campaign_route.gd")
const DistrictLandscape = preload("res://src/world/district_landscape.gd")
const SplitCrown = preload("res://src/game/split_crown.gd")
const AbandonedMine = preload("res://src/game/abandoned_mine.gd")
const Loot = preload("res://src/game/loot.gd")
const DeathGold = preload("res://src/game/death_gold.gd")
const RespawnRefuges = preload("res://src/game/respawn_refuges.gd")
const SCHEMA = 1
const GENERATOR_VERSION = 1
const COASTAL_GEOGRAPHY = "coastal-v1"
const PRIMARY_GEOGRAPHY = "hollow-road-v1"
const TRAVELLER_FIELDS = [
	"tick", "calling", "coin", "hp", "max_hearts", "stamina", "magicka",
	"selected_ability", "lantern", "weapon_ready", "weapon", "potions", "armour",
	"attack_serial", "last_resource_spend", "loot",
]
const START_TICK = 95400
const DAY_TICKS = DistrictSession.DAY_TICKS
const CHUNK_SIZE = SplitCrown.CHUNK_SIZE

var manifest: Dictionary
var data: Dictionary
var dirty = true
var surface_district: RefCounted
var _surface_refuges: Array[Dictionary] = []
var _objective_district: RefCounted

func _init(seed_text: String = "00000000", calling: String = "Fighter", geography: String = "") -> void:
	var seed = Generator.canonical_seed(seed_text)
	manifest = {"seed": seed, "version": GENERATOR_VERSION}
	if geography in [COASTAL_GEOGRAPHY, PRIMARY_GEOGRAPHY]: manifest.geography = geography
	data = {
		"tick": START_TICK, "calling": calling, "coin": 38, "hp": 12,
		"progression": DistrictSession.Progression.new_record(calling),
		"max_hearts": 3, "stamina": 100, "magicka": 100,
		"selected_ability": 0, "space": "surface",
		"position": [0.0, 0.1, 0.0], "yaw": 0.0, "pitch": 0.0,
		"lantern": false, "weapon_ready": true, "weapon": "starter",
		"potions": 3, "armour": 2, "attack_serial": 0,
		"loot": Loot.new_record(),
		"enemy_hp": {}, "kills": {}, "death_cache": {},
		"last_resource_spend": 0, "last_safe_space": "surface",
		"last_safe_position": [0.0, 0.1, 0.0],
		"surface_refuge": default_surface_refuge(geography),
	}
	if geography == PRIMARY_GEOGRAPHY:
		data.court_breach = CourtBreach.new_record()
		var district := DistrictSession.new(seed, calling, Generator.CAMPAIGN_GEOGRAPHY)
		district.data.festival = {}
		district.data.dawn_quest = false
		district.enable_hush()
		district.data.hush.fane_trial = {"drained": false, "warden_defeated": false}
		_objective_district = district
		capture_district(district)
		place_surface_from_district(district)
		manifest.route = CampaignRoute.make(data.district.manifest, true)

func is_primary() -> bool:
	return manifest.get("geography") == PRIMARY_GEOGRAPHY

func in_split_crown() -> bool:
	return data.get("campaign_space") == SplitCrown.ID

func in_abandoned_mine() -> bool:
	return data.get("campaign_space") == AbandonedMine.ID

func in_site_dungeon() -> bool:
	return in_split_crown() or in_abandoned_mine()

func main_quest_objective(district: RefCounted = null) -> Dictionary:
	if not is_primary(): return {}
	var road: Dictionary = data.get("road_story", {})
	if road.has("wayfarers_rest"): return {}
	if in_split_crown():
		return {"id": "split_crown_exit", "space": SplitCrown.ID, "name": "Surface stair",
			"action": "Take the stair back to the road", "input": "interact"}
	if in_abandoned_mine():
		return {"id": "abandoned_mine_exit", "space": AbandonedMine.ID, "name": "Mine entrance",
			"action": "Leave the mine and return to the road", "input": "interact"}
	if district == null: district = surface_district
	var opening: Dictionary = district.data if district != null else data.district.state
	if CampaignStory.ready(opening):
		match opening.space:
			"hush": return {"id": "return_threshold", "space": "hush", "name": "Return arch",
				"action": "Go back to the Fane", "input": "interact"}
			"dungeon": return DistrictSession.fane_exit_guidance(opening)
		return _road_quest_objective(road, opening)
	if district == null:
		_objective_district.manifest = data.district.manifest
		_objective_district.data = opening
		district = _objective_district
	return district.main_quest_objective()

func dawn_quest_recap(opening: Dictionary) -> String:
	if not opening.has("dawn_quest"): return ""
	var road: Dictionary = data.get("road_story", {})
	if CampaignStory.finished(road): return ""
	var breach: Dictionary = data.get("court_breach", {})
	if CourtBreach.active(breach): return "The Crown is breaking apart. Run down the middle of the courtyard to the south gate."
	match data.get("relay_release", ""):
		"ready": return "You took the Dawnfire back from the Listener. The Last Road relay controls the only way back to Mere’s End."
		"primed": return "The Listener used Miri’s voice to trick Varek. Your lantern can catch the fire and break the thorns that block the wheel."
	if CourtBreach.finished(breach): return "The Dawnfire broke free of the Crown. Its light leads to the Last Road relay."
	if CampaignStory.ready(opening): return _eastern_recap(road)
	var hush: Dictionary = opening.hush
	if hush.site != "taken": return "Someone stole the Dawnfire. Without it, the valley’s roads are splitting open under people’s feet."
	if not Festival.finished(opening.festival):
		if opening.festival.is_empty(): return "The inn ward holds. A second rift has opened in Halia’s market."
		if opening.festival.has("escort"):
			var group := Festival.escort_group(opening.festival)
			return "%s · Stay close and lead them along the marked lane. Bring them inside at the refuge." % Festival.GROUPS[group].name
		return "The rift swallowed the east arcade. Only two groups can escape before it spreads. The volunteers can guard a crossing later."
	if hush.capability != "hush":
		if opening.space == "dungeon" and HushRescue.uses_galleries(opening):
			if HushRescue.galleries_clear(opening):
				return "The Bell Warden guards Miri’s trail. Its lens will light the stone arch outside."
			return "The two passages past the lantern meet at the archive gate. Defeat both guards to reach the Bell Warden."
		return "Miri, the missing scout, followed the cracks to the Sunken Fane. A lantern lens there can reveal her path."
	if opening.space == "hush":
		if hush.evidence.has("miri_witness"): return "The arch leads back to the Fane. Bring Miri home. You can take others with you or come back for them."
		return "Beyond the arch is the Hush. The missing village is here, and someone is ringing its bell."
	return "The lens reveals the path to the lost village. Find Miri beyond the stone arch and bring her home."


func _eastern_recap(road: Dictionary) -> String:
	var fort: Dictionary = data.get("fort_relief", {})
	if not road.has(Relief.GATE) and not fort.is_empty():
		if Relief.finished(fort): return "The watchtower overlooks the road east. Look for the trail of the stolen fire there."
		if fort.plan == "escort": return "Nessa’s supply crew needs you at the fort. Stay close and lead them north to the watchtower."
		return "The Hollowed have reached Nessa’s gate. When both raiders fall, light the signal for her watch."
	var work: Dictionary = data.get("thornrest_work", {})
	if not road.has("thornrest") and not work.is_empty():
		if work.outcome == "failed": return "Thornrest’s crew fell back. They left directions to the Pale Court at their post."
		if work.plan == "refuge": return "Thornrest’s families need shelter. Stay close as you lead them east, then bring them inside."
		if work.get("mended") == 3: return "The road is whole again. Meet Thornrest’s crew at the east marker."
		if work.get("mended", 0) != 0: return "One crack still blocks Thornrest’s crew. Raise the lantern beside the glowing break."
		return "Two cracks cut off Thornrest. Your lantern can mend them one at a time or together where they meet."
	if road.has("thornrest") and road.has(Relief.GATE):
		return "Both trails lead to the Pale Court. Varek needs to know his daughter Miri is safe."
	if CampaignStory.has_court_lead(road):
		var other := "Nessa’s fort" if road.has("thornrest") else "Thornrest"
		return "Varek took the fire to the Pale Court. Tell him Miri is safe. You can still help %s before you stop him." % other
	return "Miri is safe. Her father Varek went east. Captain Nessa or the Thornrest crew can put you on his trail."


func _road_quest_objective(road: Dictionary, opening: Dictionary) -> Dictionary:
	var id := CampaignStory.current_stop(data)
	match id:
		Relief.GATE: return _fort_quest_objective(CampaignStory.is_dawn_quest(opening))
		"thornrest":
			var work: Dictionary = data.get("thornrest_work", {})
			match work.get("outcome", ""):
				"failed": return _road_guidance(id, "Read the written Court orders")
				"":
					if work.get("plan") == "refuge":
						return _overland_guidance("thornrest_finish", "Thornrest shelter", "Walk the families to shelter")
					if work.get("plan") == "anchor":
						return _overland_guidance("thornrest_finish", "East road marker", "Mend the cracks with the lantern")
			return _road_guidance(id, "Talk to the Thornrest road crew")
		"pale_court":
			if CampaignStory.is_dawn_quest(opening):
				if data.get("court_breach", {}).get("service") == "open":
					return _overland_guidance(CourtBreach.SERVICE_PANEL, "Service walk", "Read the backup controls")
				return _overland_guidance("court_confrontation", "Varek", "Stop Varek’s machine")
			return _road_guidance(id, "Find out how to stop the Crown")
		"last_relay":
			var breach: Dictionary = data.get("court_breach", {})
			if CourtBreach.active(breach):
				var seconds := CourtBreach.seconds_left(breach, int(data.tick))
				return _overland_guidance("court_escape", "Pale Court south gate", "Run for the south gate · %d s" % seconds, "")
			if not breach.is_empty() and not CourtBreach.finished(breach):
				return _overland_guidance("court_confrontation", "Varek", "Stop Varek’s machine")
			if data.get("relay_release") == "primed":
				return _overland_guidance(Finale.RELEASE_HANDLE, "Last Road relay", "Bring the fire to the wheel")
			if data.get("relay_release") == "ready":
				return _road_guidance(id, "Choose the fate of the crossing")
			var action := "Free the Dawnfire at the relay" if CampaignStory.is_dawn_quest(opening) else (
				"Decide what happens to the crossing")
			return _road_guidance(id, action)
		"wayfarers_rest":
			return {"id": "innkeeper", "space": "surface", "name": "Wayfarer’s Rest",
				"action": "Tell the innkeeper who made it home", "input": "interact"}
	return {}

func _fort_quest_objective(dawn: bool) -> Dictionary:
	var record: Dictionary = data.get("fort_relief", {})
	var station: String = Relief.objective(record).station
	if record.is_empty():
		return _road_guidance(station, "Ask Nessa where Varek went" if dawn else "Talk to Nessa at the gate")
	if Relief.finished(record): return _road_guidance(station, "Find out where to go next")
	if record.task: return _road_guidance(station, "Tell Nessa the gate is safe" if record.plan == "defend" else "Tell the crews they’re safe")
	if record.plan == "defend":
		for id: String in Relief.GATE_RAIDERS:
			if not data.kills.has(id): return _overland_guidance(id, "Hollowed raider", "Drive the raiders off", "")
		return _road_guidance(station, "Light the all-clear signal")
	if float(record.get("escort_progress", 0.0)) < 1.0:
		return _overland_guidance("nessa_relief_crews", "Relief crews", "Lead the crews north. Stay close.", "")
	return _road_guidance(station, "Confirm the crews have reached the refuge")

func _road_guidance(id: String, action: String) -> Dictionary:
	return _overland_guidance(id, CampaignRoute.site(manifest.route, id).title, action)

func _overland_guidance(id: String, title: String, action: String, input: String = "interact") -> Dictionary:
	var guidance := {"id": id, "space": "overland", "name": title, "action": action}
	if not input.is_empty(): guidance.input = input
	return guidance

static func default_surface_refuge(geography: String) -> String:
	return RespawnRefuges.WAYFARERS_REST if geography == PRIMARY_GEOGRAPHY else RespawnRefuges.JOURNEY_START

static func refuges_for_world(manifest: Dictionary, district: Dictionary = {}) -> Array[Dictionary]:
	match manifest.get("geography", ""):
		PRIMARY_GEOGRAPHY: return RespawnRefuges.primary(manifest.seed, district)
		COASTAL_GEOGRAPHY: return RespawnRefuges.coastal(manifest.seed)
		_: return RespawnRefuges.overland()

func surface_refuges() -> Array[Dictionary]:
	if _surface_refuges.is_empty():
		_surface_refuges = refuges_for_world(manifest, data.get("district", {}).get("manifest", {}))
	return _surface_refuges

func surface_refuge() -> Dictionary:
	return RespawnRefuges.find(surface_refuges(), data.surface_refuge)

func activate_surface_refuge(id: String) -> bool:
	if in_site_dungeon() or data.surface_refuge == id: return false
	if is_primary() and data.get("campaign_space") == "district" and data.district.state.space != "surface": return false
	if RespawnRefuges.find(surface_refuges(), id).is_empty(): return false
	data.surface_refuge = id
	dirty = true
	return true

func drop_death_gold(point: Vector3, district_space: String = "") -> String:
	var space := _death_space(district_space)
	var message := DeathGold.drop(data, space, [point.x, point.y, point.z])
	if space == "surface" and not data.death_cache.is_empty():
		if district_space == "surface":
			_anchor_district_death_cache(data.death_cache, data.district.manifest)
		else:
			data.death_cache.origin_chunk = data.get("origin_chunk", [0, 0]).duplicate()
	dirty = true
	return message

func recover_death_gold(point: Vector3, district_space: String = "") -> String:
	var previous := int(data.coin)
	var message := DeathGold.recover(data, point, death_gold_position(district_space))
	if int(data.coin) != previous: dirty = true
	return message

func death_gold_amount() -> int:
	return int(data.death_cache.get("coin", 0))

func death_gold_space() -> String:
	return data.death_cache.get("space", "")

func death_gold_position(district_space: String = "") -> Vector3:
	var space := death_gold_space()
	if space != _death_space(district_space): return Vector3.INF
	if space != "surface": return DeathGold.position(data.death_cache)
	if district_space == "surface":
		var offset := DistrictLandscape.offset_for(data.district.manifest)
		return _surface_death_point(data.death_cache.position, data.death_cache.origin_chunk, [0, 0]) - Vector3(offset.x, 0.0, offset.y)
	return death_gold_surface_position()

func death_gold_surface_position() -> Vector3:
	var space := death_gold_space()
	var origin: Array = data.get("origin_chunk", [0, 0])
	if space == "surface":
		return _surface_death_point(data.death_cache.position, data.death_cache.origin_chunk, origin)
	if space in ["dungeon", "hush"]:
		var district: Dictionary = data.district
		var point := Generator.position(district.manifest, "fane") + Vector3(0.0, 0.0, -3.0)
		if space == "hush":
			point = DistrictLandscape.HushWorld.anchor_position(district.manifest, district.state, "fane_threshold")
		var offset := DistrictLandscape.offset_for(district.manifest)
		return _surface_death_point([point.x + offset.x, point.y, point.z + offset.y], [0, 0], origin)
	if space.is_empty(): return Vector3.INF
	var records: String = AbandonedMine.MINES_FIELD if space.begins_with("mine/") else SplitCrown.CIRCLES_FIELD
	var site: Dictionary = data.get(records, {}).get(space, {})
	if site.is_empty(): return Vector3.INF
	return _surface_death_point(site.return_position, site.chunk, origin)

func migrate_district_death_gold(district: RefCounted) -> void:
	var cache: Dictionary = district.data.death_cache
	if int(cache.get("coin", 0)) <= 0: return
	data.death_cache = {"coin": int(cache.coin), "space": cache.space, "position": cache.position.duplicate()}
	if cache.space == "surface": _anchor_district_death_cache(data.death_cache, district.manifest)

func _death_space(district_space: String) -> String:
	if not district_space.is_empty(): return district_space
	if in_split_crown(): return data[SplitCrown.ACTIVE_FIELD]
	if in_abandoned_mine(): return data[AbandonedMine.ACTIVE_FIELD]
	return "surface"

func _anchor_district_death_cache(cache: Dictionary, district_manifest: Dictionary) -> void:
	var offset := DistrictLandscape.offset_for(district_manifest)
	var point: Array = cache.position
	var x := float(point[0]) + offset.x
	var z := float(point[2]) + offset.y
	var chunk := [floori(x / CHUNK_SIZE), floori(z / CHUNK_SIZE)]
	cache.origin_chunk = chunk
	cache.position = [x - int(chunk[0]) * CHUNK_SIZE, point[1], z - int(chunk[1]) * CHUNK_SIZE]

func _surface_death_point(point: Array, point_origin: Array, current_origin: Array) -> Vector3:
	# Subtract the integer chunks before converting the nearby point to a Vector3.
	return Vector3(float(point[0]) + (int(point_origin[0]) - int(current_origin[0])) * CHUNK_SIZE,
		point[1], float(point[2]) + (int(point_origin[1]) - int(current_origin[1])) * CHUNK_SIZE)

func capture_district(district: RefCounted) -> void:
	if is_primary() and data.has("district") and data.district.manifest != district.manifest:
		manifest.route = CampaignRoute.make(district.manifest, true)
		_surface_refuges = []
	for field in TRAVELLER_FIELDS:
		data[field] = district.data.get(field, data[field])
	data.progression = district.data.progression.duplicate(true)
	data.district = district.snapshot()
	if district == surface_district and district.data.space == "surface":
		data.district.state = district.data

func place_surface_from_district(district: RefCounted) -> void:
	var offset := DistrictLandscape.offset_for(district.manifest)
	var pose: Array = district.data.position
	var global_x := float(pose[0]) + offset.x
	var global_z := float(pose[2]) + offset.y
	var chunk_x := floori(global_x / CHUNK_SIZE)
	var chunk_z := floori(global_z / CHUNK_SIZE)
	var local_origin := Vector2(chunk_x * CHUNK_SIZE, chunk_z * CHUNK_SIZE) - offset
	data.campaign_space = "overland"
	data.origin_chunk = [chunk_x, chunk_z]
	data.position = [float(pose[0]) - local_origin.x, float(pose[1]), float(pose[2]) - local_origin.y]
	var safe: Array = district.data.last_safe_position if district.data.last_safe_space == "surface" else pose
	data.last_safe_position = [float(safe[0]) - local_origin.x, float(safe[1]), float(safe[2]) - local_origin.y]
	data.yaw = district.data.yaw
	data.pitch = district.data.pitch

func bind_surface_district(district: RefCounted) -> void:
	if surface_district != null and is_same(data.district.state, surface_district.data):
		data.district = surface_district.snapshot()
	surface_district = district
	if district == null: return
	sync_district_traveller(district)
	data.district = district.snapshot()
	data.district.state = district.data
	Finale.connect_allies(data)
	commit_surface_district()

func sync_surface_district(local_pose: Vector3, safe_pose: Vector3, yaw: float) -> void:
	if surface_district == null: return
	_sync_surface_traveller()
	# Campaign travel can exceed the range of a local quest checkpoint.
	if absf(local_pose.x) <= 100000.0 and absf(local_pose.z) <= 100000.0:
		surface_district.data.position = [local_pose.x, local_pose.y, local_pose.z]
		surface_district.data.yaw = yaw
	if absf(safe_pose.x) <= 100000.0 and absf(safe_pose.z) <= 100000.0:
		surface_district.data.last_safe_position = [safe_pose.x, safe_pose.y, safe_pose.z]
		surface_district.data.last_safe_space = "surface"

func _sync_surface_traveller() -> void:
	if not is_same(data.district.state, surface_district.data):
		# Story transactions may replace the campaign dictionary on commit or rollback.
		surface_district.data = data.district.state
		surface_district.data.tick = int(surface_district.data.tick)
		for event: Dictionary in surface_district.data.events: event.tick = int(event.tick)
	surface_district.data.progression = data.progression
	for field in TRAVELLER_FIELDS:
		if field != "tick": surface_district.data[field] = data[field]

func commit_surface_district() -> void:
	if surface_district == null: return
	for field in TRAVELLER_FIELDS:
		data[field] = surface_district.data[field]
	data.progression = surface_district.data.progression

func sync_district_traveller(district: RefCounted) -> void:
	district.data.progression = data.progression.duplicate(true)
	# Pending wagon events can award quest XP while the traveller is away.
	district.advance(maxi(0, int(data.tick) - int(district.data.tick)))
	for field in TRAVELLER_FIELDS:
		district.data[field] = data[field]

func level_attribute(id: String) -> bool:
	if not DistrictSession.train_attribute(data, id): return false
	dirty = true
	return true


func record_enemy_defeat(id: String, kind: String, credit_player: bool = true) -> Dictionary:
	var reward := DistrictSession.finish_enemy(data, id, kind, credit_player)
	if reward.accepted: dirty = true
	return reward


static func legacy_overland_progression(manifest: Dictionary, state: Dictionary, record: Dictionary) -> void:
	var road: Dictionary = state.get("road_story", {})
	var milestones := {"nessa_fort": "nessa_fort", "thornrest": "thornrest",
		"pale_court": "pale_court", "last_relay": "last_road", "wayfarers_rest": "road_home"}
	for stop: String in milestones:
		if road.has(stop): DistrictSession.Progression.award_milestone(record, milestones[stop])
	for id: String in state.get("kills", {}):
		if not state.kills[id]: continue
		var kind := "skirmisher"
		if id == "nessa/gate/1" or (id.begins_with("enemy/")
			and Generator.draw(manifest.seed, "campaign-enemies", id.rsplit("/", false, 1)[0] + "/kind") % 3 == 0):
			kind = "charger"
		DistrictSession.Progression.award_combat(record, kind)


func max_hp() -> int:
	return int(data.max_hearts) * 4

func time_text() -> String:
	var minute = int(data.tick / 90) % 1440
	return "Day %d · %02d:%02d" % [int(data.tick / DAY_TICKS) + 1, int(minute / 60), minute % 60]

func weather() -> String:
	var day = int(data.tick / DAY_TICKS)
	var minute = int(data.tick / 90) % 1440
	return "Fog" if minute >= 1200 or minute < 360 else ("Rain" if Generator.draw(manifest.seed, "events", "weather", day) % 3 == 0 else "Clear")

func river_edges(_z: float) -> Vector2:
	# The initial overland world has no river hazard.
	return Vector2(INF, INF)

func advance(ticks: int = 1) -> void:
	if surface_district != null:
		_sync_surface_traveller()
		var elapsed := maxi(0, int(data.tick) - int(surface_district.data.tick))
		surface_district.advance(elapsed + maxi(0, ticks))
		commit_surface_district()
		return
	var previous := int(data.tick)
	data.tick = previous + maxi(ticks, 0)
	DistrictSession.recover_combat_resources(data, previous)

func snapshot() -> Dictionary:
	var state := data.duplicate(true)
	if is_primary():
		state.district.state.tick = str(state.district.state.tick)
		for event: Dictionary in state.district.state.events: event.tick = str(event.tick)
	return {"schema": SCHEMA, "content": "campaign-world", "manifest": manifest.duplicate(true), "state": state}
