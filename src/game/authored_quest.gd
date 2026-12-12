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
		"message": "The arch opened by itself. I left my lamp here. Follow the high-water mark to the archive. Watch the doorways. The Hollowed came through with the tide.",
		"next": FANE_FLOODMARK,
	},
	FANE_FLOODMARK: {
		"chapter": 1, "space": "fane", "site": "sunken_fane",
		"checkpoint": "sunken_fane",
		"name": "Flood marks",
		"action": "Follow the flood marks through the east doorway",
		"prompt": "",
		"speaker": "",
		"message": "The water came from the sea. A guard blocks the archive.",
		"next": FANE_ARCHIVE_RECORD,
	},
	FANE_ARCHIVE_RECORD: {
		"chapter": 1, "space": "fane", "site": "sunken_fane",
		"checkpoint": "fane_archive_record",
		"name": "East archive",
		"action": "Take the east passage and defeat the archive guard",
		"prompt": "",
		"speaker": "",
		"message": "The last flood came through the arch. A second guard stands in your way.",
		"next": FANE_ARCH_PRESSURE,
	},
	FANE_ARCH_PRESSURE: {
		"chapter": 1, "space": "fane", "site": "sunken_fane",
		"checkpoint": "fane_arch_pressure",
		"name": "Arch approach",
		"action": "Defeat the guard on the way to the Fane arch",
		"prompt": "",
		"speaker": "",
		"message": "The arch is clear. Take Iven’s lamp through.",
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
		"name": "Candle Marsh",
		"action": "Follow the lamps across the marsh and defeat the wraith",
		"prompt": "",
		"speaker": "",
		"message": "The path winds north to the ruined bell.",
		"next": HUSH_ECHO_TRIAL,
	},
	HUSH_ECHO_TRIAL: {
		"chapter": 1, "space": "hush", "site": "sunken_fane",
		"checkpoint": "hush_echo_trial",
		"name": "Low Bell ruins",
		"action": "Defeat the Hollowed at the ruined bell",
		"prompt": "",
		"speaker": "",
		"message": "East of the bell, a beacon shines over the water.",
		"next": HUSH_WATCH_BEACON,
	},
	HUSH_WATCH_BEACON: {
		"chapter": 1, "space": "hush", "site": "sunken_fane",
		"checkpoint": "hush_watch_beacon",
		"name": "Keeper’s beacon",
		"action": "Cross the walkway to the beacon on the east bank",
		"prompt": "",
		"speaker": "",
		"message": "The Drowned Watcher wakes. Dodge the warning, then strike its open core.",
		"next": HUSH_SHADOW_GUARD,
	},
	HUSH_SHADOW_GUARD: {
		"chapter": 1, "space": "hush", "site": "sunken_fane",
		"checkpoint": "hush_shadow_guard",
		"name": "Drowned Watcher",
		"action": "Dodge the Drowned Watcher’s surge and strike its open core",
		"prompt": "",
		"speaker": "",
		"message": "The watcher sinks. Iven calls from his shelter.",
		"next": HUSH_KEEPER,
	},
	HUSH_KEEPER: {
		"chapter": 1, "space": "hush", "site": "sunken_fane",
		"name": "Iven in the Hush",
		"action": "Reach Iven’s shelter in the Hush",
		"prompt": "Speak to Iven",
		"speaker": "Iven",
		"message": "I can see the Tidewatch boats through the far arch. Every swell pushes a little more seawater in here. I’ll keep this gate shut as long as I can. Take the path through my reflection back to the Fane stairs. Tell Captain Rusk to clear the harbour.",
		"next": HUSH_RETURN,
	},
	HUSH_RETURN: {
		"chapter": 1, "space": "hush", "site": "sunken_fane",
		"name": "Keeper’s reflection",
		"action": "Cross Iven’s reflection to the Sunken Fane stairs",
		"prompt": "Cross Iven’s reflection",
		"speaker": "",
		"message": "The reflection closes behind you. Follow the coast road from the Fane steps.",
		"destination": "fane",
		"next": TIDEWATCH,
	},
	TIDEWATCH: {
		"chapter": 1, "space": "surface", "site": "tidewatch",
		"name": "Captain Rusk at Tidewatch",
		"action": "Warn Captain Rusk at Tidewatch",
		"prompt": "Warn Captain Rusk",
		"speaker": "Captain Rusk",
		"message": "I’ll ring the bell and get the crews uphill. Take the old watchhouse stair to the sea gate. Fight your way to the shutter wheel and close it before the next wave.",
		"next": SEA_GATE_PRIME,
	},
	SEA_GATE_PRIME: {
		"chapter": 2, "space": "sea_gate", "site": "sea_gate",
		"checkpoint": "entry",
		"name": "Forebay",
		"action": "Defeat the Hollowed in the forebay below Tidewatch",
		"prompt": "",
		"speaker": "",
		"message": "The way to the shutter wheel is clear.",
		"next": SEA_GATE_SHUTTER,
	},
	SEA_GATE_SHUTTER: {
		"chapter": 2, "space": "sea_gate", "site": "sea_gate",
		"name": "Tidal gate wheel",
		"action": "Close the tidal shutter under Tidewatch",
		"prompt": "Close the tidal shutter",
		"speaker": "",
		"message": "The shutter drops. Cross the tide piers to reach the spillway.",
		"next": SEA_GATE_TEST,
	},
	SEA_GATE_TEST: {
		"chapter": 2, "space": "sea_gate", "site": "sea_gate",
		"checkpoint": "sea_gate_shutter",
		"name": "Tide piers",
		"action": "Cross the wooden tide piers north of the shutter",
		"prompt": "",
		"speaker": "",
		"message": "A guard is waiting on the spillway.",
		"next": SEA_GATE_DISPATCH,
	},
	SEA_GATE_DISPATCH: {
		"chapter": 2, "space": "sea_gate", "site": "sea_gate",
		"checkpoint": "sea_gate_dispatch",
		"name": "Spillway",
		"action": "Defeat the spillway guard to reach the survey cabinet",
		"prompt": "",
		"speaker": "",
		"message": "The survey cabinet is within reach.",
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
		"message": "The brake catches. The gallery beneath the lookout is safe to enter, but the Hollowed still hold its three halls.",
		"next": PRESSURE_GALLERY_INTAKE,
	},
	PRESSURE_GALLERY_INTAKE: {
		"chapter": 3, "space": "pressure_gallery", "site": "stillmere_outlook",
		"checkpoint": "intake_checkpoint",
		"name": "Intake hall",
		"action": "Follow either rim of the intake hall and defeat the guard",
		"prompt": "",
		"speaker": "",
		"message": "The first bulkhead lifts. A sentry holds the bridge below.",
		"next": PRESSURE_GALLERY_BRIDGE,
	},
	PRESSURE_GALLERY_BRIDGE: {
		"chapter": 3, "space": "pressure_gallery", "site": "stillmere_outlook",
		"checkpoint": "bridge_checkpoint",
		"name": "Suspended bridge",
		"action": "Defeat the sentry on the suspended bridge",
		"prompt": "",
		"speaker": "",
		"message": "A wraith guards the far floodgate. Follow the bridge to the east bank.",
		"next": PRESSURE_GALLERY_BALANCE,
	},
	PRESSURE_GALLERY_BALANCE: {
		"chapter": 3, "space": "pressure_gallery", "site": "stillmere_outlook",
		"checkpoint": "balance_checkpoint",
		"name": "Counterweight basin",
		"action": "Cross the counterweight basin and defeat the wraith",
		"prompt": "",
		"speaker": "",
		"message": "The outlet gate opens. Take the bridge or skirt the basin.",
		"next": PRESSURE_GALLERY_DELIVERY,
	},
	PRESSURE_GALLERY_DELIVERY: {
		"chapter": 3, "space": "pressure_gallery", "site": "stillmere_outlook",
		"checkpoint": "delivery_checkpoint",
		"name": "Relief outlet",
		"action": "Defeat the last guard on the outlet deck",
		"prompt": "",
		"speaker": "",
		"message": "Water runs beneath the lake again. Take the service ladder up and check the depth at Reedharbor.",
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
		"name": "Drowned Court",
		"action": "Defeat the Hollowed in the Drowned Court",
		"prompt": "",
		"speaker": "",
		"message": "Follow the lamps to the watch platform.",
		"next": HEADWORKS_HUSH_SIGNAL,
	},
	HEADWORKS_HUSH_SIGNAL: {
		"chapter": 3, "space": "headworks_hush", "site": "headworks",
		"checkpoint": "headworks_hush_signal",
		"name": "Watch platform",
		"action": "Cross the watch platform to reach Iven’s refuge",
		"prompt": "",
		"speaker": "",
		"message": "The Flood Warden wakes. Avoid the marked ground and strike when its core opens.",
		"next": HEADWORKS_HUSH_WARD,
	},
	HEADWORKS_HUSH_WARD: {
		"chapter": 3, "space": "headworks_hush", "site": "headworks",
		"checkpoint": "headworks_hush_ward",
		"name": "Flood Warden",
		"action": "Dodge the Flood Warden’s attacks and strike its open core",
		"prompt": "",
		"speaker": "",
		"message": "The Warden falls. Iven steps out from behind the refuge stones.",
		"next": HEADWORKS_IVEN,
	},
	HEADWORKS_IVEN: {
		"chapter": 3, "space": "headworks_hush", "site": "headworks",
		"name": "Iven above the flood",
		"action": "Reach Iven beyond the drowned terraces",
		"prompt": "Call to Iven",
		"speaker": "Iven",
		"message": "The water’s falling. I can leave now. Take the bridge south to the east landing and I’ll meet you at the arch. We can settle the crossing’s fate on dry ground.",
		"next": HEADWORKS_HUSH_EXTRACT,
	},
	HEADWORKS_HUSH_EXTRACT: {
		"chapter": 3, "space": "headworks_hush", "site": "headworks",
		"checkpoint": "headworks_iven",
		"name": "East landing",
		"action": "Lead Iven south across the bridge to the east landing",
		"prompt": "",
		"speaker": "",
		"message": "Iven is ready to cross back through the arch.",
		"next": HEADWORKS_RETURN,
	},
	HEADWORKS_RETURN: {
		"chapter": 3, "space": "headworks_hush", "site": "headworks",
		"name": "Highwater return arch",
		"action": "Bring Iven back through the high arch",
		"prompt": "Cross back with Iven",
		"speaker": "",
		"message": "Iven follows you through. Both ramps lead down to the sluice.",
		"destination": "headworks",
		"next": HEADWORKS_RELIEF,
	},
	HEADWORKS_RELIEF: {
		"chapter": 3, "space": "headworks", "site": "headworks",
		"checkpoint": "headworks_relief",
		"name": "Lower walk",
		"action": "Take either ramp down to the sluice deck",
		"prompt": "",
		"speaker": "",
		"message": "One last guard blocks the sluice.",
		"next": HEADWORKS_SLUICE_TEST,
	},
	HEADWORKS_SLUICE_TEST: {
		"chapter": 3, "space": "headworks", "site": "headworks",
		"checkpoint": "headworks_sluice_test",
		"name": "Lower sluice deck",
		"action": "Defeat the guard on the lower sluice deck",
		"prompt": "",
		"speaker": "",
		"message": "The way to the upper sluice is clear.",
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
		result.message = CHARTERS[charter]
	return result
