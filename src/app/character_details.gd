extends RefCounted

const Progression = preload("res://src/game/progression.gd")
const TRAINING_ACTIONS = {
	"str": "Train swordplay", "dex": "Practice guarding", "con": "Build endurance",
	"int": "Train spellcraft", "wis": "Practice recovery", "cha": "Practice persuasion",
}
const ABILITIES = ["Shove", "Defensive ward"]
const INK = Color("f5efdc")
const MUTED = Color("bdc9be")
const GOLD = Color("f0d28b")


static func summary(parent: VBoxContainer, session: RefCounted, player: Node3D, router: RefCounted, add_text: Callable) -> void:
	var calling: String = session.data.calling
	add_text.call(parent, "%s  ·  %s / %d hearts" % [calling,
		String.num(float(session.data.hp) / 4.0, 2), int(session.max_hp() / 4)], 29, GOLD)
	if Progression.unspent(session.data.get("progression", {}), calling) > 0:
		add_text.call(parent, "Training available", 23, GOLD)
	var attack_tips: Label = add_text.call(parent, "%s  %s (free)     %s  %s (uses %s)" % [router.hint("primary"),
		player.combat_name("primary"), router.hint("heavy"), player.combat_name("heavy"), player.combat_resource()], 24, INK)
	attack_tips.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var ability_tips: Label = add_text.call(parent, "%s  Use selected ability  ·  %s / %s  Choose ability" % [
		router.hint("ability"), router.hint("slot_1"), router.hint("slot_2")], 23, MUTED)
	ability_tips.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


static func guided_training(session: RefCounted) -> String:
	var record: Dictionary = session.data.progression
	var calling: String = session.data.calling
	if Progression.unspent(record, calling) == 0: return ""
	var order := ["str", "dex", "con", "wis", "int", "cha"] if calling == "Fighter" else ["int", "con", "wis", "dex", "cha", "str"]
	var fallback := ""
	for id: String in order:
		var current := Progression.score(record, id)
		if current >= Progression.MAX_SCORE: continue
		if fallback.is_empty(): fallback = id
		if current % 2 == 1: return id
	return fallback


static func populate(parent: VBoxContainer, session: RefCounted, player: Node3D, add_text: Callable, add_button: Callable,
		allocate: Callable, focus_id: String = "", feedback: String = "") -> void:
	var calling: String = session.data.calling
	var record: Dictionary = session.data.get("progression", Progression.new_record(calling))
	var points := Progression.unspent(record, calling)
	var progress: Label = add_text.call(parent, Progression.progress_text(record, calling), 27, GOLD)
	progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var instruction: Label = add_text.call(parent, "Attribute effects improve when the modifier in parentheses rises.", 21, MUTED)
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not feedback.is_empty():
		var message: Label = add_text.call(parent, feedback, 23, GOLD)
		message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for id: String in Progression.ATTRIBUTES:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		parent.add_child(row)
		var entry := VBoxContainer.new()
		entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		entry.add_theme_constant_override("separation", 1)
		row.add_child(entry)
		var title: String = Progression.ATTRIBUTES[id]
		var score := Progression.score(record, id)
		add_text.call(entry, "%s  %d  (%s)" % [title, score, _signed(Progression.attribute_modifier(record, id))], 26, INK)
		var effects: Label = add_text.call(entry, Progression.describe_attribute(id), 21, MUTED)
		effects.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if points == 0 or score >= Progression.MAX_SCORE: continue
		var button: Button = add_button.call(row, "Raise " + title, func(): allocate.call(id))
		button.name = "Raise_" + id
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
		button.custom_minimum_size.y = 48
		button.size_flags_horizontal = Control.SIZE_SHRINK_END
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if id == focus_id: button.call_deferred("grab_focus")
	add_text.call(parent, "Armour rating  ·  %d" % int(session.data.armour), 23, MUTED)
	var costs: Label = add_text.call(parent, "%s  ·  %d %s     Shove or Ward  ·  %d %s" % [
		player.combat_name("heavy"), player.combat_cost("heavy"), player.combat_resource(),
		player.combat_cost("ability"), player.combat_resource()], 22, MUTED)
	costs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_check_log(parent, session.data, add_text)


static func _add_check_log(parent: VBoxContainer, state: Dictionary, add_text: Callable) -> void:
	var checks: Dictionary = state.get("checks", state.get("district", {}).get("state", {}).get("checks", {}))
	var reeve: Dictionary = checks.get("reeve", {})
	if not reeve.has("roll"): return
	var roll := int(reeve.roll)
	var modifier := int(reeve.get("modifier", 0))
	var result := "Succeeded" if roll + modifier >= 13 else "Failed"
	var entry: Label = add_text.call(parent, "Reeve persuasion  ·  d20 %d %s = %d against 13  ·  %s" % [
		roll, _signed(modifier), roll + modifier, result], 22, MUTED)
	entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


static func _signed(value: int) -> String:
	return "+%d" % value if value >= 0 else str(value)
