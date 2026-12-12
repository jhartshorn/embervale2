extends SceneTree

const Session := preload("res://src/game/authored_session.gd")
const Store := preload("res://src/save/authored_store.gd")
const Exploration := Session.Exploration
const WORLD := Exploration.WORLD

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_check_fog()
	_check_visits()
	_check_legacy_visits()
	_check_checkpoints()
	print("AUTHORED_EXPLORATION_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(int(not failures.is_empty()))


func _check_fog() -> void:
	var exploration := Exploration.new()
	for point in [Vector2.INF, WORLD.position - Vector2.ONE, WORLD.end]:
		exploration.reveal(point)
	_check(not exploration.bounds().has_area() and exploration.snapshot().is_empty(),
		"invalid positions reveal nothing")
	var start := Vector2(-1.6, 3.8)
	exploration.reveal(start)
	var initial := exploration.bounds()
	_check(initial.size == Vector2.ONE * 120 and initial.has_point(start), "start with one small patch")
	for i in 16:
		_check(exploration.is_revealed(start + Vector2.RIGHT.rotated(i * TAU / 16) * 44),
			"the whole minimap is clear in direction %d" % i)
	_check(not exploration.is_revealed(initial.position + Vector2.ONE), "corners stay black")
	var texture := exploration.fog_texture()
	_check(texture.get_size() == Vector2(Exploration.GRID), "mask spans the world at its original aspect")
	for x in range(0, 201, 4): exploration.reveal(Vector2(x, 0))
	_check(exploration.bounds().encloses(initial) and exploration.bounds().size.x > 300
		and exploration.bounds().size.y == initial.size.y, "eastward travel widens the explored span")
	_check(exploration.is_revealed(Vector2(100, 0)) and not exploration.is_revealed(Vector2(100, 90)),
		"travel clears the walked strip only")
	var path := exploration.snapshot()
	for x in range(200, -1, -4): exploration.reveal(Vector2(x, 0))
	_check(exploration.snapshot() == path and exploration.fog_texture() == texture,
		"backtracking reuses the same mask and checkpoint cells")
	for point in [WORLD.position, WORLD.end - Vector2(0.0002, 0.00006)]:
		exploration.reveal(point)
		_check(exploration.is_revealed(point), "reveal clips to a world corner at %s" % point)
	_check(Exploration.valid(exploration.snapshot()), "far edge still saves a valid cell")
	_check(exploration.bounds() == WORLD and not exploration.is_revealed(Vector2(0, -2000)),
		"jumping between distant checkpoints leaves intervening land black")


func _check_visits() -> void:
	var session := Session.new()
	_check(session.visited == {"wayfarers_rest": true} and session.visit(Vector2.INF).is_empty(),
		"a new journey starts at the inn")
	var inn := session.snapshot()
	for site: Dictionary in Session.Geography.new().landmarks():
		var expected: String = "" if site.id == "wayfarers_rest" else site.id
		_check(session.visit(site.point) == expected and session.visit(site.point).is_empty()
			and session.visited.has(site.id) and not Session.checkpoint_label("surface", site.id).is_empty(),
			site.id + " unlocks once and has a surface checkpoint")
	_check(inn.visited == {"wayfarers_rest": true}, "visits do not mutate older snapshots")
	var coast := Session.new()
	_check(coast.visit(Vector2(691, 133.6)) == "tidewatch" and not coast.visited.has("sea_gate"),
		"meeting the Tidewatch crew does not unlock the nearby gate")
	var gate := Vector2(697, 137)
	_check(coast.visit(gate) == "sea_gate" and Session.new().visit(gate) == "sea_gate",
		"the gate can be visited independently of the town")
	coast.enter_area("sea_gate", "entry")
	_check(coast.visit(Vector2(140, 48)).is_empty(), "dungeon coordinates cannot unlock outdoor sites")


func _check_legacy_visits() -> void:
	var store := Store.new()
	var old := Session.new().snapshot()
	old.revision = "1"
	for invalid in [null, [], {}, {"wayfarers_rest": true, "unknown": true},
			{"wayfarers_rest": true, "mirecross": 1}, {"wayfarers_rest": false}]:
		old.visited = invalid
		_check(not store.validate(old).is_empty(), "reject malformed visits %s" % str(invalid))
	old.erase("visited")
	old.quest.stage = "sunken_fane"
	old.side_quests = {"last_graft": {"step": 1}}
	old.coast_story = "inspected"
	var trail := Exploration.new()
	trail.reveal(Vector2(304, -254))
	trail.reveal(Vector2(-145, -97))
	old.exploration = trail.snapshot()
	var loaded := store.restore_snapshot(old)
	_check(store.validate(old).is_empty() and loaded.visited.has("cinder_overlook")
		and loaded.exploration.is_revealed(Vector2(-188, -97)) and not loaded.visited.has("alder_hollow"),
		"legacy trails count walked cells, not every marker revealed by the fog")
	_check(loaded.visited.has("river_bridge") and loaded.visited.has("thornapple")
		and loaded.visited.has("brine_head") and not loaded.visited.has("sunken_fane")
		and not loaded.visited.has("orra") and not loaded.visited.has("tidewatch")
		and loaded.exploration.is_revealed(Vector2(-193, 204)),
		"completed steps restore charted places without unlocking future objectives")
	old.erase("exploration")
	old.quest = {"version": 1, "stage": "complete"}
	loaded = store.restore_snapshot(old)
	_check(loaded.visited.has("tidewatch") and not loaded.visited.has("river_bridge")
		and not loaded.visited.has("sea_gate"), "opening saves skip stations added in later versions")
	old.area = "sea_gate"
	old.anchor = "entry"
	_check(store.restore_snapshot(old).visited.has("sea_gate"), "old dungeon saves include the entrance")


func _check_checkpoints() -> void:
	var folder := OS.get_cache_dir().path_join("embervale-authored-map-" + str(OS.get_process_id()))
	var store := Store.new(folder)
	var session := Session.new()
	var old := session.snapshot()
	old.revision = "1"
	_check(not old.has("exploration") and store.validate(old).is_empty()
		and not store.restore_snapshot(old).exploration.bounds().has_area(), "legacy checkpoints start uncharted")
	for invalid in [null, {}, "0", [-1], [1.1], [true], ["1"], [0, 0], [2, 1], [Exploration.GRID.x * Exploration.GRID.y]]:
		old.exploration = invalid
		_check(not store.validate(old).is_empty(), "reject malformed cells %s" % str(invalid))
	var bridge := Vector2(140, 48)
	session.exploration.reveal(bridge)
	session.exploration.reveal(Vector2.ZERO)
	session.visit(bridge)
	session.enter_area("surface", "river_bridge")
	_check(store.save_session(session, "walk"), "save an explored checkpoint")
	var loaded := store.load_session("walk")
	_check(loaded != null and loaded.visited == session.visited and loaded.visited.has("river_bridge")
		and not Session.new().visited.has("river_bridge"), "visits persist per journey")
	_check(loaded != null and loaded.exploration.bounds() == session.exploration.bounds()
		and loaded.exploration.is_revealed(bridge) and loaded.exploration.is_revealed(Vector2.ZERO)
		and not loaded.exploration.is_revealed(bridge * 0.5), "reload both patches and the fog between them")
	_check(not Session.new().exploration.is_revealed(bridge), "other journeys start independently")
	var slot := folder.path_join("walk")
	for file in DirAccess.get_files_at(slot): DirAccess.remove_absolute(slot.path_join(file))
	DirAccess.remove_absolute(slot)
	DirAccess.remove_absolute(folder)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)
