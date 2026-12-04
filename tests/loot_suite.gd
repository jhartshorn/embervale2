extends SceneTree

const Campaign = preload("res://src/game/campaign_session.gd")
const CampaignStore = preload("res://src/save/campaign_store.gd")
const Loot = preload("res://src/game/loot.gd")
const SEEDS = ["00000000", "00000001", "A82E31BE"]
const SAMPLE_SIZE := 4096

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_check_rolls()
	_check_rewards()
	_check_effects()
	_check_checkpoint()
	print("LOOT_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func _check(passed: bool, label: String) -> void:
	checks += 1
	if passed: return
	failures.append(label)
	printerr("FAIL · " + label)


func _check_rolls() -> void:
	var profiles := {
		"settlement": {"weights": [8000, 1800, 200, 0, 0], "gold": Vector2i(2, 4)},
		"wilderness": {"weights": [6900, 2500, 500, 80, 20], "gold": Vector2i(3, 5)},
		"dungeon": {"weights": [5400, 3200, 1100, 250, 50], "gold": Vector2i(4, 7)},
		"fort": {"weights": [4200, 3600, 1700, 400, 100], "gold": Vector2i(5, 8)},
	}
	var tiers := ["common", "uncommon", "rare", "epic", "ultra_rare"]
	var items_by_tier := {
		"common": ["gold", "healing_draught"], "uncommon": ["might_draught", "stone_draught"],
		"rare": ["waysteel"], "epic": ["emberbound"], "ultra_rare": ["stormbound"],
	}
	for profile: String in profiles:
		var first: Dictionary = Loot.roll(SEEDS[0], "test/one", profile)
		var different_seeds := {}
		var different_containers := {}
		for seed: String in SEEDS:
			for id in ["test/one", "test/two", "test/three"]:
				var rolled: Dictionary = Loot.roll(seed, id, profile)
				_check(rolled == Loot.roll(seed.to_lower(), id, profile) and not rolled.is_empty(),
					"%s uses the canonical seed for %s %s" % [profile, seed, id])
				if id == "test/one": different_seeds[str(rolled)] = true
				if seed == SEEDS[0]: different_containers[str(rolled)] = true
		_check(first == Loot.roll(SEEDS[0], "test/one", profile), profile + " roll is independent of intervening rolls")
		_check(different_seeds.size() > 1 and different_containers.size() > 1, profile + " uses both stable seed and container ID")

		var seen := {}
		var gold_bounds: Vector2i = profiles[profile].gold
		var valid_contents := true
		for index in SAMPLE_SIZE:
			var reward: Dictionary = Loot.roll("%08X" % index, "test/distribution", profile)
			var tier: String = reward.get("tier", "")
			var id: String = reward.get("item_id", "")
			var gold: int = int(reward.get("gold", 0)) - (3 if id == "gold" else 0)
			seen[tier] = seen.get(tier, 0) + 1
			valid_contents = valid_contents and id in items_by_tier.get(tier, []) and gold >= gold_bounds.x and gold <= gold_bounds.y
		_check(valid_contents, profile + " always grants bounded gold and an item from the rolled tier")
		for tier_index in tiers.size():
			var tier: String = tiers[tier_index]
			var observed: int = seen.get(tier, 0)
			var probability := float(profiles[profile].weights[tier_index]) / 10000.0
			var expected := SAMPLE_SIZE * probability
			var tolerance := maxf(5.0, 6.0 * sqrt(expected * (1.0 - probability)))
			var plausible := observed == 0 if probability == 0.0 else observed > 0 and absf(observed - expected) <= tolerance
			_check(plausible, "%s %s occurs within the expected distribution (%d/%d)" % [profile, tier, observed, SAMPLE_SIZE])
	_check(Loot.roll("invalid", "test/one", "fort").is_empty()
		and Loot.roll(SEEDS[0], "", "fort").is_empty()
		and Loot.roll(SEEDS[0], "test/one", "unknown").is_empty(), "invalid roll inputs award nothing")


func _check_rewards() -> void:
	var state := {"calling": "Fighter", "coin": 0, "potions": 4, "tick": 0}
	var healing := _find_reward("healing_draught")
	var might := _find_reward("might_draught")
	var stone := _find_reward("stone_draught")
	var weapon := _find_reward("stormbound")
	_check(not healing.is_empty() and not might.is_empty() and not stone.is_empty() and not weapon.is_empty(),
		"all grant fixtures can be supplied by actual container rolls")
	if healing.is_empty() or might.is_empty() or stone.is_empty() or weapon.is_empty(): return

	var rows: Array[Dictionary] = Loot.grant(state, healing)
	_check(state.potions == 5 and state.coin == healing.gold and _has_reward(rows, "healing_draught", 1)
		and _has_reward(rows, "gold", healing.gold), "healing and gold immediately enter their existing stacks")
	rows = Loot.grant(state, healing)
	var conversion: int = healing.gold + 3
	_check(state.potions == 5 and state.coin == healing.gold + conversion and _reward_quantity(rows, "gold") == conversion
		and not _has_reward(rows, "healing_draught", 1), "capped healing becomes gold and its receipt reflects the conversion")

	Loot.grant(state, might)
	Loot.grant(state, might)
	var previous_coin: int = state.coin
	rows = Loot.grant(state, might)
	_check(Loot.draught_count(state, "might_draught") == 2 and not _has_reward(rows, "might_draught", 1)
		and state.coin == previous_coin + might.gold + 3, "stat draught overflow converts without blocking the whole pickup")
	Loot.grant(state, stone)
	_check(Loot.draught_count(state, "stone_draught") == 1 and Loot.active_draught(state).is_empty(),
		"stacked stat draughts wait for deliberate use")

	rows = Loot.grant(state, weapon)
	_check(Loot.owned_gear(state) == ["stormbound"] and Loot.equipped_gear(state).is_empty()
		and _has_reward(rows, "stormbound", 1), "a new weapon is collected once and retains the player's loadout")
	previous_coin = state.coin
	rows = Loot.grant(state, weapon)
	conversion = weapon.gold + 15
	_check(Loot.owned_gear(state) == ["stormbound"] and state.coin == previous_coin + conversion
		and _reward_quantity(rows, "gold") == conversion and not _has_reward(rows, "stormbound", 1),
		"a second copy from another roll becomes gold and never occupies an inventory slot")
	var mage := {"calling": "Mage", "coin": 0, "potions": 0, "tick": 0}
	var mage_rows: Array[Dictionary] = Loot.grant(mage, weapon)
	var staff: Dictionary = mage_rows.back()
	var sword: Dictionary = Loot.item("stormbound", "Fighter")
	_check(staff.id == sword.id and staff.tier == sword.tier and staff.name.ends_with("Staff")
		and sword.name.ends_with("Sword") and staff.icon != sword.icon,
		"the same rarity roll awards the calling's matching weapon name and art")


func _check_effects() -> void:
	for calling in ["Fighter", "Mage"]:
		var state := {"calling": calling, "coin": 0, "potions": 0, "tick": 200}
		_check(Loot.attack_bonus(state, 18, false) == 0 and Loot.attack_bonus(state, 32, true) == 0
			and Loot.mitigation(state) == 0, calling + " starter stats keep their existing values")
		_check(not Loot.equip(state, "stormbound") and not Loot.drink(state, "stone_draught"),
			calling + " cannot equip or drink an unowned item")
		for row in [["waysteel", -1, 2], ["emberbound", 1, 2], ["stormbound", 2, 5]]:
			Loot.grant(state, _find_reward(row[0]))
			_check(Loot.equip(state, row[0]) and Loot.equipped_gear(state) == row[0]
				and Loot.attack_bonus(state, 18, false) == row[1] and Loot.attack_bonus(state, 32, true) == row[2],
				calling + " receives the expected quick and heavy changes with " + row[0])
		Loot.grant(state, _find_reward("might_draught"))
		Loot.grant(state, _find_reward("stone_draught"))
		_check(Loot.drink(state, "might_draught") and Loot.draught_count(state, "might_draught") == 0
			and Loot.active_draught(state) == "might_draught" and Loot.attack_bonus(state, 32, true) == 8,
			calling + " spends one Might, granting a bounded attack bonus alongside the equipped weapon")
		state.tick += 100
		_check(not Loot.drink(state, "stone_draught") and Loot.draught_count(state, "stone_draught") == 1
			and Loot.active_draught(state) == "might_draught", calling + " keeps the second draught while Might is active")
		state.tick += 800
		_check(Loot.drink(state, "stone_draught") and Loot.active_draught(state) == "stone_draught"
			and Loot.mitigation(state) == 1 and Loot.attack_bonus(state, 32, true) == 5,
			calling + " can drink Stone when the first draught expires")
		state.tick += 899
		_check(Loot.mitigation(state) == 1, calling + " Stone stays active until the last tick")
		state.tick += 1
		_check(Loot.active_draught(state).is_empty() and Loot.mitigation(state) == 0,
			calling + " Stone expires when its recorded duration ends")
		_check(Loot.equip(state, "") and Loot.attack_bonus(state, 18, false) == 0,
			calling + " can return to starter gear without losing ownership")


func _check_checkpoint() -> void:
	var path := OS.get_cache_dir().path_join("embervale-loot-" + str(OS.get_process_id()))
	var store := CampaignStore.new(path)
	var journey := Campaign.new(SEEDS[0], "Mage", Campaign.PRIMARY_GEOGRAPHY)
	journey.data.opened_caches = {"nessa_supplies": true}
	var legacy: Dictionary = journey.snapshot()
	legacy.revision = "1"
	legacy.state.erase("loot")
	legacy.state.district.state.erase("loot")
	_check(store.validate(legacy).is_empty(), "a checkpoint from before random loot remains valid")
	var resumed: RefCounted = store.restore_snapshot(legacy)
	_check(resumed.data.opened_caches == {"nessa_supplies": true} and Loot.owned_gear(resumed.data).is_empty(),
		"restoring old data keeps previously opened chests and defaults to the starter gear")

	Loot.grant(journey.data, _find_reward("waysteel"))
	Loot.grant(journey.data, _find_reward("might_draught"))
	Loot.grant(journey.data, _find_reward("stone_draught"))
	Loot.equip(journey.data, "waysteel")
	Loot.drink(journey.data, "stone_draught")
	var expected: Dictionary = journey.data.loot.duplicate(true)
	var changed: Dictionary = journey.snapshot()
	changed.revision = "1"
	changed.state.loot.equipped = "stormbound"
	_check(not store.validate(changed).is_empty(), "the checkpoint rejects equipment the player has never collected")
	changed.state.loot = expected.duplicate(true)
	changed.state.loot.draughts.might_draught = 3
	_check(not store.validate(changed).is_empty(), "the checkpoint rejects a draught stack beyond its cap")

	var slot := "loot"
	_check(store.save_session(journey, slot), "loot is written by the existing checkpoint store (%s)" % store.error)
	resumed = store.load_session(slot)
	_check(resumed != null and resumed.data.loot == expected and Loot.mitigation(resumed.data) == 1
		and resumed.data.opened_caches == journey.data.opened_caches, "gear, draught, active effect and opening state survive a JSON round trip")
	if resumed != null:
		var district: RefCounted = store.restore_district(resumed)
		resumed.sync_district_traveller(district)
		_check(Loot.equipped_gear(district.data) == "waysteel" and Loot.mitigation(district.data) == 1,
			"the indoor traveller retains the surface weapon and active stat draught")
		district.data.space = "dungeon"
		district.data.last_safe_space = "dungeon"
		resumed.data.campaign_space = "district"
		district.advance(900)
		_check(Loot.drink(district.data, "might_draught"), "the equipped traveller can use a stat draught indoors")
		resumed.capture_district(district)
		_check(store.save_session(resumed, slot), "a checkpoint with an indoor loot change saves successfully (%s)" % store.error)
		resumed = store.load_session(slot)
		_check(resumed != null and resumed.data.campaign_space == "district"
			and Loot.active_draught(resumed.data) == "might_draught", "a stat draught used indoors survives the checkpoint")
		if resumed != null:
			district = store.restore_district(resumed)
			district.data.space = "surface"
			district.data.last_safe_space = "surface"
			resumed.capture_district(district)
			resumed.place_surface_from_district(district)
			_check(resumed.data.campaign_space == "overland" and Loot.attack_bonus(resumed.data, 32, true) == 5,
				"returning outside carries indoor loot changes into surface combat")
	var folder := path.path_join(slot)
	for file: String in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(path)


func _find_reward(item_id: String) -> Dictionary:
	for index in SAMPLE_SIZE:
		var reward: Dictionary = Loot.roll("%08X" % index, "test/reward", "fort")
		if reward.get("item_id") == item_id: return reward
	return {}


func _has_reward(rows: Array[Dictionary], id: String, quantity: int) -> bool:
	return rows.any(func(row: Dictionary) -> bool: return row.get("id") == id and row.get("quantity") == quantity)


func _reward_quantity(rows: Array[Dictionary], id: String) -> int:
	var quantity := 0
	for row: Dictionary in rows:
		if row.id == id: quantity += int(row.quantity)
	return quantity
