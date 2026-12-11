extends RefCounted
## Short field directions. The journal keeps the full objective, and the
## interaction itself always takes precedence when the player is in range.

const Quest := preload("res://src/game/authored_quest.gd")
const HEADINGS := {
	Quest.WAYFARERS_REST: "Speak to Mara",
	Quest.RELAY_TALLY: "Read the Alder Bridge tally",
	Quest.SUNKEN_FANE: "Recover Iven’s survey lamp",
	Quest.FANE_FLOODMARK: "Light the flood plate",
	Quest.FANE_ARCHIVE_RECORD: "Reconstruct the flood",
	Quest.FANE_ARCH_PRESSURE: "Isolate the seaward circuit",
	Quest.FANE_THRESHOLD: "Cross the Fane arch",
	Quest.HUSH_LAMP_FOCUS: "Aim the survey prism",
	Quest.HUSH_ECHO_TRIAL: "Find Iven’s real trail",
	Quest.HUSH_WATCH_BEACON: "Restore the keeper’s beacon",
	Quest.HUSH_KEEPER: "Reach Iven’s shelter",
	Quest.HUSH_RETURN: "Cross Iven’s reflection",
	Quest.SEA_GATE_PRIME: "Prime the recirculation circuit",
	Quest.SEA_GATE_SHUTTER: "Close the tidal shutter",
	Quest.SEA_GATE_TEST: "Test the spillway",
	Quest.SEA_GATE_DISPATCH: "Route both surges",
	Quest.SEA_GATE_SPILLWAY: "Read the spillway survey",
	Quest.CAUSEWAY_STAFF: "Check the Saltfen water level",
	Quest.CAUSEWAY_OUTFALL: "Open the Saltfen outfall",
	Quest.MIRECROSS_PILOT: "Divert the Mirecross channel",
	Quest.LARCHGLASS_JAM: "Clear the Larchglass intake",
	Quest.LARCHGLASS_FEEDER: "Open the Larchglass feeder",
	Quest.STILLMERE_BYPASS: "Open the Stillmere bypass",
	Quest.STILLMERE_BRAKE: "Lock the Stillmere brake",
	Quest.PRESSURE_GALLERY_INTAKE: "Steady the intake flow",
	Quest.PRESSURE_GALLERY_BALANCE: "Balance the counterweights",
	Quest.PRESSURE_GALLERY_DELIVERY: "Test the relief outlet",
	Quest.REEDHARBOR_SOUNDING: "Check the Reedharbor depth",
	Quest.HEADWORKS_THRESHOLD: "Cross the Highwater arch",
	Quest.HEADWORKS_HUSH_REFLECTOR: "Aim the survey reflector",
	Quest.HEADWORKS_HUSH_SIGNAL: "Signal Iven’s refuge",
	Quest.HEADWORKS_HUSH_WARD: "Break the flood ward",
	Quest.HEADWORKS_IVEN: "Reach Iven",
	Quest.HEADWORKS_HUSH_EXTRACT: "Secure Iven’s tether",
	Quest.HEADWORKS_RETURN: "Cross back with Iven",
	Quest.HEADWORKS_RELIEF: "Release the pressure",
	Quest.HEADWORKS_SLUICE_TEST: "Test the upper sluice",
	Quest.HEADWORKS_SLUICE: "Drain the Hush",
	Quest.HEADWORKS_CHARTER: "Decide the crossing’s fate",
}


static func heading(id: String, action: String) -> String:
	# A return trip can reuse a stage's anchor with a different action.
	if Quest.STAGES.get(id, {}).get("action") != action: return action
	return HEADINGS.get(id, action)
