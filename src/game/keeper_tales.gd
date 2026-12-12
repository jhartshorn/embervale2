extends RefCounted
## Optional chapters share the main checkpoint. A missing key always means
## the action is still available, including for pre-lamp journeys.
const Doors := preload("res://src/world/two_doors.gd")
const RoadScenes := preload("res://src/world/keeper_roads.gd")
const Epilogue := preload("res://src/world/keeper_epilogue.gd")
const Quest := preload("res://src/game/authored_quest.gd")


static func valid(record: Variant, quest: Dictionary) -> bool:
	if not record is Dictionary or not RoadScenes.valid(record): return false
	for key in record:
		match key:
			"roads", "echoes": continue
			"well", "post", "scriptorium", "candle":
				if not record[key] is bool or not record[key]: return false
			"doors":
				if not Doors.valid(record[key], quest): return false
			"coda":
				if not Quest.finished(quest) or record[key] not in ["home", "loft", "supper"]: return false
			"flood":
				if record[key] not in ["wide", "held"] or not Quest.passed(quest.stage, Quest.MIRECROSS_PILOT): return false
			_: return false
	return true


static func can_send(session: RefCounted) -> bool:
	var stage: String = session.quest.stage
	return Quest.passed(stage, Quest.HUSH_KEEPER) and not Quest.passed(stage, Quest.REEDHARBOR_SOUNDING) and not session.tales.has("post")


static func mara(session: RefCounted) -> String:
	if Quest.passed(session.quest.stage, Quest.REEDHARBOR_SOUNDING):
		return "The well’s gone sweet again. He knocked twice, clear as anything. Bring him down from Highwater. I’ll keep the oven warm."
	if session.tales.has("post"):
		return "Your bird’s asleep in the flour bin. I’ve been drawing a map of the wells. His voice is strongest under the lake."
	return "I heard three villages drawing water with my bucket this morning. Send word from the Forest Post. I think I know how to reach him."


static func notes(session: RefCounted, binding: String) -> String:
	var stage: String = session.quest.stage
	var lines: PackedStringArray = []
	if Quest.finished(session.quest): lines.append(Epilogue.notes(session))
	if session.data.lantern:
		lines.append("%s   ·   Raise or lower Iven’s lamp. Look for traces of the Hush in familiar places." % binding)
	var clue := Doors.notes(session)
	if not clue.is_empty(): lines.append(clue)
	if session.tales.has("flood"):
		lines.append("Mirecross   ·   " + ("The families are safe. Red flags mark the punt across Saltfen." if session.tales.flood == "wide" else "I defended the channel. Everyone got down and the causeway stayed dry."))
	if session.tales.has("scriptorium"):
		lines.append("Fane ledger   ·   Bring home anyone whose lamp you see. Nobody ever gave the Warden a last day to search.")
	if session.tales.has("candle"):
		lines.append("Candle Marsh   ·   I picked out Iven’s signal among the echoes.")
	if session.tales.has("well"):
		lines.append("I answered Iven at the well. One knock for ‘come in’.")
	elif stage != Quest.WAYFARERS_REST and not Quest.passed(stage, Quest.HUSH_KEEPER):
		lines.append("Tap the rim of the well south of the fruit stall at Wayfarer’s Rest.")
	if session.tales.has("post"):
		lines.append("I sent word to Mara. She’s listening at the well.")
	elif can_send(session):
		lines.append("Send Mara news of Iven from the Forest Post in eastern Briarstead, or the pigeon loft on the road to the grove.")
	if lines.is_empty(): lines.append("Mara is waiting in the inn yard at Wayfarer’s Rest.")
	lines.append(RoadScenes.journal(session.tales))
	return "\n\n".join(lines)
