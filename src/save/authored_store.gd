extends "res://src/save/store.gd"

const AuthoredSession = preload("res://src/game/authored_session.gd")
const Quest = preload("res://src/game/authored_quest.gd")
const Training = preload("res://src/game/keeper_training.gd")
const Tales = preload("res://src/game/keeper_tales.gd")
const Keepsakes = preload("res://src/game/authored_keepsakes.gd")
const SideQuests = preload("res://src/game/authored_side_quests.gd")

var checkpoint_copy_damaged := false


func validate(payload: Dictionary) -> String:
	if payload.get("schema") != AuthoredSession.SCHEMA: return "This save uses an unsupported schema."
	if payload.get("content") != AuthoredSession.WORLD_ID: return "This world needs compatible content."
	if not _counter(payload.get("revision"), 1): return "Invalid revision."
	if payload.has("saved_at_ms") and not _counter(payload.saved_at_ms, 1): return "Invalid save time."
	if payload.has("valley_ticks") and (not _counter(payload.valley_ticks) or payload.valley_ticks.length() > 15):
		return "Invalid valley time."
	if payload.has("patrols") and (not payload.has("valley_ticks")
			or not AuthoredSession.Patrols.valid(payload.patrols, int(payload.valley_ticks))):
		return "Invalid patrol record."
	if payload.has("exploration") and not AuthoredSession.Exploration.valid(payload.exploration):
		return "Invalid exploration record."
	if payload.has("visited") and not _valid_visits(payload.visited):
		return "Invalid visited places."
	if payload.get("calling") not in ["Fighter", "Mage"]: return "Invalid calling."
	if not Quest.valid(payload.get("quest")): return "Invalid quest progress."
	if not payload.get("skip_quest_text", false) is bool: return "Invalid quest text preference."
	if payload.get("coast_story", "unstarted") not in AuthoredSession.COAST_STATES:
		return "Invalid coastal story progress."
	if not SideQuests.valid(payload.get("side_quests", {})): return "Invalid side quest progress."
	if not Training.valid(payload.get("training", {}), payload.calling): return "Invalid keeper training."
	if not Tales.valid(payload.get("tales", {}), payload.quest): return "Invalid valley story."
	if not Keepsakes.valid(payload.get("keepsakes", {})): return "Invalid wayside notes."
	var area: Variant = payload.get("area")
	var anchor: Variant = payload.get("anchor")
	if not area is String or AuthoredSession.checkpoint_label(area, anchor).is_empty():
		return "Invalid checkpoint location."
	var quest := Quest.restore(payload.quest)
	var stage: String = quest.stage
	if area == "sea_gate" and not Quest.warned(quest): return "Invalid sea gate checkpoint."
	if area == "headworks" and not Quest.reaches_headworks(quest): return "Invalid headworks checkpoint."
	var watched: bool = Quest.finished(quest) and quest.get("charter") == "watch"
	if area == "headworks_hush" and not Quest.can_reenter_headworks_hush(quest) and stage != Quest.HEADWORKS_RETURN and not watched:
		return "Invalid Highwater Hush checkpoint."
	if area == "hush" and not Quest.can_reenter_fane_hush(quest) and stage != Quest.HUSH_RETURN:
		return "Invalid Hush checkpoint."
	if area == "fane" and stage == "wayfarers_rest":
		return "Invalid Fane checkpoint."
	if area == "pressure_gallery" and not Quest.passed(stage, Quest.STILLMERE_BRAKE):
		return "Invalid pressure gallery checkpoint."
	return ""


static func _valid_visits(places: Variant) -> bool:
	if not places is Dictionary or not places.has("wayfarers_rest"): return false
	for id in places:
		if not id is String or AuthoredSession.checkpoint_label("surface", id).is_empty(): return false
		if not places[id] is bool or not places[id]: return false
	return true


func save_session(session: RefCounted, slot: String) -> bool:
	var previous: String = session.saved_at_ms
	session.saved_at_ms = str(int(Time.get_unix_time_from_system() * 1000.0))
	if super.save_session(session, slot): return true
	session.saved_at_ms = previous
	return false


