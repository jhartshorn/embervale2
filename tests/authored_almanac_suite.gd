extends SceneTree

const Almanac := preload("res://src/game/authored_almanac.gd")
const Session := preload("res://src/game/authored_session.gd")
const Store := preload("res://src/save/authored_store.gd")
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	var journey := Session.new()
	var store := Store.new(OS.get_cache_dir().path_join("embervale-clock-" + str(OS.get_process_id())))
	_check(Almanac.time_label(journey.minutes()) == "08:00", "opening")
	_check(Almanac.time_label(1440.1) == "00:00", "midnight")
	_check(Almanac.until(Almanac.START, 8) == Almanac.START + 86400, "tomorrow")
	_check(Almanac.until(Almanac.START, -1) == Almanac.START + 3600, "one hour")
	_check(Almanac.daylight(60) == 0 and Almanac.daylight(710) == 1, "day cycle")
	var record := journey.snapshot()
	record.revision = "1"
	record.erase("valley_ticks")
	_check(store.validate(record) == "" and store.restore_snapshot(record).valley_ticks == Almanac.START, "old save")
	for invalid in ["-1", "1.5", "0123", "9223372036854775807", 30, [], null]:
		record.valley_ticks = invalid
		_check(store.validate(record) != "", str(invalid))
	journey.valley_ticks += 1234567
	record = journey.snapshot()
	record.revision = "1"
	var loaded: RefCounted = store.restore_snapshot(record)
	_check(store.validate(record) == "" and loaded.minutes() == journey.minutes(), "date round trip")
	var climates := {}
	for biome in ["coast", "desert", "upland", "mire", "hearth"]:
		var seen := {}
		for period in 48:
			var weather := Almanac.weather(90 * period, Vector2.ZERO, biome)
			seen[weather] = true
			climates[weather] = true
		_check(seen.size() >= 3, biome)
		if biome == "desert": _check(seen.has("dust") and not seen.has("rain"), "dunes")
		if biome == "upland": _check(seen.has("snow") and not seen.has("rain"), "summit")
	_check(climates.size() == Almanac.NAMES.size(), "weather coverage")
	_check(Almanac.weather(685, Vector2(-2000, 0), "hearth") != Almanac.weather(685, Vector2(0, 0), "hearth"), "moving front")
	print("ALMANAC ", checks, " checks. Failures ", failures)
	quit(int(not failures.is_empty()))


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)
