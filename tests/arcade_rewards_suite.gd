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
	_check_pairing_stats()
	_check_pairing_preview()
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
	_expect(evolution.choose("focused_bolt") and evolution.pending == 0,
		"the evolution consumes its own choice")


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
	_expect(is_equal_approx(rewards.weapon("turnip").range, 22.95),
		"the Turnip pairing improves focused bolt reach after evolution")
	rewards.evolution = "wide_sweep"
	_expect(is_equal_approx(rewards.weapon("turnip").radius, 7.75),
		"the Turnip pairing improves sweep radius after evolution")
	rewards.ranks.gravy = 1
	_expect(is_equal_approx(rewards.weapon("turnip").radius, 7.0),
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
		_tap_enter()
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
	game.queue_free()
	await process_frame


func _tap_enter() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_ENTER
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
