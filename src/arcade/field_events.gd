extends RefCounted
## One optional landmark at a time. Independent draws keep routes, encounter
## types and bargains repeatable even when a player skips the first invitation.
const Horde = preload("res://src/arcade/horde.gd")
const TITLES := {
	"chest": "Cursed chest", "migration": "The Great Goose Migration",
	"merchant": "The Travelling Merchant", "goblin": "Treasure Goblin",
	"feast": "The Midnight Feast", "ambush": "Champion Ambush",
}
const LABELS := {"chest": "Cursed chest", "merchant": "Merchant", "feast": "Feast",
	"goblin": "Goblin", "ambush": "Ambush", "migration": "Migration"}
const BARGAINS := {
	"power": ["Reckless Gravy", "Double your spell and companion damage.",
		"Enemies move 25% faster for the rest of the run."],
	"heart": ["Borrowed Heart", "Evolve a second rank 5 spell this run.",
		"Lose 25% of maximum HP for the rest of the run. Current HP is capped to match."],
	"gold": ["Triple or Trouble", "Earn triple tickets for the next 60 seconds.",
		"Three champions surround you immediately."],
	"heat": ["Too Hot to Handle", "Keep Hot Sauce active for 30 seconds.",
		"All healing stops for those 30 seconds."],
}
const EVENTS := ["merchant", "goblin", "migration", "feast", "ambush"]
const WINDOWS := [[32, 56], [74, 96], [202, 219], [252, 282]]
const TINT := Color("ffce76")
const CURSE := Color("ec9aff")
const RANGE := 2.3
const REWARD := 4
var kind := ""
var bargain := ""
var point := Vector2.ZERO
var facing := Vector2.DOWN
var pending := false
var active := false
var ends := 0.0
var invitation_until := 0.0
var outcome := ""
var outcome_until := 0.0
var hot_until := 0.0
var triple_until := 0.0
var watch := false
var completed: Array[String] = []
var deals: Array[String] = []
var extra_tickets := 0
var _previous_tickets := 0
var _deck: Array = []
var _curses: Array = []
var _rng := RandomNumberGenerator.new()
var _next_window := 0
var _start := 0.0
var _next_pack := 0
var _thefts := 0
var _marked: Array[Horde.Mob] = []


func _init(seed_value: int, region: int) -> void:
	_rng.seed = seed_value ^ (0x738e51 + region)
	_deck = _shuffle(EVENTS)
	_curses = _shuffle(BARGAINS.keys())


func _shuffle(source: Array) -> Array:
	var cards := source.duplicate()
	for i in range(cards.size() - 1, 0, -1):
		var other := _rng.randi_range(0, i)
		var temp: String = cards[i]
		cards[i] = cards[other]
		cards[other] = temp
	return cards


func _schedule(game: Node) -> void:
	# Two different events per five minutes. Each of the first two chests
	# carries a different risk. No repeat purchases in overtime.
	while true:
		var index := _next_window % WINDOWS.size()
		var base := floorf(float(_next_window) / WINDOWS.size()) * 300.0
		var window: Array = WINDOWS[index]
		if game.elapsed < base + window[0]:
			return
		_next_window += 1
		var chest := index == 0 or index == 3
		if chest and base > 0:
			continue
		var event_index := (int(base / 300.0) * 2 + index - 1) % _deck.size()
		var chosen: String = "chest" if chest else _deck[event_index]
		var angle := _rng.randf_range(0.0, TAU)
		if game.elapsed >= base + window[1]:
			continue
		kind = chosen
		bargain = _curses[0 if index == 0 else 1] if chest else ""
		ends = base + window[1]
		for i in 8:
			point = game.player + Vector2.from_angle(angle + i * TAU / 8.0) * 14.0
			var nearby: Dictionary = game.exploration.nearest(point)
			if nearby.is_empty() or point.distance_to(nearby.point) > 6.0:
				break
		game.stage.cue(&"invite")
		invitation_until = game.elapsed + 3.5
		return


func invitation() -> String:
	return TITLES[kind] + " · " + ("Catch for a prize" if kind == "goblin" else "Approach to inspect")


