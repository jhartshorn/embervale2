extends RefCounted

const VERSION := 3
const WAYFARERS_REST := "wayfarers_rest"
const RELAY_TALLY := "relay_tally"
const SUNKEN_FANE := "sunken_fane"
const FANE_FLOODMARK := "fane_floodmark"
const FANE_THRESHOLD := "fane_threshold"
const HUSH_LAMP_FOCUS := "hush_lamp_focus"
const HUSH_KEEPER := "hush_keeper"
const HUSH_RETURN := "hush_return"
const TIDEWATCH := "tidewatch"
const SEA_GATE_SHUTTER := "sea_gate_shutter"
const SEA_GATE_SPILLWAY := "sea_gate_spillway"
const CAUSEWAY_STAFF := "causeway_staff"
const CAUSEWAY_OUTFALL := "causeway_outfall"
const MIRECROSS_PILOT := "mirecross_pilot"
const LARCHGLASS_JAM := "larchglass_jam"
const LARCHGLASS_FEEDER := "larchglass_feeder"
const STILLMERE_BYPASS := "stillmere_bypass"
const STILLMERE_BRAKE := "stillmere_brake"
const PRESSURE_GALLERY_INTAKE := "pressure_gallery_intake"
const PRESSURE_GALLERY_BALANCE := "pressure_gallery_balance"
const PRESSURE_GALLERY_DELIVERY := "pressure_gallery_delivery"
const REEDHARBOR_SOUNDING := "reedharbor_sounding"
const HEADWORKS_THRESHOLD := "headworks_threshold"
const HEADWORKS_HUSH_REFLECTOR := "headworks_hush_reflector"
const HEADWORKS_IVEN := "headworks_iven"
const HEADWORKS_RETURN := "headworks_return"
const HEADWORKS_RELIEF := "headworks_relief"
const HEADWORKS_SLUICE := "headworks_sluice"
const HEADWORKS_CHARTER := "headworks_charter"
const COMPLETE := "complete"

const CHAPTERS := {
	1: "The Absent Keeper",
	2: "The Tide Gate",
	3: "The Headwaters",
}
const CHARTERS := {
	"watch": "We’ll keep the arch under watch. The valley will have a crossing again, and someone will always be here to check the sluice.",
	"seal": "We’ll retire the arch. The spillway will stay open for the river, and the watch can go home.",
}

const VERSION_1_STAGES := [WAYFARERS_REST, SUNKEN_FANE, FANE_THRESHOLD,
	HUSH_KEEPER, HUSH_RETURN, TIDEWATCH]
const VERSION_2_STAGES := VERSION_1_STAGES + [SEA_GATE_SHUTTER, SEA_GATE_SPILLWAY,
	HEADWORKS_THRESHOLD, HEADWORKS_IVEN, HEADWORKS_RETURN, HEADWORKS_SLUICE, HEADWORKS_CHARTER]

