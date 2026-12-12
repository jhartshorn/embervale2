extends RefCounted

const Horde = preload("res://src/arcade/horde.gd")
const Stage = preload("res://src/arcade/stage.gd")

# Delayed effects live on the run's pause-aware simulation clock. Keep the
# damage and pairing at cast time, but test the current crowd on every tick.
class Cast:
	var source: String
	var stats: Dictionary
	var point: Vector2
	var direction: Vector2
	var age := 0.0
	var next := 1
	var previous: Vector2
	var struck := {}

var _active: Array[Cast] = []


func advance(delta: float, player: Vector2, horde: Horde, stage: Stage, hit: Callable) -> void:
	for index in range(_active.size() - 1, -1, -1):
		var cast := _active[index]
		cast.age += delta
		if cast.stats.pattern == "roll":
			if _roll(cast, player, horde, stage, hit):
				_active.remove_at(index)
			continue
		while cast.next < cast.stats.pulses and cast.age >= cast.stats.interval * cast.next:
			_pulse(cast, player, horde, stage, hit)
			cast.next += 1
		if cast.next == cast.stats.pulses:
			_active.remove_at(index)


func fire(id: String, weapon: Dictionary, caster: Vector2, facing: Vector2,
		horde: Horde, stage: Stage, hit: Callable) -> bool:
	var reach: float = maxf(weapon.range, weapon.radius)
	var count: int = weapon.get("limit", 1)
	if weapon.pattern == "verdict":
		count = Horde.MAX_MOBS
	var targets := horde.closest(caster, reach, count)
	if targets.is_empty():
		return false
	var first := targets[0]
	var cast := Cast.new()
	cast.source = id
	cast.stats = weapon
	cast.direction = caster.direction_to(first.point)
	if cast.direction == Vector2.ZERO:
		cast.direction = facing if facing != Vector2.ZERO else Vector2.DOWN
	cast.point = caster
	match weapon.pattern:
		"chain":
			_chain(cast, first, horde, stage, hit)
		"orbit":
			var impacts: Array[Vector2] = []
			for target in targets:
				# Both outer wheels sweep this band. Reward
				# keeping a little distance instead of hugging a champion.
				var crossing: bool = caster.distance_to(target.point) >= weapon.crossing
				_strike(cast, target, caster, 6.7, hit, 1.5 if crossing else 1.0)
				impacts.append(target.point)
			stage.cast_spell("wheels", caster, impacts, weapon.radius)
		"roll":
			cast.previous = caster
			stage.cast_spell("rolling", caster, [], weapon.radius)
		"verdict":
			for target in targets:
				if (target.champion and not first.champion) or (target.champion == first.champion
						and caster.distance_squared_to(target.point) < caster.distance_squared_to(first.point)):
					first = target
			if first.champion:
				_strike(cast, first, caster, 5.3, hit, weapon.verdict)
				stage.cast_spell("verdict", caster, [first.point], 0.0)
			else:
				var impacts: Array[Vector2] = []
				for target in horde.closest(caster, reach, weapon.targets):
					_strike(cast, target, caster, 5.3, hit)
					impacts.append(target.point)
				stage.cast_spell("thunder", caster, impacts, 0.0)
		_:
			if weapon.pattern in ["cluster", "poison", "storm"]:
				cast.point = first.point
			_pulse(cast, caster, horde, stage, hit)
	if weapon.has("pulses") or weapon.pattern == "roll":
		_active.append(cast)
	match id:
		"lantern": stage.cue(&"arc")
		"bell": stage.cue(&"chime")
		"thunder": stage.cue(&"rumble")
		"cheese": stage.cue(&"strike")
		_: stage.cue(&"power")
	return true


func _strike(cast: Cast, target: Horde.Mob, origin: Vector2, push: float,
		hit: Callable, scale := 1.0) -> void:
	hit.call(cast.source, target, cast.stats.damage * scale, origin,
		push * cast.stats.get("push_multiplier", 1.0), cast.stats.get("champion_damage_multiplier", 1.0))


