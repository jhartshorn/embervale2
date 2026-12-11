extends RefCounted

const VERSION := 1
const WAYFARERS_REST := "wayfarers_rest"
const SUNKEN_FANE := "sunken_fane"
const FANE_THRESHOLD := "fane_threshold"
const HUSH_KEEPER := "hush_keeper"
const HUSH_RETURN := "hush_return"
const TIDEWATCH := "tidewatch"
const COMPLETE := "complete"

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
		"next": COMPLETE,
	},
}


static func new_record() -> Dictionary:
	return {"version": VERSION, "stage": WAYFARERS_REST}


static func valid(record: Variant) -> bool:
	if not record is Dictionary or record.get("version") != VERSION:
		return false
	var stage: Variant = record.get("stage")
	return stage is String and (stage == COMPLETE or STAGES.has(stage))


static func finished(record: Dictionary) -> bool:
	return record.get("stage") == COMPLETE


static func objective(record: Dictionary) -> Dictionary:
	var id: Variant = record.get("stage")
	if not STAGES.has(id): return {}
	var stage: Dictionary = STAGES[id]
	return {"id": id, "space": stage.space, "name": stage.name, "action": stage.action, "input": "interact"}


static func prompt(id: String) -> String:
	return STAGES.get(id, {}).get("prompt", "")


static func act(record: Dictionary, id: String) -> Dictionary:
	if not valid(record) or finished(record) or record.stage != id:
		return {"accepted": false, "message": ""}
	var stage: Dictionary = STAGES[id]
	record.stage = stage.next
	var result := {"accepted": true, "message": stage.message, "speaker": stage.speaker}
	if stage.has("destination"):
		result.destination = stage.destination
	return result
