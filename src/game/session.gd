extends RefCounted

const Generator = preload("res://src/world/generator.gd")
const SettlementLayout = preload("res://src/world/settlement_layout.gd")
const River = preload("res://src/world/river.gd")
const Progression = preload("res://src/game/progression.gd")
const NightEncounters = preload("res://src/game/night_encounters.gd")
const Loot = preload("res://src/game/loot.gd")
const HushRescue = preload("res://src/game/hush_rescue.gd")
const Festival = preload("res://src/game/festival_emergency.gd")
const DeathGold = preload("res://src/game/death_gold.gd")
const CASE_PATH = "res://content/case.json"
const QUEST_CATALOG_PATH = "res://content/quests.json"
const QUEST_TRACKING_VERSION = 1
const QUEST_CATALOG_VERSION = 1
const START_TICK = 95400
const DAY_TICKS = NightEncounters.DAY_TICKS
const QUARTERS_PER_HEART = 4
const STARTING_HEARTS = 3
const MAX_HEARTS = 20
const STONE_DRAUGHT_PRICE := 10
const FANE_ENTRY := Vector3(0.0, 0.15, 3.0)
const FANE_ARCHIVE_GATE_Z := -43.0
const DAWN_RAIDER := "dawn/raider"
const DAWN_OPENING_POSITIONS := {
	"dawn_alarm": Vector3(1.2, 0, 3.8),
	"dawn_ward": Vector3(4.5, 0, 5.2),
	DAWN_RAIDER: Vector3(5.2, 0, 12.5),
}
const RECEIPT_GUIDANCE := {
	"start": ["Carter", "Accept the grain delivery"],
	"wagon": ["Grain wagon", "Check the wagon or unload the grain when it stops"],
	"damaged_bridge": ["Miller", "Ask for timber and pins to repair the bridge"],
	"repair_bridge": ["Washed-out bridge", "Use the timber and pins to mend the bridge"],
	"guarded_bridge": ["Hold officer", "Arrange passage for the grain wagon"],
	"carry_grain": ["Southern footbridge", "Carry the grain across to the east bank"],
	"hand_over": ["Mere’s End storekeeper", "Hand over today’s three sacks"],
	"wagon_crossing": ["Mere’s End", "Meet the grain wagon at the storehouse"],
	"signature": ["Innkeeper", "Ask to see the book of deliveries"],
	"shipment": ["Miller", "Ask about the first load of grain"],
	"fane_keeper": ["Fane keeper", "Ask how a village name could disappear"],
	"waystone_rule": ["Fane keeper", "Ask how a village name could disappear"],
	"waystone_lantern": ["Old waystone", "Inspect the marks with the lantern"],
	"confront": ["Reeve", "Present your evidence and choose a settlement"],
	"return": ["Wayfarer’s Rest innkeeper", "Report on the delivery and the reeve"],
}

var manifest: Dictionary
var data: Dictionary
var case_definition: Dictionary
var quest_catalog: Dictionary
var quest_definitions: Dictionary = {}
var last_message = ""
var dirty = true
var cart_route_cache: Dictionary = {}
var river_profile_cache: Dictionary = {}
var river_profile_key = ""

func _init(seed_text: String = "00000000", calling: String = "Fighter", geography_recipe: String = "") -> void:
	manifest = Generator.make(seed_text, false, geography_recipe)
	var start_pose := [-106.0, 0.1, -29.0]
	if not manifest.is_empty():
		var inn := Generator.position(manifest, "inn")
		start_pose = [inn.x, 0.1, inn.z + 6.0]
	case_definition = JSON.parse_string(FileAccess.get_file_as_string(CASE_PATH))
	quest_catalog = JSON.parse_string(FileAccess.get_file_as_string(QUEST_CATALOG_PATH))
	for definition in quest_catalog.get("quests", []):
		quest_definitions[definition.id] = definition
	data = {
		"building_layout_version": 3,
		"quest_tracking_version": QUEST_TRACKING_VERSION, "quest_catalog_version": QUEST_CATALOG_VERSION,
		"tracked_quest": "main/receipt", "quest_unlocks": [], "quest_progress": {},
		"tick": START_TICK, "calling": calling, "coin": 38, "hp": STARTING_HEARTS * QUARTERS_PER_HEART,
		"progression": Progression.new_record(calling),
		"max_hearts": STARTING_HEARTS,
		"stamina": 100, "magicka": 100, "selected_ability": 0, "space": "surface",
		"position": start_pose, "yaw": 0.0, "pitch": 0.0,
		"authority": "unsettled", "cargo": "wagon", "delivered": false, "supply": 0,
		"reward_claimed": false, "materials": false, "materials_collected": false,
		"evidence": {}, "accepted": false, "lantern": false, "mechanism": false,
		"case_outcome": "", "case_reward": false, "hints": 0, "checks": {},
		"ferry_done": false, "discovered": ["inn"], "kills": {}, "enemy_hp": {},
		"death_cache": {}, "death_serial": 0, "attack_serial": 0,
		"potions": 3, "armour": 2, "weapon": "starter", "weapon_ready": true,
		"cart": {"status": "staging", "start": START_TICK, "end": 96300, "trip": 0, "route_version": 1},
		"events": [{"id": "cart/depart/0", "tick": 96300, "kind": "depart", "priority": 40}],
		"last_safe_space": "surface", "last_safe_position": start_pose.duplicate(),
	}

func enable_hush() -> void:
	if not has_hush():
		data.hush = HushRescue.new_record()
		dirty = true
	if HushRescue.fit_earned_lens(data): dirty = true

func has_hush() -> bool:
	return data.has("hush")

