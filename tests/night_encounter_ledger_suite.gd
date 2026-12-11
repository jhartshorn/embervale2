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
	var district_store := DistrictStore.new(folder.path_join("district"))
	_check_rewards(district_store)
	_check_regeneration(district_store)
	_check_legacy_reinforcements(district_store)
	var district := District.new("00000000", "Mage")
	district.advance(Night.DAY_TICKS - 120 - int(district.data.tick))
	_check_reinforcements(district_store, district, Night.enemy_id(0, Vector2i(-2, 3), 0), Night.FIELD, Night.NIGHT_RESPAWN_TICKS)
	_check_bounds()
	_check_wave_bounds()
	_check_many_nights()
	var store := CampaignStore.new(folder.path_join("campaign"))
	_check_campaign_handoff(store)
	_check_day_patrols(store)
	_check_travel_patrols(store)
	var campaign := Campaign.new("00000000", "Fighter", Campaign.PRIMARY_GEOGRAPHY)
	_check_reinforcements(store, campaign, Night.day_enemy_id(0, -2, 3), Night.DAY_FIELD, Night.DAY_RESPAWN_TICKS)
	_remove_tree(folder)
	print("NIGHT_LEDGER_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func _check_clock_and_rest() -> void:
	var midnight := Night.DAY_TICKS
	_check(not Night.is_night(Night.DUSK_TICK - 1) and Night.is_night(Night.DUSK_TICK), "dusk changes at 20:00")
	_check(not Night.dusk_approaching(Night.DUSK_TICK - Night.DUSK_WARNING_TICKS - 1)
		and Night.dusk_approaching(Night.DUSK_TICK - Night.DUSK_WARNING_TICKS)
		and Night.dusk_approaching(midnight + Night.DUSK_TICK - 1)
		and not Night.dusk_approaching(midnight + Night.DUSK_TICK),
		"the travel warning precedes dusk on each day and gives way to night")
	_check(Night.is_night(midnight - 1) and Night.is_night(midnight), "night spans midnight")
	_check(Night.is_night(midnight + Night.DAWN_TICK - 1) and not Night.is_night(midnight + Night.DAWN_TICK), "dawn changes at 06:00")
	_check(Night.epoch(Night.DUSK_TICK - 1) == -1 and Night.epoch(Night.DUSK_TICK) == 0, "first dusk begins a fresh night")
	_check(Night.epoch(midnight) == 0 and Night.epoch(midnight + Night.DAWN_TICK) == 0, "midnight and dawn share the previous evening's epoch")
	_check(Night.epoch(midnight + Night.DUSK_TICK - 1) == 0 and Night.epoch(midnight + Night.DUSK_TICK) == 1,
		"the ledger advances at the next dusk")
	var dawn := midnight + Night.DAWN_TICK
	_check(Night.day_epoch(Night.DAWN_TICK - 1) == -1 and Night.day_epoch(Night.DAWN_TICK) == 0
		and Night.day_epoch(midnight) == 0 and Night.day_epoch(dawn - 1) == 0 and Night.day_epoch(dawn) == 1,
		"day patrols keep one occurrence through dusk and midnight until the next dawn")
	_check(not Night.dawn_grace_active(dawn - 1) and Night.dawn_grace_active(dawn)
		and Night.dawn_grace_active(dawn + Night.DAWN_GRACE_TICKS - 1)
		and not Night.dawn_grace_active(dawn + Night.DAWN_GRACE_TICKS), "the dawn grace lasts fifteen simulation seconds")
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
	_check(reloaded.data[Night.FIELD].hp.keys() == [next] and Night.health(reloaded.data, next, 55) == 0
		and reloaded.data.progression.xp == 42,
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


func _check_regeneration(store: RefCounted) -> void:
	var district := District.new("00000000", "Mage")
	district.advance(Night.DUSK_TICK - int(district.data.tick))
	var troll := Night.enemy_id(0, Vector2i(-2, 3), 0)
	var ogre := Night.enemy_id(0, Vector2i(-2, 3), 1)
	_check(not Night.recover_health(district.data, troll, 90, 90),
		"regeneration cannot create an encounter record for an unwounded spawn")
	_check(Night.record_health(district.data, troll, 80) and Night.recover_health(district.data, troll, 88, 90)
		and not Night.recover_health(district.data, troll, 91, 90),
		"regeneration can raise a real wound up to the troll’s maximum")
	_check(Night.record_health(district.data, ogre, 104) and store.save_session(district, "regeneration"),
		"wounded high-health enemies save together")
	var reloaded: RefCounted = store.load_session("regeneration")
	_check(reloaded != null and Night.health(reloaded.data, troll, 90) == 88 and Night.health(reloaded.data, ogre, 112) == 104,
		"regeneration and high-health wounds survive loading")
	if reloaded == null: return
	_check(reloaded.record_enemy_defeat(troll, "troll").accepted and not Night.recover_health(reloaded.data, troll, 90, 90)
		and reloaded.data.progression.xp == 24,
		"a defeated troll awards XP and cannot regenerate")
	reloaded.advance(Night.NIGHT_RESPAWN_TICKS)
	var replacement := Night.spawn_id(reloaded.data, troll)
	_check(replacement != troll and not Night.recover_health(reloaded.data, troll, 90, 90)
		and not Night.recover_health(reloaded.data, replacement, 90, 90),
		"stale regeneration cannot heal or overwrite a replacement patrol")


func _check_legacy_reinforcements(store: RefCounted) -> void:
	var district := District.new("00000000", "Mage")
	district.advance(Night.DUSK_TICK - int(district.data.tick))
	var base_id := Night.enemy_id(0, Vector2i(-2, 3), 0)
	var wounded := Night.enemy_id(0, Vector2i(-2, 3), 1)
	district.data[Night.FIELD] = {"version": Night.LEGACY_VERSION, "epoch": 0, "hp": {base_id: 0, wounded: 32}}
	_check(store.save_session(district, "legacy-reinforcements"), "the original encounter ledger remains loadable")
	var loaded: RefCounted = store.load_session("legacy-reinforcements")
	_check(loaded != null, "reloads the legacy patrol records")
	if loaded == null: return
	_check(Night.spawn_id(loaded.data, wounded) == wounded and Night.health(loaded.data, wounded, 55) == 32,
		"legacy wounds stay with the original patrol occurrence")
	_check(Night.spawn_id(loaded.data, base_id) == base_id + "/1" and not loaded.record_enemy_defeat(base_id, "skirmisher").accepted,
		"a legacy defeat can be reinforced without reopening the original reward")


func _check_reinforcements(store: RefCounted, session: RefCounted, base_id: String, field: String, delay: int) -> void:
	var slot := field.replace("_", "-") + "-reinforcements"
	var period := field.get_slice("_", 0)
	var gold := int(session.data.coin)
	_check(Night.spawn_id(session.data, base_id) == base_id and not session.data.has(field),
		period + " unchallenged slots offer the original occurrence without writing a record")
	_check(session.record_enemy_defeat(base_id, "skirmisher").accepted and Night.spawn_id(session.data, base_id).is_empty(),
		period + " defeat starts a quiet cooldown")
	session.advance(delay - 1)
	_check(store.save_session(session, slot), period + " saves a patrol cooldown " + store.error)
	var loaded: RefCounted = store.load_session(slot)
	_check(loaded != null and Night.spawn_id(loaded.data, base_id).is_empty(),
		period + " cooldown survives reload up to its final tick")
	if loaded == null: return
	loaded.advance(1)
	var first := Night.spawn_id(loaded.data, base_id)
	_check(first == base_id + "/1" and Night.can_spawn(loaded.data, first) and Night.health(loaded.data, first, 55) == 55,
		period + " first reinforcement arrives at full health exactly when its cooldown ends")
	_check(not loaded.record_enemy_defeat(base_id, "skirmisher").accepted and int(loaded.data.coin) == gold + 4,
		period + " stale defeat cannot pay after a reinforcement becomes available")
	_check(Night.record_health(loaded.data, first, 27) and store.save_session(loaded, slot),
		period + " saves a wounded reinforcement " + store.error)
	loaded = store.load_session(slot)
	_check(loaded != null, period + " reloads the reinforcement checkpoint")
	if loaded == null: return
	loaded.advance(delay * 2)
	_check(Night.spawn_id(loaded.data, base_id) == first and Night.health(loaded.data, first, 55) == 27,
		period + " a living wounded reinforcement persists beyond its spawn cooldown")
	_check(loaded.record_enemy_defeat(first, "skirmisher").accepted and Night.spawn_id(loaded.data, base_id).is_empty(),
		period + " defeating the reinforcement restarts the cooldown")
	loaded.advance(delay)
	var second := Night.spawn_id(loaded.data, base_id)
	_check(second == base_id + "/2" and Night.can_spawn(loaded.data, second) and not Night.can_spawn(loaded.data, first)
		and loaded.record_enemy_defeat(second, "skirmisher").accepted and int(loaded.data.coin) == gold + 12
		and loaded.data[field].hp.keys() == [base_id],
		period + " subsequent reinforcements pay once each and reuse one bounded slot record")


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
	var future := {"hp": 0, "wave": 1, "defeated_at": Night.DUSK_TICK + 1}
	_check(not Night.valid({"version": Night.VERSION, "epoch": current, "hp": {existing: future}}, state.tick),
		"rejects reinforcement cooldowns written in the future")


func _check_wave_bounds() -> void:
	var dusk := Night.DUSK_TICK
	var base_id := Night.enemy_id(0, Vector2i.ZERO, 0)
	var slot := {"hp": 0, "wave": 2, "defeated_at": dusk}
	var record := {"version": Night.VERSION, "epoch": 0, "hp": {base_id: slot}}
	_check(not Night.valid(record, dusk + Night.NIGHT_RESPAWN_TICKS),
		"a defeated reinforcement's wave must have been reachable on the defeat tick")
	slot.erase("defeated_at")
	slot.hp = 37
	_check(not Night.valid(record, dusk), "a wounded reinforcement's wave must have been reachable on the save tick")
	slot.wave = Night.DAY_TICKS / Night.NIGHT_RESPAWN_TICKS + 1
	_check(not Night.valid(record, dusk + Night.DAY_TICKS * 2),
		"newer save ticks cannot increase the wave limit of earlier cycles")
	slot.wave = 1
	slot.hp = 0
	slot.defeated_at = dusk
	_check(Night.valid(record, dusk), "validation allows an immediate first reinforcement for an untimed legacy defeat")
	var state := {"tick": dusk + Night.NIGHT_RESPAWN_TICKS, Night.FIELD: record}
	var next := Night.spawn_id(state, base_id)
	_check(next == base_id + "/2" and Night.record_health(state, next, 37) and Night.valid(record, state.tick),
		"a slot at the wave limit can replenish into a new valid save after its cooldown")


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


func _check_day_patrols(store: RefCounted) -> void:
	var journey := Campaign.new("00000000", "Fighter", Campaign.PRIMARY_GEOGRAPHY)
	journey.advance(Night.DUSK_TICK - int(journey.data.tick))
	var wounded := Night.day_enemy_id(0, 3_000_000_000, -3_000_000_000)
	var defeated := Night.day_enemy_id(0, -2, 3)
	var second := Night.day_enemy_id(0, -2, 3, 1)
	var legacy_wounded := "enemy/3000000000/-3000000000/0"
	var legacy_defeated := "enemy/-2/3/0"
	journey.data.enemy_hp[legacy_wounded] = 21
	journey.data.kills[legacy_defeated] = true
	journey.data.kills["nessa/gate/0"] = true
	var original_xp: int = journey.data.progression.xp
	_check(store.save_session(journey, "day-patrols"), "a primary save can have legacy roaming and authored outcomes")
	var loaded: RefCounted = store.load_session("day-patrols")
	_check(loaded != null and Night.health(loaded.data, wounded, 55) == 21 and not Night.can_spawn(loaded.data, defeated),
		"legacy wounds and defeats migrate into the current dawn-to-dawn record")
	if loaded == null: return
	_check(loaded.data[Night.DAY_FIELD].hp == {wounded: 21, defeated: 0}
		and loaded.data.kills == journey.data.kills and loaded.data.progression.xp == original_xp
		and loaded.data.coin == journey.data.coin,
		"migration preserves historical outcomes and does not award gold or XP")
	_check(Night.can_spawn(loaded.data, second) and Night.health(loaded.data, second, 55) == 55
		and Night.record_health(loaded.data, second, 32) and not Night.can_spawn(loaded.data, defeated),
		"the second patrol in a chunk starts at full health and tracks wounds independently of the legacy defeat")
	var night := Night.enemy_id(0, Vector2i(-2, 3), 0)
	var before: int = loaded.data.coin
	_check(loaded.record_enemy_defeat(night, "skirmisher").accepted and Night.health(loaded.data, defeated, 55) == 0,
		"a night enemy at the same coordinates has its own occurrence")
	_check(loaded.record_enemy_defeat(wounded, "skirmisher").accepted
		and not loaded.record_enemy_defeat(wounded, "skirmisher").accepted and loaded.data.coin == before + 8,
		"a daytime fight can finish after dusk with one reward")
	_check(store.save_session(loaded, "day-patrols"), "day and night records save together")
	loaded = store.load_session("day-patrols")
	_check(loaded != null and not Night.can_spawn(loaded.data, wounded) and not Night.can_spawn(loaded.data, night),
		"reloading preserves both defeat records")
	if loaded == null: return
	_check(Night.can_spawn(loaded.data, second) and Night.health(loaded.data, second, 55) == 32
		and not Night.can_spawn(loaded.data, defeated), "saving and reloading preserves both patrols in the same chunk")
	loaded.advance(Night.DAY_TICKS + Night.DAWN_TICK - int(loaded.data.tick))
	_check(store.save_session(loaded, "day-patrols"), "an unopened new daytime roster saves with the old record")
	loaded = store.load_session("day-patrols")
	if loaded == null:
		_check(false, "a save with a previous day's patrols loads")
		return
	var next := Night.day_enemy_id(1, -2, 3)
	_check(Night.can_spawn(loaded.data, next) and not Night.can_spawn(loaded.data, defeated),
		"the next dawn renews a patrol without importing its legacy defeat again")
	_check(loaded.record_enemy_defeat(next, "skirmisher").accepted and loaded.data[Night.DAY_FIELD].hp.keys() == [next]
		and Night.health(loaded.data, night, 55) == 0, "day turnover bounds the record independently of the night roster")
	var invalid: Dictionary = loaded.snapshot()
	invalid.revision = "1"
	invalid.state[Night.DAY_FIELD].hp = {"day/1/-2/3/3": 0}
	_check(store.validate(invalid).contains("Invalid day encounter record"), "day patrol records reject slots beyond the roster")
	invalid.state[Night.DAY_FIELD].hp = {night: 0}
	_check(store.validate(invalid).contains("Invalid day encounter record"), "day patrol records reject night IDs")
	invalid.state[Night.DAY_FIELD] = {"version": Night.VERSION, "epoch": 2, "hp": {}}
	_check(store.validate(invalid).contains("Invalid day encounter record"), "day patrol records reject future epochs")

	var prototype := Campaign.new("00000000", "Mage")
	prototype.data.kills[legacy_defeated] = true
	_check(store.save_session(prototype, "old-prototype"), "the old campaign prototype still saves permanent roaming kills")
	var restored: RefCounted = store.load_session("old-prototype")
	_check(restored != null and restored.data.kills.has(legacy_defeated) and not restored.data.has(Night.DAY_FIELD),
		"prototype saves keep permanent outcomes without creating a day roster")


func _check_travel_patrols(store: RefCounted) -> void:
	var journey := Campaign.new("00000000", "Fighter", Campaign.PRIMARY_GEOGRAPHY)
	journey.advance(Night.DUSK_TICK - int(journey.data.tick))
	var day := Night.day_enemy_id(0, -2, 3, Night.DAY_TRAVEL_SLOT)
	var first := Night.enemy_id_at(0, -2, 3, Night.NIGHT_TRAVEL_SLOT)
	var second := Night.enemy_id_at(0, -2, 3, Night.NIGHT_TRAVEL_SLOT + 1)
	# A traveller can cross dusk with wounds recorded against older chunk patrols.
	var ambient_day := Night.day_enemy_id(0, -2, 3, 1)
	var ambient_night := Night.enemy_id_at(0, -2, 3, 5)
	journey.data[Night.DAY_FIELD] = {"version": Night.LEGACY_VERSION, "epoch": 0, "hp": {ambient_day: 17}}
	journey.data[Night.FIELD] = {"version": Night.LEGACY_VERSION, "epoch": 0, "hp": {ambient_night: 41}}
	_check(Night.record_health(journey.data, day, 11) and Night.record_health(journey.data, first, 23)
		and Night.record_health(journey.data, second, 31), "travel patrols can join existing day and night records")
	_check(store.save_session(journey, "travel"), "wounded travel patrols save alongside ambient patrols")
	var loaded: RefCounted = store.load_session("travel")
	_check(loaded != null and Night.health(loaded.data, day, 28) == 11 and Night.health(loaded.data, first, 55) == 23
		and Night.health(loaded.data, second, 55) == 31 and Night.health(loaded.data, ambient_day, 28) == 17
		and Night.health(loaded.data, ambient_night, 55) == 41, "reload keeps travel and chunk wounds separate at equal coordinates")
	if loaded == null: return
	_check(loaded.record_enemy_defeat(day, "skirmisher").accepted and loaded.record_enemy_defeat(first, "skirmisher").accepted
		and store.save_session(loaded, "travel"), "a day scout and night hunter can fall together at dusk")
	loaded = store.load_session("travel")
	_check(loaded != null and Night.spawn_id(loaded.data, day).is_empty() and Night.spawn_id(loaded.data, first).is_empty()
		and not loaded.record_enemy_defeat(first, "skirmisher").accepted, "reload preserves travel cooldowns and prevents duplicate rewards")
	if loaded == null: return
	loaded.advance(Night.NIGHT_RESPAWN_TICKS)
	_check(Night.spawn_id(loaded.data, first) == first + "/1" and Night.health(loaded.data, second, 55) == 31
		and Night.spawn_id(loaded.data, day).is_empty(), "the fallen night hunter returns before the scout without healing its partner")
	loaded.advance(Night.DAY_RESPAWN_TICKS - Night.NIGHT_RESPAWN_TICKS)
	_check(Night.spawn_id(loaded.data, day) == day + "/1" and not Night.can_spawn(loaded.data, day),
		"the day scout has an independent cooldown and cannot pay for the original defeat again")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures.append(label)
	printerr("FAIL · " + label)


func _remove_tree(directory: String) -> void:
	for file in DirAccess.get_files_at(directory): DirAccess.remove_absolute(directory.path_join(file))
	for subdirectory in DirAccess.get_directories_at(directory): _remove_tree(directory.path_join(subdirectory))
	DirAccess.remove_absolute(directory)
