extends RefCounted

const VERSION := 4
const WAYFARERS_REST := "wayfarers_rest"
const RELAY_TALLY := "relay_tally"
const SUNKEN_FANE := "sunken_fane"
const FANE_FLOODMARK := "fane_floodmark"
const FANE_ARCHIVE_RECORD := "fane_archive_record"
const FANE_ARCH_PRESSURE := "fane_arch_pressure"
const FANE_THRESHOLD := "fane_threshold"
const HUSH_LAMP_FOCUS := "hush_lamp_focus"
const HUSH_ECHO_TRIAL := "hush_echo_trial"
const HUSH_WATCH_BEACON := "hush_watch_beacon"
const HUSH_SHADOW_GUARD := "hush_shadow_guard"
const HUSH_KEEPER := "hush_keeper"
const HUSH_RETURN := "hush_return"
const TIDEWATCH := "tidewatch"
const SEA_GATE_PRIME := "sea_gate_prime"
const SEA_GATE_SHUTTER := "sea_gate_shutter"
const SEA_GATE_TEST := "sea_gate_test"
const SEA_GATE_DISPATCH := "sea_gate_dispatch"
const SEA_GATE_SPILLWAY := "sea_gate_spillway"
const CAUSEWAY_STAFF := "causeway_staff"
const CAUSEWAY_OUTFALL := "causeway_outfall"
const MIRECROSS_PILOT := "mirecross_pilot"
const LARCHGLASS_JAM := "larchglass_jam"
const LARCHGLASS_FEEDER := "larchglass_feeder"
const STILLMERE_BYPASS := "stillmere_bypass"
const STILLMERE_BRAKE := "stillmere_brake"
const PRESSURE_GALLERY_INTAKE := "pressure_gallery_intake"
const PRESSURE_GALLERY_BRIDGE := "pressure_gallery_bridge"
const PRESSURE_GALLERY_BALANCE := "pressure_gallery_balance"
const PRESSURE_GALLERY_DELIVERY := "pressure_gallery_delivery"
const REEDHARBOR_SOUNDING := "reedharbor_sounding"
const HEADWORKS_THRESHOLD := "headworks_threshold"
const HEADWORKS_HUSH_REFLECTOR := "headworks_hush_reflector"
const HEADWORKS_HUSH_SIGNAL := "headworks_hush_signal"
const HEADWORKS_HUSH_WARD := "headworks_hush_ward"
const HEADWORKS_IVEN := "headworks_iven"
const HEADWORKS_HUSH_EXTRACT := "headworks_hush_extract"
const HEADWORKS_RETURN := "headworks_return"
const HEADWORKS_RELIEF := "headworks_relief"
const HEADWORKS_SLUICE_TEST := "headworks_sluice_test"
const HEADWORKS_SLUICE := "headworks_sluice"
const HEADWORKS_CHARTER := "headworks_charter"
const COMPLETE := "complete"

# Keep saved stage IDs stable. Rooms advance on a defeat or a crossing,
# with explicit interaction reserved for story beats, gates and travel.
const GUARDS := {
	FANE_ARCHIVE_RECORD: "skirmisher", FANE_ARCH_PRESSURE: "charger",
	HUSH_LAMP_FOCUS: "wraith", HUSH_ECHO_TRIAL: "goblin",
	SEA_GATE_PRIME: "skirmisher", SEA_GATE_DISPATCH: "ogre",
	PRESSURE_GALLERY_INTAKE: "goblin", PRESSURE_GALLERY_BRIDGE: "skirmisher",
	PRESSURE_GALLERY_BALANCE: "wraith",
	PRESSURE_GALLERY_DELIVERY: "charger", HEADWORKS_HUSH_REFLECTOR: "skirmisher",
	HEADWORKS_SLUICE_TEST: "ogre",
}
const CROSSINGS := [FANE_FLOODMARK, HUSH_WATCH_BEACON, SEA_GATE_TEST,
	HEADWORKS_HUSH_SIGNAL, HEADWORKS_HUSH_EXTRACT, HEADWORKS_RELIEF]