static func dawn_opening_position(world_manifest: Dictionary, id: String) -> Vector3:
	return Generator.position(world_manifest, "inn") + DAWN_OPENING_POSITIONS[id]

func dawn_opening_action(id: String) -> Dictionary:
	if not data.has("dawn_quest") or data.space != "surface" or data.hush.site != "present":
		return {"accepted": false, "message": "The inn is safe."}
	if id == "dawn_alarm" and not data.dawn_quest:
		data.dawn_quest = true
		dirty = true
		return {"accepted": true, "message": "Someone stole the Dawnfire. It kept these cracks shut! Look out!"}
	if id == "dawn_ward" and data.dawn_quest and data.kills.has(DAWN_RAIDER):
		return hush_action("dawn_rift")
	return {"accepted": false, "message": "Drive off the Hollowed first."}

func hush_action(action: String, person: String = "") -> Dictionary:
	if not has_hush(): return {"accepted": false, "message": "This journey has no Hollow Road crossing."}
	var result := HushRescue.act(data, action, person)
	if result.accepted: dirty = true
	return result

func hush_transfer(to_space: String, position: Vector3, brought: Array = []) -> Dictionary:
	if not has_hush(): return {"accepted": false, "message": "This journey has no Hollow Road crossing.", "returned": [], "reward": false}
	var result := HushRescue.transfer(data, to_space, position, brought)
	if result.accepted:
		dirty = true
		if to_space == "surface":
			if HushRescue.survival_known(data.hush.evidence):
				result.message += milestone_note(data, "hush_expedition")
			if result.reward: result.message += milestone_note(data, "hush_rescue")
	return result

func hush_gather(person: String, anchor: String) -> bool:
	if not has_hush() or not HushRescue.gather(data, person, anchor): return false
	dirty = true
	return true

func hush_checkpoint(anchor: String, position: Vector3) -> bool:
	if not has_hush() or not HushRescue.checkpoint(data, anchor, position): return false
	dirty = true
	return true

func hush_objective() -> Dictionary:
	return HushRescue.objective(data) if has_hush() else {}

func main_quest_objective() -> Dictionary:
	if data.has("dawn_quest"):
		if data.hush.site == "present": return _dawn_opening_guidance()
		return HushRescue.campaign_guidance(data)
	if not data.get("completed", false): return _receipt_guidance()
	if not has_hush(): return {}
	var release := _fane_release_guidance(data)
	if not release.is_empty(): return release
	var festival: Dictionary = data.get("festival", {})
	if data.has("festival") and Festival.ready(data) and not Festival.finished(festival):
		if data.space == "dungeon": return fane_exit_guidance(data)
		if festival.is_empty():
			return _guidance("festival_workbench", "Western market workbench", "Read Halia’s survey")
		return _guidance("festival_refuge", "Market refuge", "Choose who to help at the refuge")
	return _hush_guidance()

func _dawn_opening_guidance() -> Dictionary:
	if data.space == "dungeon": return fane_exit_guidance(data)
	if not data.dawn_quest: return _guidance("dawn_alarm", "Inn yard alarm", "Sound the alarm")
	if not data.kills.has(DAWN_RAIDER):
		return _guidance(DAWN_RAIDER, "Hollowed", "Drive off the Hollowed", "primary")
	return _guidance("dawn_ward", "Inn ward", "Light the ward with the last ember")

func _receipt_guidance() -> Dictionary:
	var topic := hint_topic()
	if data.space == "dungeon":
		match topic:
			"fane": return _guidance("room/lantern", "Surveyor’s lantern", "Take the lantern from its stand")
			"mechanism": return _guidance("room/mechanism", "Lantern mechanism", "Open the charter room with the lantern")
			"register": return _guidance("room/archive", "Charter stone", "Read the old charter entry")
			_: return fane_exit_guidance(data)
	var id: String = case_definition.leads[topic].target
	if id == "fane": return _guidance(id, "Sunken Fane entrance", "Enter the Sunken Fane")
	var guidance: Array = RECEIPT_GUIDANCE[topic]
	var walking: bool = topic in ["carry_grain", "wagon_crossing"] or (topic == "wagon" and not data.cart.status in ["staging", "waiting"])
	return _guidance(id, guidance[0], guidance[1], "" if walking else "interact")

func _hush_guidance() -> Dictionary:
	var hush: Dictionary = data.hush
	if data.space == "hush":
		if not HushRescue.survival_known(hush.evidence):
			if hush.evidence.has("roster"):
				return _guidance("hush_message", "Miri’s notice", "Read Miri’s notice in the square")
			if hush.evidence.has("witnessed_message"):
				return _guidance("hush_roster", "Storekeeper’s list", "Read the list outside the storehouse")
			return _guidance("hush_person/miri", "Mere’s End square", "Find out what happened to the villagers")
		return _guidance("return_threshold", "Hush return arch", "Return to the Fane refuge")
	if hush.entered and HushRescue.survival_known(hush.evidence): return {}
	var lead := hush_objective()
	if lead.space != data.space:
		if data.space == "dungeon": return fane_exit_guidance(data)
		return _guidance("fane", "Sunken Fane entrance", "Enter the Sunken Fane")
	match lead.anchor:
		HushRescue.SQUARE: return _guidance("hush_visit", "Mere’s End square", "Visit Miri by the bell")
		"village_exit": return _guidance(lead.anchor, "Mere’s End west road", "Leave Mere’s End by the west road")
		"meadow_boundary": return _guidance(lead.anchor, "Empty meadow", "Search the meadow where the village stood")
		"lysa": return _pendant_guidance(hush.evidence)
		"room/lantern": return _guidance(lead.anchor, "Surveyor’s lantern", "Take the lantern from its stand")
		"fane_mark": return _guidance(lead.anchor, "Surveyor’s mark", "Raise the lantern at the mark", "lantern")
		"fane_sluice": return _guidance(lead.anchor, "Archive sluice wheel", "Drain the archive")
		"room/mechanism": return _guidance(lead.anchor, "Lantern mechanism", "Open the archive gate with the lantern")
		"fane_warden": return _guidance(lead.anchor, "Bell Warden", "Defeat the Bell Warden", "")
		"fane_upgrade": return _guidance(lead.anchor, "Lantern bench", "Fit the lantern’s second lens")
		"stone": return _guidance("route_diagram", "Fane route diagram", "Read the diagram to identify the crossing")
		HushRescue.THRESHOLD:
			if hush.crossing == "revealed": return _guidance(lead.anchor, "Fane threshold", "Enter the Hollow Road to Mere’s End")
			return _guidance(lead.anchor, "Fane threshold", "Raise the lantern at the threshold", "lantern")
	return {}

