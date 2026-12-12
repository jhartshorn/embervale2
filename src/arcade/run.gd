extends Node

signal settings_changed
signal return_to_title

const MenuBackdrop = preload("res://src/app/menu_backdrop.gd")
const Exploration = preload("res://src/arcade/exploration.gd")
const EvolutionCombat = preload("res://src/arcade/evolution_combat.gd")
const Wayfinder = preload("res://src/arcade/wayfinder.gd")
const Progression = preload("res://src/arcade/progression.gd")
const Arena = preload("res://src/arcade/arena.gd")
const FieldEvents = preload("res://src/arcade/field_events.gd")
const EventVisual = preload("res://src/arcade/event_visual.gd")
const FieldWard = preload("res://src/arcade/field_ward.gd")
const Horde = preload("res://src/arcade/horde.gd")
const Stage = preload("res://src/arcade/stage.gd")
const Rewards = preload("res://src/arcade/rewards.gd")
const Profile = preload("res://src/arcade/profile.gd")
const Hud = preload("res://src/arcade/hud.gd")

const DASH_RECHARGE := 2.45
const DASH_DURATION := 0.21
const MOVE_SPEED := 5.85
const MAX_XP_DROPS := 225
const MAX_TREAT_DROPS := 60
const UPGRADE_TAP_SLOP_SQUARED := 24.0 * 24.0
const OVERTIME_BOUNTY_SECONDS := 35
const OVERTIME_BOUNTY_KOS := 120
const OVERTIME_BOUNTY_TICKETS := 6
const CACHE_HEAL_PER_DRAFT := 35
const RELAXED_DAMAGE_MULTIPLIER := 0.65
const RELAXED_RECOVERY := 1.1
const FINAL_HIT_TIPS := {
	&"skull": "Skeleton · Dash through the pack",
	&"goose": "Goose · Keep your distance",
	&"goose_rush": "Goose charge · Dodge sideways",
	&"pot": "Soup pot · Circle the pot",
	&"boss": "Crowned goose · Keep your distance",
	&"queen": "Gooseberry Queen · Dash across the jam",
	&"soup": "Grand Soupremacy · Slip through the volley",
	&"general": "Necromancer General · Slip between skulls",
	&"crowned_rush": "Crown charge · Dodge sideways",
	&"honk": "Crown shockwave · Leave the red zone",
	&"potshot": "Pot shot · Dash to deflect",
	&"crossfire": "Crossfire · Leave the warning lane",
}

class Pickup:
	var kind: StringName
	var point: Vector2
	var value: int
	var attracted := false
	var invitation := false
	var drafts := 1
	var age := 0.0

	func _init(drop_kind: StringName, location: Vector2, amount: int) -> void:
		kind = drop_kind
		point = location
		value = amount

var router: RefCounted
var settings: Dictionary
var profile: Profile
var hud: Hud
var menu_backdrop: MenuBackdrop
var arena: Arena
var stage: Stage
var horde: Horde
var events: FieldEvents
var event_visual: EventVisual
var ward: FieldWard
var rewards: Rewards
var space: Node3D
var state := "lobby"
var seed_value: int
var run_setup: Dictionary
var rng := RandomNumberGenerator.new()
var player := Vector2.ZERO
var facing := Vector2.DOWN
var dash_direction := Vector2.ZERO
var dash_remaining := 0.0
var dash_cooldown := 0.0
var dash_deflected := false
var deflect_feedback_until := 0.0
var elapsed := 0.0
var health := 100
var invulnerable := 0.0
var sauce_time := 0.0
var kills := 0
var champions := 0
var ticket_drops := 0
var next_treat := 7
var treat_count := 0
var boss_defeated := false
var first_crown_at := -1.0
var cashout_queued := false
var cashout_cache: Pickup
var cache_drafts := 0
var bounty_deadline := 0.0
var bounty_start_kills := 0
var bounty_tickets := 0
var bounty_notice_until := 0.0
var ward_notice_until := 0.0
var spell_damage: Dictionary[String, float] = {}
var spell_kills: Dictionary[String, int] = {}
var drops: Array[Pickup] = []
var cooldowns: Dictionary = {}
var notice := ""
var notice_time := 0.0
var banner := ""
var banner_time := 0.0
var result_reason := ""
var run_earned := -1
var final_hit := ""
var setup_code_text := ""
var menu_direction := ""
var menu_repeat := 0.0
var menu_stick_ready := false
var upgrade_touch_index := -1
var upgrade_touch_start := Vector2.ZERO
var upgrade_touch_scroll := -1
var upgrade_touch_dragged := false
var _application_focused := true
var _application_suspended := false
var _spell_labels: Array[String] = []
var evolutions := EvolutionCombat.new()
var exploration: Exploration
var wayfinder: Wayfinder
var _marked_champion: Horde.Mob
var _starting_profile: Dictionary
var _pursuing_goal := false
var _milestone := ""
var _milestone_until := 0.0
var _secret := ""


func configure(input_router: RefCounted, preferences: Dictionary, profile_path: String) -> void:
	router = input_router
	settings = preferences
	profile = Profile.new(profile_path)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hud = Hud.new()
	if menu_backdrop != null:
		hud.menu_backdrop = menu_backdrop
	hud.configure(float(settings.get("text_scale", 1.0)))
	hud.action_requested.connect(_action)
	add_child(hud)
	wayfinder = Wayfinder.new()
	hud._run.add_child(wayfinder)
	hud._run.move_child(wayfinder, 0)
	_show_lobby()


func start_run(run_seed: int, challenge: String = Profile.STANDARD) -> void:
	_start_setup(profile.run_setup(run_seed, challenge))