const STAGES := {
	WAYFARERS_REST: {
		"chapter": 1, "space": "surface", "site": "wayfarers_rest",
		"name": "Mara at Wayfarer’s Rest",
		"action": "Ask Mara about the missing keeper",
		"prompt": "Speak to Mara",
		"speaker": "Mara",
		"message": "Iven always leaves his river reading on Alder Bridge before he comes in. His supper’s been cold two nights running. Check the bridge tally. If he left a fresh mark, it may tell us where he went.",
		"next": RELAY_TALLY,
	},
	RELAY_TALLY: {
		"chapter": 1, "space": "surface", "site": "river_bridge",
		"checkpoint": "river_bridge",
		"name": "Alder Bridge tally",
		"action": "Read Iven’s last tally at Alder Bridge",
		"prompt": "Read the bridge tally",
		"speaker": "Iven’s tally",
		"message": "River fell at dusk. The mark at the Fane went up. I’ve gone through Ashspine Pass to check the arch. Spare lamp on the survey stone.",
		"next": SUNKEN_FANE,
	},
	SUNKEN_FANE: {
		"chapter": 1, "space": "fane", "site": "sunken_fane",
		"name": "Sunken Fane survey stone",
		"action": "Recover Iven’s survey lamp in the Sunken Fane",
		"prompt": "Take the survey lamp",
		"speaker": "Iven’s note",
		"message": "The arch opened before I lit the lamp. The flood plate flashed out of order. Raise the lamp to the plate before you cross. If one line burns blue, that’s the side the water’s coming from.",
		"next": FANE_FLOODMARK,
	},
	FANE_FLOODMARK: {
		"chapter": 1, "space": "fane", "site": "sunken_fane",
		"checkpoint": "sunken_fane",
		"name": "Fane flood plate",
		"action": "Read the flood plate with Iven’s lamp",
		"prompt": "Light the flood plate",
		"speaker": "",
		"message": "The seaward line burns blue. The river mark stays dark. Water is coming into the Fane from the wrong side of the arch.",
		"next": FANE_THRESHOLD,
	},
	FANE_THRESHOLD: {
		"chapter": 1, "space": "fane", "site": "sunken_fane",
		"name": "Fane arch",
		"action": "Cross the Fane arch to follow Iven",
		"prompt": "Raise the lamp and cross",
		"speaker": "",
		"message": "Beyond the arch, the survey lamps fade into the dark.",
		"destination": "hush",
		"next": HUSH_LAMP_FOCUS,
	},
	HUSH_LAMP_FOCUS: {
		"chapter": 1, "space": "hush", "site": "sunken_fane",
		"checkpoint": "entry",
		"name": "Hush survey prism",
		"action": "Aim the survey prism to find Iven’s light",
		"prompt": "Aim the survey prism",
		"speaker": "",
		"message": "A thread of light catches on a lamp beyond the black water. Someone is still tending it.",
		"next": HUSH_KEEPER,
	},
	HUSH_KEEPER: {
		"chapter": 1, "space": "hush", "site": "sunken_fane",
		"name": "Iven in the Hush",
		"action": "Reach Iven’s shelter in the Hush",
		"prompt": "Speak to Iven",
		"speaker": "Iven",
		"message": "I can see the Tidewatch boats through the far arch. Every swell pushes a little more seawater in here. I’ll keep this gate shut as long as I can. Tell Captain Rusk to clear the harbour. He’ll know the stair down to the sea gate.",
		"next": HUSH_RETURN,
	},
	HUSH_RETURN: {
		"chapter": 1, "space": "hush", "site": "sunken_fane",
		"name": "Return arch",
		"action": "Return through the arch to the Sunken Fane",
		"prompt": "Return to the Sunken Fane",
		"speaker": "",
		"message": "The arch closes behind you. Follow the coast road from the Fane steps.",
		"destination": "fane",
		"next": TIDEWATCH,
	},
	TIDEWATCH: {
		"chapter": 1, "space": "surface", "site": "tidewatch",
		"name": "Captain Rusk at Tidewatch",
		"action": "Warn Captain Rusk at Tidewatch",
		"prompt": "Warn Captain Rusk",
		"speaker": "Captain Rusk",
		"message": "We blamed the flooded cellar on bad mortar. I’ll ring the bell and get the crews uphill. Take the old watchhouse stair to the sea gate and drop the shutter. I’ll keep the stair clear for you.",
		"next": SEA_GATE_SHUTTER,
	},
	SEA_GATE_SHUTTER: {
		"chapter": 2, "space": "sea_gate", "site": "sea_gate",
		"name": "Tidal gate wheel",
		"action": "Close the tidal shutter under Tidewatch",
		"prompt": "Close the tidal shutter",
		"speaker": "",
		"message": "The shutter drops. The seawater stops coming in. The trapped water begins to hammer on the landward wall.",
		"next": SEA_GATE_SPILLWAY,
	},
	SEA_GATE_SPILLWAY: {
		"chapter": 2, "space": "sea_gate", "site": "sea_gate",
		"name": "Spillway survey",
		"action": "Find a safe outlet on the spillway survey",
		"prompt": "Read the spillway survey",
		"speaker": "Tidewatch spillway survey",
		"message": "To drain the high sluice, ready the relief line from the coast inland. Start at the Saltfen Causeway. Read the measuring staff before clearing the outfall. Diverting the flow too early will send it under the houses at Mirecross.",
		"next": CAUSEWAY_STAFF,
	},
	CAUSEWAY_STAFF: {
		"chapter": 2, "space": "surface", "site": "saltfen_causeway",
		"checkpoint": "saltfen_causeway",
		"name": "Saltfen measuring staff",
		"action": "Check the water level at Saltfen Causeway",
		"prompt": "Read the measuring staff",
		"speaker": "",
		"message": "The water sits below the red notch. The reed bed can take the relief flow. The outfall is still shut.",
		"next": CAUSEWAY_OUTFALL,
	},
	CAUSEWAY_OUTFALL: {
		"chapter": 2, "space": "surface", "site": "saltfen_causeway",
		"checkpoint": "saltfen_causeway",
		"name": "Saltfen reed-bed outfall",
		"action": "Open the outfall into the Saltfen reed bed",
		"prompt": "Open the reed-bed outfall",
		"speaker": "",
		"message": "The outfall opens into the low reeds. Its plate names the next control at Mirecross. With this outlet open, the village can safely divert the flow.",
		"next": MIRECROSS_PILOT,
	},
	MIRECROSS_PILOT: {
		"chapter": 2, "space": "surface", "site": "mirecross",
		"checkpoint": "mirecross",
		"name": "Mirecross pilot gate",
		"action": "Divert the Mirecross pilot channel into the reeds",
		"prompt": "Set the pilot gate to the reed bed",
		"speaker": "",
		"message": "Water turns away from the houses. The frame shudders, then settles. The forest feeder is still holding back the relief line. Its grate lies among the flood marks in Larchglass Grove.",
		"next": LARCHGLASS_JAM,
	},
	LARCHGLASS_JAM: {
		"chapter": 2, "space": "surface", "site": "larchglass_grove",
		"checkpoint": "larchglass_grove",
		"name": "Larchglass intake grate",
		"action": "Clear the jam from the Larchglass intake",
		"prompt": "Free the intake grate",
		"speaker": "",
		"message": "The pine wreckage comes loose from the bars. The feeder lever can travel again.",
		"next": LARCHGLASS_FEEDER,
	},
	LARCHGLASS_FEEDER: {
		"chapter": 2, "space": "surface", "site": "larchglass_grove",
		"checkpoint": "larchglass_grove",
		"name": "Larchglass feeder gate",
		"action": "Open the Larchglass feeder",
		"prompt": "Raise the feeder gate",
		"speaker": "",
		"message": "A steady current runs below the flood-marked trees. The relief line is open as far as Stillmere. Prepare the dam brake on the western shore so the surge passes beneath the lake instead of through it.",
		"next": STILLMERE_BYPASS,
	},
	STILLMERE_BYPASS: {
		"chapter": 3, "space": "surface", "site": "stillmere_outlook",
		"checkpoint": "stillmere_outlook",
		"name": "Stillmere dam bypass",
		"action": "Open the bypass on Stillmere’s west shore",
		"prompt": "Open the dam bypass",
		"speaker": "",
		"message": "The bypass carries the current below the dam. With the load off the brake, you can lock it in place.",
		"next": STILLMERE_BRAKE,
	},
	STILLMERE_BRAKE: {
		"chapter": 3, "space": "surface", "site": "stillmere_outlook",
		"checkpoint": "stillmere_outlook",
		"name": "Stillmere dam brake",
		"action": "Lock the Stillmere brake against the surge",
		"prompt": "Lock the dam brake",
		"speaker": "",
		"message": "The brake catches. The pressure gallery below the lookout is safe to enter. Ready its intake before feeding the relief line.",
		"next": PRESSURE_GALLERY_INTAKE,
	},
	PRESSURE_GALLERY_INTAKE: {
		"chapter": 3, "space": "pressure_gallery", "site": "stillmere_outlook",
		"checkpoint": "intake_checkpoint",
		"name": "Stillmere intake glass",
		"action": "Bring a steady feed to the gallery’s intake glass",
		"prompt": "Verify the intake feed",
		"speaker": "",
		"message": "Clear water fills the glass. The first bulkhead lifts, exposing the walk down to the counterweights.",
		"next": PRESSURE_GALLERY_BALANCE,
	},
	PRESSURE_GALLERY_BALANCE: {
		"chapter": 3, "space": "pressure_gallery", "site": "stillmere_outlook",
		"checkpoint": "balance_checkpoint",
		"name": "Stillmere counterweight scale",
		"action": "Balance the counterweights to raise the outlet bulkhead",
		"prompt": "Release the balanced gate",
		"speaker": "",
		"message": "The beam lies level. The second bulkhead rises over the path to the relief outlet.",
		"next": PRESSURE_GALLERY_DELIVERY,
	},
	PRESSURE_GALLERY_DELIVERY: {
		"chapter": 3, "space": "pressure_gallery", "site": "stillmere_outlook",
		"checkpoint": "delivery_checkpoint",
		"name": "Stillmere outlet test",
		"action": "Prove the relief line carries water beneath Stillmere",
		"prompt": "Test the relief outlet",
		"speaker": "",
		"message": "The relief line takes the test flow. The service ladder leads back to the lookout. At Reedharbor, check that the lake depth held steady.",
		"next": REEDHARBOR_SOUNDING,
	},
	REEDHARBOR_SOUNDING: {
		"chapter": 3, "space": "surface", "site": "reedharbor",
		"checkpoint": "reedharbor",
		"name": "Reedharbor sounding pier",
		"action": "Check the lake depth at Reedharbor’s sounding pier",
		"prompt": "Lower the sounding weight",
		"speaker": "",
		"message": "The weight returns at the normal mark. The relief flow is passing below Stillmere. The way is clear to drain the Hush. Follow the high road to the Headworks, where Iven’s far arch should be.",
		"next": HEADWORKS_THRESHOLD,
	},
	HEADWORKS_THRESHOLD: {
		"chapter": 3, "space": "headworks", "site": "headworks",
		"name": "Highwater arch",
		"action": "Cross the Highwater arch to reach Iven",
		"prompt": "Raise the lamp and cross",
		"speaker": "",
		"message": "The lamp lights the high arch. Someone on the far terrace answers with a flash.",
		"destination": "headworks_hush",
		"next": HEADWORKS_HUSH_REFLECTOR,
	},
	HEADWORKS_HUSH_REFLECTOR: {
		"chapter": 3, "space": "headworks_hush", "site": "headworks",
		"checkpoint": "entry",
		"name": "Highwater survey reflector",
		"action": "Use the survey reflector to open a path to Iven",
		"prompt": "Aim the survey reflector",
		"speaker": "",
		"message": "The light reaches the receiving plate. A bypass opens above the drowned terraces.",
		"next": HEADWORKS_IVEN,
	},
	HEADWORKS_IVEN: {
		"chapter": 3, "space": "headworks_hush", "site": "headworks",
		"name": "Iven above the flood",
		"action": "Reach Iven beyond the drowned terraces",
		"prompt": "Call to Iven",
		"speaker": "Iven",
		"message": "The current turned when you set the lower gates. I can leave the arch now. I’ve seen this crossing get people home through worse than winter, but we can settle its fate on dry ground. Lead me back.",
		"next": HEADWORKS_RETURN,
	},
	HEADWORKS_RETURN: {
		"chapter": 3, "space": "headworks_hush", "site": "headworks",
		"name": "Highwater return arch",
		"action": "Bring Iven back through the high arch",
		"prompt": "Cross back with Iven",
		"speaker": "",
		"message": "Iven follows you through. Above the sluice, a relief valve rattles under the pressure.",
		"destination": "headworks",
		"next": HEADWORKS_RELIEF,
	},
	HEADWORKS_RELIEF: {
		"chapter": 3, "space": "headworks", "site": "headworks",
		"checkpoint": "headworks_threshold",
		"name": "Highwater relief valve",
		"action": "Release the pressure ahead of the upper sluice",
		"prompt": "Open the relief valve",
		"speaker": "",
		"message": "The valve hisses and steadies. The outlet is carrying the pressure. You can lift the upper sluice.",
		"next": HEADWORKS_SLUICE,
	},
	HEADWORKS_SLUICE: {
		"chapter": 3, "space": "headworks", "site": "headworks",
		"name": "Upper sluice controls",
		"action": "Drain the Hush through the upper sluice",
		"prompt": "Open the upper sluice",
		"speaker": "",
		"message": "The water drops below the terraces. The surge passes below Tidewatch and out to sea.",
		"next": HEADWORKS_CHARTER,
	},
	HEADWORKS_CHARTER: {
		"chapter": 3, "space": "headworks", "site": "headworks",
		"name": "Iven and the Highwater charter",
		"action": "Decide what becomes of the Highwater crossing",
		"prompt": "Speak to Iven about the charter",
		"speaker": "Iven",
		"message": "Under watch, the crossing could spare a sick traveller a winter on the passes. Retire it and the river stays clear without another keeper on duty.",
		"next": COMPLETE,
	},
}


