extends RefCounted

const Progression = preload("res://src/game/progression.gd")
const Session = preload("res://src/game/session.gd")
const Combat = preload("res://src/combat/player_combat.gd")
const TRAINING_ACTIONS = {
	"str": "Train swordplay", "dex": "Practice guarding", "con": "Build endurance",
	"int": "Train spellcraft", "wis": "Practice recovery", "cha": "Practice persuasion",
}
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

static func add_technique(parent: VBoxContainer, state: Dictionary, add_text: Callable, add_button: Callable,
		choose: Callable) -> void:
	if not Progression.technique_available(state.progression, state.calling): return
	var alternate: bool = state.progression.has("technique")
	var mage: bool = state.calling == "Mage"
	var description := ("Quick ward costs 11 Mana and lasts 60% as long as Ward."
		if mage else "Driving shove reaches farther and hits harder in a narrower arc.")
	var label: Label = add_text.call(parent, description, 23, MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var name := ("Ward" if mage else "Shove") if alternate else ("Quick ward" if mage else "Driving shove")
	add_button.call(parent, "Use " + name, choose.bind(not alternate))


static func equip_technique(state: Dictionary, alternate: bool, save: Callable) -> bool:
	var previous: Dictionary = state.progression.duplicate(true)
	var previous_slot: int = state.selected_ability
	if not Progression.choose_technique(state.progression, state.calling, alternate): return false
	state.selected_ability = 1 if state.calling == "Mage" else 0
	if save.call(): return true
	state.progression.assign(previous)
	state.selected_ability = previous_slot
	return false


static func technique_equipped_feedback(state: Dictionary, router: RefCounted) -> String:
	var name := Combat.ability_name(state, state.selected_ability)
	return "%s equipped. Use %s to activate it." % [name, router.hint("ability")]


static func populate(parent: VBoxContainer, session: RefCounted, player: Node3D, add_text: Callable, add_button: Callable,
		allocate: Callable, focus_id: String = "", feedback: String = "") -> void:
	var calling: String = session.data.calling
	var record: Dictionary = session.data.get("progression", Progression.new_record(calling))
	var points := Progression.unspent(record, calling)
	var progress: Label = add_text.call(parent, Progression.progress_text(record, calling), 27, GOLD)
	progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var instruction: Label = add_text.call(parent, "Choose an attribute. The preview shows what one point would change.", 21, MUTED)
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
		var preview := training_preview(session.data, id) if points > 0 else ""
		var effects: Label = add_text.call(entry, Progression.describe_attribute(id) if preview.is_empty() else preview, 21, MUTED)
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
	var costs: Label = add_text.call(parent, "%s  ·  %d %s     %s  ·  %d %s     %s  ·  %d %s" % [
		player.combat_name("heavy"), player.combat_cost("heavy"), player.combat_resource(),
		Combat.ability_name(session.data, 0), Combat.ability_cost(session.data, 0), player.combat_resource(),
		Combat.ability_name(session.data, 1), Combat.ability_cost(session.data, 1), player.combat_resource()], 22, MUTED)
	costs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_check_log(parent, session.data, add_text)

static func training_preview(state: Dictionary, id: String) -> String:
	var candidate := state.duplicate()
	candidate.progression = state.progression.duplicate(true)
	var current := Progression.score(state.progression, id)
	if not Session.train_attribute(candidate, id): return ""
	var before := _training_values(state, id)
	var after := _training_values(candidate, id)
	var changes: PackedStringArray = []
	for label: String in before:
		if before[label] != after[label]:
			changes.append("%s %s → %s" % [label, before[label], after[label]])
	if not changes.is_empty(): return " · ".join(changes)
	if current + 1 < Progression.MAX_SCORE and current % 2 == 0:
		return "No immediate effect. The modifier rises at %d." % (current + 2)
	return "No immediate effect."


static func _training_values(state: Dictionary, id: String) -> Dictionary:
	var calling: String = state.calling
	var mage := calling == "Mage"
	match id:
		"str", "int":
			var values := {"Shove reach": "%.2f m" % Combat.shove_reach(state)} if id == "str" \
				else {"Ward duration": "%.1f s" % (Combat.ward_duration(state) / 60.0)}
			if (id == "int") == mage:
				for heavy in [false, true]:
					var attack := Combat.attack(calling, heavy)
					values[attack.name + " damage"] = str(Combat.attack_damage(state, attack, id))
			return values
		"dex":
			return {"Guard cost": str(Combat.guard_cost(state))}
		"con":
			return {"Maximum hearts": str(state.max_hearts)}
		"wis":
			var wisdom := Progression.gained_modifier(state.progression, calling, id)
			return {("Mana recovery" if mage else "Focus recovery"): "%.1f/s" % (60.0 / Session.recovery_interval(wisdom, mage))}
		"cha":
			return {"Healing draught": "%d gold" % Session.healing_price(state),
				"Future persuasion": _signed(Progression.attribute_modifier(state.progression, id))}
	return {}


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
