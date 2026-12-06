extends SceneTree

const CampaignScene = preload("res://scenes/campaign.tscn")
const Campaign = preload("res://src/app/campaign_app.gd")
const Arcade = preload("res://src/arcade/run.gd")
const Profile = preload("res://src/arcade/profile.gd")
const Rewards = preload("res://src/arcade/rewards.gd")
const Router = preload("res://src/input/router.gd")
const MOVE_ACTIONS := ["move_left", "move_right", "move_forward", "move_back"]

var checks := 0
var failures := 0
var app: Campaign
var arcade: Arcade
var scratch := OS.get_cache_dir().path_join("embervale-arcade-%s" % Crypto.new().generate_random_bytes(8).hex_encode())
var profile_path := scratch.path_join("profile.json")


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL · " + description)
	return condition


func _frames(count: int = 3) -> void:
	for index in count:
		await physics_frame
	await process_frame


func _tap(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await _frames()


func _select(buttons: Array[Button], caption: String, shop_id := "") -> void:
	for button in buttons:
		if button.text == caption and (shop_id.is_empty() or button.get_meta("focus_id", "") == shop_id):
			if _check(not button.disabled, "menu enables " + caption):
				button.grab_focus()
				await _tap(KEY_ENTER)
			return
	_check(false, "menu offers " + caption)


func _steer(direction: Vector2) -> void:
	for action in MOVE_ACTIONS:
		Input.action_release(action)
	if direction.x < -0.2:
		Input.action_press("move_left")
	elif direction.x > 0.2:
		Input.action_press("move_right")
	if direction.y < -0.2:
		Input.action_press("move_forward")
	elif direction.y > 0.2:
		Input.action_press("move_back")


func _nearest_crystal() -> Arcade.Pickup:
	var closest: Arcade.Pickup
	var distance := INF
	for drop in arcade.drops:
		var separation := drop.point.distance_squared_to(arcade.player)
		if drop.kind == &"xp" and separation < distance:
			distance = separation
			closest = drop
	return closest


func _approach_gems(until_pickup: Arcade.Pickup = null) -> void:
	for frame in 900:
		if arcade.state != "run":
			break
		if until_pickup != null and until_pickup not in arcade.drops:
			break
		var closest := _nearest_crystal() if until_pickup == null else until_pickup
		_steer((closest.point - arcade.player).normalized() if closest != null else Vector2.ZERO)
		await physics_frame
	_steer(Vector2.ZERO)


func _play() -> void:
	app = CampaignScene.instantiate() as Campaign
	root.add_child(app)
	app.settings.erase("keys")
	app.settings.erase("joy")
	app.router = Router.new(app.settings)
	await _frames()
	await _select(app.buttons, "Arcade")
	arcade = app.arcade
	if not _check(is_instance_valid(arcade) and arcade.state == "lobby" and not app.canvas.visible,
			"campaign title opens the arcade lobby"):
		return
	arcade.profile = Profile.new(profile_path)
	arcade.settings.volume = 0.0
	arcade.hud.show_lobby(arcade.profile.snapshot(), arcade.profile.shop())
	seed(0x84A5)
	await _select(arcade.hud._buttons, "Start run")
	if not _check(arcade.state == "run" and arcade.arena.arena_name != "" and arcade.rewards.ranks == {"lantern": 1},
			"the lobby starts a generated arena with the default weapon"):
		return

	await _tap(KEY_ESCAPE)
	var paused_at := arcade.elapsed
	await _frames(12)
	_check(arcade.state == "pause" and arcade.elapsed == paused_at, "pause freezes the run clock")
	await _tap(KEY_ESCAPE)
	_check(arcade.state == "run" and arcade.elapsed > paused_at, "Escape resumes the same run")
	await _tap(KEY_SPACE)
	_check(arcade.dash_cooldown > 0.0 and arcade.player.length() > 0.0, "Space activates dash and moves the player")

	for frame in 380:
		if arcade.kills > 0:
			break
		await physics_frame
	var crystal := _nearest_crystal()
	var gems: MultiMesh = arcade.stage.pools.get(&"gem")
	_check(arcade.kills > 0 and crystal != null and gems != null and gems.visible_instance_count > 0,
		"the starter automatically defeats a spawned mob and a crystal appears in the arena")
	_check(arcade.rewards.xp == 0 and arcade.rewards.level == 1, "a defeat grants no XP until its crystal is collected")
	if crystal != null:
		await _approach_gems(crystal)
		_check(crystal not in arcade.drops and (arcade.rewards.xp >= crystal.value or arcade.rewards.level > 1),
			"moving onto a crystal removes it and credits its XP")
	await _approach_gems()
	if not _check(arcade.state == "upgrade" and arcade.rewards.level == 2 and arcade.rewards.choices().size() == 3,
			"collecting early gems offers three choices at level two"):
		return
	var offered: Dictionary = arcade.rewards.choices()[0]
	var upgrade_at := arcade.elapsed
	await _frames(12)
	_check(arcade.elapsed == upgrade_at, "upgrade selection freezes the run clock")
	await _tap(KEY_F8)
	await _tap(KEY_K)
	_check(arcade.state == "run" and arcade.rewards.ranks.get(offered.id) == offered.rank,
		"controller confirm applies the focused upgrade and resumes")
	await _tap(KEY_F8)

	# Seek to the champion's scheduled entry and resolve combat to isolate the cache flow.
	arcade.elapsed = 299.97
	arcade.horde.next_champion = 300.0
	await _frames(5)
	var boss: Arcade.Horde.Mob
	for mob in arcade.horde.mobs:
		if mob.kind == &"boss":
			boss = mob
			break
	if not _check(boss != null and boss.champion and arcade.horde.wave > 10,
			"the scheduled five-minute champion arrives at the overtime boundary"):
		return
	var boss_position := boss.point
	var distant := -boss_position.normalized() * 30.0
	arcade._add_drop(Arcade.Pickup.new(&"cache", distant, 2))
	for index in Arcade.MAX_TREAT_DROPS - 1:
		arcade._add_drop(Arcade.Pickup.new(&"feast", distant, 1))
	boss.hp = 0.0
	await _frames()
	var cache: Arcade.Pickup
	for drop in arcade.drops:
		if drop.kind == &"cache" and drop.invitation:
			cache = drop
			break
	if not _check(cache != null and arcade.boss_defeated, "the first champion drops a cash-out cache"):
		return
	_check(cache.point.distance_to(boss_position) < 0.5,
		"a full pickup field leaves the milestone cache at the champion")
	arcade.player = cache.point
	await _frames()
	_check(arcade.state == "upgrade" and arcade.ticket_drops == cache.value,
		"collecting the champion cache grants tickets and a bonus upgrade")
	for index in 6:
		if arcade.state != "upgrade":
			break
		await _tap(KEY_ENTER)
	if not _check(arcade.state == "cashout" and arcade.profile.runs == 0,
			"the cache offers cash out or overtime after its upgrades"):
		return
	var overtime_at := arcade.elapsed
	await _select(arcade.hud._buttons, "Keep fighting")
	_check(arcade.state == "run" and arcade.elapsed > overtime_at and arcade.horde.wave > 10,
		"overtime continues the same arena and its clock")

	await _tap(KEY_ESCAPE)
	await _select(arcade.hud._buttons, "End run")
	_check(arcade.state == "pause" and arcade.profile.runs == 0, "ending a paused run asks for confirmation")
	_check(DirAccess.make_dir_recursive_absolute(profile_path) == OK, "fixture blocks the profile publish")
	await _select(arcade.hud._buttons, "End run")
	_check(arcade.state == "results" and arcade.run_earned < 0 and arcade.profile.runs == 0,
		"failed profile publish keeps the run reward pending")
	_check(arcade.hud._buttons.all(func(button: Button) -> bool: return button.text not in ["Retry", "Arcade lobby"]),
		"pending rewards prevent an unconfirmed restart or return to the lobby")
	await _tap(KEY_ESCAPE)
	await _select(arcade.hud._buttons, "Keep pending rewards")
	_check(arcade.state == "results" and arcade.run_earned < 0,
		"back from the unsaved-results page offers to keep the pending reward")
	_check(DirAccess.remove_absolute(profile_path) == OK, "fixture unblocks the profile publish")
	await _select(arcade.hud._buttons, "Retry saving rewards")
	var awarded := arcade.run_earned
	var cheese_price: int = Profile.COSTS["cheese"]
	_check(awarded >= cheese_price and arcade.profile.tickets == awarded and arcade.profile.runs == 1,
		"retry banks the tickets and records the completed run")
	arcade.hud.action_requested.emit("save_rewards", null)
	var saved := Profile.new(profile_path)
	_check(saved.tickets == awarded and saved.runs == 1 and is_equal_approx(saved.best_time, arcade.elapsed)
		and saved.best_kills == arcade.kills, "repeated save keeps one reward and records reload from disk")

	await _select(arcade.hud._buttons, "Arcade lobby")
	await _select(arcade.hud._buttons, "%d tickets" % cheese_price, "cheese")
	_check(arcade.profile.tickets == awarded - cheese_price and arcade.profile.starter == "cheese",
		"the prize counter buys and equips an alternate starter")
	await _select(arcade.hud._buttons, "Equip", "lantern")
	_check(arcade.profile.starter == "lantern", "the original starter can be re-equipped")
	await _select(arcade.hud._buttons, "Equip", "cheese")
	_check(Profile.new(profile_path).starter == "cheese", "equipped starter persists across profile reload")
	await _select(arcade.hud._buttons, "Start run")
	_check(arcade.state == "run" and arcade.rewards.ranks == {"cheese": 1} and arcade.kills == 0,
		"the next run starts fresh with the equipped weapon")
	await _tap(KEY_ESCAPE)
	await _select(arcade.hud._buttons, "End run")
	await _select(arcade.hud._buttons, "End run")
	await _select(arcade.hud._buttons, "Arcade lobby")
	await _select(arcade.hud._buttons, "Back to title")
	_check(app.arcade == null and app.modal == "Embervale 2" and app.canvas.visible and app.session == null,
		"back restores the title without starting or changing a campaign")


func _check_upgrade_burst() -> void:
	var rewards := Rewards.new(42)
	rewards.add_xp(2400)
	var carried := rewards.pending
	var endless: Dictionary
	for offer: Dictionary in rewards.choices():
		if offer.id in Rewards.ENDLESS_PASSIVES:
			endless = offer
		else:
			_check(offer.rank <= 5, "carried levels respect the rank cap")
	if not _check(carried > 5 and not endless.is_empty() and endless.gain == carried,
			"an XP burst offers a way to spend all carried levels at once"):
		return
	_check(rewards.choose(endless.id) and rewards.ranks[endless.id] == carried and rewards.pending == 0,
		"choosing the bundled perk clears the draft backlog")
	var bonus := 5 * 12 + (carried - 5) * 4
	var actual := rewards.max_health() - 100 if endless.id == "seconds" else roundi((rewards.damage_multiplier() - 1.0) * 100)
	_check(actual == bonus, "bundled endless ranks apply diminishing health or damage gains")


func _run() -> void:
	_check_upgrade_burst()
	await _play()
	if is_instance_valid(app):
		app.queue_free()
		await process_frame
	if FileAccess.file_exists(profile_path) or DirAccess.dir_exists_absolute(profile_path):
		DirAccess.remove_absolute(profile_path)
	if DirAccess.dir_exists_absolute(scratch):
		DirAccess.remove_absolute(scratch)
	print("Arcade · %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
