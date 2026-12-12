extends RefCounted

const Almanac = preload("res://src/game/authored_almanac.gd")
const Exploration = preload("res://src/game/authored_exploration.gd")
const Geography = preload("res://src/world/authored_geography.gd")
const Patrols = preload("res://src/game/authored_patrol_ledger.gd")
const Quest = preload("res://src/game/authored_quest.gd")
const Progression = preload("res://src/game/progression.gd")
const WORLD_ID := Geography.ID
const LANDMARKS := Geography.LANDMARKS + Geography.Layout.LANDMARKS
const SCHEMA := 1
const MAX_HP := 12
const AREA_NAMES := {
	"surface": "Valley", "fane": "Sunken Fane", "hush": "The Hush",
	"sea_gate": "Tidewatch Sea Gate", "headworks": "Highwater Headworks",
	"headworks_hush": "The Highwater Hush", "pressure_gallery": "Stillmere Pressure Gallery",
}
const SURFACE_SITES := {
	"fane": "sunken_fane", "hush": "sunken_fane", "sea_gate": "sea_gate",
	"headworks": "headworks", "headworks_hush": "headworks", "pressure_gallery": "stillmere_outlook",
}
const TOWNS := {
	"mirecross": "Mirecross", "briarstead": "Briarstead", "brackenfold": "Brackenfold",
	"windmere": "Windmere", "glasswell": "Glasswell", "dunewatch": "Dunewatch",
	"reedharbor": "Reedharbor", "highwater": "Highwater",
	"hewn_pine": "Hewn Pine Camp", "sunspoke": "Sunspoke Court",
}
const SURFACE_CHECKPOINTS := {
	"wayfarers_rest": "Wayfarer’s Rest", "sunken_fane": "the Sunken Fane steps", "tidewatch": "Tidewatch",
	"alder_hollow": "Alder Hollow", "cinder_overlook": "Cinder Overlook", "ridge_pass": "Ashspine Pass",
	"brine_head": "Brine Head", "sea_gate": "the Tidewatch sea gate stairs", "headworks": "Highwater Headworks",
	"river_bridge": "Alder Bridge", "saltfen_causeway": "the Saltfen Causeway",
	"larchglass_grove": "Larchglass Grove", "stillmere_outlook": "Stillmere Outlook",
	"bellwether": "Bellwether Tor", "broken_sundial": "the Broken Sundial",
	"thornapple": "Thornapple Press", "orra": "Orra’s Cloister",
	"mosslight": "Mosslight Kilns", "rainvault": "Rainvault Aqueduct",
	"gullfire": "Gullfire Beacon", "prism_quarry": "Prism Quarry",
	"cloudfold": "Cloudfold", "star_ring": "The Star Ring",
}
const INSIDE_CHECKPOINTS := {
	"pressure_gallery": {"entry": "the pressure gallery stairs", "intake_checkpoint": "the intake gallery",
		"bridge_checkpoint": "the suspended bridge",
		"balance_checkpoint": "the balancing gallery", "delivery_checkpoint": "the delivery gallery"},
	"fane": {"entry": "the Sunken Fane stairs", "sunken_fane": "the survey stone",
		"fane_threshold": "the Sunken Fane arch", "fane_archive_record": "the east archive",
		"fane_arch_pressure": "the arch approach"},
	"hush": {"entry": "the Hush crossing", "hush_keeper": "Iven’s shelter",
		"hush_echo_trial": "the ruined bell", "hush_watch_beacon": "the keeper’s beacon",
		"hush_shadow_guard": "the watcher’s bank"},
	"sea_gate": {"entry": "the sea gate stairs", "sea_gate_shutter": "the tidal gate wheel",
		"sea_gate_spillway": "the spillway survey", "sea_gate_dispatch": "the spillway"},
	"headworks": {"entry": "the headworks landing", "headworks_threshold": "the Highwater arch",
		"headworks_relief": "the lower walk", "headworks_sluice_test": "the lower sluice deck",
		"headworks_sluice": "the upper sluice", "headworks_charter": "the Highwater charter"},
	"headworks_hush": {"entry": "the Highwater Hush threshold", "headworks_iven": "Iven’s upper terrace",
		"headworks_hush_signal": "the Highwater signal deck", "headworks_hush_ward": "the refuge ward"},
}

