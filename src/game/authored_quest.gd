extends RefCounted

const VERSION := 2
const WAYFARERS_REST := "wayfarers_rest"
const SUNKEN_FANE := "sunken_fane"
const FANE_THRESHOLD := "fane_threshold"
const HUSH_KEEPER := "hush_keeper"
const HUSH_RETURN := "hush_return"
const TIDEWATCH := "tidewatch"
const SEA_GATE_SHUTTER := "sea_gate_shutter"
const SEA_GATE_SPILLWAY := "sea_gate_spillway"
const HEADWORKS_THRESHOLD := "headworks_threshold"
const HEADWORKS_IVEN := "headworks_iven"
const HEADWORKS_RETURN := "headworks_return"
const HEADWORKS_SLUICE := "headworks_sluice"
const HEADWORKS_CHARTER := "headworks_charter"
const COMPLETE := "complete"

const AFTER_WARNING := [SEA_GATE_SHUTTER, SEA_GATE_SPILLWAY, HEADWORKS_THRESHOLD,
	HEADWORKS_IVEN, HEADWORKS_RETURN, HEADWORKS_SLUICE, HEADWORKS_CHARTER, COMPLETE]
const AT_HEADWORKS := [HEADWORKS_THRESHOLD, HEADWORKS_IVEN, HEADWORKS_RETURN,
	HEADWORKS_SLUICE, HEADWORKS_CHARTER, COMPLETE]
const CHARTERS := {
	"watch": "We’ll keep the arch under watch. The valley will have a crossing again, and someone will always be here to check the sluice.",
	"seal": "We’ll retire the arch. The spillway will stay open for the river, and the watch can go home.",
}

const STAGES := {
	WAYFARERS_REST: {
		"space": "surface",
		"name": "Mara at Wayfarer’s Rest",
		"action": "Speak to Mara about the missing keeper",
		"prompt": "Speak to Mara",
		"speaker": "Mara",
		"message": "Iven tends the Sunken Fane. He always sends word before a spring tide, but his room’s been empty for two nights. Cross the river bridge and follow the pass markers. If he left a note, it’ll be at the survey stone.",
		"next": SUNKEN_FANE,
	},
	SUNKEN_FANE: {
		"space": "fane",
		"name": "Sunken Fane survey stone",
		"action": "Search the Sunken Fane for Iven",
		"prompt": "Inspect the survey stone",
		"speaker": "Iven’s note",
		"message": "The arch opened before I lit the lamp. I heard water behind it and went through to check. If I’m late, take the lamp and hold it to the mark on the arch. It’ll show you where I went.",
		"next": FANE_THRESHOLD,
	},
	FANE_THRESHOLD: {
		"space": "fane",
		"name": "Fane arch",
		"action": "Raise the survey lamp at the arch",
		"prompt": "Raise the lamp and cross",
		"speaker": "",
		"message": "The arch opens. Small lamps mark a path into the Hush.",
		"destination": "hush",
		"next": HUSH_KEEPER,
	},
	HUSH_KEEPER: {
		"space": "hush",
		"name": "Iven in the Hush",
		"action": "Follow the lamps to find Iven",
		"prompt": "Speak to Iven",
		"speaker": "Iven",
		"message": "There’s a second arch under Tidewatch. I saw the harbour through it, right down to the boats. When the tide turns, this water will have a way through. I can hold this gate for now. Take the road out to the coast and tell Captain Rusk to ring the warning bell.",
		"next": HUSH_RETURN,
	},
	HUSH_RETURN: {
		"space": "hush",
		"name": "Return arch",
		"action": "Return through the arch to the Sunken Fane",
		"prompt": "Return to the Sunken Fane",
		"speaker": "",
		"message": "The lamp catches again at the Fane. The coast road leads to Tidewatch.",
		"destination": "fane",
		"next": TIDEWATCH,
	},
	TIDEWATCH: {
		"space": "surface",
		"name": "Captain Rusk at Tidewatch",
		"action": "Warn Captain Rusk at Tidewatch",
		"prompt": "Warn Captain Rusk",
		"speaker": "Captain Rusk",
		"message": "I’ll ring the bell and clear the harbour. The old stair under the watchhouse leads to the sea gate. If Iven’s right, that’s where we’ll find the other arch. You’ve given us time to get people inland.",
		"next": SEA_GATE_SHUTTER,
	},
	SEA_GATE_SHUTTER: {
		"space": "sea_gate",
		"name": "Tidal gate wheel",
		"action": "Close the coastal arch",
		"prompt": "Close the tidal shutter",
		"speaker": "",
		"message": "The shutter drops. Seawater stops pouring in. Something still churns behind the sealed arch.",
		"next": SEA_GATE_SPILLWAY,
	},
	SEA_GATE_SPILLWAY: {
		"space": "sea_gate",
		"name": "Spillway survey",
		"action": "Find where the trapped water can drain",
		"prompt": "Read the spillway survey",
		"speaker": "Tidewatch spillway survey",
		"message": "The backflow runs north under Stillmere. Only the sluice at Highwater Headworks can drain it to sea. Take the road around the lake through Reedharbor. Follow the marked switchbacks beyond Highwater.",
		"next": HEADWORKS_THRESHOLD,
	},
	HEADWORKS_THRESHOLD: {
		"space": "headworks",
		"name": "Highwater arch",
		"action": "Find Iven at Highwater Headworks",
		"prompt": "Raise the lamp and cross",
		"speaker": "",
		"message": "The lamp lights the high arch. Iven’s trail leads into the Hush.",
		"destination": "headworks_hush",
		"next": HEADWORKS_IVEN,
	},
	HEADWORKS_IVEN: {
		"space": "headworks_hush",
		"name": "Iven above the flood",
		"action": "Reach Iven beyond the drowned terraces",
		"prompt": "Call to Iven",
		"speaker": "Iven",
		"message": "The surface gate is shut. We can safely drain the Hush on the ebb. I’ll come back with you. Take the dry path to the arch, then open the upper sluice.",
		"next": HEADWORKS_RETURN,
	},
	HEADWORKS_RETURN: {
		"space": "headworks_hush",
		"name": "Highwater return arch",
		"action": "Bring Iven back through the high arch",
		"prompt": "Cross back with Iven",
		"speaker": "",
		"message": "Iven follows you through. The upstream sluice is ready to turn.",
		"destination": "headworks",
		"next": HEADWORKS_SLUICE,
	},
	HEADWORKS_SLUICE: {
		"space": "headworks",
		"name": "Upper sluice controls",
		"action": "Drain the Hush through the spillway",
		"prompt": "Open the upper sluice",
		"speaker": "",
		"message": "The water falls away between the terraces. The surge passes below Tidewatch and out to sea.",
		"next": HEADWORKS_CHARTER,
	},
	HEADWORKS_CHARTER: {
		"space": "headworks",
		"name": "Iven and the Highwater charter",
		"action": "Decide what becomes of the Highwater crossing",
		"prompt": "Speak to Iven about the charter",
		"speaker": "Iven",
		"message": "The valley is safe. We can retire the crossing or open it again under a keeper’s watch. What should the charter say?",
		"next": COMPLETE,
	},
}