func _pendant_guidance(evidence: Dictionary) -> Dictionary:
	if HushRescue.WRITTEN_CONNECTION.any(func(id: String) -> bool: return evidence.has(id)):
		if not evidence.has("mending_box"):
			return _guidance("mending_box", "Lysa’s mending box", "Inspect the pendant in the mending box")
		if not evidence.has("miri_note"):
			return _guidance("miri_note", "Miri’s note", "Read Miri’s note about the pendant")
		return _guidance("handover", "Carter’s log", "Read what the carter wrote about the pendant")
	return _guidance("lysa", "Lysa", "Ask about Miri’s pendant")

static func _fane_release_guidance(state: Dictionary) -> Dictionary:
	if state.has("dawn_quest"): return {}
	if state.space != "dungeon" or float(state.position[2]) >= FANE_ARCHIVE_GATE_Z: return {}
	var hush: Dictionary = state.get("hush", {})
	if hush.is_empty() or not HushRescue.trial_active(hush): return {}
	if state.mechanism and HushRescue.trial_drained(hush): return {}
	return {"id": "fane_sluice_release", "space": "dungeon", "name": "Far-side release",
		"action": "Pull the release to open the gate", "input": "interact"}

static func fane_exit_guidance(state: Dictionary) -> Dictionary:
	var release := _fane_release_guidance(state)
	if not release.is_empty(): return release
	return {"id": "fane_exit", "space": "dungeon", "name": "Fane entrance stair",
		"action": "Take the stair back to the surface", "input": "interact"}

func _guidance(id: String, title: String, action: String, input: String = "interact") -> Dictionary:
	var guidance := {"id": id, "space": data.space, "name": title, "action": action}
	if not input.is_empty(): guidance.input = input
	return guidance

func hush_people() -> Dictionary:
	return data.hush.people if has_hush() else {}

func max_hp() -> int:
	return int(data.max_hearts) * QUARTERS_PER_HEART

func grant_hearts(amount: int = 1) -> int:
	var gained := grant_heart_capacity(data, amount)
	if gained > 0: dirty = true
	return gained


# Fill the new capacity while preserving the traveller’s existing damage.
static func grant_heart_capacity(state: Dictionary, amount: int) -> int:
	var old_count := int(state.max_hearts)
	var new_count := mini(MAX_HEARTS, old_count + maxi(0, amount))
	var gained := new_count - old_count
	state.max_hearts = new_count
	state.hp = mini(new_count * QUARTERS_PER_HEART, int(state.hp) + gained * QUARTERS_PER_HEART)
	return gained

func level_attribute(id: String) -> bool:
	if not train_attribute(data, id): return false
	dirty = true
	return true


static func train_attribute(state: Dictionary, id: String) -> bool:
	var record: Dictionary = state.progression
	var previous := Progression.attribute_modifier(record, id)
	if not Progression.spend(record, state.calling, id): return false
	if id == "con" and Progression.attribute_modifier(record, id) > previous:
		grant_heart_capacity(state, 1)
	return true


static func training_note(reward: Dictionary) -> String:
	return " You feel stronger. Training is available in Character." if int(reward.levels) > 0 else ""


static func milestone_note(state: Dictionary, id: String) -> String:
	return training_note(Progression.award_milestone(state.progression, id))


func record_enemy_defeat(id: String, kind: String, credit_player: bool = true) -> Dictionary:
	var reward := finish_enemy(data, id, kind, credit_player)
	if reward.accepted: dirty = true
	if reward.accepted and id in [HushRescue.GALLERY_GUARD, HushRescue.GALLERY_WRAITH] and HushRescue.uses_galleries(data):
		if HushRescue.archive_open(data): reward.message += " The north gate opens. Rest on the landing."
		elif not data.lantern: reward.message += " The lantern is in the second chamber."
		else: reward.message += " One gallery guard remains."
	return reward


static func finish_enemy(state: Dictionary, id: String, kind: String, credit_player: bool = true) -> Dictionary:
	if NightEncounters.is_recurring_enemy(id):
		if not NightEncounters.record_health(state, id, 0): return {"accepted": false, "message": ""}
	else:
		if state.kills.has(id): return {"accepted": false, "message": ""}
		state.enemy_hp[id] = 0
		state.kills[id] = true
	if not credit_player: return {"accepted": true, "message": ""}
	state.coin += 4
	var reward := Progression.award_combat(state.progression, kind)
	return {"accepted": true, "message": "The Hollowed falls. +4 gold." + training_note(reward)}


static func recover_combat_resources(state: Dictionary, previous_tick: int) -> void:
	var now := int(state.tick)
	var first := maxi(previous_tick, int(state.get("last_resource_spend", 0)) + 30)
	if now <= first: return
	var wisdom := Progression.gained_modifier(state.get("progression", {}), state.calling, "wis")
	var focus_interval := recovery_interval(wisdom, false)
	var mana_interval := recovery_interval(wisdom, true)
	state.stamina = mini(100, int(state.stamina) + now / focus_interval - first / focus_interval)
	state.magicka = mini(100, int(state.magicka) + now / mana_interval - first / mana_interval)

