extends RefCounted

const Quest = preload("res://src/game/authored_quest.gd")
const Progression = preload("res://src/game/progression.gd")
const WORLD_ID := preload("res://src/world/authored_geography.gd").ID
const SCHEMA := 1
const AREA_NAMES := {
	"surface": "Valley", "fane": "Sunken Fane", "hush": "The Hush",
	"sea_gate": "Tidewatch Sea Gate", "headworks": "Highwater Headworks",
	"headworks_hush": "The Highwater Hush",
}
const TOWNS := {
	"mirecross": "Mirecross", "briarstead": "Briarstead", "brackenfold": "Brackenfold",
	"windmere": "Windmere", "glasswell": "Glasswell", "dunewatch": "Dunewatch",
	"reedharbor": "Reedharbor", "highwater": "Highwater",
}
const SURFACE_CHECKPOINTS := {
	"wayfarers_rest": "Wayfarer’s Rest", "sunken_fane": "the Sunken Fane steps", "tidewatch": "Tidewatch",
	"brine_head": "Brine Head", "sea_gate": "the Tidewatch sea gate stairs", "headworks": "Highwater Headworks",
}
const INSIDE_CHECKPOINTS := {
	"fane": {"entry": "the Sunken Fane stairs", "sunken_fane": "the survey stone",
		"fane_threshold": "the Sunken Fane arch"},
	"hush": {"entry": "the Hush crossing", "hush_keeper": "Iven’s shelter"},
	"sea_gate": {"entry": "the sea gate stairs", "sea_gate_shutter": "the tidal gate wheel",
		"sea_gate_spillway": "the spillway survey"},
	"headworks": {"entry": "the headworks landing", "headworks_threshold": "the Highwater arch",
		"headworks_sluice": "the upper sluice", "headworks_charter": "the Highwater charter"},
	"headworks_hush": {"entry": "the Highwater Hush threshold", "headworks_iven": "Iven’s upper terrace"},
}

const COAST_STATES := ["unstarted", "briefed", "inspected", "lit", "complete"]

var quest := Quest.new_record()
var coast_story := "unstarted"
var area := "surface"
var checkpoint := "wayfarers_rest"
var saved_at_ms := ""
var data: Dictionary


func _init(calling: String = "Fighter") -> void:
	data = {
		"calling": calling, "space": "surface", "position": [0.0, 0.0, 0.0], "yaw": 0.0,
		"tick": 95400, "hp": 12, "armour": 2, "stamina": 100, "magicka": 100,
		"progression": Progression.new_record(calling),
		"selected_ability": 0, "weapon": "starter", "weapon_ready": true,
		"attack_serial": 0, "last_resource_spend": 0, "lantern": false,
	}


func weather() -> String:
	return "Clear"


func enter_area(to: String, anchor: String) -> void:
	area = to
	checkpoint = anchor
	if area == "surface":
		data.space = "surface"
	elif area in ["hush", "headworks_hush"]:
		data.space = "hush"
	else:
		data.space = "dungeon"
	data.lantern = Quest.objective(quest).get("id", "") not in ["wayfarers_rest", "sunken_fane"]


static func checkpoint_label(space: String, anchor: Variant) -> String:
	if space == "surface": return SURFACE_CHECKPOINTS.get(anchor, TOWNS.get(anchor, ""))
	return INSIDE_CHECKPOINTS.get(space, {}).get(anchor, "")


func checkpoint_name() -> String:
	return checkpoint_label(area, checkpoint)


func snapshot() -> Dictionary:
	var result := {
		"schema": SCHEMA, "content": WORLD_ID, "calling": data.calling,
		"area": area, "anchor": checkpoint, "quest": quest.duplicate(true), "coast_story": coast_story,
	}
	if not saved_at_ms.is_empty(): result.saved_at_ms = saved_at_ms
	return result