func _start_setup(setup: Dictionary) -> void:
	if not Profile.can_retry(setup):
		return
	run_setup = setup.duplicate(true)
	var run_seed: int = run_setup.seed
	if is_instance_valid(space):
		space.hide()
		space.queue_free()
	space = Node3D.new()
	add_child(space)
	arena = Arena.new()
	space.add_child(arena)
	arena.configure(run_seed, setup.stage)
	evolutions = EvolutionCombat.new()
	exploration = Exploration.new(run_seed, setup.stage)
	arena.show_sites(exploration.sites)
	_starting_profile = profile.snapshot()
	var row: Dictionary = _starting_profile.stages[setup.stage]
	_pursuing_goal = row.unlocked and not row.completed
	_milestone_until = 0.0
	_secret = ""
	stage = Stage.new()
	space.add_child(stage)
	var crossfire: bool = run_setup.challenge == Profile.CROSSFIRE
	stage.configure(float(settings.get("volume", 0.5)), float(settings.get("bob", 1.0)) > 0.0, crossfire)
	seed_value = run_seed
	rng.seed = run_seed ^ 0xD09E
	horde = Horde.new(run_seed, crossfire, setup.stage)
	events = FieldEvents.new(run_seed, setup.stage)
	event_visual = EventVisual.new()
	space.add_child(event_visual)
	ward = null
	var spell_limit := 3 if run_setup.challenge == Profile.SPECIALIST else 0
	rewards = Rewards.new(run_seed, run_setup.pool, run_setup.starter, spell_limit, run_setup.talents)
	_refresh_spell_labels()
	elapsed = 0.0
	kills = 0
	champions = 0
	ticket_drops = 0
	next_treat = 7
	treat_count = 0
	boss_defeated = false
	first_crown_at = -1.0
	cashout_queued = false
	cashout_cache = null
	cache_drafts = 0
	bounty_deadline = 0.0
	bounty_start_kills = 0
	bounty_tickets = 0
	bounty_notice_until = 0.0
	ward_notice_until = 0.0
	spell_damage.clear()
	spell_kills.clear()
	result_reason = ""
	final_hit = ""
	run_earned = -1
	health = rewards.max_health()
	invulnerable = 0.0
	sauce_time = 0.0
	dash_cooldown = 0.0
	dash_remaining = 0.0
	dash_deflected = false
	deflect_feedback_until = 0.0
	player = Vector2.ZERO
	facing = Vector2.DOWN
	cooldowns.clear()
	drops.clear()
	banner_time = 0.0
	notice_time = 0.0
	_resume()
	stage.sync(horde.mobs, drops, player, facing, 0.0, 0.0, false, false, true)


func _show_lobby(daily_notice: String = "") -> void:
	state = "lobby"
	_clear_menu_input()
	if is_instance_valid(space):
		space.hide()
		space.queue_free()
		space = null
	var snapshot := profile.snapshot()
	snapshot.save_error = profile.error
	snapshot.message = profile.notice
	snapshot.daily_notice = daily_notice
	hud.show_lobby(snapshot, profile.shop(), Profile.daily_setup())


func _build_summary(include_contributions := false) -> Array[Dictionary]:
	var build: Array[Dictionary] = []
	for id: String in Rewards.WEAPONS + Rewards.PASSIVES:
		if not rewards.ranks.has(id):
			continue
		var is_spell := id in Rewards.WEAPONS
		var item := {"id": id, "name": rewards.build_name(id), "rank": rewards.ranks[id],
			"kind": "spell" if is_spell else "perk"}
		if include_contributions and (is_spell or id == Rewards.DASH_SPARK):
			item.damage = roundi(spell_damage.get(id, 0.0))
			item.kills = spell_kills.get(id, 0)
		elif is_spell:
			item.pairing = rewards.pairing_note(id)
		build.append(item)
	if exploration.hatched:
		var ally := {"id": "gosling", "name": "Golden gosling", "rank": exploration.rank, "kind": "perk"}
		if not exploration.form.is_empty():
			ally.name = Exploration.FORMS[exploration.form].name
		if include_contributions:
			ally.damage = roundi(spell_damage.get("gosling", 0.0))
			ally.kills = spell_kills.get("gosling", 0)
		build.append(ally)
	return build


func _available_tickets() -> int:
	return profile.run_tickets(elapsed, kills, champions, ticket_drops, bounty_tickets, events.extra_tickets)


func _pause(message: String = "") -> void:
	if state != "run":
		return
	_update_hud()
	state = "pause"
	_clear_menu_input()
	stage.animator.pause()
	hud.show_pause(_build_summary(), ceili(_rapid_fire()), _available_tickets(), message, events.pause_details(elapsed))


func _resume() -> void:
	state = "run"
	_clear_menu_input()
	stage.animator.play()
	hud.show_run()
	_update_hud()


func _show_upgrades() -> void:
	state = "upgrade"
	_clear_menu_input()
	stage.animator.pause()
	_draw_upgrades()
	stage.cue(&"level")


func _draw_upgrades() -> void:
	var offers := rewards.choices()
	if not _can_heal():
		for offer in offers:
			if offer.id == "seconds":
				var lines: PackedStringArray = offer.description.split("\n")
				lines[0] = lines[0].get_slice(" · ", 0) + " · Healing blocked by curse"
				offer.description = "\n".join(lines)
	var rerolls := rewards.rerolls_left if rewards.can_reroll() else -1
	var banish_ids: Array[String] = []
	for offer in offers:
		if rewards.can_banish(offer.id):
			banish_ids.append(offer.id)
	hud.show_upgrades(offers, router.hint("ui_accept"), rerolls, banish_ids)


func _choose_upgrade(id: String) -> void:
	if state != "upgrade":
		return
	var before := rewards.max_health()
	if not rewards.choose(id):
		return
	_refresh_spell_labels()
	if _can_heal():
		health += rewards.max_health() - before
	_open_reward_menu()


func _open_reward_menu() -> void:
	# Let earlier upgrades settle first. A full-health meal would waste the cache.
	if rewards.pending == 0 and cache_drafts > 0 and _cache_healing() == 0:
		_take_cache_upgrades()
	if rewards.pending > 0:
		_show_upgrades()
	elif cache_drafts > 0:
		state = "cache"
		_clear_menu_input()
		stage.animator.pause()
		hud.show_cache_choice(cache_drafts, _cache_healing())
	elif cashout_queued:
		cashout_queued = false
		state = "cashout"
		hud.show_cashout(_available_tickets(), _overtime_terms())
	elif events.pending:
		state = "event"
		_clear_menu_input()
		stage.animator.pause()
		hud.show_event(events.offer(self))
		if events.kind == "chest":
			stage.cue(&"chest")
	else:
		_resume()


func _can_heal() -> bool:
	return elapsed >= events.hot_until


func _rapid_fire() -> float:
	return maxf(sauce_time, events.hot_until - elapsed)


func _cache_healing() -> int:
	if not _can_heal():
		return 0
	return mini(rewards.max_health() - health, cache_drafts * CACHE_HEAL_PER_DRAFT)


func _take_cache_upgrades() -> void:
	for draft in cache_drafts:
		rewards.add_choice()
	cache_drafts = 0