static func new_record() -> Dictionary:
	return {"version": VERSION, "stage": WAYFARERS_REST}


static func valid(record: Variant) -> bool:
	if not record is Dictionary: return false
	var stage: Variant = record.get("stage")
	if not stage is String: return false
	var version: Variant = record.get("version")
	if version == 1: return stage == COMPLETE or stage in VERSION_1_STAGES
	if version != 2 and version != VERSION: return false
	if stage == COMPLETE: return CHARTERS.has(record.get("charter"))
	if record.has("charter"): return false
	return stage in VERSION_2_STAGES if version == 2 else STAGES.has(stage)


static func restore(record: Dictionary) -> Dictionary:
	var result := record.duplicate(true)
	if result.get("version") == 1:
		result.version = VERSION
		if result.stage == COMPLETE: result.stage = SEA_GATE_SHUTTER
		result.erase("charter")
	elif result.get("version") == 2:
		# Preserve the old checkpoint and resume from its current objective.
		result.version = VERSION
	return result


static func warned(record: Dictionary) -> bool:
	return finished(record) or STAGES.get(record.get("stage"), {}).get("chapter", 0) > 1


static func reaches_headworks(record: Dictionary) -> bool:
	return finished(record) or STAGES.get(record.get("stage"), {}).get("site") == "headworks"