func load_session(slot: String) -> RefCounted:
	checkpoint_copy_damaged = false
	var checkpoint := _writable_checkpoint(candidates(slot))
	error = checkpoint.problem
	if checkpoint.active.is_empty():
		if error.is_empty(): error = "No complete checkpoint is available."
		return null
	var session := restore_snapshot(checkpoint.active.payload)
	for suffix in ["a", "b"]:
		var path := directory.path_join(slot + "/" + suffix + ".json")
		if FileAccess.file_exists(path) and not validate(_read(path)).is_empty():
			checkpoint_copy_damaged = true
			break
	return session


func restore_snapshot(payload: Dictionary) -> RefCounted:
	var session := AuthoredSession.new(payload.calling)
	session.quest = Quest.restore(payload.quest)
	session.skip_quest_text = payload.get("skip_quest_text", false)
	session.valley_ticks = int(payload.get("valley_ticks", session.valley_ticks))
	session.patrols.restore(payload.get("patrols", {}))
	session.exploration.restore(payload.get("exploration", []))
	session.saved_at_ms = payload.get("saved_at_ms", "")
	session.coast_story = payload.get("coast_story", "unstarted")
	session.side_quests = SideQuests.restore(payload.get("side_quests", {}))
	session.training = payload.get("training", {}).duplicate(true)
	session.tales = payload.get("tales", {}).duplicate(true)
	session.keepsakes = payload.get("keepsakes", {}).duplicate()
	session.enter_area(payload.area, payload.anchor)
	if payload.has("visited"):
		session.visited = payload.visited.duplicate()
	else:
		_recover_visits(session, int(payload.quest.version))
	return session


# Older journeys have no explicit visits. Count only completed steps from
# that quest version, never the current objective or a lead in the journal.
static func _recover_visits(session: AuthoredSession, version: int) -> void:
	var visited: Dictionary = session.visited
	visited[AuthoredSession.SURFACE_SITES.get(session.area, session.checkpoint)] = true
	var stages: Array = Quest.STAGES.keys()
	match version:
		1: stages = Quest.VERSION_1_STAGES
		2: stages = Quest.VERSION_2_STAGES
		3: stages = Quest.VERSION_3_STAGES
	for stage: String in stages:
		if Quest.passed(session.quest.stage, stage): visited[Quest.STAGES[stage].site] = true
	for id: String in session.side_quests:
		for step in SideQuests.step(session.side_quests, id):
			visited[SideQuests.QUESTS[id].steps[step].site] = true
	if session.coast_story in ["briefed", "complete"]: visited.tidewatch = true
	if session.coast_story in ["inspected", "lit", "complete"]: visited.brine_head = true
	for site: Dictionary in AuthoredSession.LANDMARKS:
		if session.exploration.visited_within(site.point, AuthoredSession.visit_radius(site)):
			visited[site.id] = true
	# Restore chart coverage for proven visits that predate saved trails.
	# A fresh journey receives its first patch at the actual spawn point.
	if visited.size() == 1 and not session.exploration.bounds().has_area(): return
	for site: Dictionary in AuthoredSession.LANDMARKS:
		if visited.has(site.id) and not session.exploration.is_revealed(site.point):
			session.exploration.reveal(site.point)


func story_library() -> Dictionary:
	var entries: Array[Dictionary] = []
	var library := {"entries": entries, "incompatible": false, "unreadable": false}
	if not DirAccess.dir_exists_absolute(directory): return library
	for slot in DirAccess.get_directories_at(directory):
		if not valid_slot(slot): continue
		var path: String = directory.path_join(slot)
		var checkpoint := _writable_checkpoint(candidates(slot))
		var record: Dictionary = checkpoint.active
		if not checkpoint.problem.is_empty():
			library.incompatible = true
			continue
		if record.is_empty():
			if FileAccess.file_exists(path.path_join("a.json")) or FileAccess.file_exists(path.path_join("b.json")):
				library.unreadable = true
			continue
		var saved_at := float(record.payload.get("saved_at_ms", "0")) / 1000.0
		if saved_at <= 0.0:
			saved_at = FileAccess.get_modified_time(path.path_join(record.copy + ".json"))
		entries.append({
			"slot": slot, "area": record.payload.area, "calling": record.payload.calling, "time": saved_at,
			"checkpoint": AuthoredSession.checkpoint_label(record.payload.area, record.payload.anchor),
		})
	entries.sort_custom(func(a, b): return a.time > b.time if a.time != b.time else a.slot < b.slot)
	return library