const COAST_STATES := ["unstarted", "briefed", "inspected", "lit", "complete"]

var valley_ticks := Almanac.START
var exploration := Exploration.new()
var visited := {"wayfarers_rest": true}
var _sites := {}
var patrols := Patrols.new()
var sky := "clear"
var quest := Quest.new_record()
var skip_quest_text := false
var coast_story := "unstarted"
var side_quests: Dictionary = {}
var keepsakes: Dictionary = {}
var tales: Dictionary = {}
var training: Dictionary = {}
var area := "surface"
var checkpoint := "wayfarers_rest"
var saved_at_ms := ""
var data: Dictionary


func _init(calling: String = "Fighter") -> void:
	for site: Dictionary in LANDMARKS: _sites[site.id] = site
	data = {
		"calling": calling, "space": "surface", "position": [0.0, 0.0, 0.0], "yaw": 0.0,
		"tick": 95400, "hp": MAX_HP, "armour": 2, "stamina": 100, "magicka": 100,
		"progression": Progression.new_record(calling),
		"selected_ability": 0, "weapon": "starter", "weapon_ready": true,
		"attack_serial": 0, "last_resource_spend": 0, "lantern": false,
	}


func visit(point: Vector2) -> String:
	if area != "surface" or not point.is_finite(): return ""
	for id: String in _sites:
		if visited.has(id) or not near_site(id, point): continue
		visited[id] = true
		return id
	return ""


func near_site(id: String, point: Vector2) -> bool:
	if not _sites.has(id): return false
	# The gate has its own approach inside Tidewatch's usual town radius.
	if id == "tidewatch" and near_site("sea_gate", point): return false
	var site: Dictionary = _sites[id]
	var radius := visit_radius(site)
	return point.distance_squared_to(site.point) <= radius * radius


static func visit_radius(site: Dictionary) -> float:
	match site.id:
		"sea_gate": return 5.0
		"sunken_fane", "river_bridge", "ridge_pass": return 12.0
		"headworks": return 28.0 # Include the trail register.
	return 38.0 if site.kind == "settlement" else 24.0


func minutes() -> float:
	return float(valley_ticks) / Almanac.TICKS_PER_MINUTE


func patrol_night() -> bool:
	return Patrols.is_night(valley_ticks)


func patrol_health(id: String, maximum: int) -> int:
	return patrols.health(id, maximum, valley_ticks)


func record_patrol_health(id: String, hp: int) -> bool:
	if not patrols.record(id, hp, valley_ticks): return false
	if hp == 0: reward_patrol_defeat()
	return true


func reward_patrol_defeat() -> void:
	if data.hp > 0: data.hp = mini(MAX_HP, int(data.hp) + 1)


func weather() -> String:
	return Almanac.NAMES[sky]


func enter_area(to: String, anchor: String) -> void:
	area = to
	checkpoint = anchor
	if area == "surface":
		data.space = "surface"
	elif area in ["hush", "headworks_hush"]:
		data.space = "hush"
	else:
		data.space = "dungeon"
	data.lantern = Quest.has_lantern(quest)


static func checkpoint_label(space: String, anchor: Variant) -> String:
	if space == "surface": return SURFACE_CHECKPOINTS.get(anchor, TOWNS.get(anchor, ""))
	return INSIDE_CHECKPOINTS.get(space, {}).get(anchor, "")


func checkpoint_name() -> String:
	return checkpoint_label(area, checkpoint)


func snapshot() -> Dictionary:
	var result := {
		"schema": SCHEMA, "content": WORLD_ID, "calling": data.calling,
		"area": area, "anchor": checkpoint, "quest": quest.duplicate(true), "coast_story": coast_story,
		"valley_ticks": str(valley_ticks),
		"visited": visited.duplicate(),
		"side_quests": side_quests.duplicate(true), "keepsakes": keepsakes.duplicate(),
	}
	if not training.is_empty(): result.training = training.duplicate(true)
	if not tales.is_empty(): result.tales = tales.duplicate(true)
	var sites := patrols.snapshot(valley_ticks)
	if not sites.is_empty(): result.patrols = sites
	if skip_quest_text: result.skip_quest_text = true
	var cells := exploration.snapshot()
	if not cells.is_empty(): result.exploration = cells
	if not saved_at_ms.is_empty(): result.saved_at_ms = saved_at_ms
	return result
