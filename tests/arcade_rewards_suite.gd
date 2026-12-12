extends SceneTree

const Rewards = preload("res://src/arcade/rewards.gd")
const Arcade = preload("res://src/arcade/run.gd")
const Router = preload("res://src/input/router.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_rerolls()
	_check_reroll_limits()
	_check_spell_limit()
	_check_banish()
	_check_dash_spark()
	_check_pairing_stats()
	_check_pairing_preview()
	_check_bargains()
	await _check_live_rewards()
	for failure: String in failures:
		push_error(failure)
	print("Arcade rewards: %d checks, %d failures." % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _check_rerolls() -> void:
	for seed_value in 24:
		var rewards := Rewards.new(seed_value)
		var replay := Rewards.new(seed_value)
		rewards.add_xp(24)
		replay.add_xp(24)
		var starting_ranks := rewards.ranks.duplicate()
		var pending := rewards.pending
		var xp := rewards.xp
		var last := rewards.choices()
		_expect(pending > 2 and last == replay.choices(), "seed %d starts with matching bundled offers" % seed_value)
		for charge in Rewards.REROLLS_PER_RUN:
			_expect(rewards.can_reroll() and rewards.reroll() and replay.reroll()
				and rewards.rerolls_left == Rewards.REROLLS_PER_RUN - charge - 1,
				"seed %d spends exactly one reroll charge" % seed_value)
			var redrawn := rewards.choices()
			_expect(redrawn == replay.choices() and redrawn.size() == 3 and _has_new_offer(last, redrawn),
				"seed %d redraws at least one choice in a deterministic set" % seed_value)
			_expect(rewards.pending == pending and rewards.xp == xp and rewards.ranks == starting_ranks,
				"seed %d redraws without spending a draft, XP, or rank" % seed_value)
			_expect(redrawn.any(func(offer: Dictionary) -> bool:
				return offer.id in Rewards.ENDLESS_PASSIVES and offer.gain == pending),
				"seed %d keeps a choice that spends the whole batch" % seed_value)
			last = redrawn
		_expect(not rewards.can_reroll() and not rewards.reroll() and rewards.choices() == last,
			"seed %d cannot redraw after spending both charges" % seed_value)
		var selection: Dictionary = last.front()
		_expect(rewards.choose(selection.id) and rewards.ranks[selection.id] == selection.rank,
			"seed %d can still take one of the redrawn choices" % seed_value)


func _has_new_offer(before: Array[Dictionary], after: Array[Dictionary]) -> bool:
	for offer: Dictionary in after:
		if not before.any(func(previous: Dictionary) -> bool: return previous.id == offer.id):
			return true
	return false


func _check_reroll_limits() -> void:
	var capped := Rewards.new(42, ["thunder"])
	for id: String in Rewards.WEAPONS + Rewards.PASSIVES:
		capped.ranks[id] = 5
	_expect(not capped.can_reroll() and not capped.reroll(), "no draft means no reroll")
	capped.add_choice()
	var capped_choices := capped.choices()
	_expect(capped_choices.size() == 2 and not capped.can_reroll() and not capped.reroll()
		and capped.rerolls_left == Rewards.REROLLS_PER_RUN and capped.choices() == capped_choices,
		"fully ranked capped rewards leave two endless choices and preserve the reroll charges")

	var evolution := Rewards.new(42)
	evolution.ranks.lantern = Rewards.MAX_WEAPON_RANK - 1
	evolution.add_choice()
	_expect(evolution.choose("lantern"), "the starter can reach top rank from an ordinary draft")
	var forks := evolution.choices()
	_expect(forks.size() == 2 and forks[0].has("evolves") and not evolution.can_reroll()
		and not evolution.reroll() and evolution.rerolls_left == Rewards.REROLLS_PER_RUN and evolution.choices() == forks,
		"the evolution decision does not offer a reroll")
	_expect(not evolution.can_banish("wide_sweep") and not evolution.banish("focused_bolt"),
		"neither of the active evolution choices can be banished")
	_expect(evolution.choose("focused_bolt") and evolution.pending == 0,
		"the evolution consumes its own choice")


func _check_spell_limit() -> void:
	var specialist := Rewards.new(42, Rewards.WEAPONS, "thunder", 3)
	_expect(specialist.spell_limit == 3 and specialist.spell_count() == 1
		and specialist.ranks == {"thunder": 1}, "the specialist's equipped starter occupies the first slot")
	for expected_count in [2, 3]:
		specialist.add_choice()
		var acquisition: Dictionary = specialist.choices()[0]
		_expect(acquisition.id in Rewards.WEAPONS and not specialist.ranks.has(acquisition.id)
			and specialist.choose(acquisition.id) and specialist.spell_count() == expected_count,
			"the specialist can fill slot %d from the normal draft" % expected_count)
	specialist.add_choice()
	_expect(specialist.can_reroll() and specialist.reroll(), "a full specialist build keeps seeded rerolls")
	var choices := specialist.choices()
	_expect(choices.any(func(offer: Dictionary) -> bool: return offer.id in Rewards.PASSIVES)
		and choices.any(func(offer: Dictionary) -> bool: return offer.id in Rewards.WEAPONS)
		and choices.all(func(offer: Dictionary) -> bool: return offer.id in Rewards.PASSIVES or specialist.ranks.has(offer.id)),
		"a full specialist build can improve its spells and perks")
	for id: String in Rewards.WEAPONS:
		if not specialist.ranks.has(id):
			_expect(not specialist.choose(id) and not specialist.can_banish(id),
				"%s remains outside the full specialist build" % id)
	specialist.choose(choices[0].id)
	for id: String in specialist.ranks:
		if id in Rewards.WEAPONS:
			specialist.ranks[id] = Rewards.MAX_WEAPON_RANK
	specialist.ranks.thunder = Rewards.MAX_WEAPON_RANK - 1
	specialist.add_xp(24)
	_expect(specialist.choose("thunder") and specialist.choices()[0].has("evolves")
		and specialist.choose("wide_sweep") and specialist.spell_count() == 3,
		"an owned spell can evolve from a late batch without creating a fourth slot")


func _check_banish() -> void:
	var model := Rewards.new(42, Rewards.WEAPONS)
	var replay := Rewards.new(42, Rewards.WEAPONS)
	for fixture: Rewards in [model, replay]:
		fixture.add_xp(24)
	var before := model.choices()
	var target: String = before[0].id
	var hidden: String = Rewards.WEAPONS.filter(func(id: String) -> bool:
		return id != target and not model.ranks.has(id))[0]
	var pending := model.pending
	var ranks := model.ranks.duplicate()
	_expect(not model.banish("lantern") and not model.banish("seconds") and not model.banish("gravy")
		and not model.banish(hidden) and not model.banish("not_in_catalog"),
		"owned ranks, endless perks, hidden spells and unknown items cannot be banished")
	_expect(model.can_banish(target) and model.banish(target) and replay.banish(target)
		and model.banished == target and model.pending == pending and model.ranks == ranks
		and model.rerolls_left == Rewards.REROLLS_PER_RUN and _has_new_offer(before, model.choices()),
		"one visible unowned option can be banished without spending ranks or rerolls")
	_expect(model.choices() == replay.choices() and model.reroll() and replay.reroll()
		and model.choices() == replay.choices() and not model.choose(target),
		"banish order and reroll stay deterministic and exclude the banished spell")
	_expect(not model.banish(model.choices()[0].id) and model.banished == target,
		"a second banish leaves the first choice in place")
	for draft in 14:
		var offer: Dictionary = model.choices()[0]
		model.choose(offer.id)
		model.add_choice()
	_expect(not model.ranks.has(target) and not model.can_banish(target)
		and model.choices().all(func(offer: Dictionary) -> bool: return offer.id != target),
		"the banished spell stays outside later drafts")

	var perk := Rewards.new(42, [], "lantern", 1)
	perk.ranks.merge({"boots": 5, "magnet": 5, "lantern": 5}, true)
	perk.add_choice()
	_expect(perk.can_banish(Rewards.DASH_SPARK) and perk.banish(Rewards.DASH_SPARK)
		and perk.choices().size() == 2 and perk.pending == 1 and not perk.can_reroll(),
		"banishing the last eligible perk leaves both endless perks and one usable draft")


func _check_dash_spark() -> void:
	var model := Rewards.new(42, [], "lantern", 1)
	model.ranks.merge({"boots": 5, "magnet": 5, "lantern": 5}, true)
	_expect(Rewards.display_name(Rewards.DASH_SPARK) == "Dash Spark" and model.dash_spark().is_empty(),
		"Dash Spark stays inactive until drafted")
	model.add_choice()
	for offer: Dictionary in model.choices():
		if offer.id == Rewards.DASH_SPARK:
			_expect(offer.description.contains("28 damage") and offer.description.contains("2.8 m"),
				"the first Dash Spark card shows its real damage and radius")
	_expect(model.choose(Rewards.DASH_SPARK) and model.dash_spark() == {"damage": 28.0, "radius": 2.8},
		"the first Dash Spark rank enables the short landing burst")
	model.add_xp(24)
	for offer: Dictionary in model.choices():
		if offer.id == Rewards.DASH_SPARK:
			_expect(offer.rank == 2 and offer.gain == 1 and offer.description.contains("44 damage")
				and offer.description.contains("3.6 m"), "a batch previews only the remaining Dash Spark rank")
	_expect(model.choose(Rewards.DASH_SPARK) and model.dash_spark() == {"damage": 44.0, "radius": 3.6}
		and model.pending == 2 and model.choices().size() == 2 and not model.choose(Rewards.DASH_SPARK),
		"the second rank caps Dash Spark and preserves unused drafts")


func _check_pairing_stats() -> void:
	var rewards := Rewards.new(42, ["thunder"])
	for id: String in Rewards.WEAPONS:
		rewards.ranks[id] = 1
	for perk: String in Rewards.PASSIVES:
		rewards.ranks[perk] = 2
	var early := rewards.weapon("lantern")
	_expect(is_equal_approx(early.range, 12.0), "the perk alone does not activate a rank-one spell pairing")
	for id: String in Rewards.WEAPONS:
		rewards.ranks[id] = 2
	_expect(is_equal_approx(rewards.weapon("lantern").range, 14.8), "Magnet adds bolt reach")
	_expect(is_equal_approx(rewards.weapon("cheese").cooldown, 0.398 * 0.88), "Boots shorten Brie cooldown")
	_expect(is_equal_approx(rewards.weapon("bell").push_multiplier, 1.25), "Second Breakfast increases Bell knockback")
	_expect(is_equal_approx(rewards.weapon("turnip").radius, 4.5), "Gravy expands Turnip blast radius")
	_expect(is_equal_approx(rewards.weapon("thunder").champion_damage_multiplier, 1.15), "Magnet improves Thunder damage to champions")

	rewards.evolved_spell = "turnip"
	rewards.evolution = "focused_bolt"
	rewards.ranks.turnip = Rewards.MAX_WEAPON_RANK
	_expect(is_equal_approx(rewards.weapon("turnip").radius, 7.15),
		"the Turnip pairing improves Poison Patch radius")
	rewards.evolution = "wide_sweep"
	_expect(is_equal_approx(rewards.weapon("turnip").radius, 6.15),
		"the Turnip pairing improves Cluster Crop radius")
	rewards.ranks.gravy = 1
	_expect(is_equal_approx(rewards.weapon("turnip").radius, 5.4),
		"an under-ranked perk does not apply the pairing")


func _check_pairing_preview() -> void:
	var model := Rewards.new(42)
	model.ranks.magnet = 2
	model.add_choice()
	var choices := model.choices()
	for offer: Dictionary in choices:
		if offer.id == "lantern":
			_expect(offer.description.contains("Pairing with Goblin Magnet") and offer.description.contains("+2 m reach"),
				"the spell rank preview exposes its activating perk and bonus")
	_expect(model.choose("lantern") and model.pairing_note("lantern").contains("+2 m reach"),
		"the live build exposes the active pairing")
	_expect(model.pairing_note("cheese").contains("both rank 2") and model.pairing_note("magnet").is_empty(),
		"known spells explain their pairing requirement")

	var perk_seen := false
	for seed_value in 24:
		var perk_preview := Rewards.new(seed_value)
		perk_preview.ranks.lantern = 2
		perk_preview.ranks.magnet = 1
		perk_preview.add_choice()
		for offer: Dictionary in perk_preview.choices():
			if offer.id == "magnet":
				perk_seen = true
				_expect(offer.description.contains("Pairing with Disrespectful Lantern")
					and offer.description.contains("+2 m reach"), "the perk rank also previews the newly active spell bonus")
	_expect(perk_seen, "the preview sample exercises the perk route")


func _check_bargains() -> void:
	var draft := Rewards.new(47)
	draft.ranks.lantern = 4
	draft.add_choice()
	_expect(draft.choose("lantern") and draft.choose("wide_sweep"), "first fork accepted normally")
	draft.ranks.bell = 5
	draft.grant_extra_evolution()
	draft.grant_extra_evolution()
	_expect(draft.pending == 1 and draft.choices()[0].evolves == "bell"
		and draft.weapon("lantern").pattern == "chain" and draft.weapon("bell").pattern == "pulse",
		"late second fork keeps first spell active and waits to apply the new power")
	_expect(draft.choose("focused_bolt") and draft.pending == 0
		and draft.weapon("lantern").pattern == "chain" and draft.weapon("bell").pattern == "stun"
		and draft.evolved == {"lantern": "wide_sweep", "bell": "focused_bolt"},
		"both evolutions remain active and appear on the spell strip")
	draft.ranks.thunder = 5
	draft.grant_extra_evolution()
	_expect(draft.pending == 0 and draft.evolved.size() == 2, "a second bargain cannot add a third slot")
	var early := Rewards.new(47)
	early.grant_extra_evolution()
	for id in ["lantern", "turnip"]:
		early.ranks[id] = 4
		early.add_choice()
		_expect(early.choose(id) and early.choose("focused_bolt"), "%s gets its promised fork" % id)
	early.vitality_factor = 0.75
	early.bargain_power = 1.4
	early.ranks.seconds = 2
	early.ranks.gravy = 1
	_expect(early.max_health() == 93 and is_equal_approx(early.damage_multiplier(), 1.12 * 1.4),
		"bargains multiply the final health and damage including later ranks")


func _check_evolved_combat(game: Arcade) -> void:
	var seen := {}
	for spell: String in Rewards.WEAPONS:
		for branch: String in Rewards.EVOLUTIONS:
			var combat := game.evolutions
			var model := Rewards.new(41)
			model.evolved_spell = spell
			model.ranks[spell] = 5
			model.add_choice()
			var options := model.choices()
			var title := Rewards.evolution_name(spell, branch)
			_expect(options.size() == 2 and options.any(func(card: Dictionary) -> bool:
				return card.name == title and card.description.contains("damage per hit"))
				and not seen.has(title) and model.choose(branch) and model.build_name(spell).contains(title),
				"%s has a unique preview and a matching build entry" % title)
			seen[title] = true
			var stats := model.weapon(spell)
			game.horde.mobs.clear()
			game.spell_damage.clear()
			game.spell_kills.clear()
			var near := game.horde.spawn(&"pot", Vector2(2, 0), 40)
			var line := game.horde.spawn(&"pot", Vector2(7, 0), 40)
			var side := game.horde.spawn(&"pot", Vector2(0, 6), 40)
			var elite := game.horde.spawn(&"pot", Vector2(13 if stats.pattern != "stun" else 5, 0), 40, true)
			_expect(not game._fire(spell, stats, Vector2.ZERO),
				"%s ignores an unformed pack" % title)
			for mob in game.horde.mobs:
				mob.born = 1.0
			_expect(game._fire(spell, stats, Vector2.ZERO),
				"%s fires at an eligible pack" % title)
			var first_loss := near.max_hp - near.hp
			var initial_line_loss := line.max_hp - line.hp
			var player := Vector2.DOWN * 15.0 if stats.pattern == "echo" else Vector2.ZERO
			for frame in 110:
				combat.advance(1.0 / 60.0, player, game.horde, game.stage, game._hit)
				game.stage.spells.sync(1.0 / 60.0, frame % 2 == 0, player, frame / 60.0,
					stats if stats.pattern == "orbit" else {})
			var near_loss := near.max_hp - near.hp
			var line_loss := line.max_hp - line.hp
			var side_loss := side.max_hp - side.hp
			var elite_loss := elite.max_hp - elite.hp
			_expect(combat._active.is_empty() and is_equal_approx(game.spell_damage.get(spell, 0.0),
				near_loss + line_loss + side_loss + elite_loss), "%s expires and credits each hit once" % title)
			match stats.pattern:
				"chain":
					_expect(near_loss > 0 and line_loss > 0 and elite_loss > 0 and side_loss == 0,
						"light jumps from one enemy to the next without revisiting or skipping a gap")
				"beam":
					_expect(is_equal_approx(line_loss, stats.damage * 4) and elite_loss > 0 and side_loss == 0,
						"the ray burns every enemy along its bearing")
				"orbit":
					_expect(is_equal_approx(side_loss, near_loss * 1.5) and line_loss == 0 and stats.targets == 3,
						"three wheels hit harder in the outer sweep")
				"roll":
					_expect(first_loss == 0 and is_equal_approx(near_loss, stats.damage * 2)
						and side_loss == 0 and not game.stage.spells.wheel.is_finite(),
						"the rolling wheel strikes once outbound and once when returning")
				"echo":
					_expect(is_equal_approx(near_loss, first_loss * 2), "the echo stays at the original cast position")
				"stun":
					_expect(near.stun > 0.0 and line.stun > 0.0 and elite_loss > 0 and elite.stun == 0.0,
						"the stunning toll interrupts nearby regular mobs")
				"cluster":
					_expect(initial_line_loss > 0 and line_loss > initial_line_loss and near_loss == first_loss,
						"the cluster bursts again at the edge")
				"poison":
					_expect(is_equal_approx(near_loss, stats.damage * 5), "the poison pool ticks five times")
				"storm":
					_expect(is_equal_approx(elite_loss, stats.damage) and is_equal_approx(near_loss, stats.damage * 3),
						"the last travelling storm strike reaches a distant foe")
				"verdict":
					_expect(near_loss == 0 and is_equal_approx(elite_loss, stats.damage * stats.verdict),
						"the verdict singles out a distant champion before nearby targets")


func _check_live_rewards() -> void:
	var scratch := OS.get_cache_dir().path_join("arcade-rewards-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode())
	var game := Arcade.new()
	game.configure(Router.new(), {"volume": 0.0, "bob": 0.0}, scratch)
	root.add_child(game)
	game.set_physics_process(false)
	game.start_run(42)
	game.rewards.ranks.merge({"bell": 2, "seconds": 2, "thunder": 2, "magnet": 2})
	var pot := game.horde.spawn(&"pot", Vector2(4, 0), 4)
	var champion := game.horde.spawn(&"pot", Vector2(-4, 0), 4, true)
	pot.born = 1.0
	champion.born = 1.0
	_expect(game._fire("bell", game.rewards.weapon("bell"))
		and is_equal_approx(pot.knockback.length(), 8.6 * 1.25)
		and is_equal_approx(champion.knockback.length(), 8.6 * 1.25 * 0.35),
		"live Bell applies paired knockback and retains champion resistance")
	var pot_health := pot.hp
	var champion_health := champion.hp
	var thunder := game.rewards.weapon("thunder")
	_expect(game._fire("thunder", thunder) and is_equal_approx(pot_health - pot.hp, thunder.damage)
		and is_equal_approx(champion_health - champion.hp, thunder.damage * 1.15),
		"live Thunder applies paired damage only to champions")

	game.rewards.add_choice()
	game._show_upgrades()
	for frame in 3:
		await process_frame
	var before := game.rewards.choices()
	var elapsed := game.elapsed
	var reroll := game.hud._reroll_button
	if is_instance_valid(reroll):
		reroll.grab_focus()
		_tap_key(KEY_ENTER)
	for frame in 3:
		await process_frame
	var after := game.rewards.choices()
	_expect(game.state == "upgrade" and game.elapsed == elapsed and game.rewards.pending == 1
		and game.rewards.rerolls_left == 1 and _has_new_offer(before, after),
		"keyboard confirmation redraws a live draft while gameplay remains paused")

	reroll = game.hud._reroll_button
	if is_instance_valid(reroll):
		var point := reroll.get_global_rect().get_center()
		_touch(point)
		_expect(game.rewards.rerolls_left == 1 and root.gui_get_focus_owner() == reroll,
			"the first touch focuses the reroll button without spending it")
		_touch(point)
	_expect(game.state == "upgrade" and game.rewards.pending == 1 and game.rewards.rerolls_left == 0
		and _has_new_offer(after, game.rewards.choices()) and not is_instance_valid(game.hud._reroll_button),
		"the second touch redraws once and the exhausted button disappears")
	await _check_live_banish(game)
	_check_evolved_combat(game)
	game.queue_free()
	await process_frame


func _check_live_banish(game: Arcade) -> void:
	for use_touch: bool in [false, true]:
		game.start_run(42)
		game.rewards.add_choice()
		game._show_upgrades()
		var before := game.rewards.choices()
		var elapsed := game.elapsed
		var target: String = before[0].id
		for frame in 3:
			await process_frame
		var menu := game.hud._overlay.find_child("ArcadeBanishMenu", true, false) as Button
		_expect(is_instance_valid(menu), "the ordinary draft exposes its available banish")
		if not is_instance_valid(menu):
			continue
		if use_touch:
			var point := menu.get_global_rect().get_center()
			_touch(point)
			_touch(point)
		else:
			menu.grab_focus()
			_tap_key(KEY_ENTER)
			_tap_key(KEY_ESCAPE)
			_expect(game.rewards.banished.is_empty() and game.rewards.choices() == before,
				"Escape from the banish picker preserves the original choices")
			menu = game.hud._overlay.find_child("ArcadeBanishMenu", true, false) as Button
			if not is_instance_valid(menu):
				continue
			menu.grab_focus()
			_tap_key(KEY_ENTER)
		for frame in 3:
			await process_frame
		var row: Button
		var only_eligible := true
		for button: Button in game.hud._buttons:
			var id := str(button.get_meta("upgrade_id", ""))
			if id == target:
				row = button
			if not id.is_empty() and not game.rewards.can_banish(id):
				only_eligible = false
		_expect(only_eligible and is_instance_valid(row) and game.rewards.banished.is_empty(),
			"the banish picker offers only eligible cards and waits for a decision")
		if not is_instance_valid(row):
			continue
		if use_touch:
			var point := row.get_global_rect().get_center()
			_touch(point)
			_expect(game.rewards.banished.is_empty() and root.gui_get_focus_owner() == row,
				"touch previews the card on the first tap without banishing it")
			_touch(point)
		else:
			row.grab_focus()
			_tap_key(KEY_ENTER)
		_expect(game.state == "upgrade" and game.elapsed == elapsed and game.rewards.pending == 1
			and game.rewards.banished == target and game.rewards.rerolls_left == Rewards.REROLLS_PER_RUN
			and _has_new_offer(before, game.rewards.choices()),
			"the banish choice redraws the paused draft and preserves both rerolls")


func _tap_key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _touch(point: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.pressed = pressed
		root.push_input(event, true)


func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
