extends RefCounted

const Generator = preload("res://src/world/generator.gd")
const DistrictSession = preload("res://src/game/session.gd")
const CourtBreach = preload("res://src/game/court_breach.gd")
const CampaignRoute = preload("res://src/world/campaign_route.gd")
const SCHEMA = 1
const GENERATOR_VERSION = 1
const COASTAL_GEOGRAPHY = "coastal-v1"
const PRIMARY_GEOGRAPHY = "hollow-road-v1"
const TRAVELLER_FIELDS = [
	"tick", "calling", "coin", "hp", "max_hearts", "stamina", "magicka",
	"selected_ability", "lantern", "weapon_ready", "weapon", "potions", "armour",
	"attack_serial", "last_resource_spend",
]
const START_TICK = 95400
const DAY_TICKS = DistrictSession.DAY_TICKS

var manifest: Dictionary
var data: Dictionary
var dirty = true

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
		"enemy_hp": {}, "kills": {},
		"last_resource_spend": 0, "last_safe_space": "surface",
		"last_safe_position": [0.0, 0.1, 0.0],
	}
	if geography == PRIMARY_GEOGRAPHY:
		# River March road at the Wayfarer's Rest district sign.
		data.origin_chunk = [4, 0]
		data.position = [38.0, 0.15, 0.0]
		data.last_safe_position = data.position.duplicate()
		data.campaign_space = "district"
		data.court_breach = CourtBreach.new_record()
		var district := DistrictSession.new(seed, calling, Generator.DISTRICT_GEOGRAPHY)
		district.data.festival = {}
		district.enable_hush()
		district.data.hush.fane_trial = {"drained": false, "warden_defeated": false}
		capture_district(district)
		manifest.route = CampaignRoute.make(data.district.manifest)

func is_primary() -> bool:
	return manifest.get("geography") == PRIMARY_GEOGRAPHY

func capture_district(district: RefCounted) -> void:
	for field in TRAVELLER_FIELDS:
		data[field] = district.data.get(field, data[field])
	data.progression = district.data.progression.duplicate(true)
	data.district = district.snapshot()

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


func record_enemy_defeat(id: String, kind: String) -> Dictionary:
	var reward := DistrictSession.finish_enemy(data, id, kind)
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
	var previous := int(data.tick)
	data.tick = previous + maxi(ticks, 0)
	DistrictSession.recover_combat_resources(data, previous)

func snapshot() -> Dictionary:
	return {"schema": SCHEMA, "content": "campaign-world", "manifest": manifest.duplicate(true), "state": data.duplicate(true)}
