extends RefCounted
## A repeatable local atlas. Only claimed cells and the revealed egg need memory
## outside the neighbourhood. Entering a cell never consumes the combat RNG.

const SPACING := 62.0
const CLAIM_RADIUS := 2.0
const TRAINING_SHRINES := 8
const EGG_TICKETS := 3
const KINDS := ["star", "well", "flame", "well", "flame", "well", "flame"]
const COLORS := {"star": Color("ffdf78"), "well": Color("80f6d1"),
	"flame": Color("ffab62"), "relic": Color("fff199")}
const LABELS := {"star": "Upgrade", "well": "Heal +30", "flame": "Rapid fire", "relic": "Golden egg"}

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


func follow(player: Vector2) -> bool:
	var cell := Vector2i((player / SPACING).round())
	if _cell == cell:
		return false
	_cell = cell
	_refresh()
	return true


func nearest(player: Vector2, prefer_egg := false) -> Dictionary:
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
	if site.kind == "relic":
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
	return "Gosling · %s · +50%% damage" % companion.hint