const CHAPTERS := {
	1: "The Absent Keeper",
	2: "The Drowned Come Calling",
	3: "One Knock for Home",
}
const ENDING_TITLE := "Main quest complete"
const CHARTERS := {
	"watch": "Iven hangs two lamps at the arch. No one will keep watch alone again.\n\nTwo knocks at the inn. One in reply. Then the scrape of a second chair.",
	"seal": "Iven slides the iron bar home. The last keeper walks down the mountain.\n\nAt the inn, Mara has him in her arms before he can knock twice.",
}

const VERSION_1_STAGES := [WAYFARERS_REST, SUNKEN_FANE, FANE_THRESHOLD,
	HUSH_KEEPER, HUSH_RETURN, TIDEWATCH]
const VERSION_2_STAGES := VERSION_1_STAGES + [SEA_GATE_SHUTTER, SEA_GATE_SPILLWAY,
	HEADWORKS_THRESHOLD, HEADWORKS_IVEN, HEADWORKS_RETURN, HEADWORKS_SLUICE, HEADWORKS_CHARTER]

const VERSION_3_STAGES := VERSION_2_STAGES + [
	RELAY_TALLY, FANE_FLOODMARK, HUSH_LAMP_FOCUS, CAUSEWAY_STAFF, CAUSEWAY_OUTFALL,
	MIRECROSS_PILOT, LARCHGLASS_JAM, LARCHGLASS_FEEDER, STILLMERE_BYPASS, STILLMERE_BRAKE,
	PRESSURE_GALLERY_INTAKE, PRESSURE_GALLERY_BALANCE, PRESSURE_GALLERY_DELIVERY,
	REEDHARBOR_SOUNDING, HEADWORKS_HUSH_REFLECTOR, HEADWORKS_RELIEF,
]

