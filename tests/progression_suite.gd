extends SceneTree

const Progress = preload("res://src/game/progression.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_check_callings()
	_check_curve()
	_check_first_level()
	_check_spending()
	_check_cap()
	_check_invalid()
	for failure in failures: push_error(failure)
	print("PROGRESSION_CHECK %s · %d checks · %d failures"
		% ["PASSED" if failures.is_empty() else "FAILED", checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _check_callings() -> void:
	var fighter := Progress.new_record("Fighter")
	var mage := Progress.new_record("Mage")
	_check(fighter.attributes == {"str": 15, "dex": 11, "con": 14, "int": 9, "wis": 10, "cha": 10}, "Fighter tailored scores")
	_check(mage.attributes == {"str": 8, "dex": 12, "con": 11, "int": 15, "wis": 12, "cha": 11}, "Mage tailored scores")
	_check(Progress.valid(fighter, "Fighter") and Progress.valid(mage, "Mage"), "callings create valid progression")
	for id: String in Progress.ATTRIBUTES:
		_check(not Progress.describe_attribute(id).is_empty(), "describes " + Progress.ATTRIBUTES[id])
		_check(Progress.gained_modifier(fighter, "Fighter", id) == 0, "starter combat tuning stays at baseline " + id)
		_check(Progress.gained_modifier({}, "Mage", id) == 0, "older save remains at baseline " + id)
	for sample in [[7, -2], [8, -1], [9, -1], [10, 0], [11, 0], [12, 1], [13, 1], [16, 3]]:
		_check(Progress.modifier(sample[0]) == sample[1], "modifier floors score " + str(sample[0]))


func _check_curve() -> void:
	var record := Progress.new_record("Fighter")
	_check(Progress.xp_for_level(1) == 0 and Progress.xp_for_level(2) == 150, "first cumulative threshold")
	for current in range(2, Progress.MAX_LEVEL + 1):
		var threshold := Progress.xp_for_level(current)
		record.xp = threshold - 1
		_check(Progress.level(record) == current - 1, "level threshold excludes preceding XP " + str(current))
		record.xp = threshold
		_check(Progress.level(record) == current, "level threshold inclusive " + str(current))
	_check(Progress.xp_for_level(100) == Progress.xp_for_level(Progress.MAX_LEVEL), "queries saturate at the level cap")


func _check_first_level() -> void:
	var campaign := Progress.new_record("Fighter")
	_check(Progress.award_milestone(campaign, "grain_delivery") == {"xp": 45, "levels": 0, "points": 0}, "grain award")
	_check(Progress.award_milestone(campaign, "receipt_case").xp == 80, "receipt award")
	_check(Progress.award_milestone(campaign, "receipt_case").xp == 0, "receipt cannot grant twice")
	_check(Progress.award_combat(campaign, "skirmisher").xp == 12 and Progress.level(campaign) == 1, "first fight approaches level")
	_check(Progress.award_combat(campaign, "charger") == {"xp": 18, "levels": 1, "points": 1}, "second fight earns first point")
	_check(campaign.xp == 155 and campaign.milestones.size() == 2, "ordinary kills add no ledger entries")
	_check(Progress.unspent(campaign, "Fighter") == 1 and Progress.progress_text(campaign, "Fighter").contains("1 attribute point available"),
		"levelled traveller sees one spendable point")
	var optional := Progress.new_record("Mage")
	Progress.award_milestone(optional, "grain_delivery")
	Progress.award_milestone(optional, "receipt_case")
	_check(Progress.award_milestone(optional, "ferry_story").levels == 1 and optional.xp == 155, "ferryman route earns first level without combat")
	var resumed: Dictionary = JSON.parse_string(JSON.stringify(optional))
	_check(Progress.valid(resumed, "Mage") and Progress.award_milestone(resumed, "ferry_story").xp == 0, "milestone dedup survives reload")
	_check(Progress.award_milestone(resumed, "hush_expedition").xp == 75 and Progress.award_milestone(resumed, "hush_rescue").xp == 45,
		"required expedition and optional rescue are independently awarded")
	_check(Progress.valid(resumed, "Mage"), "XP ledger stays valid after distinct Hush awards")


func _check_spending() -> void:
	for calling in ["Fighter", "Mage"]:
		var record := Progress.new_record(calling)
		var primary := "str" if calling == "Fighter" else "int"
		_check(not Progress.spend(record, calling, primary), calling + " cannot spend a point at level one")
		record.xp = Progress.xp_for_level(2)
		_check(not Progress.spend(record, calling, "unknown"), calling + " cannot spend on an unknown attribute")
		_check(Progress.spend(record, calling, primary), calling + " spends one point on primary offence")
		_check(Progress.score(record, primary) == 16 and Progress.gained_modifier(record, calling, primary) == 1,
			calling + " first offence point yields a tangible modifier")
		_check(Progress.unspent(record, calling) == 0 and not Progress.spend(record, calling, "con"), calling + " cannot reuse spent point")
		_check(Progress.valid(JSON.parse_string(JSON.stringify(record)), calling), calling + " spent point persists on reload")
		_check(Progress.score(Progress.new_record(calling), primary) == 15, calling + " spending cannot mutate shared defaults")


func _check_cap() -> void:
	var record := Progress.new_record("Fighter")
	record.xp = Progress.xp_for_level(Progress.MAX_LEVEL) - 1
	_check(Progress.award_combat(record, "charger") == {"xp": 1, "levels": 1, "points": 1}, "final combat award clamps XP")
	_check(Progress.level(record) == 12 and Progress.unspent(record, "Fighter") == 11, "level cap earns exactly eleven points")
	_check(Progress.award_milestone(record, "road_home").xp == 0 and record.milestones.road_home, "capped milestone still records completion")
	_check(Progress.award_combat(record, "skirmisher").xp == 0 and Progress.award_combat(record, "unknown").xp == 0,
		"combat award cannot exceed cap or pay for an unknown kind")
	for point in range(5):
		_check(Progress.spend(record, "Fighter", "str"), "strength point before cap " + str(point))
	_check(Progress.score(record, "str") == 20 and not Progress.spend(record, "Fighter", "str"), "attribute cap rejects additional point")
	_check(Progress.unspent(record, "Fighter") == 6 and Progress.valid(record, "Fighter"), "rejected capped spend preserves points")


func _check_invalid() -> void:
	var record := Progress.new_record("Mage")
	_check(not Progress.valid(record, "Fighter"), "progression must belong to the selected calling")
	record.attributes.str += 1
	_check(not Progress.valid(record, "Mage"), "cannot spend points before earning a level")
	record = Progress.new_record("Mage")
	record.milestones.grain_delivery = true
	_check(not Progress.valid(record, "Mage"), "milestone ledger cannot exceed earned XP")
	record.xp = 45
	record.milestones.unrecognised = true
	_check(not Progress.valid(record, "Mage"), "rejects unknown milestone IDs")
	record.milestones.erase("unrecognised")
	record.xp = 45.5
	_check(not Progress.valid(record, "Mage"), "rejects fractional XP")
	record.xp = 45
	record.version += 1
	_check(not Progress.valid(record, "Mage"), "rejects a newer progression shape")


func _check(pass_case: bool, context: String) -> void:
	checks += 1
	if not pass_case: failures.append(context)