static func recovery_interval(wisdom_gain: int, mage: bool) -> int:
	return maxi(5, 10 - wisdom_gain) if mage else maxi(3, 6 - wisdom_gain)


static func legacy_district_progression(state: Dictionary) -> Dictionary:
	var record := Progression.new_record(state.calling)
	var hush: Dictionary = state.get("hush", {})
	var facts := {
		"grain_delivery": state.get("delivered", false),
		"receipt_case": state.get("completed", false),
		"inn_defence": state.get("dawn_quest", false) and hush.get("site") == "taken",
		"ferry_story": state.get("ferry_done", false),
		"festival": not state.get("festival", {}).get("steps", []).is_empty()
			and (state.festival.steps.size() == 2 or "withdraw" in state.festival.steps),
		"bell_warden": HushRescue.trial_won(hush),
		"hush_expedition": hush.get("entered", false) and state.get("space") != "hush"
			and HushRescue.survival_known(hush.get("evidence", {})),
		"hush_rescue": hush.get("reward_claimed", false),
	}
	for id: String in facts:
		if facts[id]: Progression.award_milestone(record, id)
	for id in state.get("kills", {}):
		if state.kills[id]:
			Progression.award_combat(record, "charger" if id == "fane/guardian" else "skirmisher")
	return record


func time_text() -> String:
	var minute = int(data.tick / 90) % 1440
	return "Day %d · %02d:%02d" % [int(data.tick / DAY_TICKS) + 1, int(minute / 60), minute % 60]

func weather() -> String:
	var day = int(data.tick / DAY_TICKS)
	var minute = int(data.tick / 90) % 1440
	return "Fog" if minute >= 1200 or minute < 360 else ("Rain" if Generator.draw(manifest.seed, "events", "weather", day) % 3 == 0 else "Clear")

func queue(kind: String, tick: int, priority: int, suffix: String) -> void:
	data.events.append({"id": "cart/" + kind + "/" + suffix, "tick": tick, "kind": kind, "priority": priority})

func advance(ticks: int = 1) -> void:
	var previous_tick := int(data.tick)
	var target := previous_tick + maxi(0, ticks)
	while not data.events.is_empty():
		data.events.sort_custom(func(a, b):
			if a.tick != b.tick: return a.tick < b.tick
			if a.priority != b.priority: return a.priority < b.priority
			return a.id < b.id)
		var event: Dictionary = data.events[0]
		if int(event.tick) > target:
			break
		data.events.pop_front()
		data.tick = event.tick
		_process_event(event)
	data.tick = target
	recover_combat_resources(data, previous_tick)

func _process_event(event: Dictionary) -> void:
	var cart: Dictionary = data.cart
	match event.kind:
		"depart":
			if data.cargo != "wagon" or cart.status != "staging": return
			# A legacy returning cart can be parked at the approach after its
			# old leg finishes; keep it there until its scheduled approach event.
			cart["approach_from_parked"] = cart.get("parked_at_approach", false)
			cart.erase("parked_at_approach")
			cart["route_version"] = 1
			cart.status = "approaching"
			cart.start = data.tick
			cart.end = int(data.tick) + 900
			queue("approach", cart.end, 20, str(cart.trip))
		"approach":
			if cart.status != "approaching": return
			cart.status = "waiting"
			cart.erase("approach_from_parked")
			cart["route_version"] = 1
			_resume_cart()
		"resume":
			_resume_cart()
		"arrive":
			if cart.status != "travelling": return
			cart.status = "arrived"
			cart["route_version"] = 1
			if data.cargo == "wagon" and not data.delivered:
				_deliver()
			if data.authority != "unsettled":
				queue("return", int(data.tick) + 3600, 40, str(cart.trip))
		"return":
			if cart.status != "arrived": return
			cart.status = "returning"
			cart["route_version"] = 1
			cart.start = data.tick
			cart.end = int(data.tick) + 2400
			queue("restage", cart.end, 20, str(cart.trip))
		"restage":
			if cart.status != "returning": return
			if int(cart.get("route_version", 0)) == 0:
				cart["parked_at_approach"] = true
			else:
				cart.erase("parked_at_approach")
			cart["route_version"] = 1
			cart.status = "staging"
			cart.trip = int(cart.trip) + 1
			queue("depart", int(data.tick) + 7200, 40, str(cart.trip))

func _resume_cart() -> void:
	if data.cart.status != "waiting" or data.authority == "unsettled": return
	if data.cargo == "player" and not data.delivered: return
	data.cart["route_version"] = 1
	data.cart.status = "travelling"
	data.cart.start = data.tick
	data.cart.end = int(data.tick) + 2400
	queue("arrive", data.cart.end, 20, str(data.cart.trip))

func _deliver() -> void:
	data.delivered = true
	data.cargo = "recipient"
	data.supply = 3
	dirty = true
	last_message = "The grain has reached Mere's End. Its people will eat tonight." + milestone_note(data, "grain_delivery")

func _legacy_cart_path() -> Array[Vector3]:
	var approach = Generator.position(manifest, "cart_approach")
	var crossing = Generator.position(manifest, "causeway" if data.authority == "hold" and manifest.profile == 0 else "bridge")
	return [approach, Vector3(-19, 0, crossing.z), Vector3(19, 0, crossing.z), Generator.position(manifest, "recipient") + Vector3(-6, 0, 3)]

