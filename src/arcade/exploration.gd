extends RefCounted
## A repeatable local atlas. Only claimed cells, the egg and the four altars need memory
## outside the neighbourhood. Entering a cell never consumes the combat RNG.

const CompanionPower = preload("res://src/arcade/companion_power.gd")
const FORMS := CompanionPower.FORMS
const SPACING := 62.0
const CLAIM_RADIUS := 2.0
const TRAINING_SHRINES := 8
const EGG_TICKETS := 3
const KINDS := ["star", "well", "flame", "well", "flame", "well", "flame"]
const COLORS := {"star": Color("ffdf78"), "well": Color("80f6d1"),
	"flame": Color("ffab62"), "relic": Color("fff199")}
const LABELS := {"star": "Upgrade", "well": "Heal +30", "flame": "Rapid fire", "relic": "Golden egg",
	"war": "War Goose", "guardian": "Guardian Goose", "treasure": "Treasure Goose", "storm": "Storm Goose"}

# Each stage hides a different ability. Reuse the mage's attack patterns
# so range, knockback, target limits and damage accounting stay consistent.
const COMPANIONS := [
	{"hint": "Turnip blasts", "effect": "turnip", "pattern": "blast", "range": 10.0,
		"radius": 2.4, "damage": 28.0, "cooldown": 1.8},
	{"hint": "Twin bolts", "effect": "lantern", "pattern": "nearest", "targets": 2,
		"range": 11.0, "damage": 22.0, "cooldown": 1.25},
	{"hint": "Healing pulse", "effect": "wide_sweep", "pattern": "pulse",
		"radius": 5.0, "damage": 32.0, "heal": 2, "cooldown": 2.5},
	{"hint": "Champion lightning", "effect": "thunder", "pattern": "nearest", "targets": 3,
		"range": 14.0, "damage": 26.0, "champion_damage_multiplier": 3.0, "cooldown": 1.65},
]

var power := CompanionPower.new()
var form: String:
	get:
		return power.form
var _altars: Array[Dictionary] = []
var required: int
var companion: Dictionary
var sites: Array[Dictionary] = []
var count := 0
var hatched := false
var rank := 0
var _training_goal := 0
var _egg: Dictionary = {}
var _seed: int
var _claimed: Dictionary[Vector2i, bool] = {}
var _cell: Vector2i


func _init(seed_value: int, region: int) -> void:
	required = 3 + region * 2
	companion = COMPANIONS[region]
	_seed = seed_value ^ ((region + 1) * 0x37a1)
	_refresh()


func _shrine(cell: Vector2i) -> Dictionary:
	# The first shrine is visible from spawn. Jitter the rest within their
	# cells, leaving space to read and approach one landmark at a time.
	var point := Vector2(15, -1)
	var kind := "star"
	if cell != Vector2i.ZERO:
		var rng := RandomNumberGenerator.new()
		rng.seed = _seed ^ hash(cell)
		point = Vector2(cell) * SPACING + Vector2(rng.randf_range(-14, 14), rng.randf_range(-14, 14))
		kind = KINDS[rng.randi_range(0, KINDS.size() - 1)]
	return {"cell": cell, "point": point, "kind": kind, "color": COLORS[kind]}


func _refresh() -> void:
	sites.clear()
	for x in range(-2, 3):
		for y in range(-2, 3):
			var cell := _cell + Vector2i(x, y)
			if not _claimed.has(cell):
				sites.append(_shrine(cell))
	if not _egg.is_empty():
		sites.append(_egg)
	sites.append_array(_altars)


func choosing() -> bool:
	return not _altars.is_empty()


func _offer_forms(center: Vector2) -> void:
	# Inside one camera view, far enough apart to choose by movement. These
	# persist across streamed cells until a single altar is claimed.
	for id: String in FORMS:
		var spec: Dictionary = FORMS[id]
		var altar := {"kind": id, "form": id, "color": spec.color, "point": center + spec.direction * 9.0}
		_altars.append(altar)
		sites.append(altar)


func follow(player: Vector2) -> bool:
	var cell := Vector2i((player / SPACING).round())
	if _cell == cell:
		return false
	_cell = cell
	_refresh()
	return true


func nearest(player: Vector2, prefer_egg := false) -> Dictionary:
	if prefer_egg and choosing():
		var altar := _altars[0]
		for option in _altars:
			if player.distance_squared_to(option.point) < player.distance_squared_to(altar.point):
				altar = option
		return altar
	var best := _egg if prefer_egg else {}
	var distance := 16.0 * 16.0 if not best.is_empty() else INF
	for site in sites:
		var separation := player.distance_squared_to(site.point)
		if separation < distance:
			best = site
			distance = separation
	return best


func collect(player: Vector2) -> Dictionary:
	var site := nearest(player)
	if site.is_empty() or player.distance_squared_to(site.point) > CLAIM_RADIUS * CLAIM_RADIUS:
		return {}
	sites.erase(site)
	if site.has("form"):
		power.form = site.form
		power.next_cache = count + CompanionPower.CACHE_INTERVAL
		for altar in _altars:
			sites.erase(altar)
		_altars.clear()
	elif site.kind == "relic":
		hatched = true
		rank = 1
		_training_goal = count + TRAINING_SHRINES
		_egg = {}
	else:
		_claimed[site.cell] = true
		count += 1
		if hatched and count == _training_goal:
			rank = 2
			site.trained = true
			_offer_forms(site.point)
		if count == required:
			var angle := TAU * float(posmod(_seed, 101)) / 101.0
			_egg = {"kind": "relic", "point": site.point + Vector2.from_angle(angle) * 24.0,
				"color": COLORS.relic}
			sites.append(_egg)
	return site


func hunt() -> String:
	if not hatched:
		if count >= required:
			return "Find the golden egg"
		return "Shrines %d/%d · Reveal the golden egg" % [count, required]
	if rank == 1:
		var left := _training_goal - count
		return "Gosling · %s · %d more %s to grow" % [companion.hint, left, "shrine" if left == 1 else "shrines"]
	var growth := "%s · +50%% damage" % companion.hint
	if choosing():
		var directions := PackedStringArray([growth, "Walk to one shrine to choose for this run."])
		for spec: Dictionary in FORMS.values():
			directions.append("%s · %s · %s" % [spec.bearing, spec.name, spec.description])
		return "\n".join(directions)
	if not form.is_empty():
		return "%s · %s\n%s" % [FORMS[form].name, growth, FORMS[form].description]
	return "Gosling · " + growth


func progress() -> String:
	if not hatched:
		return "Find the egg" if count >= required else "Egg · %d/%d shrines" % [count, required]
	if rank == 1:
		return "Grow · %d/%d shrines" % [TRAINING_SHRINES - (_training_goal - count), TRAINING_SHRINES]
	if choosing():
		return "Choose a goose"
	if form == "treasure":
		return "Cache · %d/%d shrines" % [CompanionPower.CACHE_INTERVAL - (power.next_cache - count),
			CompanionPower.CACHE_INTERVAL]
	return FORMS[form].name if not form.is_empty() else "Gosling"
