extends SceneTree

const District = preload("res://src/game/session.gd")
const Campaign = preload("res://src/game/campaign_session.gd")
const DistrictStore = preload("res://src/save/store.gd")
const CampaignStore = preload("res://src/save/campaign_store.gd")
const Progression = preload("res://src/game/progression.gd")
const Combat = preload("res://src/combat/player_combat.gd")
const Loot = preload("res://src/game/loot.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	var directory := OS.get_cache_dir().path_join("embervale-training-" + str(OS.get_process_id()))
	var campaign_store := CampaignStore.new(directory)
	_check_quest_and_enemy_progress()
	_check_recovery()
	_check_save_and_transfer(campaign_store, directory)
	_check_techniques_and_supplies(campaign_store)
	for slot: String in campaign_store.slots():
		var folder := directory.path_join(slot)
		for file: String in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(directory)
	print("PROGRESSION_INTEGRATION_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func _check_quest_and_enemy_progress() -> void:
	var district := _opening()
	var progress: Dictionary = district.data.progression
	_check(progress.xp == 125 and Progression.level(progress) == 1, "delivery and receipt case earn XP")
	district.command("finish")
	district.command("deliver")
	_check(progress.xp == 125, "repeating a completed quest pays no extra experience")
	var coin: int = district.data.coin
	district.record_enemy_defeat("fane/skirmisher", "skirmisher")
	var reward: Dictionary = district.record_enemy_defeat("fane/guardian", "charger")
	_check(progress.xp == 155 and Progression.level(progress) == 2, "ordinary Fane defeats earn the first level")
	_check(reward.message.contains("Training is available"), "the level notice has words rather than XP numbers")
	_check(not district.record_enemy_defeat("fane/guardian", "charger").accepted and progress.xp == 155
		and district.data.coin == coin + 8, "repeated defeat awards neither experience nor gold")
	district.data.hp = 8
	_check(district.level_attribute("con") and district.data.hp == 12 and district.max_hp() == 16,
		"Constitution grants a filled heart without erasing existing damage")
	_check(not district.level_attribute("int"), "one trained attribute spends the earned point")

	var social := _opening()
	social.command("ferry")
	_check(social.level_attribute("cha") and social.potion_price() == 7, "Charisma affects a useful purchase")
	coin = social.data.coin
	social.command("buy_potion")
	_check(social.data.coin == coin - 7, "the purchase uses the advertised Charisma price")
	var result: Dictionary = social.command_result("persuade")
	var original: Dictionary = social.data.checks.reeve.duplicate()
	_check(original.modifier == 1 and not result.message.contains("d20"), "persuasion saves the modifier and keeps numbers off the dialogue")
	social.data.progression.xp = Progression.xp_for_level(4)
	social.level_attribute("cha")
	social.level_attribute("cha")
	social.command_result("persuade")
	_check(social.data.checks.reeve == original, "later training cannot reroll or rewrite a resolved persuasion check")


func _check_recovery() -> void:
	var district := District.new("00000000", "Mage")
	district.data.stamina = 0
	district.data.magicka = 0
	district.data.last_resource_spend = district.data.tick
	district.advance(30)
	_check(district.data.magicka == 0 and district.data.stamina == 0, "paid actions delay passive recovery")
	district.advance(60)
	_check(district.data.stamina == 10 and district.data.magicka == 6, "Focus and Mana recover at distinct rates")
	var campaign := Campaign.new("00000000", "Mage")
	campaign.data.stamina = 0
	campaign.data.magicka = 0
	campaign.data.last_resource_spend = campaign.data.tick
	for frame in 90: campaign.advance()
	_check(campaign.data.stamina == district.data.stamina and campaign.data.magicka == district.data.magicka,
		"recovery is identical across the district and overland clocks")
	campaign.data.progression.xp = Progression.xp_for_level(3)
	campaign.level_attribute("wis")
	campaign.level_attribute("wis")
	campaign.data.magicka = 0
	campaign.data.last_resource_spend = campaign.data.tick
	campaign.advance(90)
	_check(campaign.data.magicka > district.data.magicka, "Wisdom improves active recovery")


func _check_save_and_transfer(store: RefCounted, directory: String) -> void:
	var district := _opening()
	district.command("ferry")
	district.level_attribute("int")
	var journey := Campaign.new("00000000", "Mage", Campaign.PRIMARY_GEOGRAPHY)
	journey.capture_district(district)
	_check(store.save_session(journey, "training"), "campaign saves compatible earned attributes")
	district.data.progression.attributes.int += 1
	_check(Progression.score(journey.data.progression, "int") == 16, "live district attributes cannot mutate an archived checkpoint")
	var loaded: RefCounted = store.load_session("training")
	_check(loaded != null and Progression.score(loaded.data.progression, "int") == 16, "trained offense survives reload")
	if loaded == null: return
	_check(loaded.data.progression == journey.data.progression and
		store.restore_district(loaded).data.progression == journey.data.progression,
		"progression retains integer fields in both records after a JSON round trip")
	loaded.data.campaign_space = "overland"
	loaded.record_enemy_defeat("nessa/gate/0", "skirmisher")
	_check(store.save_session(loaded, "training"), "overland earns XP with its district unloaded")
	loaded = store.load_session("training")
	var resumed: RefCounted = store.restore_district(loaded)
	loaded.sync_district_traveller(resumed)
	_check(resumed.data.progression.xp == 167 and Progression.score(resumed.data.progression, "int") == 16,
		"returning to the district carries overland XP and earlier training")
	loaded.capture_district(resumed)
	loaded.data.campaign_space = "district"
	_check(store.save_session(loaded, "training"), "the new traveller record and district publish together")
	var inconsistent: Dictionary = loaded.snapshot()
	inconsistent.revision = "10"
	inconsistent.state.progression.attributes.int = 15
	_check(store.validate(inconsistent).contains("out of sync"), "the store rejects divergent active traveller records")

	var legacy: Dictionary = loaded.snapshot()
	legacy.revision = "1"
	legacy.state.erase("progression")
	legacy.state.district.state.erase("progression")
	var folder := directory.path_join("pre-training")
	DirAccess.make_dir_recursive_absolute(folder)
	var payload := JSON.stringify(legacy)
	var file := FileAccess.open(folder.path_join("a.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"payload": payload, "sha256": payload.sha256_text()}))
	file.close()
	var migrated: RefCounted = store.load_session("pre-training")
	_check(migrated != null and migrated.data.progression.xp == 167
		and migrated.data.progression == migrated.data.district.state.progression,
		"legacy migration credits completed quests and recorded defeats exactly once (%s)" %
			[store.validate(JSON.parse_string(payload)) if migrated == null else str(migrated.data.progression)])
	if migrated != null:
		var xp: int = migrated.data.progression.xp
		_check(store.save_session(migrated, "pre-training")
			and int(store.load_session("pre-training").data.progression.xp) == xp, "reloading a migrated slot does not replay awards")
	var legacy_district: Dictionary = district.snapshot()
	legacy_district.state.erase("progression")
	var migrated_demo := DistrictStore.new().restore_snapshot(legacy_district)
	_check(migrated_demo.data.progression.xp == 155, "the standalone receipt save has the same migration rules")


func _opening() -> RefCounted:
	var district := District.new("00000000", "Mage")
	district.command("take_cargo")
	district.command("deliver")
	district.data.case_outcome = "publish"
	district.command("finish")
	return district


func _check_techniques_and_supplies(store: RefCounted) -> void:
	for calling in ["Fighter", "Mage"]:
		var journey := Campaign.new("00000000", calling, Campaign.PRIMARY_GEOGRAPHY)
		var district: RefCounted = store.restore_district(journey)
		var state: Dictionary = district.data
		state.progression.version = Progression.LEGACY_VERSION
		_check(Progression.valid(state.progression, calling)
			and not Progression.choose_technique(state.progression, calling, true),
			calling + " opens an old record with its standard ability before the inn defence")
		Progression.award_milestone(state.progression, "inn_defence")
		_check(Progression.choose_technique(state.progression, calling, true)
			and Progression.valid(state.progression, calling), calling + " unlocks a valid alternate")
		if calling == "Fighter":
			_check(Combat.ability_name(state, 0) == "Driving shove" and Combat.shove_reach(state) == 6.25,
				"Driving shove changes its live name and reach")
		else:
			_check(Combat.ability_name(state, 1) == "Quick ward" and Combat.ability_cost(state, 1) == 11
				and Combat.ward_duration(state) == 108, "Quick ward changes its live cost and duration")
		var purse: int = state.coin
		_check(district.command_result("buy_stone_draught").accepted
			and district.command_result("buy_stone_draught").accepted
			and not district.command_result("buy_stone_draught").accepted
			and state.coin == purse - 2 * District.STONE_DRAUGHT_PRICE
			and Loot.draught_count(state, "stone_draught") == 2, calling + " buys only up to the draught cap")
		_check(district.command_result("ferry").accepted and not district.command_result("ferry").accepted
			and Loot.owned_gear(state) == ["waysteel"], calling + " earns a guaranteed weapon once")
		journey.capture_district(district)
		var slot: String = calling.to_lower() + "_technique"
		_check(store.save_checkpoint(journey, slot), calling + " saves kit and quest reward together")
		var saved: RefCounted = store.load_session(slot)
		if saved == null:
			_check(false, calling + " reloads the upgraded campaign")
			continue
		var returned: RefCounted = store.restore_district(saved)
		saved.sync_district_traveller(returned)
		_check(returned.data.progression.technique == Progression.TECHNIQUES[calling]
			and Loot.owned_gear(returned.data) == ["waysteel"] and returned.data.ferry_done,
			calling + " carries the technique, weapon and completion back into the district")
		_check(Progression.choose_technique(returned.data.progression, calling, false)
			and not returned.data.progression.has("technique"), calling + " can return to the standard ability")


func _check(passed: bool, label: String) -> void:
	checks += 1
	if passed: return
	failures.append(label)
	printerr("FAIL · " + label)
