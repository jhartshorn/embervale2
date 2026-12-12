extends RefCounted
## Short field directions. The journal keeps the full objective, and the
## interaction itself always takes precedence when the player is in range.

const Quest := preload("res://src/game/authored_quest.gd")
const HEADINGS := {
	Quest.HUSH_SHADOW_GUARD: "Defeat the Drowned Watcher",
	Quest.WAYFARERS_REST: "Speak to Mara",
	Quest.RELAY_TALLY: "Read the Alder Bridge tally",
	Quest.SUNKEN_FANE: "Recover Iven’s survey lamp",
	Quest.FANE_FLOODMARK: "Take the east passage",
	Quest.FANE_ARCHIVE_RECORD: "Defeat the archive guard",
	Quest.FANE_ARCH_PRESSURE: "Defeat the arch guard",
	Quest.FANE_THRESHOLD: "Cross the Fane arch",
	Quest.HUSH_LAMP_FOCUS: "Defeat the marsh wraith",
	Quest.HUSH_ECHO_TRIAL: "Defeat the bell guard",
	Quest.HUSH_WATCH_BEACON: "Cross to the beacon",
	Quest.HUSH_KEEPER: "Speak to Iven",
	Quest.HUSH_RETURN: "Cross Iven’s reflection",
	Quest.TIDEWATCH: "Warn Captain Rusk",
	Quest.SEA_GATE_PRIME: "Defeat the forebay guard",
	Quest.SEA_GATE_SHUTTER: "Close the tidal shutter",
	Quest.SEA_GATE_TEST: "Cross the tide piers",
	Quest.SEA_GATE_DISPATCH: "Defeat the spillway guard",
	Quest.SEA_GATE_SPILLWAY: "Read the spillway survey",
	Quest.CAUSEWAY_STAFF: "Check the Saltfen water level",
	Quest.CAUSEWAY_OUTFALL: "Open the Saltfen outfall",
	Quest.MIRECROSS_PILOT: "Divert the Mirecross channel",
	Quest.LARCHGLASS_JAM: "Clear the Larchglass intake",
	Quest.LARCHGLASS_FEEDER: "Open the Larchglass feeder",
	Quest.STILLMERE_BYPASS: "Open the Stillmere bypass",
	Quest.STILLMERE_BRAKE: "Lock the Stillmere brake",
	Quest.PRESSURE_GALLERY_INTAKE: "Defeat the intake guard",
	Quest.PRESSURE_GALLERY_BRIDGE: "Defeat the bridge sentry",
	Quest.PRESSURE_GALLERY_BALANCE: "Defeat the basin wraith",
	Quest.PRESSURE_GALLERY_DELIVERY: "Defeat the outlet guard",
	Quest.REEDHARBOR_SOUNDING: "Check the Reedharbor depth",
	Quest.HEADWORKS_THRESHOLD: "Cross the Highwater arch",
	Quest.HEADWORKS_HUSH_REFLECTOR: "Defeat the court guard",
	Quest.HEADWORKS_HUSH_SIGNAL: "Cross the watch platform",
	Quest.HEADWORKS_HUSH_WARD: "Defeat the Flood Warden",
	Quest.HEADWORKS_IVEN: "Speak to Iven",
	Quest.HEADWORKS_HUSH_EXTRACT: "Reach the east landing",
	Quest.HEADWORKS_RETURN: "Cross back with Iven",
	Quest.HEADWORKS_RELIEF: "Descend to the sluice",
	Quest.HEADWORKS_SLUICE_TEST: "Defeat the sluice guard",
	Quest.HEADWORKS_SLUICE: "Drain the Hush",
	Quest.HEADWORKS_CHARTER: "Speak to Iven",
}


static func heading(id: String, action: String) -> String:
	# A return trip can reuse a stage's anchor with a different action.
	if Quest.STAGES.get(id, {}).get("action") != action: return action
	return HEADINGS.get(id, action)
