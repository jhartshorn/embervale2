extends SceneTree
## Run through tools/run.py arcade-field-events-test. The live run and HUD own
## choices. For timed challenges, place the player and enemies at the boundary
## under test, then advance the same field clock used by normal play.

const Arcade = preload("res://src/arcade/run.gd")
const Events = preload("res://src/arcade/field_events.gd")
const Horde = preload("res://src/arcade/horde.gd")
const Router = preload("res://src/input/router.gd")
const DT := 1.0 / 60.0
const SEED := 351

var game: Arcade
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var folder := OS.get_cache_dir().path_join("survival-events-" + Crypto.new().generate_random_bytes(8).hex_encode())
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_error("Cannot isolate Survival event saves.")
		quit(1)
		return
	game = Arcade.new()
	game.configure(Router.new(), {"volume": 0.0, "bob": 0.0}, folder.path_join("events.json"))
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	_check_schedule()
	_check_choice_order()
	_check_goals()
	await process_frame
	_check_merchant()
	_check_power()
	_check_heart()
	await process_frame
	_check_heat()
	_check_gold()
	_check_capacity()
	await process_frame
	_check_goblin()
	_check_migration()
	_check_ambush()
	_check_feast()
	game.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	for failure in failures:
		push_error(failure)
	print("Survival field events: %d checks, %d failures." % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func _reset() -> void:
	game.start_run(SEED)
	game.horde.next_spawn = INF
	game.horde.next_champion = INF


func _inspect(kind: String, bargain := "") -> void:
	game.events.kind = kind
	game.events.bargain = bargain
	game.events.point = game.player
	game.events.ends = game.elapsed + 20.0
	game.events.advance(game, DT)
	game._open_reward_menu()
	_expect(game.state == "event" and game.events.pending, "Inspect %s %s before committing" % [kind, bargain])


func _answer(accept: bool) -> void:
	game.hud.action_requested.emit("event_accept" if accept else "event_decline", null)


func _check_schedule() -> void:
	_reset()
	var before := game.horde.rng.state
	var curses := {}
	for seed_value in 8:
		var normal := Events.new(seed_value, 0)
		var skipped := Events.new(seed_value, 0)
		var first := ""
		var events := {}
		for at in [32, 74, 202, 252, 374, 502, 674]:
			game.elapsed = at
			normal.advance(game, DT)
			_expect(normal.marker(game.player, at) and is_equal_approx(normal.point.distance_to(game.player), 14.0)
				and normal.point.distance_to(game.exploration.nearest(normal.point).point) > 6.0,
				"Seed %d at %d guides to a reachable invitation clear of shrines" % [seed_value, at])
			if at == 32 or at == 252:
				_expect(normal.kind == "chest" and normal.bargain in Events.BARGAINS and normal.bargain != first,
					"Seed %d offers two distinct bargains" % seed_value)
				first = normal.bargain
				curses[first] = true
			else:
				events[normal.kind] = true
			if at > 32:
				skipped.advance(game, DT)
				_expect(normal.kind == skipped.kind and normal.bargain == skipped.bargain
					and normal.point == skipped.point, "Skipping an earlier invitation preserves the seeded route")
			game.elapsed = normal.ends
			normal.advance(game, DT)
			if at > 32:
				skipped.advance(game, DT)
			_expect(normal.kind.is_empty() and normal.completed.is_empty(), "Ignoring a site expires without reward")
		_expect(events.size() == Events.EVENTS.size() and not events.has("chest"),
			"The first five activities cycle once without extra overtime chests")
	_expect(curses.size() == Events.BARGAINS.size() and game.horde.rng.state == before,
		"All four curses occur without consuming the combat RNG")


func _check_choice_order() -> void:
	_reset()
	game.elapsed = 32.0 - DT
	game.step(DT, Vector2.ZERO)
	game._announce("+1 ticket")
	game._update_hud()
	_expect(game.banner_time > 0.0 and game.hud._notice.text.contains("Cursed chest"),
		"An invitation stays readable over a wave title and ordinary loot")
	var site := game.events.point
	var bargain := game.events.bargain
	_expect(game.events.kind == "chest" and game.event_visual.visible and game.state == "run",
		"The first chest appears in the field without interrupting play")
	game.player = site
	game.health = 40
	game.cache_drafts = 1
	game.rewards.add_choice()
	game.step(DT, Vector2.ZERO)
	_expect(game.events.pending and game.state == "upgrade", "An earned draft precedes a simultaneous invitation")
	_answer(true)
	_expect(game.events.deals.is_empty(), "An event action outside the inspection screen cannot accept a curse")
	game._choose_upgrade("lantern")
	_expect(game.state == "cache", "The champion cache follows the draft before the invitation")
	game.hud.action_requested.emit("cache_meal", null)
	_expect(game.state == "event" and game.events.offer(game).name == Events.BARGAINS[bargain][0],
		"The original offer survives the other menus")
	var now := game.elapsed
	game._physics_process(DT)
	_expect(game.elapsed == now, "Reading the risk pauses the run clock")
	_answer(false)
	_answer(true)
	game.step(DT, Vector2.ZERO)
	_expect(game.state == "run" and game.events.deals.is_empty() and game.events.kind.is_empty()
		and not game.event_visual.visible, "Decline removes the site, ignores stale acceptance and resumes once")
	_reset()
	game.elapsed = 32.0
	game.step(DT, Vector2.ZERO)
	_expect(game.events.point == site and game.events.bargain == bargain, "A fresh retry offers the same chest")


func _check_goals() -> void:
	_reset()
	game.elapsed = 60.0 - DT
	game.horde.spawn(&"goose", Vector2.RIGHT * 8, 1, true).hp = 0
	game.step(DT, Vector2.ZERO)
	game._update_hud()
	_expect(game.hud._notice.text.contains("Goal met") and game.hud._notice.text.contains("Orchard"),
		"First champion announces the unlock over the new wave")
	game.elapsed += 5.0
	game.step(DT, Vector2.ZERO)
	game._update_hud()
	_expect(not game.hud._notice.text.contains("Goal met"), "A stage goal is announced only once")


func _check_merchant() -> void:
	_reset()
	game.elapsed = 45
	_inspect("merchant")
	_expect(game._available_tickets() == 1 and game.events.offer(game).accept.is_empty(),
		"The merchant only accepts tickets found in the run, excluding time rewards")
	_answer(true)
	_expect(game.state == "event" and not game.events.watch and game.ticket_drops == 0, "Cannot spend a missing ticket")
	_answer(false)
	game.ticket_drops = 2
	game.dash_cooldown = 1.0
	_inspect("merchant")
	_answer(true)
	_answer(true)
	_expect(game.state == "run" and game.ticket_drops == 1 and game.events.watch
		and is_equal_approx(game.dash_cooldown, 0.65), "A single purchase speeds the active dash cooldown once")
	game.dash_cooldown = 0
	game._dash(Vector2.RIGHT)
	_expect(is_equal_approx(game.dash_cooldown, Arcade.DASH_RECHARGE * 0.65), "Future dashes keep the watch benefit")
	var before := game.rewards.rerolls_left
	_inspect("merchant")
	_expect(game.events.offer(game).name == "Lucky dice", "An overtime merchant sells dice after the watch")
	_answer(true)
	_expect(game.rewards.rerolls_left == before + 2 and game.ticket_drops == 0,
		"Lucky dice cost exactly one ticket and give two rerolls")


func _check_power() -> void:
	_reset()
	var target := game.horde.spawn(&"pot", Vector2(4, 0), 12)
	target.born = 1.0
	var damage: float = game.rewards.weapon("lantern").damage
	_inspect("chest", "power")
	_answer(true)
	_answer(true)
	_expect(game.events.deals == ["power"] and game.rewards.weapon("lantern").damage == damage * 2.0,
		"Reckless Gravy doubles damage only once")
	var origin := target.point
	game.horde.advance(DT, game.elapsed, game.player)
	var fresh := game.horde.spawn(&"goose", Vector2(10, 0), 1)
	_expect(is_equal_approx(target.speed_factor, 1.25) and is_equal_approx(fresh.speed_factor, 1.25)
		and is_equal_approx(origin.distance_to(target.point), target.speed * 1.25 * DT),
		"The same speed penalty applies to existing and new foes")
	var hp := target.hp
	game._tick_gosling(DT)
	_expect(is_equal_approx(hp - target.hp, game.exploration.companion.damage * 2.0),
		"The active companion receives the promised damage multiplier")


func _check_heart() -> void:
	_reset()
	game.rewards.ranks.lantern = 4
	game.rewards.add_choice()
	game.rewards.choose("lantern")
	game.rewards.choose("focused_bolt")
	game.rewards.ranks.bell = 5
	game.rewards.ranks.cheese = 5
	_inspect("chest", "heart")
	_expect(game.events.offer(game).gain.contains("Bell of Bad Decisions"),
		"Borrowed Heart names the first eligible spell before taking any HP")
	_answer(true)
	_expect(game.health == 75 and game.rewards.max_health() == 75 and game.state == "upgrade"
		and game.rewards.choices()[0].evolves == "bell", "Borrowed Heart caps HP and opens a second eligible evolution")
	game._choose_upgrade("focused_bolt")
	_expect(game.state == "run" and game.rewards.evolved == {"lantern": "focused_bolt", "bell": "focused_bolt"},
		"Both evolved spells stay active")
	var strip := game.hud._spell_strip
	_expect(strip.get_child(0).get_child(0).item == "lantern" and strip.get_child(2).get_child(0).item == "bell"
		and strip.get_child(2).get_child(0).branch == "focused_bolt",
		"Two spells on the same evolution branch keep their own icons")
	_expect(game.events.pause_details(game.elapsed).contains("25% less maximum HP"), "Pause explains the lasting cost")
	_reset()
	game.health = 22
	_inspect("chest", "heart")
	_answer(true)
	_expect(game.health == 22 and game.rewards.max_health() == 75 and game.state == "run",
		"Accepting below the reduced cap preserves current HP")


func _check_heat() -> void:
	_reset()
	game.health = 33
	_inspect("chest", "heat")
	_answer(true)
	game.cooldowns.lantern = 1.0
	game._tick_weapons(0.20)
	_expect(not game._can_heal() and game._rapid_fire() == 30.0 and is_equal_approx(game.cooldowns.lantern, 0.65),
		"Heat grants actual rapid casting for the same thirty seconds that it blocks healing")
	var meal := Arcade.Pickup.new(&"feast", game.player, 1)
	game._add_drop(meal)
	game._tick_drops(DT)
	_expect(meal in game.drops and game.health == 33, "A picnic remains on the field during the lock")
	game.exploration.companion = Arcade.Exploration.COMPANIONS[2]
	var enemy := game.horde.spawn(&"pot", Vector2(2, 0), 4)
	enemy.born = 1.0
	game._tick_gosling(DT)
	_expect(game.health == 33 and enemy.hp < enemy.max_hp, "Fen gosling damage continues without its heal")
	game.exploration.sites.append({"kind": "well", "cell": Vector2i.ZERO, "point": game.player,
		"color": Arcade.Exploration.COLORS.well})
	game._explore()
	_expect(game.health == 33 and game.exploration.count == 1, "Well still counts for egg progress without healing")
	# Restrict the picker to its two uncapped perks.
	game.rewards.ranks.merge({"lantern": 5, "cheese": 5, "bell": 5, "turnip": 5,
		"boots": 5, "magnet": 5, "dash_spark": 2}, true)
	game.cache_drafts = 1
	game._open_reward_menu()
	_expect(game.state == "upgrade" and game.cache_drafts == 0, "A locked cache grants a draft in place of a meal")
	for button in game.hud._buttons:
		if button.get_meta("upgrade_id", "") == "seconds":
			_expect(button.accessibility_description.contains("Healing blocked") and button.accessibility_description.contains("knockback"),
				"A blocked heal preserves the Bell pairing preview")
	game._choose_upgrade("seconds")
	_expect(game.health == 33 and game.rewards.max_health() == 112, "Second Breakfast adds to the cap without healing")
	game.elapsed = game.events.hot_until - DT
	_expect(not game._can_heal(), "No healing on the final cursed tick")
	game.elapsed = game.events.hot_until
	game._tick_drops(DT)
	_expect(game._can_heal() and game.health == 60 and meal not in game.drops and game._rapid_fire() == 0.0,
		"The preserved picnic heals once when the lock expires")


func _check_gold() -> void:
	_reset()
	game.elapsed = 32
	game.kills = 9
	_inspect("chest", "gold")
	_answer(true)
	_expect(game.horde.mobs.size() == 3 and game.horde.mobs.all(func(mob: Horde.Mob) -> bool:
		return mob.champion and mob.point.distance_to(game.player) >= 13.0), "Triple or Trouble summons three champions")
	game.kills = 10
	game.events.account(game)
	_expect(game._available_tickets() == 3, "A first ten-KO guarantee is tripled exactly once")
	game.elapsed = 40
	game.events.account(game)
	_expect(game._available_tickets() == 3, "The 40-second threshold cannot pay twice for the early guarantee")

	_reset()
	game.elapsed = 252
	game.kills = 64
	game.ticket_drops = 2
	var start := game._available_tickets()
	_inspect("chest", "gold")
	_answer(true)
	var deadline := game.events.triple_until
	_expect(deadline == 312.0 and game._available_tickets() == start, "Pre-existing earnings stay outside the multiplier")
	# A merchant payment changes the baseline before the next simulation tick.
	_inspect("merchant")
	_answer(true)
	game._collect(Arcade.Pickup.new(&"ticket", game.player, 1))
	game.events.account(game)
	_expect(game._available_tickets() == start - 1 + 3, "Spending and finding a ticket do not cancel the new bonus")
	game.kills += 1
	game.champions += 1
	game.events.account(game)
	var expected := start - 1 + 3 * (1 + 1 + 2)
	_expect(game._available_tickets() == expected, "One KO bracket and one champion each earn triple")
	game.events.account(game)
	_expect(game._available_tickets() == expected, "Repeated accounting never multiplies the bonus itself")
	game.elapsed = 300
	game.events.account(game)
	expected += 3 * (1 + 5)
	_expect(game._available_tickets() == expected, "Time and the five-minute milestone are both tripled")
	game.elapsed = deadline - DT
	game._collect(Arcade.Pickup.new(&"ticket", game.player, 2))
	game.events.account(game)
	expected += 6
	game.elapsed = deadline
	game._collect(Arcade.Pickup.new(&"ticket", game.player, 1))
	game.events.account(game)
	expected += 1
	_expect(game._available_tickets() == expected and game.events.effects(game.elapsed).is_empty(),
		"Earnings before expiry multiply, later earnings do not")
	game._finish("You cashed out")
	game.hud.action_requested.emit("save_rewards", null)
	_expect(game.run_earned == expected and game.profile.tickets == expected and game.profile.runs == 1,
		"The same amount settles once, including event bonuses")
	game.hud.action_requested.emit("retry_seed", null)
	_expect(game.state == "run" and game.events.summary().is_empty() and game.events.effects(0).is_empty()
		and game._available_tickets() == 0 and not game.events.watch and game.horde.mobs.is_empty(),
		"Retry clears previous timers, merchant purchases and extra champions")


func _check_capacity() -> void:
	_reset()
	for _index in Horde.MAX_MOBS - 1:
		game.horde.spawn(&"skull", Vector2.LEFT * 16, 1)
	for kind in ["ambush", "chest"]:
		_inspect(kind, "gold" if kind == "chest" else "")
		_expect(game.events.offer(game).accept.is_empty(), "Cannot accept %s without space for its champions" % kind)
		_answer(true)
		_expect(game.state == "event" and game.events.deals.is_empty()
			and game.horde.mobs.size() == Horde.MAX_MOBS - 1, "A rejected %s cannot spawn or pay partially" % kind)
		_answer(false)
	_expect(game.state == "run" and not game.events.pending, "A crowded field still lets the player leave")


	for kind in ["migration", "feast"]:
		_reset()
		var champ := game.horde.spawn(&"pot", Vector2.LEFT * 33, 1, true)
		for i in Horde.MAX_MOBS - 3:
			game.horde.spawn(&"skull", Vector2.LEFT * 21, 1)
		_inspect(kind)
		_answer(true)
		var migration: bool = kind == "migration"
		for wave in (5 if migration else 3):
			game.elapsed = wave * (2.6 if migration else 3.8) + DT
			game.events.advance(game, DT)
			var pack := game.horde.mobs.filter(func(mob: Horde.Mob) -> bool:
				return mob.royal_charge or mob.destination.is_finite())
			_expect(pack.size() == (wave + 1) * (7 if migration else 3) and champ in game.horde.mobs
				and game.horde.mobs.size() == Horde.MAX_MOBS - 2, "Full horde leaves room for %s pack %d" % [kind, wave])


func _check_goblin() -> void:
	for catch_it: bool in [true, false]:
		_reset()
		game.events.kind = "goblin"
		game.events.point = Vector2(8, 0)
		game.events.ends = 20
		game.step(DT, Vector2.ZERO)
		_expect(game.state == "run" and game.events.active and game.event_visual.visible
			and game.events.objective(game.elapsed).contains("Catch"), "Approach starts a visible chase without pausing")
		var before := game.events.point
		game.step(DT, Vector2.ZERO)
		_expect(game.events.point.length() > before.length(), "The goblin flees the approaching player")
		if catch_it:
			game.player = game.events.point
			game.step(DT, Vector2.ZERO)
			_expect(game.state == "upgrade" and not game.event_visual.visible, "Catching the goblin opens its reward")
			_check_win("goblin")
		else:
			game.elapsed = game.events.ends
			game.player = game.events.point
			game.step(DT, Vector2.ZERO)
			_expect(not game.event_visual.visible and game.state == "run"
				and game.ticket_drops == 0 and game.rewards.pending == 0, "An escaped goblin disappears without a reward")


func _check_win(kind: String) -> void:
	game.events.advance(game, DT)
	_expect(game.events.completed == [kind] and game.ticket_drops == Events.REWARD and game.rewards.pending == 1
		and not game.events.active and not game.events.pending and game.events.kind.is_empty(),
		"Winning %s awards one upgrade and four tickets exactly once" % kind)


func _check_migration() -> void:
	_reset()
	_inspect("migration")
	_answer(true)
	_expect(game.events.active and not game.event_visual.visible and game.events.ends == 14.0,
		"Migration trades its invitation marker for a timed objective")
	for wave in 5:
		game.elapsed = wave * 2.6 + DT
		game.events.advance(game, DT)
		_expect(game.horde.mobs.size() == (wave + 1) * 7, "Migration releases seven geese in flock %d" % (wave + 1))
	_expect(game.horde.mobs.all(func(mob: Horde.Mob) -> bool:
		return mob.kind == &"goose" and mob.royal_charge and mob.is_winding_up() and mob.point.length() >= 9.99),
		"All five flocks provide warning and safe approach distance")
	game.elapsed = game.events.ends - DT
	game.events.advance(game, DT)
	_expect(game.rewards.pending == 0, "The last flock alone does not earn the survival reward")
	game.elapsed = game.events.ends
	game.events.advance(game, DT)
	_check_win("migration")


func _check_ambush() -> void:
	for won: bool in [true, false]:
		_reset()
		var other := game.horde.spawn(&"pot", Vector2(15, 0), 3, true)
		_inspect("ambush")
		_answer(true)
		var marked := game.events._marked.duplicate()
		_expect(marked.size() == 2 and marked[0].kind == &"goose" and marked[1].kind == &"pot"
			and game.events.ends == 19.0, "The ambush marks just its pair of champions")
		if marked.size() != 2:
			continue
		marked[0].hp = 0.0
		other.hp = 0.0
		game._collect_defeats()
		game.events.advance(game, DT)
		_expect(game.events.active and game.events.objective(game.elapsed).contains("1 left"),
			"An unrelated champion cannot substitute for the second marked target")
		if won:
			marked[1].hp = 0.0
			game._collect_defeats()
			game.events.advance(game, DT)
			_check_win("ambush")
		else:
			game.elapsed = game.events.ends
			game.events.advance(game, DT)
			_expect(game.events.kind.is_empty() and game.events._marked.is_empty() and game.ticket_drops == 0
				and game.rewards.pending == 0, "Ambush timeout clears targets without paying the event reward")


func _check_feast() -> void:
	for outcome in ["guard", "theft", "abandon"]:
		_reset()
		_inspect("feast")
		_answer(true)
		game.events.advance(game, DT)
		var wave := game.events._marked.duplicate()
		_expect(wave.size() == 3 and game.event_visual.visible and wave.all(func(thief: Horde.Mob) -> bool:
			return thief.kind == &"skull" and thief.summoned and thief.destination == game.events.point),
			"Thieves seek the visible feast table")
		if wave.size() != 3:
			continue
		if outcome == "guard":
			for index in 2:
				game.elapsed = 3.8 * (index + 1) + DT
				game.events.advance(game, DT)
			_expect(game.events._marked.size() == 9, "The feast has three waves of thieves")
			for mob in game.events._marked:
				mob.hp = 0.0
			game.elapsed = game.events.ends
			game.events.advance(game, DT)
			_check_win("feast")
		elif outcome == "theft":
			wave[0].point = game.events.point
			game.events.advance(game, DT)
			game.events.advance(game, DT)
			_expect(game.events.objective(game.elapsed).contains("1/3"), "One thief only steals one plate")
			wave[1].point = game.events.point
			wave[2].point = game.events.point
			game.events.advance(game, DT)
		else:
			game.player = game.events.point + Vector2.RIGHT * 17.0
			game.drops.append(Arcade.Pickup.new(&"cache", game.player + Vector2.RIGHT * 16, 1))
			game._update_hud()
			_expect(game.wayfinder._caption.begins_with("Feast") and game.wayfinder._heading.x < 0.0,
				"Feast leads back to the table even with a fresh cache in the other direction")
			game.player = game.events.point + Vector2.RIGHT * 20.1
			game.events.advance(game, DT)
		_expect(wave.all(func(thief: Horde.Mob) -> bool: return not thief.destination.is_finite())
			and game.events._marked.is_empty() and game.events.kind.is_empty(), "Feast %s clears all destinations" % outcome)
		if outcome != "guard":
			game.banner = "The next wave"
			game.banner_time = 2.0
			game._update_hud()
			_expect(game.hud._notice.text.begins_with("Feast"), "Feast failure stays readable during a wave")
			_expect(game.ticket_drops == 0 and game.rewards.pending == 0, "Feast %s fails without a prize" % outcome)