func _chain(cast: Cast, first: Horde.Mob, horde: Horde, stage: Stage, hit: Callable) -> void:
	var path: Array[Vector2] = []
	var origin := cast.point
	var target := first
	while target != null:
		_strike(cast, target, origin, 4.1, hit)
		cast.struck[target] = true
		origin = target.point
		path.append(origin)
		if path.size() == cast.stats.targets:
			break
		target = null
		for next in horde.closest(origin, cast.stats.jump, cast.stats.targets):
			if not cast.struck.has(next):
				target = next
				break
	stage.cast_spell("chain", cast.point, path, 0.0)


func _pulse(cast: Cast, player: Vector2, horde: Horde, stage: Stage, hit: Callable) -> void:
	var weapon := cast.stats
	var point := cast.point
	var radius: float = weapon.radius
	var tick := 0 if cast.age == 0.0 else cast.next
	var fx := stage.spells
	match weapon.pattern:
		"beam":
			var tip: Vector2 = player + cast.direction * weapon.range
			_line(cast, player, tip, horde, hit)
			if tick == 0:
				stage.cast_spell("beam", player, [tip], radius)
			else:
				fx.cast("beam", player, [tip], radius)
		"echo", "stun":
			for target in horde.closest(point, radius, Horde.MAX_MOBS):
				_strike(cast, target, point, 8.6, hit)
				if weapon.pattern == "stun" and not target.champion:
					target.stun_for(weapon.stun)
			if tick == 0:
				stage.cast_spell(weapon.pattern, point, [], radius)
			else:
				fx.cast("echo", point, [], radius)
		"cluster":
			if tick == 0:
				_area(cast, point, radius, horde, hit, 1.0)
				stage.cast_spell("turnip", player, [point], radius)
			else:
				for index in 3:
					var offset := cast.direction.rotated(index * TAU / 3) * radius * 0.60
					_area(cast, point + offset, radius * 0.53, horde, hit, 0.55)
					fx.cast("cluster", point, [point + offset], radius * 0.53)
		"poison":
			_area(cast, point, radius, horde, hit, 1.0)
			if tick == 0:
				stage.cast_spell("poison", player, [point], radius)
			else:
				fx.cast("pool", point, [], radius)
		"storm":
			point += cast.direction * (weapon.stride * tick)
			var strikes: Array[Vector2] = []
			for target in horde.closest(point, radius, weapon.targets):
				_strike(cast, target, point, 2.1, hit)
				strikes.append(target.point)
			if tick == 0:
				stage.cast_spell("storm", point, strikes, radius)
			else:
				fx.cast("storm", point, strikes, radius)


func _area(cast: Cast, point: Vector2, radius: float, horde: Horde, hit: Callable, scale: float) -> void:
	for target in horde.closest(point, radius, Horde.MAX_MOBS):
		_strike(cast, target, point, 1.0 if cast.stats.pattern == "poison" else 5.9, hit, scale)


func _line(cast: Cast, start: Vector2, end: Vector2, horde: Horde, hit: Callable) -> void:
	var rolling: bool = cast.stats.pattern == "roll"
	for target in horde.mobs:
		if target.hp <= 0.0 or target.born < 0.32 or cast.struck.has(target):
			continue
		var reach: float = cast.stats.radius + target.body_radius
		var near := start if start == end else Geometry2D.get_closest_point_to_segment(target.point, start, end)
		if near.distance_squared_to(target.point) <= reach * reach:
			_strike(cast, target, start, 3.5 if rolling else 0.75, hit)
			if rolling:
				cast.struck[target] = true


func _roll(cast: Cast, player: Vector2, horde: Horde, stage: Stage, hit: Callable) -> bool:
	var leg: float = cast.age / cast.stats.interval
	var turn: Vector2 = cast.point + cast.direction * cast.stats.range
	if leg >= 1.0 and cast.next == 1:
		_line(cast, cast.previous, turn, horde, hit)
		cast.previous = turn
		cast.next = 2
		cast.struck.clear()
	var point := cast.point.lerp(turn, leg) if leg < 1.0 else turn.lerp(player, minf(1.0, leg - 1.0))
	_line(cast, cast.previous, point, horde, hit)
	cast.previous = point
	stage.spells.wheel = point if leg < 2.0 else Vector2.INF
	return leg >= 2.0
