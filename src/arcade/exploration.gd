extends RefCounted
## A repeatable local atlas. Only claimed cells and the revealed egg need memory
## outside the neighbourhood. Entering a cell never consumes the combat RNG.

const SPACING := 62.0
const CLAIM_RADIUS := 2.0
const SHRINES_TO_EGG := 3
const EGG_TICKETS := 3
const KINDS := ["star", "well", "flame", "well", "flame"]
const COLORS := {"star": Color("ffdf78"), "well": Color("80f6d1"),
	"flame": Color("ffab62"), "relic": Color("fff199")}
const LABELS := {"star": "Upgrade", "well": "Heal +30", "flame": "Rapid fire", "relic": "Golden egg"}

var sites: Array[Dictionary] = []
var count := 0
var hatched := false
var _egg: Dictionary = {}
var _seed: int
var _claimed: Dictionary[Vector2i, bool] = {}
var _cell: Vector2i


func _init(seed_value: int, region: int) -> void:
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
		_egg = {}
	else:
		_claimed[site.cell] = true
		count += 1
		if count == SHRINES_TO_EGG:
			var angle := TAU * float(posmod(_seed, 101)) / 101.0
			_egg = {"kind": "relic", "point": site.point + Vector2.from_angle(angle) * 24.0,
				"color": COLORS.relic}
			sites.append(_egg)
	return site
