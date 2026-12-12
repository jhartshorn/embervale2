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
	Quest.FANE_ARCH_PRESSURE: "Clear the arch approach",
	Quest.FANE_THRESHOLD: "Cross the Fane arch",
	Quest.HUSH_LAMP_FOCUS: "Defeat the marsh wraith",
	Quest.HUSH_ECHO_TRIAL: "Clear the bell ruins",
	Quest.HUSH_WATCH_BEACON: "Cross to the beacon",
	Quest.HUSH_KEEPER: "Reach Iven’s shelter",
	Quest.HUSH_RETURN: "Cross Iven’s reflection",
	Quest.SEA_GATE_PRIME: "Clear the forebay",
	Quest.SEA_GATE_SHUTTER: "Close the tidal shutter",
	Quest.SEA_GATE_TEST: "Cross the tide piers",
	Quest.SEA_GATE_DISPATCH: "Clear the spillway",
	Quest.SEA_GATE_SPILLWAY: "Read the spillway survey",
	Quest.CAUSEWAY_STAFF: "Check the Saltfen water level",
	Quest.CAUSEWAY_OUTFALL: "Open the Saltfen outfall",
	Quest.MIRECROSS_PILOT: "Divert the Mirecross channel",
	Quest.LARCHGLASS_JAM: "Clear the Larchglass intake",
	Quest.LARCHGLASS_FEEDER: "Open the Larchglass feeder",
	Quest.STILLMERE_BYPASS: "Open the Stillmere bypass",
	Quest.STILLMERE_BRAKE: "Lock the Stillmere brake",
	Quest.PRESSURE_GALLERY_INTAKE: "Clear the intake hall",
	Quest.PRESSURE_GALLERY_BRIDGE: "Clear the suspended bridge",
	Quest.PRESSURE_GALLERY_BALANCE: "Defeat the basin wraith",
	Quest.PRESSURE_GALLERY_DELIVERY: "Clear the outlet deck",
	Quest.REEDHARBOR_SOUNDING: "Check the Reedharbor depth",
	Quest.HEADWORKS_THRESHOLD: "Cross the Highwater arch",
	Quest.HEADWORKS_HUSH_REFLECTOR: "Clear the Drowned Court",
	Quest.HEADWORKS_HUSH_SIGNAL: "Cross the watch platform",
	Quest.HEADWORKS_HUSH_WARD: "Defeat the Flood Warden",
	Quest.HEADWORKS_IVEN: "Reach Iven",
	Quest.HEADWORKS_HUSH_EXTRACT: "Reach the east landing",
	Quest.HEADWORKS_RETURN: "Cross back with Iven",
	Quest.HEADWORKS_RELIEF: "Descend to the sluice",
	Quest.HEADWORKS_SLUICE_TEST: "Clear the sluice deck",
	Quest.HEADWORKS_SLUICE: "Drain the Hush",
	Quest.HEADWORKS_CHARTER: "Decide the crossing’s fate",
}


static func heading(id: String, action: String) -> String:
	# A return trip can reuse a stage's anchor with a different action.
	if Quest.STAGES.get(id, {}).get("action") != action: return action
	return HEADINGS.get(id, action)