func _choose_cache(heal: bool) -> void:
	if state != "cache" or cache_drafts <= 0:
		return
	if heal:
		var amount := _cache_healing()
		if amount <= 0:
			return
		health += amount
		cache_drafts = 0
	else:
		_take_cache_upgrades()
	_open_reward_menu()


func _finish(reason: String) -> void:
	if state not in ["run", "pause", "cashout", "upgrade", "cache", "event"]:
		return
	state = "results"
	result_reason = reason
	_clear_menu_input()
	stage.animator.pause()
	_save_result()


func _save_result() -> void:
	if state != "results":
		return
	if run_earned < 0:
		run_earned = profile.finish_run(elapsed, kills, champions, ticket_drops, run_setup, bounty_tickets,
			{"crown_time": first_crown_at, "bounty_completed": bounty_tickets > 0,
			"extra_tickets": events.extra_tickets, "secret": exploration.hatched, "form": exploration.form})
	var settled := run_earned >= 0
	var new_run_label := "New run"
	match run_setup.challenge:
		Profile.CROSSFIRE: new_run_label = "New Crossfire run"
		Profile.DAILY: new_run_label = "New standard run"
		Profile.SPECIALIST: new_run_label = "New Three-spell run"
		Profile.RELAXED: new_run_label = "New Relaxed run"
	hud.show_results({
		"elapsed": elapsed, "kills": kills, "level": rewards.level, "earned": maxi(0, run_earned),
		"currency": profile.tickets, "best_time": profile.best_time, "best_kills": profile.best_kills,
		"arena": arena.arena_name, "seed": _seed_label(), "reason": result_reason, "milestone": boss_defeated,
		"boss_name": Horde.crown_name(run_setup.stage),
		"final_hit": final_hit, "setup": run_setup, "seed_record": profile.seed_record(run_setup),
		"pending": not settled, "save_error": profile.error,
		"message": profile.notice if settled else "",
		"build": _build_summary(true), "new_run_label": new_run_label, "bonus_detail": _bounty_result(),
		"events": events.summary(),
		"ticket_breakdown": profile.settled_ticket_breakdown if settled else {},
		"previous_record": profile.previous_settled_record if settled else {},
		"medals": profile.settled_medals if settled else [],
		"unlocks": profile.settled_unlocks if settled else [],
		"next_goal": profile.snapshot().next_goal if settled else "",
		"next_stage": _new_stage() if settled else -1,
		"sites": exploration.count, "secret": _secret,
	})


func _new_stage() -> int:
	var next: int = run_setup.stage + 1
	return next if next < Progression.STAGES.size() and not profile.settled_unlocks.is_empty() else -1


func quit() -> void:
	if state in ["run", "pause", "cashout", "upgrade", "cache", "event"]:
		_finish("You cashed out")
	if state == "results" and run_earned < 0:
		return
	get_tree().quit()


func _action(action: String, payload: Variant) -> void:
	if not _application_active():
		return
	match action:
		"start":
			if state == "lobby":
				start_run(randi())
		"next_stage":
			if state == "results" and run_earned >= 0 and payload == _new_stage() and payload >= 0:
				if profile.select_stage(payload):
					start_run(randi(), run_setup.challenge if run_setup.challenge != Profile.DAILY else Profile.STANDARD)
				else:
					_show_lobby()
		"retry":
			if state == "results" and run_earned >= 0:
				var challenge: String = Profile.STANDARD if run_setup.challenge == Profile.DAILY else run_setup.challenge
				start_run(randi(), challenge)
		"start_challenge":
			if state == "lobby":
				start_run(randi(), Profile.CROSSFIRE)
		"start_specialist", "start_relaxed":
			if state == "lobby":
				start_run(randi(), Profile.SPECIALIST if action == "start_specialist" else Profile.RELAXED)
		"medals":
			if state == "lobby":
				state = "medals"
				_clear_menu_input()
				hud.show_medals(profile.medals())
		"enter_setup_code":
			if state in ["lobby", "setup_preview"]:
				if state == "lobby":
					setup_code_text = ""
				_show_setup_code()
		"preview_setup_code":
			if state == "setup_code":
				setup_code_text = str(payload).strip_edges()
				var decoded := Profile.decode_setup_code(setup_code_text)
				if decoded.error.is_empty():
					state = "setup_preview"
					_clear_menu_input()
					hud.show_setup_preview(decoded.setup)
				else:
					_show_setup_code(decoded.error)
		"start_shared_setup":
			if state == "setup_preview" and payload is Dictionary:
				_start_setup(payload)
		"lobby_back":
			if state in ["medals", "setup_code", "setup_preview"]:
				_show_lobby()
		"start_daily":
			if state == "lobby" and payload is Dictionary and payload.get("challenge") == Profile.DAILY:
				if payload == Profile.daily_setup():
					_start_setup(payload)
				else:
					_show_lobby("A new Daily Trial is available. Review its starter before playing.")
		"run_history":
			if state == "lobby":
				state = "history"
				_clear_menu_input()
				hud.show_history(profile.recent_seed_records())
		"history_retry":
			if state == "history" and payload is Dictionary:
				_start_setup(payload)
		"history_back":
			if state == "history":
				_show_lobby()
		"retry_seed":
			if state == "results" and run_earned >= 0:
				_start_setup(run_setup)
			elif state == "lobby":
				_start_setup(profile.last_seed_record().get("setup", {}))
		"return_to_title":
			return_to_title.emit()
		"buy", "equip", "buy_talent", "select_stage":
			if state != "lobby":
				return
			match action:
				"buy": profile.purchase(str(payload))
				"equip": profile.equip(str(payload))
				"buy_talent": profile.buy_talent(str(payload))
				"select_stage": profile.select_stage(int(payload))
			_show_lobby()
		"upgrade":
			_choose_upgrade(str(payload))
		"upgrade_reroll":
			if state == "upgrade" and rewards.reroll():
				_clear_menu_input()
				_draw_upgrades()
		"upgrade_banish":
			if state == "upgrade" and rewards.banish(str(payload)):
				_clear_menu_input()
				_draw_upgrades()
		"event_decline", "event_accept":
			if state == "event" and events.resolve(self, action == "event_accept"):
				_sync_event()
				_open_reward_menu()
		"cache_draft":
			_choose_cache(false)
		"cache_meal":
			_choose_cache(true)
		"pause":
			_pause()
		"audio_settings":
			if state == "pause":
				_clear_menu_input()
				hud.show_audio_settings(settings, settings_changed.emit, stage, payload)
		"resume":
			if state == "pause":
				_resume()
		"continue_run":
			if state == "cashout":
				_milestone_until = 0.0
				if _can_start_bounty():
					bounty_start_kills = kills
					bounty_deadline = elapsed + OVERTIME_BOUNTY_SECONDS
					bounty_notice_until = 0.0
				_resume()
		"end_run":
			_finish("You cashed out")
		"save_rewards":
			_save_result()
		"discard_rewards":
			if state == "results" and run_earned < 0:
				_show_lobby()
		"lobby":
			if state == "results" and run_earned >= 0:
				_show_lobby()
		"quit":
			quit()


