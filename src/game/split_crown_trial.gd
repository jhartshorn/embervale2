extends RefCounted

const Generator = preload("res://src/world/generator.gd")
const VERSION := 2
const STREAM := "stone-circle-trial-v1"
const SEALS := "seals"
const GUARDIAN := "guardian"
const GUARDIAN_PREFIX := "delve/"
const GLYPHS := ["sun", "moon", "star"]


static func new_record() -> Dictionary:
	return {"version": VERSION, "kind": GUARDIAN, "cache_taken": false}


# Only the first catalogue stored a seal sequence. Keep checking the seed
# on those checkpoints without putting a new enemy under a returning player.
static func legacy_plan(layout_seed: String) -> Dictionary:
	var kind := SEALS if _draw(layout_seed, "kind") % 2 == 0 else GUARDIAN
	var order := []
	if kind == SEALS:
		var glyphs := GLYPHS.duplicate()
		order.append(glyphs.pop_at(_draw(layout_seed, "first-seal") % glyphs.size()))
		order.append(glyphs.pop_at(_draw(layout_seed, "second-seal") % glyphs.size()))
		order.append(glyphs[0])
	return {"kind": kind, "order": order}


static func guardian_id(site_id: String) -> String:
	return GUARDIAN_PREFIX + site_id


static func guardian_defeated(state: Dictionary, site_id: String) -> bool:
	var kills: Variant = state.get("kills", {})
	return kills is Dictionary and kills.get(guardian_id(site_id)) == true


static func cleared(trial: Dictionary, defeated: bool) -> bool:
	if trial.get("kind") == GUARDIAN: return defeated
	return trial.is_empty() or trial.get("kind") == SEALS


static func valid(trial: Variant, layout_seed: String) -> bool:
	if not trial is Dictionary or not trial.get("cache_taken") is bool: return false
	if trial.get("version") == VERSION: return trial.get("kind") == GUARDIAN
	if trial.get("version") != 1: return false
	var expected := legacy_plan(layout_seed)
	if trial.get("kind") != expected.kind or trial.get("order") != expected.order: return false
	if not trial.get("clue_read") is bool: return false
	var progress: Variant = trial.get("seal_progress")
	if not (progress is int or progress is float): return false
	if not is_finite(float(progress)) or progress != floorf(float(progress)): return false
	if expected.kind == GUARDIAN: return progress == 0 and not trial.clue_read
	return progress >= 0 and progress <= GLYPHS.size()


static func _draw(layout_seed: String, id: String) -> int:
	return Generator.draw(layout_seed, STREAM, id) >> 16