static func new_record() -> Dictionary:
	return {"version": VERSION, "stage": WAYFARERS_REST}


static func valid(record: Variant) -> bool:
	if not record is Dictionary: return false
	var stage: Variant = record.get("stage")
	if not stage is String: return false
	if record.get("version") == 1:
		return stage in [WAYFARERS_REST, SUNKEN_FANE, FANE_THRESHOLD, HUSH_KEEPER, HUSH_RETURN, TIDEWATCH, COMPLETE]
	if record.get("version") != VERSION: return false
	if stage == COMPLETE: return CHARTERS.has(record.get("charter"))
	return STAGES.has(stage) and not record.has("charter")


static func restore(record: Dictionary) -> Dictionary:
	var result := record.duplicate(true)
	if result.get("version") == 1:
		result.version = VERSION
		if result.stage == COMPLETE: result.stage = SEA_GATE_SHUTTER
		result.erase("charter")
	return result


static func warned(record: Dictionary) -> bool:
	return record.get("stage") in AFTER_WARNING


static func reaches_headworks(record: Dictionary) -> bool:
	return record.get("stage") in AT_HEADWORKS


static func finished(record: Dictionary) -> bool:
	return record.get("stage") == COMPLETE


static func objective(record: Dictionary) -> Dictionary:
	var id: Variant = record.get("stage")
	if not STAGES.has(id): return {}
	var stage: Dictionary = STAGES[id]
	return {"id": id, "space": stage.space, "name": stage.name, "action": stage.action, "input": "interact"}


static func prompt(id: String) -> String:
	return STAGES.get(id, {}).get("prompt", "")


static func act(record: Dictionary, id: String, charter: String = "") -> Dictionary:
	if not valid(record) or finished(record) or record.stage != id:
		return {"accepted": false, "message": ""}
	if id == HEADWORKS_CHARTER and not CHARTERS.has(charter):
		return {"accepted": false, "message": ""}
	var stage: Dictionary = STAGES[id]
	record.stage = stage.next
	var result := {"accepted": true, "message": stage.message, "speaker": stage.speaker}
	if stage.has("destination"):
		result.destination = stage.destination
	if id == HEADWORKS_CHARTER:
		record.charter = charter
		result.message = CHARTERS[charter]
	return result
