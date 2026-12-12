extends RefCounted
## Form abilities supplement the stage's egg attack. Their timers, targets and
## loot are run-local and do not draw from either the draft or the wave RNG.

const Horde = preload("res://src/arcade/horde.gd")
const FORMS := {
	"war": {"name": "War Goose", "description": "Charges through a line of enemies.",
		"color": Color("ff816d"), "direction": Vector2(-0.8, -0.6), "bearing": "Northwest"},
	"guardian": {"name": "Guardian Goose", "description": "Blocks incoming pot shots and briefly shields you.",
		"color": Color("7fffe9"), "direction": Vector2(0.8, -0.6), "bearing": "Northeast"},
	"treasure": {"name": "Treasure Goose", "description": "Pulls in distant loot and digs up a cache every 4 shrines.",
		"color": Color("ffdb62"), "direction": Vector2(0.8, 0.6), "bearing": "Southeast"},
	"storm": {"name": "Storm Goose", "description": "Strikes groups of up to 6 enemies with lightning.",
		"color": Color("beabff"), "direction": Vector2(-0.8, 0.6), "bearing": "Southwest"},
}
const CACHE_INTERVAL := 4
const CHARGE_SECONDS := 0.36
const RETURN_SECONDS := 0.30

var form := ""
var next_cache := 0
var _cooldown := 0.0
var _charge_time := 0.0
var _origin := Vector2.ZERO
var _target := Vector2.ZERO
var _charged: Array[Horde.Mob] = []


func tick(game: Node, delta: float) -> StringName:
	_cooldown = maxf(0, _cooldown - delta)
	match form:
		"war":
			if _charge(game, delta):
				return &"war"
		"guardian":
			if _cooldown <= 0 and _intercept(game):
				_cooldown = 1.4
				return &"guardian"
		"treasure":
			if game.exploration.count >= next_cache:
				next_cache = game.exploration.count + CACHE_INTERVAL
				var cache = game.Pickup.new(&"cache", game.stage.gosling, 1)
				cache.attracted = true
				game._add_drop(cache)
				game.stage.ring_effect(cache.point, 2.2, FORMS.treasure.color, 0.45)
				return &"treasure"
			if _cooldown <= 0:
				_cooldown = 1.5
				if _retrieve(game):
					return &"treasure"
		"storm":
			if _cooldown <= 0:
				var struck := _lightning(game)
				_cooldown = 3.2 if struck else 0.2
				if struck:
					return &"storm"
	return &""


func _charge(game: Node, delta: float) -> bool:
	var started := false
	if _charge_time <= 0:
		if _cooldown > 0:
			return false
		var nearest: Array = game.horde.closest(game.stage.gosling, 10.0, 1)
		if nearest.is_empty():
			_cooldown = 0.15
			return false
		_origin = game.stage.gosling
		var heading := _origin.direction_to(nearest[0].point)
		_target = _origin + (heading if heading != Vector2.ZERO else Vector2.UP) * 11.0
		_cooldown = 2.8
		_charge_time = CHARGE_SECONDS + RETURN_SECONDS
		started = true
		var impacts: Array[Vector2] = [_target]
		game.stage.cast_spell("focused_bolt", _origin, impacts, 0.0)
	var orbit: Vector2 = game.stage.gosling
	var previous := _charge_time
	_charge_time = maxf(0, previous - delta)
	if previous > RETURN_SECONDS:
		var start := _target.lerp(_origin, (previous - RETURN_SECONDS) / CHARGE_SECONDS)
		var end := _target.lerp(_origin, maxf(0, _charge_time - RETURN_SECONDS) / CHARGE_SECONDS)
		for mob: Horde.Mob in game.horde.mobs:
			if mob.hp <= 0 or mob.born < 0.32 or mob in _charged:
				continue
			var contact := Geometry2D.get_closest_point_to_segment(mob.point, start, end)
			if contact.distance_to(mob.point) <= mob.body_radius + 0.85:
				_charged.append(mob)
				game._hit("gosling", mob, 58.0 * game.rewards.damage_multiplier(), _origin, 9.0, 1.5)
		game.stage.gosling = end
	if _charge_time <= RETURN_SECONDS:
		_charged.clear()
		game.stage.gosling = _target.lerp(orbit, 1.0 - _charge_time / RETURN_SECONDS)
	return started


func _intercept(game: Node) -> bool:
	var chosen: Horde.Potshot
	var closest := 2.8 * 2.8
	for shot: Horde.Potshot in game.horde.potshots:
		var offset: Vector2 = game.player - shot.point
		var distance := offset.length_squared()
		if distance < closest and (offset.dot(shot.heading) > 0 or distance < Horde.POTSHOT_HIT_RADIUS_SQUARED):
			chosen = shot
			closest = distance
	if chosen == null:
		return false
	game.horde.potshots.erase(chosen)
	game.invulnerable = maxf(game.invulnerable, 0.45)
	var impacts: Array[Vector2] = []
	game.stage.cast_spell("bell", game.player, impacts, 2.8)
	game.stage.ring_effect(chosen.point, 0.9, FORMS.guardian.color, 0.3)
	return true


func _retrieve(game: Node) -> bool:
	var farthest := 0.0
	var point := Vector2.ZERO
	for drop in game.drops:
		# Leave Crown cash-out and unwanted meals under the player's control.
		if drop.attracted or drop.invitation or (drop.kind == &"feast" and game.health >= game.rewards.max_health()):
			continue
		var distance: float = drop.point.distance_squared_to(game.player)
		if distance <= 22.0 * 22.0:
			drop.attracted = true
			if distance > farthest:
				farthest = distance
				point = drop.point
	if farthest > 0.0:
		var impacts: Array[Vector2] = [point]
		game.stage.cast_spell("lantern", game.stage.gosling, impacts, 0.0)
		return true
	return false


func _lightning(game: Node) -> bool:
	var targets: Array[Horde.Mob] = []
	# Bounded search. Prefer a dense pack over a lone foe at the mage's feet.
	for center: Horde.Mob in game.horde.closest(game.stage.gosling, 13.5, 12):
		var group: Array[Horde.Mob] = game.horde.closest(center.point, 4.0, 6)
		if group.size() > targets.size():
			targets = group
		if targets.size() == 6:
			break
	if targets.size() < 2:
		return false
	var impacts: Array[Vector2] = []
	for mob in targets:
		impacts.append(mob.point)
		game._hit("gosling", mob, 48.0 * game.rewards.damage_multiplier(), game.stage.gosling, 5.3, 1.0)
	game.stage.cast_spell("thunder", game.stage.gosling, impacts, 0.0)
	return true
