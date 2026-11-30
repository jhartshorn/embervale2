extends SceneTree

const Night = preload("res://src/game/night_encounters.gd")
const District = preload("res://src/game/session.gd")
const Campaign = preload("res://src/game/campaign_session.gd")
const DistrictStore = preload("res://src/save/store.gd")
const CampaignStore = preload("res://src/save/campaign_store.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var folder := OS.get_cache_dir().path_join("embervale-night-ledger-%d" % OS.get_process_id())
	_check_clock_and_rest()
	_check_rewards(DistrictStore.new(folder.path_join("district")))
	_check_bounds()
	_check_many_nights()
	_check_campaign_handoff(CampaignStore.new(folder.path_join("campaign")))
	_remove_tree(folder)
	print("NIGHT_LEDGER_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func _check_clock_and_rest() -> void:
	var midnight := Night.DAY_TICKS
	_check(not Night.is_night(Night.DUSK_TICK - 1) and Night.is_night(Night.DUSK_TICK), "dusk changes at 20:00")
	_check(Night.is_night(midnight - 1) and Night.is_night(midnight), "night spans midnight")
	_check(Night.is_night(midnight + Night.DAWN_TICK - 1) and not Night.is_night(midnight + Night.DAWN_TICK), "dawn changes at 06:00")
	_check(Night.epoch(Night.DUSK_TICK - 1) == -1 and Night.epoch(Night.DUSK_TICK) == 0, "first dusk begins a fresh night")
	_check(Night.epoch(midnight) == 0 and Night.epoch(midnight + Night.DAWN_TICK) == 0, "midnight and dawn share the previous evening's epoch")
	_check(Night.epoch(midnight + Night.DUSK_TICK - 1) == 0 and Night.epoch(midnight + Night.DUSK_TICK) == 1,
		"the ledger advances at the next dusk")
	var district := District.new()
	district.data.hp = 2
	district.data.magicka = 0
	district.data.stamina = 0
	_check(district.command_result("rest_until_dusk").accepted and district.data.tick == Night.DUSK_TICK,
		"inn rest advances the clock to dusk")
	_check(district.data.hp == district.max_hp() and district.data.stamina == 100 and district.data.magicka == 100,
		"inn rest preserves the existing recovery rules")
	district.command("rest_until_dusk")
	_check(district.data.tick == midnight + Night.DUSK_TICK, "already at dusk, rest advances to the following dusk")
	_check(district.data.events.all(func(event): return int(event.tick) > int(district.data.tick)),
		"rest runs through pending world events")
	_check(not district.data.has(Night.FIELD), "rest never creates an empty encounter record")


func _check_rewards(store: RefCounted) -> void:
	var district := District.new("00000000", "Mage")
	district.advance(Night.DUSK_TICK - int(district.data.tick))
	var cell := Vector2i(-2, 3)
	var first := Night.enemy_id(0, cell, 0)
	var second := Night.enemy_id(0, cell, 1)
	_check(Night.record_health(district.data, first, 35) and Night.health(district.data, first, 55) == 35,
		"a partial fight persists in the nightly record")
	_check(not Night.record_health(district.data, first, 40) and Night.health(district.data, first, 55) == 35,
		"stale damage cannot restore previously removed health")
	_check(store.save_session(district, "partial"), "partial night patrol saves")
	var reloaded: RefCounted = store.load_session("partial")
	_check(reloaded != null and reloaded.data[Night.FIELD] == district.data[Night.FIELD],
		"partial health survives JSON round trip with integer types")
	if reloaded == null: return
	reloaded.advance(Night.DAY_TICKS - int(reloaded.data.tick))
	var before := int(reloaded.data.coin)
	_check(reloaded.record_enemy_defeat(first, "skirmisher").accepted and Night.health(reloaded.data, first, 55) == 0,
		"injured member of the same pack can be defeated across midnight")
	_check(reloaded.data.progression.xp == 12 and reloaded.data.coin == before + 4,
		"night defeat adds the ordinary combat XP and coin")
	_check(not reloaded.record_enemy_defeat(first, "skirmisher").accepted and not Night.can_spawn(reloaded.data, first),
		"same-night defeats cannot spawn or award twice")
	_check(store.save_session(reloaded, "partial"), "defeat and earned rewards save together")
	reloaded = store.load_session("partial")
	_check(reloaded != null and not reloaded.record_enemy_defeat(first, "skirmisher").accepted
		and reloaded.data.progression.xp == 12 and reloaded.data.coin == before + 4,
		"reloading a night defeat preserves both the reward and duplicate guard")
	if reloaded == null: return
	reloaded.advance(Night.DAWN_TICK)
	_check(reloaded.record_enemy_defeat(second, "charger").accepted and reloaded.data.progression.xp == 30,
		"an already-present hunt can complete at dawn")
	_check(reloaded.data.kills.is_empty() and reloaded.data.enemy_hp.is_empty(), "night outcomes leave permanent enemy records unchanged")
	reloaded.command("rest_until_dusk")
	_check(not reloaded.record_enemy_defeat(second, "charger").accepted,
		"a stale actor from the old night cannot award this dusk")
	var next := Night.enemy_id(1, cell, 0)
	_check(Night.can_spawn(reloaded.data, next) and reloaded.record_enemy_defeat(next, "skirmisher").accepted,
		"the next night offers a fresh defeat at the same cell")
	_check(reloaded.data[Night.FIELD].hp == {next: 0} and reloaded.data.progression.xp == 42,
		"entering a new cycle bounds the ledger and preserves earned XP")
	var invalid: Dictionary = reloaded.snapshot()
	invalid.revision = "1"
	invalid.state[Night.FIELD].epoch = 2
	_check(store.validate(invalid).contains("Invalid night encounter record"), "future records are invalid")
	invalid = reloaded.snapshot()
	invalid.revision = "1"
	invalid.state[Night.FIELD].version += 1
	_check(store.validate(invalid).contains("different generator catalog"), "future versions block incompatible loads")
	invalid = reloaded.snapshot()
	invalid.revision = "1"
	invalid.state.kills[next] = true
	_check(store.validate(invalid).contains("Invalid permanent enemy ID"), "a night enemy cannot pollute the permanent kill map")


func _check_bounds() -> void:
	var state := {"tick": Night.DUSK_TICK}
	var current := Night.epoch(state.tick)
	for index in Night.MAX_RECORDS:
		Night.record_health(state, Night.enemy_id_at(current, index, 0, 0), 35)
	var overflow := Night.enemy_id_at(current, Night.MAX_RECORDS, 0, 0)
	_check(state[Night.FIELD].hp.size() == Night.MAX_RECORDS and not Night.can_spawn(state, overflow)
		and not Night.record_health(state, overflow, 0),
		"overflow cannot grow or evict same-night entries")
	var existing := Night.enemy_id_at(current, 0, 0, 0)
	_check(Night.record_health(state, existing, 0) and Night.health(state, existing, 55) == 0,
		"tracked combat can still finish at the cap")
	state[Night.FIELD].hp[overflow] = 0
	_check(not Night.valid(state[Night.FIELD], state.tick), "oversized ledgers fail saved-data validation")
	var distant := Night.enemy_id_at(current, 3_000_000_000, -3_000_000_000, 1)
	_check(Night.valid({"version": 1, "epoch": current, "hp": {distant: 0}}, state.tick),
		"64-bit campaign coordinates remain distinct")
	for bad in ["night/0/01/0/0", "night/0/0/0/-1", "night/1/0/0/0", "night/0/+0/0/0"]:
		_check(not Night.valid({"version": 1, "epoch": current, "hp": {bad: 0}}, state.tick), "rejects malformed ledger ID " + bad)
	_check(not Night.valid({"version": 1, "epoch": current, "hp": {existing: 85.5}}, state.tick), "rejects fractional health")


func _check_many_nights() -> void:
	var district := District.new()
	var cycles := 900
	var accepted := 0
	var largest_record := 0
	var old_id := ""
	for index in cycles:
		district.data.tick = Night.DUSK_TICK + index * Night.DAY_TICKS
		var id := Night.enemy_id(index, Vector2i.ZERO, 0)
		if not old_id.is_empty() and district.record_enemy_defeat(old_id, "skirmisher").accepted: break
		if not district.record_enemy_defeat(id, "skirmisher").accepted: break
		accepted += 1
		largest_record = maxi(largest_record, district.data[Night.FIELD].hp.size())
		old_id = id
	_check(accepted == cycles and district.data.coin == 38 + cycles * 4, "the same location pays again across 900 consecutive nights")
	_check(largest_record == 1 and district.data.kills.is_empty(), "hundreds of nights leave only the latest hunt in the ledger")
	_check(District.Progression.level(district.data.progression) == District.Progression.MAX_LEVEL,
		"repeatable fights can reach the existing level cap")


func _check_campaign_handoff(store: RefCounted) -> void:
	var district := District.new("00000000", "Fighter")
	district.command("take_cargo")
	district.command("deliver")
	district.data.case_outcome = "publish"
	district.command("finish")
	district.command("rest_until_dusk")
	var journey := Campaign.new("00000000", "Fighter", Campaign.PRIMARY_GEOGRAPHY)
	journey.capture_district(district)
	_check(store.save_session(journey, "handoff"), "legacy-compatible campaign slot needs no night records")
	var loaded: RefCounted = store.load_session("handoff")
	_check(loaded != null and not loaded.data.has(Night.FIELD) and not loaded.data.district.state.has(Night.FIELD),
		"absence of older night ledgers is preserved on load")
	if loaded == null: return
	var id := Night.enemy_id(0, Vector2i(1, 1), 0)
	_check(district.record_enemy_defeat(id, "skirmisher").accepted, "district awards a night defeat")
	var before: int = district.data.progression.xp
	loaded.capture_district(district)
	loaded.data.campaign_space = "overland"
	_check(loaded.record_enemy_defeat(id, "charger").accepted and loaded.data.progression.xp == before + 18,
		"same coordinates in overland use a separate ledger and the same traveller XP")
	_check(store.save_session(loaded, "handoff"), "both ledgers survive the same campaign checkpoint")
	loaded = store.load_session("handoff")
	_check(loaded != null, "campaign resumes with separate ledgers")
	if loaded == null: return
	var restored: RefCounted = store.restore_district(loaded)
	loaded.advance(Night.DAY_TICKS + Night.DAWN_TICK - int(loaded.data.tick))
	loaded.sync_district_traveller(restored)
	_check(restored.data.progression.xp == before + 18 and not restored.record_enemy_defeat(id, "skirmisher").accepted,
		"district round trip preserves same-night lockout and cross-map XP")
	loaded.capture_district(restored)
	loaded.data.campaign_space = "district"
	_check(store.save_session(loaded, "handoff"), "night ledgers accept a district checkpoint after dawn")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures.append(label)
	printerr("FAIL · " + label)


func _remove_tree(directory: String) -> void:
	for file in DirAccess.get_files_at(directory): DirAccess.remove_absolute(directory.path_join(file))
	for subdirectory in DirAccess.get_directories_at(directory): _remove_tree(directory.path_join(subdirectory))
	DirAccess.remove_absolute(directory)