func _approach_path() -> Array[Vector3]:
	if not cart_route_cache.has("approach"):
		cart_route_cache["approach"] = SettlementLayout.approach_path(manifest)
	return cart_route_cache["approach"]

func cart_path() -> Array[Vector3]:
	# Existing saves finish their current trip using their original geometry.
	if int(data.cart.get("route_version", 0)) == 0:
		return _legacy_cart_path()
	var key = "hold" if data.authority == "hold" and manifest.profile == 0 else "bridge"
	if not cart_route_cache.has(key):
		cart_route_cache[key] = SettlementLayout.cart_path(manifest, data.authority)
	return cart_route_cache[key]

func cart_position() -> Vector3:
	var cart: Dictionary = data.cart
	var staging = Generator.position(manifest, "cart_staging")
	var approach = Generator.position(manifest, "cart_approach")
	var fraction = clampf(float(int(data.tick) - int(cart.start)) / maxf(1.0, float(int(cart.end) - int(cart.start))), 0.0, 1.0)
	match cart.status:
		"approaching":
			if cart.get("approach_from_parked", false): return approach
			if int(cart.get("route_version", 0)) == 0: return staging.lerp(approach, fraction)
			return _polyline(_approach_path(), fraction)
		"waiting": return approach
		"travelling": return _polyline(cart_path(), fraction)
		"arrived":
			var path = cart_path()
			if path.is_empty(): return Generator.position(manifest, "recipient") + Vector3(-6, 0, 3)
			return path[-1]
		"returning":
			if int(cart.get("route_version", 0)) == 0: return _polyline(_legacy_cart_path(), 1.0 - fraction)
			var full_return = _approach_path().duplicate()
			var onward = cart_path().duplicate()
			if full_return.is_empty() or onward.is_empty(): return approach
			if not onward.is_empty(): onward.remove_at(0)
			full_return.append_array(onward)
			return _polyline(full_return, 1.0 - fraction)
	if cart.status == "staging" and cart.get("parked_at_approach", false): return approach
	return staging

func _polyline(points: Array[Vector3], fraction: float) -> Vector3:
	if points.is_empty(): return Generator.position(manifest, "cart_approach")
	var length = 0.0
	for index in range(1, points.size()): length += points[index - 1].distance_to(points[index])
	var remaining = fraction * length
	for index in range(1, points.size()):
		var segment = points[index - 1].distance_to(points[index])
		if remaining <= segment:
			return points[index - 1].lerp(points[index], remaining / maxf(segment, 0.001))
		remaining -= segment
	return points[-1]

func add_evidence(id: String) -> bool:
	if not case_definition.evidence.has(id) or data.evidence.has(id): return false
	data.evidence[id] = {"tick": str(data.tick), "source": case_definition.evidence[id].source}
	dirty = true
	last_message = "Evidence recorded · " + str(case_definition.evidence[id].title)
	return true

func supported() -> Dictionary:
	var result = {}
	for inference in manifest.clue_sources:
		result[inference] = false
		for source in manifest.clue_sources[inference]:
			if data.evidence.has(source): result[inference] = true
	return result

func can_conclude() -> bool:
	return not supported().values().has(false)

func can_finish() -> bool:
	return data.delivered and not data.case_outcome.is_empty()

func potion_price() -> int:
	return healing_price(data)

static func healing_price(state: Dictionary) -> int:
	var delivered: bool = state.get("delivered", state.get("district", {}).get("state", {}).get("delivered", false))
	return maxi(4, (8 if delivered else 12) - Progression.gained_modifier(state.progression, state.calling, "cha"))


func command(id: String) -> String:
	return command_result(id).message

func command_result(id: String) -> Dictionary:
	last_message = ""
	var refusal = _apply_command(id)
	if not refusal.is_empty(): return {"accepted": false, "message": refusal}
	return {"accepted": true, "message": last_message}

