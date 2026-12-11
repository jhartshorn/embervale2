extends RefCounted

const Quest = preload("res://src/game/authored_quest.gd")
const Progression = preload("res://src/game/progression.gd")
const WORLD_ID := preload("res://src/world/authored_geography.gd").ID
const SCHEMA := 1
const CHECKPOINTS := {
	"surface": ["wayfarers_rest", "sunken_fane", "tidewatch", "brine_head"],
	"fane": ["entry", "sunken_fane", "fane_threshold"],
	"hush": ["entry", "hush_keeper"],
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
	data.space = "dungeon" if area == "fane" else area
	data.lantern = Quest.objective(quest).get("id", "") not in ["wayfarers_rest", "sunken_fane"]


func checkpoint_name() -> String:
	match area:
		"fane":
			return {"entry": "the Sunken Fane stairs", "sunken_fane": "the survey stone",
				"fane_threshold": "the Sunken Fane arch"}[checkpoint]
		"hush":
			return "Iven’s shelter" if checkpoint == "hush_keeper" else "the Hush crossing"
		_:
			return {"wayfarers_rest": "Wayfarer’s Rest", "sunken_fane": "the Sunken Fane steps",
				"tidewatch": "Tidewatch", "brine_head": "Brine Head"}[checkpoint]


func snapshot() -> Dictionary:
	var result := {
		"schema": SCHEMA, "content": WORLD_ID, "calling": data.calling,
		"area": area, "anchor": checkpoint, "quest": quest.duplicate(true), "coast_story": coast_story,
	}
	if not saved_at_ms.is_empty(): result.saved_at_ms = saved_at_ms
	return result