static func can_reenter_fane_hush(record: Dictionary) -> bool:
	return record.get("stage") in [HUSH_LAMP_FOCUS, HUSH_KEEPER]


static func can_reenter_headworks_hush(record: Dictionary) -> bool:
	return record.get("stage") in [HEADWORKS_HUSH_REFLECTOR, HEADWORKS_IVEN]


static func has_lantern(record: Dictionary) -> bool:
	return record.get("stage") not in [WAYFARERS_REST, RELAY_TALLY, SUNKEN_FANE]


static func finished(record: Dictionary) -> bool:
	return record.get("stage") == COMPLETE


static func passed(current_stage: String, completed_stage: String) -> bool:
	var stage := completed_stage
	for _step in STAGES.size():
		if not STAGES.has(stage): return false
		stage = STAGES[stage].next
		if stage == current_stage: return true
	return false


static func objective(record: Dictionary) -> Dictionary:
	var id: Variant = record.get("stage")
	if not STAGES.has(id): return {}
	var stage: Dictionary = STAGES[id]
	return {
		"id": id, "space": stage.space, "site": stage.site, "name": stage.name,
		"action": stage.action, "input": "interact", "chapter": stage.chapter,
		"chapter_name": CHAPTERS[stage.chapter],
	}


static func prompt(id: String) -> String:
	return STAGES.get(id, {}).get("prompt", "")


static func act(record: Dictionary, id: String, charter: String = "") -> Dictionary:
	if not valid(record) or finished(record) or record.stage != id:
		return {"accepted": false, "message": ""}
	if id == HEADWORKS_CHARTER and not CHARTERS.has(charter):
		return {"accepted": false, "message": ""}
	var stage: Dictionary = STAGES[id]
	record.version = VERSION
	record.erase("charter")
	record.stage = stage.next
	var result := {"accepted": true, "message": stage.message, "speaker": stage.speaker}
	if stage.has("destination"): result.destination = stage.destination
	if stage.has("checkpoint"): result.checkpoint = stage.checkpoint
	if id == HEADWORKS_CHARTER:
		record.charter = charter
		result.message = CHARTERS[charter]
	return result