func _show_setup_code(error := "") -> void:
	state = "setup_code"
	_clear_menu_input()
	hud.show_setup_code(setup_code_text, error)


func _input(event: InputEvent) -> void:
	if not _application_active():
		get_viewport().set_input_as_handled()
		return
	if state == "setup_code" and event is InputEventKey and get_viewport().gui_get_focus_owner() is LineEdit:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if key not in [KEY_ESCAPE, KEY_UP, KEY_DOWN]:
			return
	if state == "upgrade":
		if event is InputEventScreenTouch:
			_upgrade_touch(event)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventScreenDrag:
			_upgrade_drag(event)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
			get_viewport().set_input_as_handled()
			return
	var used_controller: bool = router.uses_controller() if state == "upgrade" else false
	var action: String = router.parse(event, state != "run")
	if state == "upgrade" and (not action.is_empty() or router.uses_controller() != used_controller):
		hud.set_upgrade_confirm_hint(router.hint("ui_accept"))
	if action.is_empty() or event is InputEventMouse:
		return
	if state == "run":
		if action == "pause":
			_pause()
		elif action in ["jump", "ability"]:
			_dash(router.movement())
		else:
			return
	elif action in ["ui_accept", "ui_cancel", "ui_up", "ui_down", "ui_left", "ui_right", "pause"]:
		hud.navigate("back" if action == "pause" else action)
	elif action != "emulation":
		return
	get_viewport().set_input_as_handled()


func _upgrade_touch(event: InputEventScreenTouch) -> void:
	if event.pressed and upgrade_touch_index < 0:
		upgrade_touch_index = event.index
		upgrade_touch_start = event.position
		upgrade_touch_scroll = hud.upgrade_scroll_at(event.position)
		upgrade_touch_dragged = false
	elif not event.pressed and event.index == upgrade_touch_index:
		upgrade_touch_index = -1
		if not event.canceled and not upgrade_touch_dragged \
				and upgrade_touch_start.distance_squared_to(event.position) <= UPGRADE_TAP_SLOP_SQUARED:
			hud.touch_upgrade_at(event.position)


func _upgrade_drag(event: InputEventScreenDrag) -> void:
	if event.index != upgrade_touch_index:
		return
	var movement := event.position - upgrade_touch_start
	if not upgrade_touch_dragged and movement.length_squared() <= UPGRADE_TAP_SLOP_SQUARED:
		return
	upgrade_touch_dragged = true
	if upgrade_touch_scroll >= 0:
		hud.scroll_upgrade_to(upgrade_touch_scroll - roundi(movement.y))


func _process(delta: float) -> void:
	if not _application_active():
		return
	if state == "run":
		_update_hud()
		return
	if router.active_device < 0:
		return
	var movement: Vector2 = router.movement()
	if movement.length() < 0.43:
		menu_direction = ""
		menu_stick_ready = true
		return
	# A level-up can interrupt walking. Require a fresh stick tilt for menus.
	if not menu_stick_ready:
		return
	var direction := "ui_down" if movement.y > 0.0 else "ui_up"
	if absf(movement.x) > absf(movement.y):
		direction = "ui_right" if movement.x > 0.0 else "ui_left"
	if direction != menu_direction:
		menu_direction = direction
		menu_repeat = 0.34
		hud.navigate(direction)
	else:
		menu_repeat -= delta
		if menu_repeat <= 0.0:
			menu_repeat = 0.12
			hud.navigate(direction)


func _physics_process(delta: float) -> void:
	if state == "run":
		step(delta, router.movement())


