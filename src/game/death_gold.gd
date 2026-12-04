extends RefCounted

const Loot = preload("res://src/game/loot.gd")
const RECOVERY_DISTANCE := 2.4


static func drop(state: Dictionary, space: String, pose: Array) -> String:
	var previous: int = int(state.death_cache.get("coin", 0))
	var amount := floori(float(state.coin) * 0.5)
	state.coin = int(state.coin) - amount
	state.death_cache = {"coin": amount, "space": space, "position": pose} if amount > 0 else {}
	var messages := PackedStringArray()
	if previous > 0: messages.append("The previous %d gold is lost." % previous)
	if amount > 0: messages.append("%d gold waits where you fell." % amount)
	return " ".join(messages)


static func recover(state: Dictionary, point: Vector3, target: Vector3) -> String:
	if not point.is_finite() or not target.is_finite() or point.distance_squared_to(target) > RECOVERY_DISTANCE * RECOVERY_DISTANCE:
		return ""
	var amount := int(state.death_cache.coin)
	var recovered := mini(amount, Loot.MAX_GOLD - int(state.coin))
	if recovered <= 0: return "Your purse is full. The gold stays here."
	state.coin = int(state.coin) + recovered
	if recovered == amount:
		state.death_cache = {}
		return "Recovered %d gold." % recovered
	state.death_cache.coin = amount - recovered
	return "Recovered %d gold. %d gold remains here." % [recovered, amount - recovered]


static func position(record: Dictionary) -> Vector3:
	var pose: Array = record.position
	return Vector3(pose[0], pose[1], pose[2])
