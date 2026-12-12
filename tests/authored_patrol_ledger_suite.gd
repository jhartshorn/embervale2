extends SceneTree

const Session := preload("res://src/game/authored_session.gd")
const Store := preload("res://src/save/authored_store.gd")
const Patrols := Session.Patrols
const Encounters := Patrols.Encounters
const SCOUT := "day/12/-4/2"
const LEAD := "night/12/-4/6"
const PARTNER := "night/12/-4/7"

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	var folder := OS.get_cache_dir().path_join("embervale-authored-patrols-" + str(OS.get_process_id()))
	var store := Store.new(folder)
	_check_patrols(store)
	_check_validation(store)
	_check_capacity()
	var slot := folder.path_join("patrol")
	for file in DirAccess.get_files_at(slot): DirAccess.remove_absolute(slot.path_join(file))
	DirAccess.remove_absolute(slot)
	DirAccess.remove_absolute(folder)
	print("AUTHORED_PATROL_LEDGER_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(int(not failures.is_empty()))


func _check_patrols(store: RefCounted) -> void:
	var session := Session.new("Mage")
	var old := session.snapshot()
	old.revision = "1"
	_check(not old.has("patrols") and store.validate(old).is_empty()
		and store.restore_snapshot(old).patrol_health(SCOUT, 28) == 28, "existing checkpoints start with healthy scouts")
	session.valley_ticks = Patrols.DUSK - 1
	_check(not session.patrol_night() and session.record_patrol_health(SCOUT, 17), "scout wounded just before dusk")
	session.valley_ticks += 1
	_check(session.patrol_night() and session.patrol_health(SCOUT, 28) == 17, "dusk preserves a visible daytime fight")
	session.data.hp = 8
	_check(session.record_patrol_health(SCOUT, 0) and session.data.hp == 9
		and not session.record_patrol_health(SCOUT, 0) and session.data.hp == 9, "one recovery per defeat")
	session.valley_ticks += Encounters.DAY_RESPAWN_TICKS - 1
	_check(session.patrol_health(SCOUT, 28) == 0, "scout stays defeated for twenty seconds")
	session.valley_ticks += 1
	_check(session.patrol_health(SCOUT, 28) == 28, "scout returns at full strength")
	session.valley_ticks = Patrols.DAY_TICKS - 60
	_check(session.record_patrol_health(LEAD, 0) and session.record_patrol_health(PARTNER, 31)
		and session.record_patrol_health(PARTNER, 39), "a surviving partner can regenerate independently")
	session.enter_area("surface", "river_bridge")
	_check(store.save_session(session, "patrol"), "checkpoint saves both night records")
	var loaded: RefCounted = store.load_session("patrol")
	_check(loaded != null and loaded.checkpoint == "river_bridge" and loaded.data.calling == "Mage"
		and loaded.patrol_health(PARTNER, 90) == 39 and loaded.patrol_health(LEAD, 55) == 0, "checkpoint round trip")
	if loaded == null: return
	loaded.valley_ticks += Encounters.NIGHT_RESPAWN_TICKS - 1
	_check(loaded.patrol_night() and not loaded.record_patrol_health(LEAD, 55)
		and loaded.patrol_health(LEAD, 55) == 0, "midnight preserves the last tick of a night cooldown")
	loaded.valley_ticks += 1
	_check(loaded.patrol_health(LEAD, 55) == 55 and loaded.patrol_health(PARTNER, 90) == 39,
		"only the defeated hunter renews after eight seconds")
	loaded.valley_ticks = Patrols.DAY_TICKS + Patrols.DAWN
	_check(not loaded.patrol_night() and loaded.record_patrol_health(PARTNER, 0)
		and loaded.data.hp == Session.MAX_HP, "a fight can end at dawn without overhealing")
	loaded.data.hp = 0
	_check(loaded.record_patrol_health(SCOUT, 0) and loaded.data.hp == 0, "a simultaneous defeat cannot revive the player")
	var previous: int = loaded.valley_ticks
	loaded.valley_ticks += Patrols.DAY_TICKS
	_check(not loaded.snapshot().has("patrols"), "a long wait drops expired records from the checkpoint")
	loaded.valley_ticks = previous
	_check(loaded.patrol_health(SCOUT, 28) == 0 and loaded.patrol_health(PARTNER, 90) == 0,
		"rolling back a failed wait preserves both cooldowns")
	loaded.valley_ticks = Patrols.DAY_TICKS + Patrols.DUSK - 1
	_check(loaded.record_patrol_health(SCOUT, 14) and loaded.record_patrol_health(LEAD, 13), "independent active records")
	loaded.valley_ticks += 1
	_check(loaded.patrol_health(LEAD, 55) == 55 and loaded.patrol_health(SCOUT, 28) == 14, "dusk renews only the night roster")
	loaded.valley_ticks = 2 * Patrols.DAY_TICKS + Patrols.DAWN
	_check(loaded.patrol_health(SCOUT, 28) == 28, "the following dawn renews the scout")


func _check_validation(store: RefCounted) -> void:
	var session := Session.new()
	var payload := session.snapshot()
	payload.revision = "1"
	var site := {"hp": 20, "tick": session.valley_ticks}
	for id in ["", "day/12/3/3", "night/1/5/8", "night/1/5/-1", "day/-0/1/0", "day/1/01/0",
			"night/999/0/1", "night/3/3/0/1", "patrol/0/0/0"]:
		payload.patrols = {id: site}
		_check(not store.validate(payload).is_empty() and session.patrol_health(id, 20) == 0, "reject invalid slot " + id)
	var now := session.valley_ticks
	for invalid in [null, [], {SCOUT: {}}, {SCOUT: {"hp": -1, "tick": now}}, {SCOUT: {"hp": 22.5, "tick": now}},
			{SCOUT: {"hp": 200, "tick": now}}, {SCOUT: {"hp": 24, "tick": now + 1}},
			{SCOUT: {"hp": 10, "tick": now - 0.5}}, {SCOUT: {"hp": 10, "tick": 0}}]:
		payload.patrols = invalid
		_check(not store.validate(payload).is_empty(), "reject malformed or expired patrols " + str(invalid))
	payload.patrols = {SCOUT: site}
	payload.erase("valley_ticks")
	_check(not store.validate(payload).is_empty(), "a patrol checkpoint must contain its clock")


func _check_capacity() -> void:
	var session := Session.new()
	for index in Encounters.MAX_RECORDS:
		session.record_patrol_health("day/%d/%d/0" % [index % 40, -(index / 40)], 16)
	var spare := "day/-1/0/0"
	var sites: Dictionary = session.snapshot().patrols
	_check(sites.size() == Encounters.MAX_RECORDS and session.patrol_health(spare, 28) == 0
		and session.record_patrol_health("day/0/0/0", 0), "a full ledger protects existing fights")
	sites[spare] = {"hp": 15, "tick": session.valley_ticks}
	_check(not Patrols.valid(sites, session.valley_ticks), "reject oversized records")
	session.valley_ticks += Patrols.DAY_TICKS
	_check(session.patrol_health(spare, 28) == 28 and session.record_patrol_health(spare, 18)
		and session.snapshot().patrols.size() == 1, "expired wounds release capacity")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)