const STAGES := {
	WAYFARERS_REST: {
		"chapter": 1, "space": "surface", "site": "wayfarers_rest",
		"name": "Mara at Wayfarer’s Rest",
		"action": "Speak to Mara at Wayfarer’s Rest",
		"prompt": "Speak to Mara",
		"speaker": "Mara",
		"message": "My brother Iven knocks twice for supper. I knock once for ‘come in’. He hasn’t come back from Alder Bridge.\n\nLast night it came from the well. Will you answer?",
		"next": RELAY_TALLY,
	},
	RELAY_TALLY: {
		"chapter": 1, "space": "surface", "site": "river_bridge",
		"checkpoint": "river_bridge",
		"name": "Alder Bridge tally",
		"action": "Read Iven’s last tally at Alder Bridge",
		"prompt": "Read the bridge tally",
		"speaker": "Iven’s tally",
		"message": "Three lamps on the bank. Four in the water. The fourth is moving upstream. I’m following it to the Sunken Fane.",
		"next": SUNKEN_FANE,
	},
	SUNKEN_FANE: {
		"chapter": 1, "space": "fane", "site": "sunken_fane",
		"name": "Sunken Fane survey stone",
		"action": "Recover Iven’s survey lamp in the Sunken Fane",
		"prompt": "Take the survey lamp",
		"speaker": "Iven’s note",
		"message": "Raise my lamp south of this table. There’s a room the water forgot. If you hear Mara calling in the Hush, remember she’s safe at the inn.",
		"next": FANE_FLOODMARK,
	},
	FANE_FLOODMARK: {
		"chapter": 1, "space": "fane", "site": "sunken_fane",
		"checkpoint": "sunken_fane",
		"name": "Flood marks",
		"action": "Follow the flood marks through the east doorway",
		"prompt": "",
		"speaker": "",
		"message": "Small wet footprints climb the wall.",
		"next": FANE_ARCHIVE_RECORD,
	},
	FANE_ARCHIVE_RECORD: {
		"chapter": 1, "space": "fane", "site": "sunken_fane",
		"checkpoint": "fane_archive_record",
		"name": "East archive",
		"action": "Take the east passage and defeat the archive guard",
		"prompt": "",
		"speaker": "",
		"message": "Salt water seeps from the books.",
		"next": FANE_ARCH_PRESSURE,
	},
	FANE_ARCH_PRESSURE: {
		"chapter": 1, "space": "fane", "site": "sunken_fane",
		"checkpoint": "fane_arch_pressure",
		"name": "Arch approach",
		"action": "Defeat the guard on the way to the Fane arch",
		"prompt": "",
		"speaker": "",
		"message": "The arch opens in your lamplight.",
		"next": FANE_THRESHOLD,
	},
	FANE_THRESHOLD: {
		"chapter": 1, "space": "fane", "site": "sunken_fane",
		"name": "Fane arch",
		"action": "Cross the Fane arch to follow Iven",
		"prompt": "Raise the lamp and cross",
		"speaker": "",
		"message": "From the dark, in Mara’s voice, ‘Come in.’",
		"destination": "hush",
		"next": HUSH_LAMP_FOCUS,
	},
	HUSH_LAMP_FOCUS: {
		"chapter": 1, "space": "hush", "site": "sunken_fane",
		"checkpoint": "entry",
		"name": "Candle Marsh",
		"action": "Follow the lamps across the marsh and defeat the wraith",
		"prompt": "",
		"speaker": "",
		"message": "A bell tolls under the marsh.",
		"next": HUSH_ECHO_TRIAL,
	},
	HUSH_ECHO_TRIAL: {
		"chapter": 1, "space": "hush", "site": "sunken_fane",
		"checkpoint": "hush_echo_trial",
		"name": "Low Bell ruins",
		"action": "Defeat the Hollowed at the ruined bell",
		"prompt": "",
		"speaker": "",
		"message": "The bell has no tongue.",
		"next": HUSH_WATCH_BEACON,
	},
	HUSH_WATCH_BEACON: {
		"chapter": 1, "space": "hush", "site": "sunken_fane",
		"checkpoint": "hush_watch_beacon",
		"name": "Keeper’s beacon",
		"action": "Cross the walkway to the beacon on the east bank",
		"prompt": "",
		"speaker": "",
		"message": "The Drowned Watcher rises.",
		"next": HUSH_SHADOW_GUARD,
	},
	HUSH_SHADOW_GUARD: {
		"chapter": 1, "space": "hush", "site": "sunken_fane",
		"checkpoint": "hush_shadow_guard",
		"name": "Drowned Watcher",
		"action": "Dodge the Drowned Watcher’s surge and strike its open core",
		"prompt": "",
		"speaker": "",
		"message": "Two knocks from the shelter.",
		"next": HUSH_KEEPER,
	},
	HUSH_KEEPER: {
		"chapter": 1, "space": "hush", "site": "sunken_fane",
		"name": "Iven in the Hush",
		"action": "Speak to Iven at his shelter in the Hush",
		"prompt": "Speak to Iven",
		"speaker": "Iven",
		"message": "The Flood Warden led that child home. Now the drowned follow its light. The sea comes with them.\n\nI’ll hold the arch. Warn Captain Rusk at Tidewatch.",
		"next": HUSH_RETURN,
	},
	HUSH_RETURN: {
		"chapter": 1, "space": "hush", "site": "sunken_fane",
		"name": "Keeper’s reflection",
		"action": "Step through Iven’s reflection to the Fane stairs",
		"prompt": "Cross Iven’s reflection",
		"speaker": "",
		"message": "Iven’s reflection stays behind to help him push.",
		"destination": "fane",
		"next": TIDEWATCH,
	},
	TIDEWATCH: {
		"chapter": 1, "space": "surface", "site": "tidewatch",
		"name": "Captain Rusk at Tidewatch",
		"action": "Warn Captain Rusk at Tidewatch",
		"prompt": "Warn Captain Rusk",
		"speaker": "Captain Rusk",
		"message": "My father’s down there asking for his boots. We buried him in them.\n\nI’ll get the crews uphill. You shut the sea gate.",
		"next": SEA_GATE_PRIME,
	},
	SEA_GATE_PRIME: {
		"chapter": 2, "space": "sea_gate", "site": "sea_gate",
		"checkpoint": "entry",
		"name": "Forebay",
		"action": "Defeat the Hollowed in the forebay below Tidewatch",
		"prompt": "",
		"speaker": "",
		"message": "The shutter wheel spins backwards.",
		"next": SEA_GATE_SHUTTER,
	},
	SEA_GATE_SHUTTER: {
		"chapter": 2, "space": "sea_gate", "site": "sea_gate",
		"name": "Tidal gate wheel",
		"action": "Close the tidal shutter under Tidewatch",
		"prompt": "Close the tidal shutter",
		"speaker": "",
		"message": "On the far side of the shutter, a man is still asking for his boots.",
		"next": SEA_GATE_TEST,
	},
	SEA_GATE_TEST: {
		"chapter": 2, "space": "sea_gate", "site": "sea_gate",
		"checkpoint": "sea_gate_shutter",
		"name": "Tide piers",
		"action": "Cross the wooden tide piers north of the shutter",
		"prompt": "",
		"speaker": "",
		"message": "Heavy footsteps shake the piers.",
		"next": SEA_GATE_DISPATCH,
	},
	SEA_GATE_DISPATCH: {
		"chapter": 2, "space": "sea_gate", "site": "sea_gate",
		"checkpoint": "sea_gate_dispatch",
		"name": "Spillway",
		"action": "Defeat the spillway guard to reach the survey cabinet",
		"prompt": "",
		"speaker": "",
		"message": "A map lies dry inside the cabinet.",
		"next": SEA_GATE_SPILLWAY,
	},
	SEA_GATE_SPILLWAY: {
		"chapter": 2, "space": "sea_gate", "site": "sea_gate",
		"name": "Spillway survey",
		"action": "Read the survey in the spillway cabinet",
		"prompt": "Read the spillway survey",
		"speaker": "Spillway map",
		"message": "To drain the Hush, give the water a safe path to sea. Start in the reeds at Saltfen. Spare the houses at Mirecross.",
		"next": CAUSEWAY_STAFF,
	},
	CAUSEWAY_STAFF: {
		"chapter": 2, "space": "surface", "site": "saltfen_causeway",
		"checkpoint": "saltfen_causeway",
		"name": "Saltfen measuring staff",
		"action": "Check the water level at Saltfen Causeway",
		"prompt": "Read the measuring staff",
		"speaker": "",
		"message": "Below the red notch. The fourth lamp hangs upside down over the outfall.",
		"next": CAUSEWAY_OUTFALL,
	},
	CAUSEWAY_OUTFALL: {
		"chapter": 2, "space": "surface", "site": "saltfen_causeway",
		"checkpoint": "saltfen_causeway",
		"name": "Saltfen reed-bed outfall",
		"action": "Open the outfall into the Saltfen reed bed",
		"prompt": "Open the reed-bed outfall",
		"speaker": "",
		"message": "The reeds bend. Hundreds of voices draw breath.",
		"next": MIRECROSS_PILOT,
	},
	MIRECROSS_PILOT: {
		"chapter": 2, "space": "surface", "site": "mirecross",
		"checkpoint": "mirecross",
		"name": "Mirecross pilot gate",
		"action": "Save the families at the Mirecross pilot gate",
		"prompt": "Choose how to save Mirecross",
		"speaker": "Nole Reedcutter",
		"message": "The last of them are off the roof. Listen to that dog. Barked his head off till all four paws touched dry road.",
		"next": LARCHGLASS_JAM,
	},
	LARCHGLASS_JAM: {
		"chapter": 2, "space": "surface", "site": "larchglass_grove",
		"checkpoint": "larchglass_grove",
		"name": "Larchglass intake grate",
		"action": "Clear the jam from the Larchglass intake",
		"prompt": "Free the intake grate",
		"speaker": "",
		"message": "I keep a brass key from the pine branch. Its tag reads ‘Reedharbor · Mending Room’.",
		"next": LARCHGLASS_FEEDER,
	},
	LARCHGLASS_FEEDER: {
		"chapter": 2, "space": "surface", "site": "larchglass_grove",
		"checkpoint": "larchglass_grove",
		"name": "Larchglass feeder gate",
		"action": "Open the Larchglass feeder",
		"prompt": "Raise the feeder gate",
		"speaker": "",
		"message": "Two knocks inside your lamp. Iven’s still holding on.",
		"next": STILLMERE_BYPASS,
	},
	STILLMERE_BYPASS: {
		"chapter": 3, "space": "surface", "site": "stillmere_outlook",
		"checkpoint": "stillmere_outlook",
		"name": "Stillmere dam bypass",
		"action": "Open the bypass on Stillmere’s west shore",
		"prompt": "Open the dam bypass",
		"speaker": "",
		"message": "A current stirs beneath the dam. The lake above stays still.",
		"next": STILLMERE_BRAKE,
	},
	STILLMERE_BRAKE: {
		"chapter": 3, "space": "surface", "site": "stillmere_outlook",
		"checkpoint": "stillmere_outlook",
		"name": "Stillmere dam brake",
		"action": "Lock the Stillmere brake against the surge",
		"prompt": "Lock the dam brake",
		"speaker": "",
		"message": "The brake bites. Something below starts pounding on the doors.",
		"next": PRESSURE_GALLERY_INTAKE,
	},
	PRESSURE_GALLERY_INTAKE: {
		"chapter": 3, "space": "pressure_gallery", "site": "stillmere_outlook",
		"checkpoint": "intake_checkpoint",
		"name": "Intake hall",
		"action": "Follow either rim of the intake hall and defeat the guard",
		"prompt": "",
		"speaker": "",
		"message": "The first door lifts.",
		"next": PRESSURE_GALLERY_BRIDGE,
	},
	PRESSURE_GALLERY_BRIDGE: {
		"chapter": 3, "space": "pressure_gallery", "site": "stillmere_outlook",
		"checkpoint": "bridge_checkpoint",
		"name": "Suspended bridge",
		"action": "Defeat the sentry on the suspended bridge",
		"prompt": "",
		"speaker": "",
		"message": "Iven’s voice echoes up the shaft. ‘Hurry.’",
		"next": PRESSURE_GALLERY_BALANCE,
	},
	PRESSURE_GALLERY_BALANCE: {
		"chapter": 3, "space": "pressure_gallery", "site": "stillmere_outlook",
		"checkpoint": "balance_checkpoint",
		"name": "Counterweight basin",
		"action": "Cross the counterweight basin and defeat the wraith",
		"prompt": "",
		"speaker": "",
		"message": "A hundred voices try the word.",
		"next": PRESSURE_GALLERY_DELIVERY,
	},
	PRESSURE_GALLERY_DELIVERY: {
		"chapter": 3, "space": "pressure_gallery", "site": "stillmere_outlook",
		"checkpoint": "delivery_checkpoint",
		"name": "Relief outlet",
		"action": "Defeat the last guard on the outlet deck",
		"prompt": "",
		"speaker": "",
		"message": "The flood runs safely under the lake.",
		"next": REEDHARBOR_SOUNDING,
	},
	REEDHARBOR_SOUNDING: {
		"chapter": 3, "space": "surface", "site": "reedharbor",
		"checkpoint": "reedharbor",
		"name": "Reedharbor sounding pier",
		"action": "Check the lake depth at Reedharbor’s sounding pier",
		"prompt": "Lower the sounding weight",
		"speaker": "Mara, through the line",
		"message": "Two knocks. The second barely stirs your hand. A firm tap answers.\n\n‘I hear him too. All the wells run together. Bring him home.’",
		"next": HEADWORKS_THRESHOLD,
	},
	HEADWORKS_THRESHOLD: {
		"chapter": 3, "space": "headworks", "site": "headworks",
		"name": "Highwater arch",
		"action": "Cross the Highwater arch to reach Iven",
		"prompt": "Raise the lamp and cross",
		"speaker": "",
		"message": "Every door in the valley is knocking.",
		"destination": "headworks_hush",
		"next": HEADWORKS_HUSH_REFLECTOR,
	},
	HEADWORKS_HUSH_REFLECTOR: {
		"chapter": 3, "space": "headworks_hush", "site": "headworks",
		"checkpoint": "entry",
		"name": "Drowned Court",
		"action": "Defeat the Hollowed in the Drowned Court",
		"prompt": "",
		"speaker": "",
		"message": "Beyond the court, one lamp still burns.",
		"next": HEADWORKS_HUSH_SIGNAL,
	},
	HEADWORKS_HUSH_SIGNAL: {
		"chapter": 3, "space": "headworks_hush", "site": "headworks",
		"checkpoint": "headworks_hush_signal",
		"name": "Watch platform",
		"action": "Cross the watch platform to reach Iven’s refuge",
		"prompt": "",
		"speaker": "",
		"message": "The Flood Warden answers Iven’s knock.",
		"next": HEADWORKS_HUSH_WARD,
	},
	HEADWORKS_HUSH_WARD: {
		"chapter": 3, "space": "headworks_hush", "site": "headworks",
		"checkpoint": "headworks_hush_ward",
		"name": "Flood Warden",
		"action": "Dodge the Flood Warden’s attacks and strike its open core",
		"prompt": "",
		"speaker": "",
		"message": "The Warden breaks. One voice is left.",
		"next": HEADWORKS_IVEN,
	},
	HEADWORKS_IVEN: {
		"chapter": 3, "space": "headworks_hush", "site": "headworks",
		"name": "Iven above the flood",
		"action": "Speak to Iven beyond the drowned terraces",
		"prompt": "Speak to Iven",
		"speaker": "Iven",
		"message": "I heard my sister grow old in here. Every night she called me in for supper.\n\nHelp me get back. We’ve still got a sea to send home.",
		"next": HEADWORKS_HUSH_EXTRACT,
	},
	HEADWORKS_HUSH_EXTRACT: {
		"chapter": 3, "space": "headworks_hush", "site": "headworks",
		"checkpoint": "headworks_iven",
		"name": "East landing",
		"action": "Cross the south bridge with Iven to the east landing",
		"prompt": "",
		"speaker": "",
		"message": "Iven runs ahead to the arch.",
		"next": HEADWORKS_RETURN,
	},
	HEADWORKS_RETURN: {
		"chapter": 3, "space": "headworks_hush", "site": "headworks",
		"name": "Highwater return arch",
		"action": "Bring Iven back through the high arch",
		"prompt": "Cross back with Iven",
		"speaker": "",
		"message": "The arch buckles. The flood is coming through.",
		"destination": "headworks",
		"next": HEADWORKS_RELIEF,
	},
	HEADWORKS_RELIEF: {
		"chapter": 3, "space": "headworks", "site": "headworks",
		"checkpoint": "headworks_relief",
		"name": "Lower walk",
		"action": "Descend either ramp to the sluice deck",
		"prompt": "",
		"speaker": "",
		"message": "The last of the Hollowed guards the wheel.",
		"next": HEADWORKS_SLUICE_TEST,
	},
	HEADWORKS_SLUICE_TEST: {
		"chapter": 3, "space": "headworks", "site": "headworks",
		"checkpoint": "headworks_sluice_test",
		"name": "Lower sluice deck",
		"action": "Defeat the guard on the lower sluice deck",
		"prompt": "",
		"speaker": "",
		"message": "Iven knocks twice on the iron rail.",
		"next": HEADWORKS_SLUICE,
	},
	HEADWORKS_SLUICE: {
		"chapter": 3, "space": "headworks", "site": "headworks",
		"name": "Upper sluice controls",
		"action": "Drain the Hush through the upper sluice",
		"prompt": "Knock once and open the sluice",
		"speaker": "",
		"message": "One knock. The valley shakes as the sea goes home.",
		"next": HEADWORKS_CHARTER,
	},
	HEADWORKS_CHARTER: {
		"chapter": 3, "space": "headworks", "site": "headworks",
		"name": "Iven and the Highwater charter",
		"action": "Speak to Iven and decide the crossing’s fate",
		"prompt": "Speak to Iven about the arch",
		"speaker": "Iven",
		"message": "Mara sent word. ‘I’ll share the watch. I won’t bury you in it.’ Keep the arch open or seal it for good?",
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
	if version != 2 and version != 3 and version != VERSION: return false
	if stage == COMPLETE: return CHARTERS.has(record.get("charter"))
	if record.has("charter"): return false
	if version == 2: return stage in VERSION_2_STAGES
	if version == 3: return stage in VERSION_3_STAGES
	return STAGES.has(stage)


static func restore(record: Dictionary) -> Dictionary:
	var result := record.duplicate(true)
	var version: Variant = record.get("version")
	if version == 1:
		result.version = VERSION
		if result.stage == COMPLETE: result.stage = SEA_GATE_SHUTTER
		result.erase("charter")
	elif version == 2 or version == 3:
		# Preserve the old checkpoint and resume from its current objective.
		result.version = VERSION
	return result


static func warned(record: Dictionary) -> bool:
	return finished(record) or STAGES.get(record.get("stage"), {}).get("chapter", 0) > 1


static func reaches_headworks(record: Dictionary) -> bool:
	return finished(record) or STAGES.get(record.get("stage"), {}).get("site") == "headworks"


static func can_reenter_fane_hush(record: Dictionary) -> bool:
	return record.get("stage") in [HUSH_LAMP_FOCUS, HUSH_ECHO_TRIAL, HUSH_WATCH_BEACON, HUSH_SHADOW_GUARD, HUSH_KEEPER]


static func can_reenter_headworks_hush(record: Dictionary) -> bool:
	return record.get("stage") in [HEADWORKS_HUSH_REFLECTOR, HEADWORKS_HUSH_SIGNAL, HEADWORKS_HUSH_WARD, HEADWORKS_IVEN, HEADWORKS_HUSH_EXTRACT]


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


# A single reminder for players returning from a detour or an older checkpoint.
static func reminder(stage: String) -> String:
	if stage == HEADWORKS_CHARTER: return "Iven is safe. The valley is dry."
	if passed(stage, HEADWORKS_IVEN): return "Iven is free. The sea is trapped in the Hush."
	if passed(stage, REEDHARBOR_SOUNDING): return "The water has a way out. Now Iven needs one."
	if passed(stage, SEA_GATE_SPILLWAY): return "Iven holds back the sea. Give it a safe way out."
	if passed(stage, HUSH_KEEPER): return "The drowned are coming home to Tidewatch."
	if passed(stage, WAYFARERS_REST): return "Mara heard Iven’s knock from the well."
	return ""


static func homecoming(id: String, charter: String) -> String:
	if id == "local_tidewatch":
		return "I took a pair of boots out to the reef. When I got back, the tide had left me a perfectly good hat."
	if id == "local_wayfarers_rest":
		if charter == "watch":
			return "I take the watch with him on Fridays. We play cards. You’d think a man who counts for a living would be better at it."
		return "My brother’s taken up baking. Knocks twice on the bottom of every loaf. I still tap the table back."
	return ""


static func objective(record: Dictionary) -> Dictionary:
	var id: Variant = record.get("stage")
	if not STAGES.has(id): return {}
	var stage: Dictionary = STAGES[id]
	return {
		"id": id, "space": stage.space, "site": stage.site, "name": stage.name,
		"action": stage.action, "input": "" if automatic(id) else "interact", "chapter": stage.chapter,
		"chapter_name": CHAPTERS[stage.chapter],
	}


static func automatic(id: String) -> bool:
	return GUARDS.has(id) or id in CROSSINGS or id in [HUSH_SHADOW_GUARD, HEADWORKS_HUSH_WARD]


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
		result.speaker = ENDING_TITLE
		result.message = CHARTERS[charter]
	return result