# The returned text is a refusal. Accepted commands use last_message.
func _apply_command(id: String) -> String:
	match id:
		"accept":
			if data.accepted: return "You already have the carter’s receipt."
			data.accepted = true
			add_evidence("receipt")
			last_message = "You take the receipt from three days ago. The three sacks on the wagon are today’s delivery."
		"materials":
			if data.materials_collected: return "The miller's supplies are already accounted for."
			data.materials_collected = true
			data.materials = true
			last_message = "You take timber and iron pins for the damaged span."
		"repair":
			if manifest.profile != 0: return "The upstream bridge belongs to the hold."
			if data.authority != "unsettled": return "The crossing's terms have already been settled."
			if not data.materials: return "The miller has timber and iron pins for the repair."
			data.materials = false
			data.authority = "local"
			queue("resume", int(data.tick) + 1, 40, "local")
			last_message = "The span is repaired. Local carters can cross without a toll."
		"agreement":
			if data.authority != "unsettled": return "An agreement already governs the crossing."
			data.authority = "hold"
			queue("resume", int(data.tick) + 1, 40, "hold")
			last_message = "The hold opens its crossing. This grain wagon has free passage; later trade pays the toll."
		"take_cargo":
			if data.cargo != "wagon" or data.delivered: return "The grain is already accounted for."
			if not data.cart.status in ["staging", "waiting"]: return "Wait until the wagon reaches its next safe stop."
			data.cargo = "player"
			data.cart.status = "retired"
			data.events.clear()
			last_message = "You take today’s three sacks. Follow the river south to the old footbridge, then find the storekeeper at Mere’s End."
		"deliver":
			if data.cargo != "player" or data.delivered: return "The settlement is waiting for its grain."
			_deliver()
		"reward":
			if not data.delivered: return "Bring the grain through first."
			if data.reward_claimed: return "The delivery has already been paid."
			data.reward_claimed = true
			data.coin += 35
			last_message = "The storekeeper pays you 35 gold for bringing today’s grain through."
		"lantern":
			if data.lantern: return "The surveyor's lantern is already yours."
			data.lantern = true
			last_message = "Surveyor's lantern acquired. Its light reveals old waystone marks."
			if HushRescue.uses_galleries(data) and Festival.finished(data.festival):
				last_message = "Lantern in hand. Clear both galleries to open the north gate."
				if HushRescue.archive_open(data): last_message = "Your lantern opens the north gate."
		"mechanism":
			if not data.lantern: return "A shallow mark waits for a different light."
			if data.mechanism: return "The charter room and return passage are already open."
			data.mechanism = true
			last_message = "The old mechanism turns. The archive and return passage open."
		"register":
			if not data.lantern or not data.mechanism: return "The register lies beyond the sealed archive."
			if not add_evidence("register"): return "You already recorded the charter register."
		"stone":
			if not data.lantern: return "Old scratches cross the stone. Remember this place."
			if not add_evidence("stone"): return "You already recorded the waystone marks."
		"publish", "restitution":
			if not data.case_outcome.is_empty(): return "The local judgment has already been recorded."
			if not can_conclude(): return "There are still gaps in your account. Check the investigation leads in your journal."
			data.case_outcome = id
			if not data.case_reward:
				data.case_reward = true
				data.coin += 20
			last_message = "The transfer order is posted in the market. A copy will go to the Pale Court." if id == "publish" else "The reeve signs a public admission and pledges to replace the eastern allotment from western stores."
		"finish":
			if not can_finish(): return "Bring the grain through and settle the case before reporting back to the innkeeper."
			if data.get("completed", false): return "The case of Mere’s End is closed."
			data.completed = true
			last_message = "Mere’s End has its grain. The case is closed." + milestone_note(data, "receipt_case")
		"persuade":
			if not data.checks.has("reeve"):
				data.checks.reeve = {"roll": 1 + Generator.draw(manifest.seed, "checks", "reeve") % 20,
					"modifier": Progression.attribute_modifier(data.progression, "cha")}
			var check: Dictionary = data.checks.reeve
			if int(check.roll) + int(check.get("modifier", 0)) >= 13:
				add_evidence("order")
				last_message = "The reeve hands over the signed transfer order."
			else:
				add_evidence("fane_lead")
				dirty = true
				return "The reeve refuses to show you the order. The old charter stone in the Fane can show what changed."
		"ferry":
			if data.ferry_done: return "The ferryman already showed you how to find the footbridge."
			data.ferry_done = true
			add_evidence("ferry")
			discover("footbridge")
			last_message = "The ferryman tells you about his passenger and marks the old footbridge on your map." + milestone_note(data, "ferry_story")
			if data.has("dawn_quest"):
				var reward := Loot.grant(data, {"item_id": "waysteel", "gold": 0})
				if not reward.is_empty():
					var entry: Dictionary = reward[0]
					last_message += " The ferryman gives you %s." % (entry.name if entry.id == "waysteel"
						else "%d gold for the Waysteel you already carry" % entry.quantity)
		"potion":
			if data.potions <= 0: return "Your draughts are spent."
			if data.hp >= max_hp(): return "You are already well."
			data.potions -= 1
			data.hp = mini(max_hp(), int(data.hp) + 6)
			last_message = "A healing draught restores up to one and a half hearts."
		"buy_potion":
			var cost := potion_price()
			if data.coin < cost: return "You need %d gold." % cost
			data.coin -= cost
			data.potions += 1
			last_message = "You buy a healing draught for %d gold." % cost
		"buy_stone_draught":
			if not data.has("dawn_quest"): return "Stone draughts are unavailable here."
			if Loot.draught_count(data, "stone_draught") >= Loot.MAX_DRAUGHT_STACK: return "Your stone draught pouch is full."
			if data.coin < STONE_DRAUGHT_PRICE: return "You need %d gold." % STONE_DRAUGHT_PRICE
			data.coin -= STONE_DRAUGHT_PRICE
			Loot.grant(data, {"item_id": "stone_draught", "gold": 0})
			last_message = "You buy a stone draught for %d gold." % STONE_DRAUGHT_PRICE
		"armour":
			if data.armour >= 5: return "Your armour is already reinforced."
			if data.coin < 18: return "Reinforcement costs 18 gold."
			data.coin -= 18
			data.armour = 5
			last_message = "The miller's anvil rings. Your armour is reinforced."
		"rest", "rest_until_dusk":
			var until_dusk := id == "rest_until_dusk"
			advance(NightEncounters.ticks_until_dusk(int(data.tick)) if until_dusk else 8 * 60 * NightEncounters.TICKS_PER_MINUTE)
			data.hp = max_hp()
			data.stamina = 100
			data.magicka = 100
			last_message = "You wake refreshed at dusk. Packs hunt the roads. Marked refuges are safe." if until_dusk else "Eight hours pass. You wake refreshed."
		_:
			if id.begins_with("evidence/"):
				if not add_evidence(id.trim_prefix("evidence/")): return "No new evidence to record."
			else:
				return "That action is unavailable."
	_reconcile_completed_tracking()
	dirty = true
	return ""

func discover(id: String) -> void:
	if not id in data.discovered:
		data.discovered.append(id)
		dirty = true

func defeat(point: Vector3 = Vector3.INF) -> void:
	var pose: Array = data.position.duplicate() if not point.is_finite() else [point.x, point.y, point.z]
	var gold := DeathGold.drop(data, data.space, pose)
	last_message = revive_at_checkpoint()
	if not data.death_cache.is_empty(): data.death_cache.id = str(data.death_serial)
	if not gold.is_empty(): last_message += " " + gold

