extends "res://src/save/store.gd"

const AuthoredSession = preload("res://src/game/authored_session.gd")
const Quest = preload("res://src/game/authored_quest.gd")


func validate(payload: Dictionary) -> String:
	if payload.get("schema") != AuthoredSession.SCHEMA: return "This save uses an unsupported schema."
	if payload.get("content") != AuthoredSession.WORLD_ID: return "This world needs compatible content."
	if not _counter(payload.get("revision"), 1): return "Invalid revision."
	if payload.get("calling") not in ["Fighter", "Mage"]: return "Invalid calling."
	if not Quest.valid(payload.get("quest")): return "Invalid quest progress."
	var area: Variant = payload.get("area")
	var anchor: Variant = payload.get("anchor")
	if not area is String or anchor not in AuthoredSession.CHECKPOINTS.get(area, []):
		return "Invalid checkpoint location."
	var objective := Quest.objective(payload.quest)
	var stage: String = objective.get("id", "")
	if area == "hush" and stage not in ["hush_keeper", "hush_return"]:
		return "Invalid Hush checkpoint."
	if area == "fane" and stage == "wayfarers_rest":
		return "Invalid Fane checkpoint."
	return ""


func restore_snapshot(payload: Dictionary) -> RefCounted:
	var session := AuthoredSession.new(payload.calling)
	session.quest = payload.quest.duplicate(true)
	session.enter_area(payload.area, payload.anchor)
	return session


func journeys() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for slot in slots():
		for record in candidates(slot):
			if not validate(record.payload).is_empty(): continue
			result.append({
				"slot": slot, "area": record.payload.area, "calling": record.payload.calling,
				"time": FileAccess.get_modified_time(directory.path_join(slot + "/" + record.copy + ".json")),
			})
			break
	result.sort_custom(func(a, b): return a.time > b.time if a.time != b.time else a.slot < b.slot)
	return result
