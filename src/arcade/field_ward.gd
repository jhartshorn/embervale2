extends RefCounted

const OPENS_AT := 150.0
const CLOSES_AT := 195.0
const HOLD_SECONDS := 8.0
const RADIUS := 5.0
const TICKETS := 3

var point: Vector2
var held := 0.0
var completed := false


func _init(seed_value: int, player: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0xA97D
	point = player + Vector2.from_angle(rng.randf_range(0.0, TAU)) * 18.0


func is_active(elapsed: float) -> bool:
	return not completed and elapsed >= OPENS_AT and elapsed < CLOSES_AT


func reachable(elapsed: float, player: Vector2, speed: float) -> bool:
	if not is_active(elapsed):
		return false
	var walk := maxf(0.0, player.distance_to(point) - RADIUS)
	var time_to_spare := CLOSES_AT - elapsed - (HOLD_SECONDS - held)
	return walk <= 45.0 and walk <= time_to_spare * speed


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


func prompt(elapsed: float) -> String:
	if not is_active(elapsed):
		return ""
	return "Hold ward %d/%d s · +%d tickets · %d\u00a0s\u00a0left" % [
		floori(held), int(HOLD_SECONDS), TICKETS, ceili(CLOSES_AT - elapsed)]


func _inside(player: Vector2) -> bool:
	return player.distance_squared_to(point) <= RADIUS * RADIUS