func revive_at_checkpoint() -> String:
	data.death_serial = int(data.death_serial) + 1
	data.hp = max_hp()
	data.stamina = 100
	data.magicka = 100
	var landing := local_respawn_position()
	data.position = [landing.x, landing.y, landing.z]
	dirty = true
	return "You recover at %s." % local_respawn_name()

func local_respawn_position() -> Vector3:
	match data.space:
		"dungeon":
			var pose: Array = data.get("fane_checkpoint", [])
			if pose.is_empty() and data.last_safe_space == "dungeon": pose = data.last_safe_position
			return FANE_ENTRY if pose.is_empty() else Vector3(pose[0], pose[1], pose[2])
		"hush":
			var pose: Array = data.last_safe_position
			return Vector3(pose[0], pose[1], pose[2])
	var inn := Generator.position(manifest, "inn")
	return Vector3(inn.x, 0.15, inn.z + 6.0)

func local_respawn_name() -> String:
	match data.space:
		"dungeon":
			return "the archive landing" if data.has("fane_checkpoint") or data.last_safe_space == "dungeon" else "the Fane stairs"
		"hush":
			return "the Hush gathering point" if data.hush.safe_anchor == HushRescue.GATHER else "the Hush entry"
	return "Wayfarer’s Rest"

func death_gold_position() -> Vector3:
	var cache: Dictionary = data.death_cache
	if cache.get("space") != data.space or int(cache.get("coin", 0)) <= 0: return Vector3.INF
	return DeathGold.position(cache)

func collect_cache(point: Vector3 = Vector3.INF) -> String:
	if not point.is_finite(): point = DeathGold.position(data)
	var previous := int(data.coin)
	var message := DeathGold.recover(data, point, death_gold_position())
	if int(data.coin) != previous: dirty = true
	return message

# Save loading can replace the manifest after construction; derive and cache
# the banks from the actual manifest used by this session.
func river_edges(z: float) -> Vector2:
	var key = str([manifest.seed, manifest.get("geography_recipe", ""), manifest.get("fallback", false),
		manifest.positions.bridge, manifest.positions.causeway, manifest.positions.footbridge])
	if key != river_profile_key:
		river_profile_cache = River.create(manifest)
		river_profile_key = key
	return River.edges(river_profile_cache, z)

func _delivery_topic() -> String:
	if data.delivered: return ""
	if data.cargo == "player":
		return "hand_over" if data.space == "surface" and data.position[0] > river_edges(float(data.position[2])).y else "carry_grain"
	if not data.accepted: return "start"
	if data.authority != "unsettled": return "wagon_crossing"
	if data.cart.status != "waiting": return "wagon"
	if manifest.profile == 1: return "guarded_bridge"
	return "repair_bridge" if data.materials else "damaged_bridge"

func _investigation_topic() -> String:
	if not data.case_outcome.is_empty(): return ""
	if not data.accepted and data.evidence.is_empty(): return "start"
	var findings = supported()
	if findings.values().all(func(proven): return proven): return "confront"
	if not findings.authority and (data.evidence.has("fane_lead") or data.evidence.has("keeper") or data.lantern):
		if not data.lantern: return "fane"
		return "register" if data.mechanism else "mechanism"
	if not findings.signature: return "signature"
	if not findings.shipment: return "shipment"
	if not findings.authority: return "fane_keeper"
	return "waystone_lantern" if data.lantern else "waystone_rule"

func hint_topic() -> String:
	var investigation = _investigation_topic()
	if data.space == "dungeon":
		if investigation in ["fane", "mechanism", "register"]: return investigation
		return "leave_fane_shortcut" if data.mechanism else "leave_fane"
	if data.get("completed", false): return "done"
	if can_finish(): return "return"
	var delivery = _delivery_topic()
	return delivery if not delivery.is_empty() else investigation

func _quest_definition(id: String) -> Dictionary:
	return quest_definitions.get(id, {})

func _quest_state(definition: Dictionary) -> String:
	match definition.get("resolver", ""):
		"receipt": return "completed" if data.get("completed", false) else "active"
		"ferry":
			if data.ferry_done: return "completed"
			return "active" if definition.id in data.quest_unlocks else "locked"
		"catalog":
			var progress = data.quest_progress.get(definition.id, {})
			if progress is Dictionary and progress.get("completed", false) == true: return "completed"
			return "active" if definition.get("auto_start", false) or definition.id in data.quest_unlocks else "locked"
	return "locked"

func _quest_stage(definition: Dictionary) -> Dictionary:
	var progress = data.quest_progress.get(definition.id, {})
	var stages = definition.get("stages", {})
	if not progress is Dictionary or not stages is Dictionary: return {}
	var stage = stages.get(str(progress.get("stage", "")), {})
	return stage if stage is Dictionary else {}

func _quest_objective(definition: Dictionary) -> String:
	match definition.get("resolver", ""):
		"receipt": return case_definition.leads["done" if data.get("completed", false) else hint_topic()].objective
		"ferry":
			if data.ferry_done: return "You heard how the ferryman's passenger found her way home."
			if data.space == "dungeon": return "Leave the Fane, then ask the ferryman about his passenger."
			return "Ask the ferryman how his passenger found her way home."
		"catalog":
			if _quest_state(definition) == "completed": return str(definition.get("completed_objective", "Completed."))
			return str(_quest_stage(definition).get("objective", definition.get("objective", "")))
	return ""

# The catalog identifies quests; their existing world facts remain the source
# of truth for demo stages. Unknown future IDs and progress stay in the save.
func quest_entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for definition in quest_catalog.get("quests", []):
		var state = _quest_state(definition)
		if state == "locked": continue
		result.append({"id": definition.id, "title": definition.title, "kind": definition.kind,
			"state": state, "objective": _quest_objective(definition), "tracked": data.tracked_quest == definition.id and state == "active"})
	return result

