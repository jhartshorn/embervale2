extends RefCounted

const Generator = preload("res://src/world/generator.gd")
const SCHEMA = 1
const GENERATOR_VERSION = 1
const COASTAL_GEOGRAPHY = "coastal-v1"
const START_TICK = 95400
const DAY_TICKS = 129600

var manifest: Dictionary
var data: Dictionary
var dirty = true

func _init(seed_text: String = "00000000", calling: String = "Fighter", geography: String = "") -> void:
	var seed = Generator.canonical_seed(seed_text)
	manifest = {"seed": seed, "version": GENERATOR_VERSION}
	if geography == COASTAL_GEOGRAPHY: manifest.geography = geography
	data = {
		"tick": START_TICK, "calling": calling, "coin": 38, "hp": 12,
		"max_hearts": 3, "stamina": 100, "magicka": 100,
		"selected_ability": 0, "space": "surface",
		"position": [0.0, 0.1, 0.0], "yaw": 0.0, "pitch": 0.0,
		"lantern": false, "weapon_ready": true, "weapon": "starter",
		"potions": 3, "armour": 2, "attack_serial": 0,
		"enemy_hp": {}, "kills": {},
		"last_resource_spend": 0, "last_safe_space": "surface",
		"last_safe_position": [0.0, 0.1, 0.0],
	}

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
	data.tick = int(data.tick) + maxi(ticks, 0)
	if int(data.tick) - int(data.last_resource_spend) > 30:
		if int(data.tick) % 6 == 0: data.stamina = mini(100, int(data.stamina) + 1)
		if int(data.tick) % 12 == 0: data.magicka = mini(100, int(data.magicka) + 1)

func snapshot() -> Dictionary:
	return {"schema": SCHEMA, "content": "campaign-world", "manifest": manifest.duplicate(true), "state": data.duplicate(true)}
