extends RefCounted

const Generator = preload("res://src/world/generator.gd")
const VERSION := 1
const STREAM := "stone-circle-trial-v1"
const SEALS := "seals"
const GUARDIAN := "guardian"
const GUARDIAN_PREFIX := "delve/"
const GLYPHS := ["sun", "moon", "star"]


static func plan(layout_seed: String) -> Dictionary:
	var kind := SEALS if _draw(layout_seed, "kind") % 2 == 0 else GUARDIAN
	var order := []
	if kind == SEALS:
		var glyphs := GLYPHS.duplicate()
		order.append(glyphs.pop_at(_draw(layout_seed, "first-seal") % glyphs.size()))
		order.append(glyphs.pop_at(_draw(layout_seed, "second-seal") % glyphs.size()))
		order.append(glyphs[0])
	return {"kind": kind, "order": order}


static func new_record(layout_seed: String) -> Dictionary:
	var trial := plan(layout_seed)
	trial.version = VERSION
	trial.seal_progress = 0
	trial.clue_read = false
	trial.cache_taken = false
	return trial


static func guardian_id(site_id: String) -> String:
	return GUARDIAN_PREFIX + site_id


static func guardian_defeated(state: Dictionary, site_id: String) -> bool:
	var kills: Variant = state.get("kills", {})
	return kills is Dictionary and kills.get(guardian_id(site_id)) == true


static func cleared(trial: Dictionary, defeated: bool) -> bool:
	match trial.get("kind"):
		SEALS: return trial.seal_progress == GLYPHS.size()
		GUARDIAN: return defeated
	return trial.is_empty()


static func next_seal_progress(trial: Dictionary, glyph: String) -> int:
	var progress := int(trial.seal_progress)
	if progress == GLYPHS.size(): return progress
	return progress + 1 if trial.order[progress] == glyph else 0


static func inscription(trial: Dictionary) -> String:
	var order: Array = trial.order
	return "The %s comes before the %s. The %s comes before the %s." % [
		order[0].capitalize(), order[1].capitalize(), order[1].capitalize(), order[2].capitalize()]


static func reward(layout_seed: String) -> Dictionary:
	var value := _draw(layout_seed, "cache")
	if value % 2 == 0: return {"coin": 0, "potions": 1}
	return {"coin": 8 + (value >> 1) % 5, "potions": 0}


static func valid(trial: Variant, layout_seed: String) -> bool:
	if not trial is Dictionary or trial.get("version") != VERSION: return false
	var expected := plan(layout_seed)
	if trial.get("kind") != expected.kind or trial.get("order") != expected.order: return false
	if not trial.get("clue_read") is bool or not trial.get("cache_taken") is bool: return false
	var progress: Variant = trial.get("seal_progress")
	if not (progress is int or progress is float): return false
	if not is_finite(float(progress)) or progress != floorf(float(progress)): return false
	if expected.kind == GUARDIAN: return progress == 0 and not trial.clue_read
	return progress >= 0 and progress <= GLYPHS.size()


static func _draw(layout_seed: String, id: String) -> int:
	return Generator.draw(layout_seed, STREAM, id) >> 16