func unlock_quest(id: String) -> bool:
	var definition = _quest_definition(id)
	if definition.is_empty() or definition.get("resolver", "") not in ["ferry", "catalog"]: return false
	if id in data.quest_unlocks: return false
	data.quest_unlocks.append(id)
	dirty = true
	return true

# Authored generic quests can transition by stable stage ID, without new
# branches in the UI. The demo's bespoke receipt/ferry facts remain authoritative.
func set_quest_stage(id: String, stage: String) -> bool:
	var definition = _quest_definition(id)
	if definition.is_empty() or definition.get("resolver", "") != "catalog" or _quest_state(definition) != "active": return false
	var stages = definition.get("stages", {})
	if not stages is Dictionary or not stages.has(stage) or not stages[stage] is Dictionary: return false
	var existing = data.quest_progress.get(id, {})
	var progress: Dictionary = existing.duplicate(true) if existing is Dictionary else {}
	if str(progress.get("stage", "")) == stage: return true
	progress.stage = stage
	data.quest_progress[id] = progress
	dirty = true
	return true

func complete_quest(id: String) -> bool:
	var definition = _quest_definition(id)
	if definition.is_empty() or definition.get("resolver", "") != "catalog" or _quest_state(definition) != "active": return false
	var existing = data.quest_progress.get(id, {})
	var progress: Dictionary = existing.duplicate(true) if existing is Dictionary else {}
	progress.completed = true
	data.quest_progress[id] = progress
	_reconcile_completed_tracking()
	dirty = true
	return true

func track_quest(id: String) -> bool:
	if not id.is_empty():
		var definition = _quest_definition(id)
		if definition.is_empty() or _quest_state(definition) != "active": return false
	if data.tracked_quest != id:
		data.tracked_quest = id
		dirty = true
	return true

func tracked_quest_id() -> String:
	var id = str(data.get("tracked_quest", ""))
	var definition = _quest_definition(id)
	return id if not definition.is_empty() and _quest_state(definition) == "active" else ""

func _reconcile_completed_tracking() -> void:
	var id = str(data.get("tracked_quest", ""))
	if id.is_empty(): return # Explicitly untracked stays untracked.
	var current = _quest_definition(id)
	# Preserve unknown IDs for content that may be restored later.
	if current.is_empty() or _quest_state(current) != "completed": return
	for definition in quest_catalog.get("quests", []):
		if _quest_state(definition) == "active":
			data.tracked_quest = definition.id
			dirty = true
			return
	data.tracked_quest = ""
	dirty = true

# Marker IDs are an information boundary: never return a hidden location.
# World and map views resolve the same authorized ID to a live position.
func marker_target() -> String:
	var selected = tracked_quest_id()
	if selected.is_empty(): return ""
	var definition = _quest_definition(selected)
	if definition.get("resolver", "") == "catalog":
		var stage = _quest_stage(definition)
		if str(stage.get("space", definition.get("space", "surface"))) != data.space: return ""
		var target = str(stage.get("target", definition.get("target", "")))
		return target if not target.is_empty() and target in data.discovered else ""
	if data.space == "dungeon":
		var room = "entry"
		if selected == "main/receipt":
			match hint_topic():
				"fane": room = "lantern"
				"mechanism": room = "mechanism"
				"register": room = "archive"
				"leave_fane_shortcut":
					if "room/shortcut" in data.discovered: room = "shortcut"
		var id = "room/" + room
		return id if id in data.discovered else ""
	var target = "ferryman" if selected == "side/ferry" else str(case_definition.leads[hint_topic()].target)
	if target == "cart": return target if data.accepted or "carter" in data.discovered else ""
	return target if not target.is_empty() and target in data.discovered else ""

func status() -> String:
	var id = tracked_quest_id()
	if id.is_empty():
		if data.get("completed", false):
			var active_exists = false
			for definition in quest_catalog.get("quests", []):
				if _quest_state(definition) == "active": active_exists = true; break
			if not active_exists: return case_definition.leads.done.objective
		return "No quest tracked. Open the journal to select one."
	return _quest_objective(_quest_definition(id))

func objectives() -> Dictionary:
	var delivery = _delivery_topic()
	var investigation = _investigation_topic()
	return {
		"delivery": "Today’s grain has reached Mere’s End." if delivery.is_empty() else case_definition.leads[delivery].objective,
		"investigation": "The case is settled." if investigation.is_empty() else case_definition.leads[investigation].objective,
	}

func lead_target() -> String:
	return "" if data.space == "dungeon" else case_definition.leads[hint_topic()].target

func current_hint(level: int, track: String = "") -> String:
	if track.is_empty() and tracked_quest_id() == "side/ferry":
		return "Ask the ferryman about the passenger he carried home." if data.space != "dungeon" else "Leave the Fane and return to the ferryman."
	if track.is_empty() and not tracked_quest_id().is_empty():
		var definition = _quest_definition(tracked_quest_id())
		if definition.get("resolver", "") == "catalog": return _quest_objective(definition)
	var topic = hint_topic()
	if data.space != "dungeon":
		if track == "delivery": topic = _delivery_topic() if not data.delivered else "delivered"
		if track == "investigation":
			var investigation = _investigation_topic()
			if not investigation.is_empty(): topic = investigation
	return case_definition.leads[topic].hints[clampi(level, 0, 2)]

func snapshot() -> Dictionary:
	var state = data.duplicate(true)
	state.tick = str(data.tick)
	for event in state.events: event.tick = str(event.tick)
	return {"schema": 1, "manifest": manifest.duplicate(true), "manifest_hash": Generator.digest(manifest), "state": state}