func lifecycle(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
				_application_focused = false
			else:
				_application_suspended = true
			_interrupt_input()
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_application_focused = true
		NOTIFICATION_APPLICATION_RESUMED:
			_application_suspended = false
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if not _application_active() or not router.accept_system_back(Time.get_ticks_msec()):
				return
			if state == "run":
				_pause()
			else:
				hud.navigate("back")


func controller_disconnected() -> void:
	_update_control_hints()
	_interrupt_input(router.disconnect_hint())


func _application_active() -> bool:
	return _application_focused and not _application_suspended


func _interrupt_input(message: String = "") -> void:
	if state == "run":
		_pause(message)
		return
	_clear_menu_input()
	if state == "upgrade":
		hud.set_upgrade_confirm_hint(router.hint("ui_accept"))


func _clear_menu_input() -> void:
	router.clear()
	menu_direction = ""
	menu_stick_ready = false
	upgrade_touch_index = -1


func _dash_period() -> float:
	return DASH_RECHARGE * (0.65 if events.watch else 1.0)


func _sync_event() -> void:
	event_visual.sync(events.visible_kind(), events.point, events.facing, elapsed, stage.motion, events.active)


func _dash(movement: Vector2) -> void:
	if dash_cooldown > 0.0:
		return
	dash_direction = movement.normalized() if movement != Vector2.ZERO else facing
	dash_remaining = DASH_DURATION
	dash_cooldown = _dash_period()
	dash_deflected = false
	invulnerable = maxf(invulnerable, DASH_DURATION + 0.04)
	stage.cue(&"dash")
	stage.ring_effect(player, 1.9, Color("f5e1a4"), 0.22, true)


func step(delta: float, movement: Vector2) -> void:
	elapsed += delta
	invulnerable = maxf(0.0, invulnerable - delta)
	dash_cooldown = maxf(0.0, dash_cooldown - delta)
	sauce_time = maxf(0.0, sauce_time - delta)
	notice_time = maxf(0.0, notice_time - delta)
	banner_time = maxf(0.0, banner_time - delta)
	var dashing := dash_remaining > 0.0
	var motion := dash_direction if dashing else movement
	var speed := 19.0 if dashing else MOVE_SPEED * rewards.speed_multiplier() * horde.ground_speed(player)
	if motion != Vector2.ZERO:
		facing = motion.normalized()
	var previous_player := player
	player += motion * speed * delta
	_explore()
	dash_remaining = maxf(0.0, dash_remaining - delta)

	var old_wave := horde.wave
	var old_lane_phase := horde.lane_phase
	horde.advance(delta, elapsed, player)
	if dashing:
		_dash_combat(previous_player)
	if horde.lane_phase != old_lane_phase and horde.lane_phase == Horde.CrossfirePhase.WARNING:
		stage.cue(&"crossfire")
	if horde.wave != old_wave:
		banner = Horde.crown_name(run_setup.stage) if horde.wave == 11 else horde.wave_title()
		banner_time = 3.2
		stage.cue(&"wave")
	_tick_weapons(delta)
	if exploration.hatched:
		_tick_gosling(delta)
	_collect_defeats()
	if _pursuing_goal and Progression.stage_cleared(run_setup.stage, elapsed, champions, boss_defeated):
		_pursuing_goal = false
		_milestone = Progression.run_goal(_starting_profile, run_setup.stage, elapsed, champions, boss_defeated)
		_milestone_until = elapsed + 4.0
	_check_bounty(delta)
	if ward == null and elapsed >= FieldWard.OPENS_AT:
		ward = FieldWard.new(seed_value, player)
		var nearby := exploration.nearest(ward.point)
		if not nearby.is_empty() and ward.point.distance_to(nearby.point) < FieldWard.RADIUS + 3.0:
			ward.point = player * 2 - ward.point
	if ward != null and ward.advance(delta, elapsed, player):
		ticket_drops += FieldWard.TICKETS
		ward_notice_until = elapsed + 3.2
		_add_drop(Pickup.new(&"feast", ward.point, 1))
		_add_drop(Pickup.new(&"magnet", ward.point + Vector2.RIGHT, 1))
		stage.cue(&"loot")
	_tick_drops(delta)
	for mob in horde.mobs:
		if mob.honk_hit:
			stage.cue(&"honk")
			stage.ring_effect(mob.point, Horde.HONK_RADIUS, Color("ff8555"), 0.42)
	if invulnerable <= 0.0:
		var damage := horde.contact_damage(player)
		if damage > 0:
			_take_damage(damage)
	if health > 0:
		events.advance(self, delta)
	events.account(self)
	_sync_event()
	var cheese := rewards.weapon("cheese")
	if cheese.get("pattern") != "orbit":
		cheese.clear()
	stage.sync(horde.mobs, drops, player, facing, elapsed, delta, motion.length_squared() > 0.01,
		invulnerable > 0.0 and not dashing, dash_cooldown <= 0.0, cheese, horde.potshots, horde, ward)
	if health <= 0:
		_finish("The horde got you")
	elif rewards.pending > 0 or cache_drafts > 0 or events.pending:
		_update_hud()
		_open_reward_menu()


func _explore() -> void:
	arena.follow(player)
	var changed := exploration.follow(player)
	var site := exploration.collect(player)
	if changed or not site.is_empty():
		arena.show_sites(exploration.sites)
	if site.is_empty():
		return
	# Every shrine recalls crystals left on the road. A new direction should
	# be a viable choice even when the mage attacks enemies far behind.
	_recall_crystals()
	var message := ""
	match site.kind:
		"star":
			rewards.add_choice()
			message = "Free upgrade"
		"well":
			var heal := mini(rewards.max_health() - health, 30) if _can_heal() else 0
			health += heal
			message = "Well · +%d HP" % heal if heal > 0 else "Well · XP gathered"
		"flame":
			sauce_time = minf(30.0, sauce_time + 7.0)
			message = "Rapid fire"
		"relic":
			_secret = Progression.STAGES[run_setup.stage].secret
			ticket_drops += Exploration.EGG_TICKETS
			message = "%s · Gosling joined! +%d tickets" % [_secret, Exploration.EGG_TICKETS]
	if site.get("trained", false):
		message = "Pick a goose shrine · Pause for details"
		stage.cue(&"peep")
	elif site.has("form"):
		message = Exploration.FORMS[site.form].name + " joined the fight!"
		stage.cue(&"victory")
	elif site.kind != "relic" and exploration.count <= exploration.required:
		if exploration.count == exploration.required:
			message = "A golden egg appeared!"
			stage.cue(&"peep")
		else:
			message += " · Shrine %d/%d" % [exploration.count, exploration.required]
	_announce(message)
	stage.cue(&"loot")
	stage.ring_effect(player, 2.8, site.color, 0.42, true)


func _tick_gosling(delta: float) -> void:
	var angle := elapsed * 1.65
	stage.gosling = player + Vector2.from_angle(angle) * 1.75
	stage.gosling_grown = exploration.rank == 2
	var remaining: float = cooldowns.get("gosling", 0.0) - delta
	if remaining <= 0.0:
		var weapon := exploration.companion.duplicate()
		weapon.damage *= rewards.damage_multiplier() * (1.5 if stage.gosling_grown else 1.0)
		remaining = 0.12
		if _fire("gosling", weapon, stage.gosling):
			remaining = weapon.cooldown
			if weapon.has("heal") and _can_heal():
				health = mini(rewards.max_health(), health + weapon.heal)
	cooldowns.gosling = remaining
	stage.gosling_form = exploration.form
	match exploration.power.tick(self, delta):
		&"war": stage.cue(&"dash")
		&"guardian": stage.cue(&"deflect")
		&"treasure": stage.cue(&"peep")
		&"storm": stage.cue(&"rumble")


func _take_damage(damage: int) -> void:
	var relaxed: bool = run_setup.challenge == Profile.RELAXED
	var received := maxi(1, roundi(damage * RELAXED_DAMAGE_MULTIPLIER)) if relaxed else damage
	health = maxi(0, health - received)
	if health == 0:
		final_hit = FINAL_HIT_TIPS.get(horde.last_impact_source, "")
	invulnerable = RELAXED_RECOVERY if relaxed else 0.72
	stage.cue(&"hurt")
	stage.ring_effect(player, 2.4, Color("ff755f"), 0.35, true)


func _dash_combat(previous_player: Vector2) -> void:
	if not dash_deflected:
		var point := horde.deflect_potshot(previous_player, player)
		if point != Vector2.INF:
			dash_deflected = true
			deflect_feedback_until = elapsed + 1.4
			stage.cue(&"deflect")
			stage.ring_effect(point, 1.55, Color("b0f4ff"), 0.28)
	if dash_remaining <= 0.0:
		var spark := rewards.dash_spark()
		if spark.is_empty():
			return
		for target in horde.closest(player, spark.radius, Horde.MAX_MOBS):
			_hit(Rewards.DASH_SPARK, target, spark.damage, player, 5.0, 1.0)
		stage.ring_effect(player, spark.radius, Color("ffe283"), 0.28)
		stage.cue(&"power")


func _tick_weapons(delta: float) -> void:
	evolutions.advance(delta, player, horde, stage, _hit)
	for id: String in Rewards.WEAPONS:
		if not rewards.ranks.has(id):
			continue
		var clock: float = cooldowns.get(id, 0.0) - delta * (1.75 if _rapid_fire() > 0.0 else 1.0)
		if clock > 0.0:
			cooldowns[id] = clock
			continue
		var weapon := rewards.weapon(id)
		cooldowns[id] = weapon.cooldown if _fire(id, weapon) else 0.10


func _fire(id: String, weapon: Dictionary, caster := Vector2.INF) -> bool:
	if caster == Vector2.INF:
		caster = player
	if weapon.has("evolution"):
		return evolutions.fire(id, weapon, caster, facing, horde, stage, _hit)
	var radius: float = weapon.get("radius", 0.0)
	var limit: int = weapon.get("targets", 1)
	var damage: float = weapon.damage
	var effect: String = weapon.get("effect", id)
	var push: float = weapon.get("push_multiplier", 1.0)
	var champion_damage: float = weapon.get("champion_damage_multiplier", 1.0)
	match weapon.pattern:
		"nearest":
			var targets := horde.closest(caster, weapon.range, limit)
			if targets.is_empty():
				return false
			var impacts: Array[Vector2] = []
			for target in targets:
				impacts.append(target.point)
				_hit(id, target, damage, caster, 5.3 * push, champion_damage)
			stage.cast_spell(effect, caster, impacts, radius)
			stage.cue(&"strike" if effect == "lantern" else &"power")
		"orbit":
			var sweep := horde.closest(caster, radius, limit)
			if sweep.is_empty():
				return false
			var impacts: Array[Vector2] = []
			for target in sweep:
				impacts.append(target.point)
				_hit(id, target, damage, caster, 6.7 * push, champion_damage)
			stage.cast_spell(effect, caster, impacts, radius)
			stage.cue(&"strike")
		"pulse":
			var targets := horde.closest(caster, radius, Horde.MAX_MOBS)
			if targets.is_empty():
				return false
			for target in targets:
				_hit(id, target, damage, caster, 8.6 * push, champion_damage)
			stage.cast_spell(effect, caster, [], radius)
			stage.cue(&"power")
		"blast":
			var primary := horde.closest(caster, weapon.range, 1)
			if primary.is_empty():
				return false
			var center: Vector2 = primary[0].point
			for target in horde.closest(center, radius, Horde.MAX_MOBS):
				_hit(id, target, damage, center, 5.9 * push, champion_damage)
			stage.cast_spell(effect, caster, [center], radius)
			stage.cue(&"power")
	return true


func _hit(id: String, target: Horde.Mob, damage: float, origin: Vector2, push: float, champion_damage: float) -> void:
	if target.hp <= 0.0:
		return
	var before := target.hp
	var was_enraged := target.enraged
	var resistance := 0.35 if target.champion else 1.0
	if target.champion:
		damage *= champion_damage
	target.hit(damage, (target.point - origin).normalized() * push * resistance)
	spell_damage[id] = spell_damage.get(id, 0.0) + before - maxf(0.0, target.hp)
	if target.hp <= 0.0:
		spell_kills[id] = spell_kills.get(id, 0) + 1
	if target.enraged and not was_enraged:
		stage.cue(&"crown_phase")


func _can_start_bounty() -> bool:
	return bounty_tickets == 0 and elapsed >= bounty_deadline


func _overtime_terms() -> String:
	var terms: String
	if bounty_tickets > 0:
		terms = "Overtime bounty earned · +%d tickets when this run ends." % bounty_tickets
	elif _can_start_bounty():
		terms = "Overtime bounty · %d KOs in %d s for %d extra tickets." % [
			OVERTIME_BOUNTY_KOS, OVERTIME_BOUNTY_SECONDS, OVERTIME_BOUNTY_TICKETS]
	else:
		terms = _run_objective()
	var next_crown := int(horde.next_crown_time())
	return terms + "\nThe next Crown arrives at %d:%02d." % [floori(next_crown / 60.0), next_crown % 60]


func _check_bounty(delta: float) -> void:
	if bounty_deadline <= 0.0 or bounty_tickets > 0:
		return
	if elapsed <= bounty_deadline and kills - bounty_start_kills >= OVERTIME_BOUNTY_KOS:
		bounty_tickets = OVERTIME_BOUNTY_TICKETS
		bounty_notice_until = elapsed + 4.0
		stage.cue(&"loot")
	elif elapsed >= bounty_deadline and elapsed - delta < bounty_deadline:
		bounty_notice_until = elapsed + 4.0


func _bounty_result() -> String:
	if bounty_tickets > 0:
		return "Overtime bounty complete"
	if bounty_deadline > 0.0:
		return "Overtime bounty expired" if elapsed >= bounty_deadline else "Overtime bounty unfinished"
	return ""


func _run_objective() -> String:
	if elapsed < bounty_notice_until:
		return "Bounty complete · +%d tickets" % bounty_tickets if bounty_tickets > 0 else "Bounty expired"
	if elapsed < bounty_deadline and bounty_tickets == 0:
		return "Bounty · %d/%d KOs · %d s" % [
			kills - bounty_start_kills, OVERTIME_BOUNTY_KOS, ceili(bounty_deadline - elapsed)]
	var kind := horde.next_champion_kind()
	return "%s in %d s" % [Horde.crown_name(run_setup.stage) if kind == &"boss" else Horde.champion_name(kind),
		maxi(0, ceili(horde.next_champion - elapsed))]


func _collect_defeats() -> void:
	for index in range(horde.mobs.size() - 1, -1, -1):
		var mob := horde.mobs[index]
		if mob.hp > 0.0:
			continue
		horde.mobs.remove_at(index)
		horde.record_defeat(mob)
		kills += 1
		if mob.champion:
			champions += 1
			var is_crown := mob.kind == &"boss"
			var cache := Pickup.new(&"cache", mob.point, 5 if is_crown else 1)
			cache.invitation = is_crown
			_add_drop(cache)
			if is_crown:
				if first_crown_at < 0.0:
					first_crown_at = elapsed
				if cashout_cache == null and cache in drops:
					cashout_cache = cache
				boss_defeated = true
				_announce("Crown defeated · Take the purple cache", 5.0)
				stage.ring_effect(mob.point, 4.7, Color("eab1ff"), 0.65)
			else:
				_announce("Champion down · Take the purple cache", 4.0)
		var xp := 1
		match mob.kind:
			&"goose": xp = 2
			&"pot": xp = 3
			&"boss": xp = 9
		_add_drop(Pickup.new(&"xp", mob.point, xp))
		stage.ring_effect(mob.point, 0.72, Stage.DROP_COLORS[&"xp"], 0.19)
		if kills >= next_treat:
			next_treat += rng.randi_range(13, 21)
			var treat: StringName = [&"feast", &"ticket", &"sauce", &"feast", &"magnet"][treat_count % 5]
			treat_count += 1
			var coords := mob.point + Vector2.from_angle(rng.randf_range(0.0, TAU))
			_add_drop(Pickup.new(treat, coords, 1))


func _add_drop(drop: Pickup) -> void:
	var count := 0
	var nearest: Pickup
	var nearest_index := -1
	var distance := INF
	var crystal := drop.kind == &"xp"
	var cap := MAX_XP_DROPS if crystal else MAX_TREAT_DROPS
	for index in drops.size():
		var other := drops[index]
		if (other.kind == &"xp") != crystal:
			continue
		count += 1
		if crystal:
			var separation := other.point.distance_squared_to(drop.point)
			if separation < distance:
				distance = separation
				nearest = other
				nearest_index = index
	if crystal and nearest != null and distance < 1.0:
		nearest.value += drop.value
	elif count < cap:
		drops.append(drop)
	elif crystal:
		# Keep the crystal at this defeat visible by consolidating two older stacks.
		var recipient: Pickup
		var stack_distance := INF
		for other in drops:
			if other.kind != &"xp" or other == nearest:
				continue
			var separation := other.point.distance_squared_to(nearest.point)
			if separation < stack_distance:
				stack_distance = separation
				recipient = other
		recipient.value += nearest.value
		recipient.attracted = recipient.attracted or nearest.attracted
		drops[nearest_index] = drop
	else:
		_place_capped_treat(drop)


func _place_capped_treat(drop: Pickup) -> void:
	# Prefer additive rewards and leave Crown invitations in place.
	var previous_by_kind: Dictionary[StringName, int] = {}
	var recipient: Pickup
	var source_index := -1
	var best_priority := 3
	var closest := INF
	for index in drops.size():
		var older := drops[index]
		if older.kind == &"xp" or older.invitation:
			continue
		if previous_by_kind.has(older.kind):
			var other := drops[previous_by_kind[older.kind]]
			var priority := 1
			if older.kind in [&"ticket", &"cache"]:
				priority = 0
			elif older.kind == &"magnet":
				priority = 2
			var separation := older.point.distance_squared_to(other.point)
			if priority < best_priority or (priority == best_priority and separation < closest):
				best_priority = priority
				closest = separation
				recipient = other
				source_index = index
		previous_by_kind[older.kind] = index
	if recipient == null:
		return
	var source := drops[source_index]
	recipient.value += source.value
	recipient.drafts += source.drafts
	recipient.attracted = recipient.attracted or source.attracted
	drops[source_index] = drop


func _recall_crystals() -> void:
	for drop in drops:
		if drop.kind == &"xp":
			drop.attracted = true


func _tick_drops(delta: float) -> void:
	var max_health := rewards.max_health()
	var pickup_radius := rewards.pickup_radius()
	for index in range(drops.size() - 1, -1, -1):
		var drop := drops[index]
		drop.age += delta
		if drop.kind == &"feast" and (not _can_heal() or health >= max_health):
			drop.attracted = false
			continue
		if drop.invitation and drop.age >= 4.0:
			drop.attracted = true
		var reach := pickup_radius if drop.kind == &"xp" else pickup_radius * 0.84
		if drop.attracted or drop.point.distance_squared_to(player) <= reach * reach:
			drop.attracted = true
			var speed := 23.0 if drop.kind == &"xp" else 26.0
			drop.point = drop.point.move_toward(player, delta * maxf(speed, drop.point.distance_to(player) * 3.0))
		if drop.point.distance_squared_to(player) > 0.31:
			continue
		drops.remove_at(index)
		_collect(drop)


func _collect(drop: Pickup) -> void:
	match drop.kind:
		&"xp":
			rewards.add_xp(drop.value)
			stage.cue(&"pickup")
			stage.ring_effect(player, 1.05, Color("b8ffdd"), 0.18)
		&"feast":
			if not _can_heal():
				return
			health = mini(rewards.max_health(), health + 27 * drop.value)
			_announce("Picnic · Health restored")
		&"magnet":
			_recall_crystals()
			_announce("XP crystals incoming!")
		&"sauce":
			sauce_time = minf(30.0, sauce_time + 9.0 * drop.value)
			_announce("Hot sauce · Rapid fire")
		&"ticket":
			ticket_drops += drop.value
			_announce("+1 ticket" if drop.value == 1 else "+%d tickets" % drop.value)
		&"cache":
			ticket_drops += drop.value
			if drop.invitation:
				for draft in drop.drafts:
					rewards.add_choice()
				cashout_queued = true
			else:
				cache_drafts += drop.drafts
			if cashout_cache == drop:
				cashout_cache = null
				for waiting_cache: Pickup in drops:
					if waiting_cache.invitation:
						cashout_cache = waiting_cache
						break
			_announce("Prize cache! Pick a bonus upgrade." if drop.invitation else "Champion’s cache collected.")
	if drop.kind != &"xp":
		stage.cue(&"loot")
		stage.ring_effect(player, 2.2, Stage.DROP_COLORS[drop.kind], 0.45)


func _announce(message: String, duration := 3.0) -> void:
	notice = message
	notice_time = duration


func _seed_label() -> String:
	return "%08X" % seed_value


func _update_control_hints() -> void:
	var movement_hint := "Left stick" if router.uses_controller() else "WASD"
	hud.update_controls(movement_hint, router.hint("jump"), router.hint("pause").replace("Escape", "Esc"))


func _refresh_spell_labels() -> void:
	_spell_labels.clear()
	for id: String in Rewards.WEAPONS:
		if rewards.ranks.has(id):
			var name := Rewards.evolution_name(id, rewards.evolved.get(id, ""))
			_spell_labels.append("%s %d" % [name, rewards.ranks[id]])
	hud.set_spells(rewards.ranks, rewards.evolved)


func _guide(champion: Horde.Mob, seek_ward: bool) -> void:
	# Show one decision at a time. Give a fresh cache a short window before
	# returning to the hunt. Never lead the player past an active Crown.
	var scale_factor := float(settings.get("text_scale", 1.0))
	# Keep the arrow until the enemy is clearly in view. A small movement
	# across the ten-metre threshold must not flip the player's destination.
	var range_limit := 8.0 if _marked_champion == champion else 10.0
	_marked_champion = champion if champion != null and champion.point.distance_to(player) > range_limit else null
	if champion != null and champion.kind == &"boss":
		if _marked_champion != null:
			wayfinder.point_to(stage.camera, player, champion.point, "Crown", Color("ff9f81"), scale_factor)
		else:
			wayfinder.hide()
		return
	# Taking a detour mid-chase or leaving the feast can forfeit its reward.
	if events.active and events.kind in ["feast", "goblin"]:
		wayfinder.point_to(stage.camera, player, events.point, FieldEvents.LABELS[events.kind],
			FieldEvents.TINT, scale_factor)
		return
	if cashout_cache != null:
		if not cashout_cache.attracted:
			wayfinder.point_to(stage.camera, player, cashout_cache.point, "Cache", Color("e1c3ff"), scale_factor)
		else:
			wayfinder.hide()
		return
	for i in range(drops.size() - 1, -1, -1):
		var drop := drops[i]
		if drop.kind == &"cache" and drop.age < 9.0 and not drop.attracted and player.distance_to(drop.point) < 36.0:
			wayfinder.point_to(stage.camera, player, drop.point, "Cache", Color("e1c3ff"), scale_factor)
			return
	if seek_ward:
		if player.distance_to(ward.point) > FieldWard.RADIUS:
			wayfinder.point_to(stage.camera, player, ward.point, "Ward", Color("e1c3ff"), scale_factor)
		else:
			wayfinder.hide()
		return
	if champion != null:
		if _marked_champion != null:
			wayfinder.point_to(stage.camera, player, champion.point, "Champion", Color("ffbd7f"), scale_factor)
		else:
			wayfinder.hide()
		return
	var site := exploration.nearest(player, true)
	var hunting: bool = site.has("form") or site.get("kind") == "relic"
	if events.marker(player, elapsed) and (events.active or not hunting):
		wayfinder.point_to(stage.camera, player, events.point, FieldEvents.LABELS[events.kind],
			FieldEvents.CURSE if events.kind == "chest" else FieldEvents.TINT, scale_factor)
		return
	if not site.is_empty():
		if site.has("form") and player.distance_to(site.point) < 12.0:
			wayfinder.hide()
			return
		var hint: String = Exploration.LABELS[site.kind]
		if site.kind == "well" and (not _can_heal() or health == rewards.max_health()):
			hint = "Gather XP"
		wayfinder.point_to(stage.camera, player, site.point, hint, site.color, scale_factor)
	else:
		wayfinder.hide()


func _update_hud() -> void:
	_update_control_hints()
	var boss_health := 0.0
	var boss_max := 0.0
	var boss_count := 0
	var boss_enraged := false
	var champion: Horde.Mob
	for mob in horde.mobs:
		if mob.champion and (champion == null or (mob.kind == &"boss" and champion.kind != &"boss")
				or (mob.kind == champion.kind and mob.point.distance_squared_to(player) < champion.point.distance_squared_to(player))):
			champion = mob
		if mob.kind == &"boss":
			boss_health += mob.hp
			boss_max += mob.max_hp
			boss_count += 1
			boss_enraged = boss_enraged or mob.enraged
	var seek_ward := ward != null and ward.reachable(elapsed, player, MOVE_SPEED * rewards.speed_multiplier())
	_guide(champion, seek_ward)
	var prompt := notice if notice_time > 0.0 else ""
	if banner_time > 0.0:
		prompt = banner
	if cashout_cache != null:
		prompt = "Cache incoming!" if cashout_cache.attracted else "Purple cache · Bank or play on"
	if elapsed < events.invitation_until and not events.active and not events.kind.is_empty():
		prompt = events.invitation()
	if elapsed < _milestone_until:
		prompt = _milestone
	if elapsed < events.outcome_until:
		prompt = events.outcome
	if prompt.is_empty() and rewards.level == 1 and rewards.xp == 0:
		prompt = "Collect XP crystals"
	var lane_prompt := ""
	match horde.lane_phase:
		Horde.CrossfirePhase.WARNING: lane_prompt = "Leave lane · %d s" % ceili(horde.lane_seconds)
		Horde.CrossfirePhase.ACTIVE: lane_prompt = "Crossfire · lane live"
	var hide_countdown := champion != null and elapsed >= bounty_notice_until and elapsed >= bounty_deadline
	var objective := events.objective(elapsed)
	if objective.is_empty() and not seek_ward and not hide_countdown:
		objective = _run_objective()
	hud.update_run({
		"lane_prompt": lane_prompt, "objective": objective,
		"curse": events.effects(elapsed),
		"hunt": exploration.hunt(),
		"goal": Progression.run_goal(_starting_profile, run_setup.stage, elapsed, champions, boss_defeated),
		"ward": "Ward held · +%d tickets" % FieldWard.TICKETS if elapsed < ward_notice_until else (
			ward.prompt(elapsed) if seek_ward else ""),
		"deflect": elapsed < deflect_feedback_until,
		"elapsed": elapsed, "health": health, "max_health": rewards.max_health(),
		"level": rewards.level, "xp": rewards.xp, "xp_goal": rewards.xp_goal(), "kills": kills,
		"wave": horde.wave, "arena": arena.arena_name, "seed": _seed_label(),
		"dash": 1.0 - dash_cooldown / _dash_period(),
		"abilities": _spell_labels, "notice": prompt,
		"sauce_seconds": ceili(_rapid_fire()),
		"boss_name": Horde.crown_name(run_setup.stage),
		"progress": exploration.progress(),
		"boss_health": boss_health, "boss_max_health": boss_max, "boss_count": boss_count, "boss_enraged": boss_enraged,
	})
