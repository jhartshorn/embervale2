extends RefCounted

const Generator = preload("res://src/world/generator.gd")
const SettlementLayout = preload("res://src/world/settlement_layout.gd")
const CASE_PATH = "res://content/case.json"
const START_TICK = 95400
const DAY_TICKS = 129600
const QUARTERS_PER_HEART = 4
const STARTING_HEARTS = 3
const MAX_HEARTS = 20

var manifest: Dictionary
var data: Dictionary
var case_definition: Dictionary
var last_message = ""
var dirty = true
var cart_route_cache: Dictionary = {}

func _init(seed_text: String = "00000000", calling: String = "Fighter") -> void:
	manifest = Generator.make(seed_text)
	case_definition = JSON.parse_string(FileAccess.get_file_as_string(CASE_PATH))
	data = {
		"building_layout_version": 3,
		"tick": START_TICK, "calling": calling, "coin": 38, "hp": STARTING_HEARTS * QUARTERS_PER_HEART,
		"max_hearts": STARTING_HEARTS,
		"stamina": 100, "magicka": 100, "selected_ability": 0, "space": "surface",
		"position": [-106.0, 0.1, -29.0], "yaw": 0.0, "pitch": 0.0,
		"authority": "unsettled", "cargo": "wagon", "delivered": false, "supply": 0,
		"reward_claimed": false, "materials": false, "materials_collected": false,
		"evidence": {}, "accepted": false, "lantern": false, "mechanism": false,
		"case_outcome": "", "case_reward": false, "hints": 0, "checks": {},
		"ferry_done": false, "discovered": ["inn"], "kills": {}, "enemy_hp": {},
		"death_cache": {}, "death_serial": 0, "attack_serial": 0,
		"potions": 3, "armour": 2, "weapon": "starter", "weapon_ready": true,
		"cart": {"status": "staging", "start": START_TICK, "end": 96300, "trip": 0, "route_version": 1},
		"events": [{"id": "cart/depart/0", "tick": 96300, "kind": "depart", "priority": 40}],
		"last_safe_space": "surface", "last_safe_position": [-106.0, 0.1, -29.0],
	}

func max_hp() -> int:
	return int(data.max_hearts) * QUARTERS_PER_HEART

# Future level rewards can grant capacity without changing the health unit.
# Newly gained hearts are filled; current damage remains unchanged.
func grant_hearts(amount: int = 1) -> int:
	var old_count = int(data.max_hearts)
	var new_count = mini(MAX_HEARTS, old_count + maxi(0, amount))
	var gained = new_count - old_count
	data.max_hearts = new_count
	data.hp = mini(max_hp(), int(data.hp) + gained * QUARTERS_PER_HEART)
	if gained > 0: dirty = true
	return gained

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
	var target = int(data.tick) + maxi(0, ticks)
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
	if ticks == 1 and target - int(data.get("last_resource_spend", 0)) > 30:
		if target % 6 == 0:
			data.stamina = mini(100, int(data.stamina) + 1)
		if target % 12 == 0:
			data.magicka = mini(100, int(data.magicka) + 1)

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
	last_message = "The grain has reached Mere's End. Its people will eat tonight."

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

func command(id: String) -> String:
	last_message = ""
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
		"mechanism":
			if not data.lantern: return "A shallow mark waits for a different light."
			if data.mechanism: return "The charter room and return passage are already open."
			data.mechanism = true
			last_message = "The old mechanism turns. The archive and return passage open."
		"register":
			if not data.lantern or not data.mechanism: return "The register lies beyond the sealed archive."
			add_evidence("register")
		"stone":
			if not data.lantern: return "Old scratches cross the stone. Remember this place."
			add_evidence("stone")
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
			last_message = "Mere’s End has its grain. The case is closed."
		"persuade":
			if not data.checks.has("reeve"):
				data.checks.reeve = {"roll": 1 + Generator.draw(manifest.seed, "checks", "reeve") % 20}
			var roll = int(data.checks.reeve.roll)
			if roll >= 13:
				add_evidence("order")
				last_message = "The reeve hands over the signed transfer order. [d20 %d vs 13]" % roll
			else:
				add_evidence("fane_lead")
				last_message = "The reeve refuses to show you the order. The old charter stone in the Fane can show what changed. [d20 %d vs 13]" % roll
		"ferry":
			if data.ferry_done: return "The ferryman already showed you how to find the footbridge."
			data.ferry_done = true
			add_evidence("ferry")
			discover("footbridge")
			last_message = "The ferryman tells you about his passenger and marks the old footbridge on your map."
		"potion":
			if data.potions <= 0: return "Your draughts are spent."
			if data.hp >= max_hp(): return "You are already well."
			data.potions -= 1
			data.hp = mini(max_hp(), int(data.hp) + 6)
			last_message = "A healing draught restores up to one and a half hearts."
		"buy_potion":
			var cost = 8 if data.delivered else 12
			if data.coin < cost: return "You need %d gold." % cost
			data.coin -= cost
			data.potions += 1
			last_message = "You buy a healing draught for %d gold." % cost
		"armour":
			if data.armour >= 5: return "Your armour is already reinforced."
			if data.coin < 18: return "Reinforcement costs 18 gold."
			data.coin -= 18
			data.armour = 5
			last_message = "The miller's anvil rings. Your armour is reinforced."
		"rest":
			advance(8 * 60 * 90)
			data.hp = max_hp()
			data.stamina = 100
			data.magicka = 100
			last_message = "Eight hours pass. You wake refreshed."
		_:
			if id.begins_with("evidence/"):
				add_evidence(id.trim_prefix("evidence/"))
			else:
				return "That action is unavailable."
	dirty = true
	return last_message

func discover(id: String) -> void:
	if not id in data.discovered:
		data.discovered.append(id)
		dirty = true

func defeat() -> void:
	var lost = int(data.coin / 2)
	data.coin -= lost
	data.death_serial += 1
	data.death_cache = {"id": str(data.death_serial), "coin": lost, "space": data.space,
		"position": data.position.duplicate()} if lost > 0 else {}
	data.hp = max_hp()
	data.stamina = 100
	data.magicka = 100
	data.space = data.last_safe_space
	data.position = data.last_safe_position.duplicate()
	dirty = true
	last_message = "You wake at the inn. %d gold waits at the place you fell." % lost

func collect_cache() -> String:
	if data.death_cache.is_empty(): return ""
	var amount = int(data.death_cache.coin)
	data.coin += amount
	data.death_cache = {}
	dirty = true
	return "Recovered %d gold." % amount

func _delivery_topic() -> String:
	if data.delivered: return ""
	if data.cargo == "player":
		return "hand_over" if data.space == "surface" and data.position[0] > 14 else "carry_grain"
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

func status() -> String:
	return case_definition.leads[hint_topic()].objective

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
