extends RefCounted

const Generator = preload("res://src/world/generator.gd")

const MAX_GOLD = 100000000
const MAX_HEALING_DROP_STACK = 5
const MAX_DRAUGHT_STACK = 2
const DRAUGHT_DURATION = 900
const MAX_DRAUGHT_EXPIRY = 1000000000 + DRAUGHT_DURATION

const TIERS = ["common", "uncommon", "rare", "epic", "ultra_rare"]
const TIER_NAMES = {
	"common": "Common", "uncommon": "Uncommon", "rare": "Rare",
	"epic": "Epic", "ultra_rare": "Ultra-rare",
}
const PROFILES = {
	"settlement": {"weights": [8000, 1800, 200, 0, 0], "purse": Vector2i(2, 4)},
	"wilderness": {"weights": [6900, 2500, 500, 80, 20], "purse": Vector2i(3, 5)},
	"dungeon": {"weights": [5400, 3200, 1100, 250, 50], "purse": Vector2i(4, 7)},
	"fort": {"weights": [4200, 3600, 1700, 400, 100], "purse": Vector2i(5, 8)},
}
const DRAUGHT_IDS = ["might_draught", "stone_draught"]
const GEAR_IDS = ["waysteel", "emberbound", "stormbound"]
const ICON_DIR = "res://assets/loot/"
const ITEMS = {
	"gold": {"name": "Gold", "tier": "common", "kind": "currency", "icon": "gold.png",
		"description": "Spend at shops and services."},
	"healing_draught": {"name": "Healing draught", "tier": "common", "kind": "healing",
		"icon": "healing_draught.png", "description": "Restores up to one and a half hearts.", "conversion": 3},
	"might_draught": {"name": "Might draught", "tier": "uncommon", "kind": "draught",
		"icon": "attack_draught.png", "description": "+10% weapon damage for 15 seconds.", "conversion": 3},
	"stone_draught": {"name": "Stone draught", "tier": "uncommon", "kind": "draught",
		"icon": "defense_draught.png", "description": "Absorbs a quarter-heart per hit for 15 seconds.", "conversion": 3},
	"waysteel": {"name": "Waysteel", "tier": "rare", "kind": "gear", "icon": "rare.png",
		"description": "+2 heavy damage, −1 quick damage.", "conversion": 7},
	"emberbound": {"name": "Emberbound", "tier": "epic", "kind": "gear", "icon": "epic.png",
		"description": "+1 quick damage and +2 fire damage on heavy attacks.", "conversion": 10},
	"stormbound": {"name": "Stormbound", "tier": "ultra_rare", "kind": "gear", "icon": "ultra_rare.png",
		"description": "+10% weapon damage and +2 lightning damage on heavy attacks.", "conversion": 15},
}


static func new_record() -> Dictionary:
	return {"draughts": {"might_draught": 0, "stone_draught": 0},
		"owned": [], "equipped": "", "active": "", "active_until": 0}


static func validate(record: Variant) -> String:
	if not record is Dictionary: return "Invalid loot record."
	var draughts: Variant = record.get("draughts")
	if not draughts is Dictionary or draughts.size() != DRAUGHT_IDS.size():
		return "Invalid loot draughts."
	for id: String in DRAUGHT_IDS:
		if not _whole_in_range(draughts.get(id), 0, MAX_DRAUGHT_STACK):
			return "Invalid loot draught count."
	var owned: Variant = record.get("owned")
	if not owned is Array or owned.size() > GEAR_IDS.size():
		return "Invalid loot gear."
	var seen := []
	for id in owned:
		if not GEAR_IDS.has(id) or seen.has(id): return "Invalid loot gear."
		seen.append(id)
	var equipped: Variant = record.get("equipped")
	if not equipped is String or (equipped != "" and not owned.has(equipped)):
		return "Invalid equipped loot gear."
	var active: Variant = record.get("active")
	var expiry: Variant = record.get("active_until")
	if not active is String or (active != "" and not DRAUGHT_IDS.has(active)):
		return "Invalid active loot draught."
	var first_tick := 0 if active == "" else DRAUGHT_DURATION
	var last_tick := 0 if active == "" else MAX_DRAUGHT_EXPIRY
	if not _whole_in_range(expiry, first_tick, last_tick):
		return "Invalid loot draught expiry."
	return ""


static func normalise(record: Dictionary) -> void:
	for id: String in DRAUGHT_IDS:
		record.draughts[id] = int(record.draughts[id])
	record.active_until = int(record.active_until)


static func _whole_in_range(value: Variant, minimum: int, maximum: int) -> bool:
	if value is int: return minimum <= value and value <= maximum
	return value is float and is_finite(value) and floorf(value) == value and minimum <= value and value <= maximum


static func item(id: String, calling: String = "Fighter") -> Dictionary:
	if not ITEMS.has(id): return {}
	var details: Dictionary = ITEMS[id].duplicate()
	details.id = id
	if details.kind == "gear":
		details.name += " Staff" if calling == "Mage" else " Sword"
		details.icon = ("mage_" if calling == "Mage" else "knight_") + details.icon
	details.icon = ICON_DIR + details.icon
	return details