func advance(game: Node, delta: float) -> void:
	if pending:
		return
	if kind.is_empty():
		_schedule(game)
		if kind.is_empty():
			return
	if not active:
		if game.elapsed >= ends:
			_clear()
		elif kind == "goblin" and point.distance_to(game.player) < 10.0:
			active = true
			_start = game.elapsed
			ends = _start + 14.0
			facing = game.player.direction_to(point)
			game.stage.cue(&"peep")
		elif point.distance_to(game.player) <= RANGE:
			pending = true
		return
	if game.elapsed >= ends and kind in ["goblin", "ambush"]:
		_fail(game, "Goblin escaped" if kind == "goblin" else "Ambush time expired")
		return
	match kind:
		"goblin":
			if point.distance_to(game.player) < 1.9:
				_win(game)
				return
			var escape: Vector2 = game.player.direction_to(point)
			facing = escape.rotated(sin((game.elapsed - _start) * 2.3) * 0.76)
			point += facing * delta * 5.7
		"ambush":
			if _marked.all(func(mob: Horde.Mob) -> bool: return mob.hp <= 0):
				_win(game)
				return
		"migration":
			if game.elapsed >= _start + _next_pack * 2.6 and _next_pack < 5:
				_migrate(game)
		"feast":
			if game.player.distance_to(point) > 20.0:
				_fail(game, "Feast abandoned")
				return
			if game.elapsed >= _start + _next_pack * 3.8 and _next_pack < 3:
				_thieves(game)
			for mob in _marked:
				if mob.hp > 0.0 and mob.destination.is_finite() and mob.point.distance_to(point) < 1.6:
					mob.destination = Vector2.INF
					_thefts += 1
					game.stage.ring_effect(point, 2.2, Color("ff826a"), 0.4)
			if _thefts >= 3:
				_fail(game, "Feast stolen")
				return
	if active and game.elapsed >= ends:
		if _next_pack == (5 if kind == "migration" else 3):
			_win(game)
		else:
			_fail(game, "Challenge incomplete")


func offer(game: Node) -> Dictionary:
	var row := {"title": TITLES[kind], "name": "", "gain": "", "risk": "", "accept": "Take the challenge"}
	match kind:
		"chest":
			var deal: Array = BARGAINS[bargain]
			row.name = deal[0]
			row.gain = deal[1]
			row.risk = deal[2]
			row.accept = "Accept the curse"
			if bargain == "heart":
				var ready: String = game.rewards.next_evolution_spell()
				if not ready.is_empty():
					row.gain = "Evolve %s now." % game.rewards.build_name(ready)
			if bargain == "gold" and not _room(game.horde, 3):
				row.risk = "Too crowded to summon three champions."
				row.accept = ""
		"merchant":
			row.name = "Pocket watch" if not watch else "Lucky dice"
			row.gain = "35% shorter dash cooldown this run." if not watch else "Gain two more draft rerolls."
			row.risk = "Pay one ticket found this run. You have %d to trade." % game.ticket_drops
			row.accept = "Trade 1 ticket" if game.ticket_drops >= 1 else ""
		"migration":
			row.risk = "Survive five flocks of charging geese in 14 seconds."
		"feast":
			row.risk = "Guard the table for 14 seconds. Stop the skulls from stealing three plates. Stay within 20 m."
		"ambush":
			row.risk = "Defeat the goose and pot champions within 19 seconds."
			if not _room(game.horde, 2):
				row.risk = "Too crowded to summon two champions."
				row.accept = ""
	if kind in ["migration", "feast", "ambush"]:
		row.gain = "Win a bonus upgrade and %d tickets." % REWARD
	return row


func resolve(game: Node, accept: bool) -> bool:
	if not pending or (accept and offer(game).accept.is_empty()):
		return false
	pending = false
	if not accept:
		_clear()
		return true
	_start = game.elapsed
	if kind == "chest":
		_take_curse(game)
		_clear()
	elif kind == "merchant":
		game.ticket_drops -= 1
		_previous_tickets = game._available_tickets()
		if watch:
			game.rewards.rerolls_left += 2
			game._announce("Lucky dice · +2 rerolls")
		else:
			watch = true
			game.dash_cooldown *= 0.65
			game._announce("Pocket watch · Faster dash")
		completed.append(kind)
		game.stage.cue(&"loot")
		_clear()
	else:
		active = true
		ends = _start + (19.0 if kind == "ambush" else 14.0)
		if kind == "ambush":
			_marked = _champions(game, 2)
		game.stage.cue(&"wave")
	return true


func _take_curse(game: Node) -> void:
	deals.append(bargain)
	match bargain:
		"power":
			game.rewards.bargain_power = 2.0
			game.horde.speed_factor = 1.25
		"heart":
			game.rewards.vitality_factor = 0.75
			game.health = mini(game.health, game.rewards.max_health())
			game.rewards.grant_extra_evolution()
		"gold":
			triple_until = game.elapsed + 60.0
			_previous_tickets = game._available_tickets()
			_champions(game, 3)
		"heat":
			hot_until = game.elapsed + 30.0
	game._announce(BARGAINS[bargain][0] + " · Curse accepted")
	game.stage.cue(&"risen")


func account(game: Node) -> void:
	if triple_until <= 0.0:
		return
	if game.elapsed >= triple_until:
		triple_until = 0.0
		return
	# Measure new earnings only. Rebase after crediting the bonus so a
	# ticket can never multiply again, even after a menu or a failed save.
	var current: int = game._available_tickets()
	if current != _previous_tickets:
		extra_tickets += 2 * maxi(0, current - _previous_tickets)
		_previous_tickets = game._available_tickets()


