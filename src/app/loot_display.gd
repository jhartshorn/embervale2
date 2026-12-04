extends RefCounted

const Loot = preload("res://src/game/loot.gd")
const TIER_COLOURS := {
	"common": Color("e1dac0"), "uncommon": Color("b4d9a8"), "rare": Color("a5c8f3"),
	"epic": Color("e3b9f5"), "ultra_rare": Color("ffd78e"),
}


static func show_receipt(column: VBoxContainer, rewards: Array[Dictionary], text_label: Callable) -> void:
	for previous in column.get_children():
		column.remove_child(previous)
		previous.queue_free()
	var display := rewards.duplicate()
	if display.size() > 1 and display[1].id != "gold": display.reverse()
	for reward: Dictionary in display:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 12)
		column.add_child(row)
		var icon := TextureRect.new()
		icon.texture = load(reward.icon)
		icon.custom_minimum_size = Vector2(44, 44)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		var tier := str(reward.tier)
		var caption: String = reward.name
		if reward.id == "gold": caption = "+%d gold" % int(reward.quantity)
		elif reward.quantity > 1: caption += " ×%d" % int(reward.quantity)
		if not str(reward.reason).is_empty(): caption += " · " + str(reward.reason)
		if reward.id != "gold": caption += " · " + Loot.TIER_NAMES[tier]
		text_label.call(row, caption, 24, TIER_COLOURS[tier])


static func add_draught_actions(column: VBoxContainer, state: Dictionary, text_label: Callable,
		add_button: Callable, drink: Callable) -> void:
	var active := Loot.active_draught(state)
	for id: String in Loot.DRAUGHT_IDS:
		var count := Loot.draught_count(state, id)
		var draught := Loot.item(id)
		if id == active: text_label.call(column, "%s · Active" % draught.name, 24)
		if count == 0: continue
		var button: Button = add_button.call(column, "Drink %s ×%d" % [draught.name, count],
			drink.bind(id), not active.is_empty())
		_add_icon(button, draught)
		var description: Label = text_label.call(column, draught.description, 22)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


static func add_weapon_options(column: VBoxContainer, state: Dictionary, text_label: Callable,
		add_button: Callable, equip: Callable) -> void:
	var equipped := Loot.equipped_gear(state)
	var owned := Loot.owned_gear(state)
	var choices := [""]
	for id: String in Loot.GEAR_IDS:
		if owned.has(id): choices.append(id)
	for id: String in choices:
		var weapon := Loot.item(id, state.calling)
		var selected := id == equipped
		var weapon_name: String = weapon.get("name", "Ash staff" if state.calling == "Mage" else "Iron sword")
		var tier: String = "" if id.is_empty() else " · " + Loot.TIER_NAMES[weapon.tier]
		var button: Button = add_button.call(column,
			weapon_name + tier + (" · Equipped" if selected else ""), equip.bind(id), selected)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_add_icon(button, weapon)
		if not str(weapon.get("description", "")).is_empty():
			var description: Label = text_label.call(column, weapon.description, 22)
			description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


static func weapon_name(state: Dictionary) -> String:
	var starter := "Ash staff" if state.calling == "Mage" else "Iron sword"
	return Loot.item(Loot.equipped_gear(state), state.calling).get("name", starter)


static func _add_icon(button: Button, entry: Dictionary) -> void:
	var path := str(entry.get("icon", ""))
	if path.is_empty(): return
	button.icon = load(path)
	button.add_theme_constant_override("icon_max_width", 38)