static func roll(seed: String, container_id: String, profile: String) -> Dictionary:
	var canonical := Generator.canonical_seed(seed)
	if canonical.is_empty() or container_id.is_empty() or not PROFILES.has(profile): return {}
	var rules: Dictionary = PROFILES[profile]
	var purse: Vector2i = rules.purse
	var gold := purse.x + _draw(canonical, container_id, "gold") % (purse.y - purse.x + 1)
	var tier := _tier(_draw(canonical, container_id, "tier") % 10000, rules.weights)
	var pick := _draw(canonical, container_id, "item") % 100
	var reward_id: String
	match tier:
		"common":
			reward_id = "healing_draught" if pick < 65 else "gold"
			if reward_id == "gold": gold += 3
		"uncommon":
			reward_id = DRAUGHT_IDS[0 if pick < 50 else 1]
		"rare":
			reward_id = "waysteel"
		"epic":
			reward_id = "emberbound"
		"ultra_rare":
			reward_id = "stormbound"
	return {"gold": gold, "item_id": reward_id, "tier": tier}


static func _draw(seed: String, container_id: String, purpose: String) -> int:
	return Generator.draw(seed, "container-loot-v1", container_id + "/" + purpose)


static func _tier(ticket: int, weights: Array) -> String:
	for index in weights.size():
		if ticket < weights[index]: return TIERS[index]
		ticket -= weights[index]
	return ""


# The interaction records that the container was opened and saves this grant in
# the same transaction. Use its existing cache ledger to prevent repeat grants.
static func grant(state: Dictionary, rolled: Dictionary) -> Array[Dictionary]:
	var rewards: Array[Dictionary] = []
	var id: String = rolled.get("item_id", "")
	if not ITEMS.has(id): return rewards
	_add_gold(state, rewards, int(rolled.get("gold", 0)))
	if id == "gold": return rewards
	var reward := item(id, state.get("calling", "Fighter"))
	var reason := ""
	match reward.kind:
		"healing":
			var potions := int(state.get("potions", 0))
			if potions < MAX_HEALING_DROP_STACK:
				state.potions = potions + 1
			else:
				reason = "Healing draught stack full"
		"draught":
			if draught_count(state, id) < MAX_DRAUGHT_STACK:
				var record := _writable(state)
				record.draughts[id] += 1
			else:
				reason = "Draught stack full"
		"gear":
			if owned_gear(state).has(id):
				reason = "Already owned"
			else:
				_writable(state).owned.append(id)
	if reason.is_empty():
		reward.quantity = 1
		reward.reason = ""
		rewards.append(reward)
	else:
		_add_gold(state, rewards, reward.conversion, reason)
	return rewards


static func _add_gold(state: Dictionary, rewards: Array[Dictionary], amount: int, reason: String = "") -> void:
	var current := int(state.get("coin", 0))
	var credit := clampi(amount, 0, maxi(0, MAX_GOLD - current))
	if credit == 0: return
	state.coin = current + credit
	var reward := item("gold")
	reward.quantity = credit
	reward.reason = reason
	rewards.append(reward)


static func _writable(state: Dictionary) -> Dictionary:
	if not state.has("loot"): state.loot = new_record()
	return state.loot


static func draught_count(state: Dictionary, id: String) -> int:
	var record: Dictionary = state.get("loot", {})
	return int(record.get("draughts", {}).get(id, 0))


static func owned_gear(state: Dictionary) -> Array:
	var record: Dictionary = state.get("loot", {})
	return record.get("owned", []).duplicate()


static func equipped_gear(state: Dictionary) -> String:
	var record: Dictionary = state.get("loot", {})
	return record.get("equipped", "")


static func equip(state: Dictionary, id: String) -> bool:
	if id == equipped_gear(state) or (not id.is_empty() and not owned_gear(state).has(id)):
		return false
	_writable(state).equipped = id
	return true


static func active_draught(state: Dictionary) -> String:
	var record: Dictionary = state.get("loot", {})
	if int(state.get("tick", 0)) < int(record.get("active_until", 0)): return record.active
	return ""


static func drink(state: Dictionary, id: String) -> bool:
	if not DRAUGHT_IDS.has(id) or draught_count(state, id) <= 0 or not active_draught(state).is_empty():
		return false
	var record := _writable(state)
	record.draughts[id] -= 1
	record.active = id
	record.active_until = int(state.get("tick", 0)) + DRAUGHT_DURATION
	return true


static func attack_bonus(state: Dictionary, base_damage: int, heavy: bool) -> int:
	var tenth := roundi(float(base_damage) * 0.10)
	var bonus := tenth if active_draught(state) == "might_draught" else 0
	match equipped_gear(state):
		"waysteel":
			bonus += 2 if heavy else -1
		"emberbound":
			bonus += 2 if heavy else 1
		"stormbound":
			bonus += tenth + (2 if heavy else 0)
	return bonus


static func mitigation(state: Dictionary) -> int:
	return 1 if active_draught(state) == "stone_draught" else 0