func _room(horde: Horde, count: int) -> bool:
	return horde.mobs.size() + count <= Horde.MAX_MOBS


func _champions(game: Node, count: int) -> Array[Horde.Mob]:
	var spawned: Array[Horde.Mob] = []
	for i in count:
		var pos: Vector2 = game.player + Vector2.from_angle(TAU * i / count) * 13.5
		spawned.append(game.horde.spawn(&"goose" if i % 2 == 0 else &"pot", pos, game.horde.wave, true))
	return spawned


func _migrate(game: Node) -> void:
	if not game.horde.reserve_event_pack(game.player, 7):
		_fail(game, "Too crowded for the flock")
		return
	var heading := Vector2.from_angle(_next_pack * 2.4)
	for wing in range(-3, 4):
		var pos: Vector2 = game.player - heading * (10.0 + absf(wing) * 0.7) + heading.orthogonal() * wing * 2.6
		var goose: Horde.Mob = game.horde.spawn(&"goose", pos, game.horde.wave)
		goose.facing = heading
		goose.royal_charge = true
		goose.phase = Horde.RUSH_ACTIVE_SECONDS + Horde.FLOCK_WINDUP
		goose.rush_in = 3.0
	_next_pack += 1


func _thieves(game: Node) -> void:
	if not game.horde.reserve_event_pack(game.player, 3):
		_fail(game, "Too crowded for the thieves")
		return
	for i in 3:
		var origin := point + Vector2.from_angle(i * TAU / 3.0 + _next_pack * 1.25) * 14.0
		var thief: Horde.Mob = game.horde.spawn(&"skull", origin, game.horde.wave)
		thief.destination = point
		thief.summoned = true
		thief.max_hp *= 2.5
		thief.hp = thief.max_hp
		_marked.append(thief)
	_next_pack += 1


func _win(game: Node) -> void:
	completed.append(kind)
	game.ticket_drops += REWARD
	game.rewards.add_choice()
	game.stage.cue(&"victory")
	outcome = "%s · +%d tickets and an upgrade" % [TITLES[kind], REWARD]
	outcome_until = game.elapsed + 4.0
	_clear()


func _fail(game: Node, message: String) -> void:
	outcome = message
	outcome_until = game.elapsed + 3.5
	_clear()


func _clear() -> void:
	for mob in _marked:
		mob.destination = Vector2.INF
	_marked.clear()
	kind = ""
	bargain = ""
	facing = Vector2.DOWN
	active = false
	pending = false
	_next_pack = 0
	_thefts = 0


func visible_kind() -> String:
	return kind if not active or kind in ["goblin", "feast"] else ""


func marker(player: Vector2, elapsed: float) -> bool:
	if visible_kind().is_empty():
		return false
	var distance := player.distance_to(point)
	return distance <= 42.0 and (active or distance <= (ends - elapsed) * 5.85 + RANGE)


func objective(elapsed: float) -> String:
	if active:
		var left := ceili(ends - elapsed)
		match kind:
			"migration": return "Survive the flock · %d s" % left
			"feast": return "Guard feast · %d/3 stolen · %d s" % [_thefts, left]
			"goblin": return "Catch goblin · %d s" % left
			"ambush":
				var alive := _marked.filter(func(mob: Horde.Mob) -> bool: return mob.hp > 0.0).size()
				return "Ambush · %d left · %d s" % [alive, left]
	return ""


func effects(elapsed: float) -> String:
	if elapsed < hot_until:
		return "No healing · %d s" % ceili(hot_until - elapsed)
	if elapsed < triple_until:
		return "Tickets ×3 · %d s" % ceili(triple_until - elapsed)
	return ""


func pause_details(elapsed: float) -> String:
	var lines := PackedStringArray()
	for curse in deals:
		var title: String = BARGAINS[curse][0]
		match curse:
			"power": lines.append(title + " · Double damage, enemies move 25% faster")
			"heart": lines.append(title + " · Extra evolution, 25% less maximum HP")
			"gold":
				if elapsed < triple_until:
					lines.append(title + " · " + effects(elapsed))
			"heat":
				if elapsed < hot_until:
					lines.append(title + " · " + effects(elapsed))
	if watch:
		lines.append("Pocket watch · 35% shorter dash cooldown")
	if active:
		lines.append(objective(elapsed))
	return "\n".join(lines)


func summary() -> String:
	var lines := PackedStringArray()
	for curse: String in deals:
		lines.append(BARGAINS[curse][0])
	if watch:
		lines.append("Pocket watch")
	if not completed.is_empty():
		lines.append("Events completed · %d" % completed.size())
	return "   ·   ".join(lines)
