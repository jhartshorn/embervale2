extends RefCounted

const OPENS_AT := 150.0
const CLOSES_AT := 195.0
const HOLD_SECONDS := 8.0
const RADIUS := 5.0
const TICKETS := 3
const DIRECTIONS := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]

var point: Vector2
var held := 0.0
var completed := false


func _init(seed_value: int, arena_radius: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0xA97D
	point = Vector2.from_angle(rng.randf_range(0.0, TAU)) * arena_radius * rng.randf_range(0.70, 0.75)


func is_active(elapsed: float) -> bool:
	return not completed and elapsed >= OPENS_AT and elapsed < CLOSES_AT


func advance(delta: float, elapsed: float, player: Vector2) -> bool:
	if completed or not _inside(player):
		return false
	var window := minf(elapsed, CLOSES_AT) - maxf(elapsed - delta, OPENS_AT)
	if window <= 0.0:
		return false
	held += window
	if held < HOLD_SECONDS - 0.00001:
		return false
	held = HOLD_SECONDS
	completed = true
	return true


func prompt(elapsed: float, player: Vector2) -> String:
	if not is_active(elapsed):
		return ""
	var lead := "Ward hold"
	if not _inside(player):
		var offset := point - player
		var direction: String = DIRECTIONS[posmod(roundi(offset.angle() * DIRECTIONS.size() / TAU), DIRECTIONS.size())]
		lead = "Ward · %d m %s" % [ceili(offset.length() - RADIUS), direction]
	return "%s · %d/%d s · %d s" % [lead, floori(held), int(HOLD_SECONDS), ceili(CLOSES_AT - elapsed)]


func _inside(player: Vector2) -> bool:
	return player.distance_squared_to(point) <= RADIUS * RADIUS
