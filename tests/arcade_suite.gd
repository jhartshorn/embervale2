extends SceneTree

const CampaignScene = preload("res://scenes/campaign.tscn")
const Campaign = preload("res://src/app/campaign_app.gd")
const Arcade = preload("res://src/arcade/run.gd")
const ActorMaterials = preload("res://src/arcade/actor_materials.gd")
const Profile = preload("res://src/arcade/profile.gd")
const PublicationLock = preload("res://src/arcade/profile_publication_lock.gd")
const Rewards = preload("res://src/arcade/rewards.gd")
const Router = preload("res://src/input/router.gd")
const MOVE_ACTIONS := ["move_left", "move_right", "move_forward", "move_back"]
const TEST_CONTROLLER := 14

class RecoveryFixture extends Profile:
	var block_archive := false

	func _archive_damaged_profile() -> bool:
		return false if block_archive else super._archive_damaged_profile()

class CompetingProfile extends Profile:
	var after_temporary_write: Callable

	func _write_verified(path: String, bytes: PackedByteArray) -> Error:
		var result := super._write_verified(path, bytes)
		if result == OK and path.ends_with(".tmp") and after_temporary_write.is_valid():
			var callback := after_temporary_write
			after_temporary_write = Callable()
			callback.call()
		return result

var checks := 0
var failures := 0
var app: Campaign
var arcade: Arcade
var scratch := OS.get_cache_dir().path_join("embervale-arcade-%s" % Crypto.new().generate_random_bytes(8).hex_encode())
var profile_path := scratch.path_join("profile.json")
var discard_path := scratch.path_join("discard.json")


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


func _stick_y(device: int, strength: float) -> void:
	var tilt := InputEventJoypadMotion.new()
	tilt.device = device
	tilt.axis = JOY_AXIS_LEFT_Y
	tilt.axis_value = strength
	Input.parse_input_event(tilt)
	Input.flush_buffered_events()


func _select(buttons: Array[Button], caption: String, shop_id := "") -> void:
	for button in buttons:
		if button.text == caption and (shop_id.is_empty() or button.get_meta("focus_id", "") == shop_id):
			if _check(not button.disabled, "menu enables " + caption):
				button.grab_focus()
				await _tap(KEY_ENTER)
			return
	_check(false, "menu offers " + caption)


func _offers(caption: String) -> bool:
	return arcade.hud._buttons.any(func(button: Button) -> bool: return button.text == caption)


func _focused_locked_starter() -> bool:
	var focused := root.gui_get_focus_owner()
	if focused == null:
		return false
	var id: String = focused.get_meta("focus_id", "")
	return Profile.COSTS.has(id) and id not in arcade.profile.unlocked


func _check_locked_starter_scroll() -> void:
	var focused := root.gui_get_focus_owner()
	for index in 6:
		if focused != null and focused.get_meta("focus_id", "") == "thunder":
			break
		await _tap(KEY_DOWN)
		focused = root.gui_get_focus_owner()
	if not _check(focused != null and focused.get_meta("focus_id", "") == "thunder",
			"keyboard can reach the last locked starter below the visible list"):
		return
	var ancestor := focused.get_parent()
	while ancestor != null and not ancestor is ScrollContainer:
		ancestor = ancestor.get_parent()
	var scroll := ancestor as ScrollContainer
	_check(scroll != null and scroll.get_global_rect().grow(1.0).encloses(focused.get_global_rect()),
		"the starter list keeps the focused locked offer fully in view")


func _check_locked_starter_navigation() -> void:
	var purchase_requests: Array[Variant] = []
	var record_purchase := func(action: String, payload: Variant) -> void:
		if action == "buy":
			purchase_requests.append(payload)
	arcade.hud.action_requested.connect(record_purchase)
	await _select(arcade.hud._buttons, "Starter spells")
	var start_button := root.gui_get_focus_owner()
	await _tap(KEY_DOWN)
	if _check(_focused_locked_starter(), "a locked starter can receive keyboard focus"):
		await _tap(KEY_ENTER)
	await _check_locked_starter_scroll()
	if is_instance_valid(start_button):
		start_button.grab_focus()
	await _tap(KEY_F8)
	await _tap(KEY_G)
	if _check(_focused_locked_starter(), "a locked starter can receive emulated controller focus"):
		await _tap(KEY_K)
	await _tap(KEY_F8)
	arcade.hud.action_requested.disconnect(record_purchase)
	await _tap(KEY_ESCAPE)
	_check(purchase_requests.is_empty() and arcade.profile.tickets == 0
		and arcade.profile.unlocked == ["lantern"] and arcade.profile.starter == "lantern",
		"confirming a locked starter does not request or grant a purchase")


func _crystal_hint_is_visible() -> bool:
	return arcade.hud._notice_card.visible and arcade.hud._notice.text.to_lower().contains("xp crystal")


func _upgrade_preview_matches(offer: Dictionary) -> bool:
	var focused := root.gui_get_focus_owner()
	var name_label := arcade.hud.find_child("UpgradeDetailName", true, false) as Label
	var description := arcade.hud.find_child("UpgradeDetailDescription", true, false) as Label
	return focused != null and focused.get_meta("upgrade_id", "") == offer.id \
		and name_label != null and name_label.text == offer.name \
		and description != null and description.text == offer.description


func _check_upgrade_navigation() -> void:
	var offers := arcade.rewards.choices()
	var ranks := arcade.rewards.ranks.duplicate()
	var pending := arcade.rewards.pending
	var upgrade_at := arcade.elapsed
	await _frames(12)
	_check(arcade.elapsed == upgrade_at and _upgrade_preview_matches(offers[0]),
		"the paused picker opens with details for the first offer")
	await _tap(KEY_DOWN)
	_check(_upgrade_preview_matches(offers[1]) and arcade.rewards.ranks == ranks and arcade.rewards.pending == pending,
		"keyboard navigation previews the next offer without applying an upgrade")
	var hint := arcade.hud.find_child("UpgradeConfirmHint", true, false) as Label
	var keyboard_hint: String = arcade.router.hint("ui_accept")
	await _tap(KEY_F8)
	await _tap(KEY_T)
	_check(_upgrade_preview_matches(offers[0]) and arcade.rewards.ranks == ranks and arcade.elapsed == upgrade_at,
		"controller navigation updates the preview without applying it or advancing time")
	var controller_hint: String = arcade.router.hint("ui_accept")
	_check(hint != null and keyboard_hint != controller_hint and hint.text.contains(" ·  %s " % controller_hint),
		"the current draft refreshes its confirm hint when the input device changes")
	await _tap(KEY_K)
	var picked: Dictionary = offers[0]
	ranks[picked.id] = picked.rank
	_check(arcade.state == "run" and arcade.rewards.ranks == ranks and arcade.rewards.pending == pending - picked.gain,
		"controller confirm applies only the highlighted offer and resumes")
	await _tap(KEY_F8)


func _check_upgrade_pointer() -> void:
	var ranks := arcade.rewards.ranks.duplicate()
	var pending := arcade.rewards.pending
	var selected: Dictionary = arcade.rewards.choices().back()
	var button: Button
	for candidate in arcade.hud._buttons:
		if candidate.get_meta("upgrade_id", "") == selected.id:
			button = candidate
			break
	if not _check(button != null, "the last offer has a pointer target"):
		return
	await _frames()
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	await _frames()
	_check(_upgrade_preview_matches(selected) and arcade.rewards.ranks == ranks and arcade.rewards.pending == pending,
		"pointing at an upgrade row previews it without spending the choice")
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = point
		click.global_position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		click.pressed = pressed
		root.push_input(click, true)
	await _frames()
	ranks[selected.id] = selected.rank
	_check(arcade.rewards.ranks == ranks and arcade.rewards.pending == pending - selected.gain,
		"clicking an upgrade row applies only the pointed-at offer")


func _send_upgrade_touch(button: Button, pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = button.get_global_rect().get_center()
	touch.pressed = pressed
	root.push_input(touch, true)


func _touch_upgrade_row(button: Button) -> void:
	_send_upgrade_touch(button, true)
	_send_upgrade_touch(button, false)
	await _frames()


func _check_upgrade_touch() -> void:
	var offers := arcade.rewards.choices()
	var ranks := arcade.rewards.ranks.duplicate()
	var pending := arcade.rewards.pending
	var first := arcade.hud._buttons[0]
	var second := arcade.hud._buttons[1]
	await _touch_upgrade_row(second)
	_check(_upgrade_preview_matches(offers[1]) and arcade.rewards.ranks == ranks and arcade.rewards.pending == pending,
		"a raw tap on a different upgrade previews without spending the choice")
	_send_upgrade_touch(second, true)
	app._handle_lifecycle_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	app._handle_lifecycle_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	app._handle_lifecycle_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await _tap(KEY_ENTER)
	_check(arcade.upgrade_touch_index == -1 and arcade.state == "upgrade" and arcade.rewards.pending == pending,
		"focus returning before app resume neither preserves the old touch nor accepts a draft")
	app._handle_lifecycle_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_send_upgrade_touch(second, false)
	await _touch_upgrade_row(second)
	_check(_upgrade_preview_matches(offers[1]) and arcade.rewards.pending == pending,
		"the interrupted release is ignored and a new tap previews the upgrade")
	Input.joy_connection_changed.emit(TEST_CONTROLLER, true)
	_send_upgrade_touch(second, true)
	Input.joy_connection_changed.emit(TEST_CONTROLLER, false)
	_send_upgrade_touch(second, false)
	_check(arcade.upgrade_touch_index == -1 and arcade.rewards.pending == pending
		and _upgrade_preview_matches(offers[1]) and root.gui_get_focus_owner() == second,
		"controller disconnect cancels the gesture and keeps the selected upgrade")
	await _touch_upgrade_row(first)
	await _touch_upgrade_row(second)
	_check(_upgrade_preview_matches(offers[1]) and arcade.rewards.ranks == ranks and arcade.rewards.pending == pending,
		"switching rows clears a previous touch confirmation")
	await _touch_upgrade_row(second)
	var selected: Dictionary = offers[1]
	ranks[selected.id] = selected.rank
	_check(arcade.rewards.ranks == ranks and arcade.rewards.pending == pending - selected.gain,
		"a second raw tap on the highlighted row takes that upgrade once")


func _check_controller_disconnect() -> void:
	Input.joy_connection_changed.emit(TEST_CONTROLLER, true)
	await _frames()
	_check(arcade.hud._controls_label.text.contains("Left stick Move"),
		"Survival Mode shows controller prompts before disconnect")
	Input.joy_connection_changed.emit(TEST_CONTROLLER, false)
	var paused_at := arcade.elapsed
	await _frames()
	var hint: String = arcade.router.disconnect_hint()
	var displayed := arcade.hud.find_children("*", "Label", true, false).any(func(label: Label) -> bool:
		return label.text == hint and label.is_visible_in_tree())
	_check(arcade.state == "pause" and arcade.elapsed == paused_at and displayed,
		"disconnect pauses the run and explains how to resume")
	_check(arcade.hud._controls_label.text.contains("WASD Move") and arcade.hud._pause_button.text == "Esc Pause",
		"the paused HUD shows keyboard controls after disconnect")
	await _tap(KEY_ENTER)
	_check(arcade.state == "run" and arcade.elapsed > paused_at,
		"keyboard confirm resumes the interrupted run")


func _check_pause_perks() -> void:
	var column := arcade.hud.find_child("BuildPerks", true, false)
	var displayed := false
	if column != null:
		for label: Label in column.find_children("*", "Label", true, false):
			for id: String in Rewards.PASSIVES:
				if not arcade.rewards.ranks.has(id) or label.text != Rewards.display_name(id):
					continue
				var rank := "Rank %d" % arcade.rewards.ranks[id]
				displayed = displayed or label.get_parent().find_children("*", "Label", true, false).any(
					func(sibling: Label) -> bool: return sibling.text == rank)
	_check(displayed, "pause lists an owned passive perk and its current rank together")


func _check_hot_sauce_status() -> void:
	arcade.banner = "Overtime warning"
	arcade.banner_time = 4.0
	arcade._add_drop(Arcade.Pickup.new(&"sauce", arcade.player, 1))
	await _frames()
	var status := arcade.hud.find_child("HotSauceStatus", true, false) as Label
	_check(arcade.sauce_time > 8.0 and status != null and status.is_visible_in_tree()
		and status.text.contains("9 s") and arcade.hud._notice.text == "Overtime warning",
		"the active Hot Sauce countdown stays visible alongside a competing banner")


func _check_discard_cancel(back: Key) -> void:
	await _tap(back)
	_check(arcade.state == "results" and arcade.run_earned < 0 and _offers("Discard and return to lobby")
		and _offers("Keep pending rewards")
		and not _offers("Retry saving rewards"), "Back opens explicit confirmation before discarding unpaid rewards")
	await _tap(back)
	_check(arcade.state == "results" and arcade.run_earned < 0 and _offers("Retry saving rewards")
		and arcade.profile.runs == 0, "Back cancels discard and leaves the unpaid result available to retry")


func _check_overlapping_goose_health() -> void:
	var first := arcade.horde.spawn(&"boss", Vector2(15, 0), 11, true)
	first.hp *= 0.1
	arcade._update_hud()
	_check(arcade.hud._boss_label.text == "Crowned goose" and is_equal_approx(arcade.hud._boss.value, 0.1),
		"the health bar shows the first crowned goose alone")
	var second := arcade.horde.spawn(&"boss", Vector2(-15, 0), 21, true)
	arcade._update_hud()
	var combined := (first.hp + second.hp) / (first.max_hp + second.max_hp)
	_check(arcade.hud._boss_label.text == "2 crowned geese · combined health"
		and is_equal_approx(arcade.hud._boss.value, combined), "overlapping crowned geese explicitly share a health bar")
	second.hp = 0.0
	arcade._collect_defeats()
	arcade._update_hud()
	_check(arcade.hud._boss_label.text == "Crowned goose" and is_equal_approx(arcade.hud._boss.value, 0.1),
		"defeating one goose leaves the survivor's health visible")


func _check_pot_attack_preview() -> void:
	for champion: bool in [false, true]:
		var horde := Arcade.Horde.new(42)
		var pot := horde.spawn(&"pot", Vector2.ZERO, 5, champion)
		pot.born = 1.0
		pot.spit_in = 0.0
		horde._tick_pot(pot, Vector2.DOWN, 64.0, 1.0 / 60.0)
		arcade.stage.sync(horde.mobs, [], Vector2(0, 8), Vector2.DOWN, 0.0, 1.0 / 60.0, false, false, true)
		var warnings: MultiMesh = arcade.stage.pools[&"warning"]
		var arrows: MultiMesh = arcade.stage.pools[&"warning_arrow"]
		var preview_count := warnings.visible_instance_count
		horde._tick_pot(pot, Vector2.DOWN, 64.0, 1.0)
		var expected := 3 if champion else 1
		_check(preview_count == expected and arrows.visible_instance_count == expected and horde.potshots.size() == expected,
			"the %s previews each direction it will fire" % ("champion pot" if champion else "regular pot"))


func _same_actor_appearance(source: StandardMaterial3D, material: StandardMaterial3D, aligned: bool) -> bool:
	if source == null or material == null: return false
	var emission_energy := 0.0 if aligned and not source.emission_enabled else source.emission_energy_multiplier
	return material.albedo_color == source.albedo_color \
		and material.albedo_texture == source.albedo_texture and material.texture_filter == source.texture_filter \
		and material.texture_repeat == source.texture_repeat and material.vertex_color_is_srgb == source.vertex_color_is_srgb \
		and material.cull_mode == source.cull_mode and material.shading_mode == source.shading_mode \
		and material.metallic == source.metallic and material.metallic_specular == source.metallic_specular \
		and material.roughness == source.roughness and material.emission == source.emission \
		and material.emission_enabled == (aligned or source.emission_enabled) \
		and material.emission_energy_multiplier == emission_energy


func _check_actor_material_copies() -> void:
	var source := StandardMaterial3D.new()
	source.albedo_texture = GradientTexture1D.new()
	source.albedo_color = Color("f7dfb0")
	source.roughness = 0.39
	source.metallic = 0.38
	source.emission = Color("4a4a4a")
	source.emission_energy_multiplier = 0.7
	var ordinary := ActorMaterials.with_vertex_colors(source, false)
	var aligned := ActorMaterials.with_vertex_colors(source, true)
	_check(ordinary != source and aligned != source and ordinary != aligned
		and ordinary.vertex_color_use_as_albedo and aligned.vertex_color_use_as_albedo
		and not source.vertex_color_use_as_albedo and not source.emission_enabled
		and _same_actor_appearance(source, ordinary, false) and _same_actor_appearance(source, aligned, true),
		"Mac alignment copies the material, preserves appearance and keeps non-emissive surfaces neutral")
	_check(ActorMaterials.with_vertex_colors(source, false) == ordinary
		and ActorMaterials.with_vertex_colors(source, true) == aligned,
		"actor and stand-in material copies can reuse the same resources")
	var gem := source.duplicate() as StandardMaterial3D
	gem.emission_enabled = true
	var aligned_gem := ActorMaterials.with_vertex_colors(gem, true)
	_check(aligned_gem != gem and aligned_gem.vertex_color_use_as_albedo
		and _same_actor_appearance(gem, aligned_gem, true) and not gem.vertex_color_use_as_albedo,
		"alignment retains the imported gem emission and leaves the original material intact")


func _check_champion_models() -> void:
	var stage := arcade.stage
	var horde := Arcade.Horde.new(42)
	var goose := horde.spawn(&"goose", Vector2(0, 3), 5, true)
	var pot := horde.spawn(&"pot", Vector2(3, 0), 5, true)
	var boss := horde.spawn(&"boss", Vector2(-3, 0), 10, true)
	horde.spawn(&"goose", Vector2(0, -3), 5)
	for mob: Arcade.Horde.Mob in horde.mobs: mob.born = 1.0
	goose.phase = Arcade.Horde.RUSH_ACTIVE_SECONDS + 0.02
	pot.spit_charge = 0.10
	pot.facing = Vector2.RIGHT
	boss.honk_charge = 0.20
	var delta := 1.0 / 60.0
	stage.sync(horde.mobs, [], Vector2.ZERO, Vector2.DOWN, 1.0, delta, false, false, true)
	var goose_visual: Node3D = stage.champion_visuals.get(goose)
	var pot_visual: Node3D = stage.champion_visuals.get(pot)
	var boss_visual: Node3D = stage.champion_visuals.get(boss)
	if not _check(goose_visual != null and pot_visual != null and boss_visual != null
			and stage.pools[&"goose"].visible_instance_count == 1,
			"all three champions use distinct models while an ordinary goose is still instanced"):
		return
	var same_materials := true
	var aligned := ActorMaterials.align_for_renderer()
	var models := {&"goose_champion": goose_visual, &"pot_champion": pot_visual, &"boss": boss_visual}
	for pool_id: StringName in models:
		var part: MeshInstance3D = models[pool_id].geometry
		var stand_in: Mesh = stage.pools[pool_id].mesh
		for surface in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(surface) as StandardMaterial3D
			var material := part.get_active_material(surface) as StandardMaterial3D
			same_materials = same_materials and material.vertex_color_use_as_albedo \
				and _same_actor_appearance(source, material, aligned) and stand_in.surface_get_material(surface) == material
	_check(same_materials, "the live champions and their stand-ins keep the same material appearance")
	_check(goose_visual.skeleton != null and boss_visual.skeleton != null
		and goose_visual.costume.rotation.x < -0.08 and pot_visual.costume.rotation.x < -0.10
		and boss_visual.costume.rotation.x < -0.08,
		"goose rush, pot spit and crowned honk each brace the imported models")
	_check(absf(stage.pools[&"goose_champion"].mesh.get_aabb().size.y - 2.18) < 0.015
		and absf(stage.pools[&"pot_champion"].mesh.get_aabb().size.y - 1.86) < 0.015
		and absf(stage.pools[&"boss"].mesh.get_aabb().size.y - 3.36) < 0.015,
		"the standing champion models match the approved heights")
	goose.phase = Arcade.Horde.RUSH_ACTIVE_SECONDS
	pot.spit_charge = delta * 0.5
	horde._move_mob(pot, pot.point + Vector2.UP * 8.0, delta)
	pot.flash = 0.13
	boss.honk_charge = 0.0
	boss.honk_hit = true
	stage.sync(horde.mobs, [], Vector2.ZERO, Vector2.DOWN, 1.05, delta, false, false, true)
	_check(goose_visual.costume.rotation.x > 0.15 and pot_visual.recoil_remaining > 0.0
		and pot_visual.geometry.material_overlay != null and boss_visual.recoil_remaining > 0.0,
		"rush, spit recoil, honk release and hits affect the rendered champions")
	_check(horde.potshots.size() == 3 and horde.potshots[1].heading.is_equal_approx(Vector2.RIGHT)
		and pot.facing.is_equal_approx(Vector2.UP) and is_equal_approx(pot_visual.rotation.y, PI * 0.5),
		"a pot champion recoils along its actual volley when movement retargets")
	goose.hp = 0.0
	horde.mobs.erase(goose)
	stage.sync(horde.mobs, [], Vector2.ZERO, Vector2.DOWN, 1.1, 0.05, false, false, true)
	_check(stage.champion_visuals.has(goose) and goose_visual.scale.x < 1.0,
		"a defeated champion falls briefly after its combat body is gone")
	for index in stage.MAX_RIGGED_CHAMPIONS:
		var late := horde.spawn(&"goose", Vector2(0.0, 5.0 + index), 20, true)
		late.born = 1.0
	stage.sync(horde.mobs, [], Vector2.ZERO, Vector2.DOWN, 1.5, 0.4, false, false, true)
	_check(not stage.champion_visuals.has(goose) and stage.champion_visuals.size() == stage.MAX_RIGGED_CHAMPIONS
		and stage.pools[&"goose_champion"].visible_instance_count == 2,
		"large overtime packs keep the approved model on a bounded animation budget")
	stage.sync([], [], Vector2.ZERO, Vector2.DOWN, 2.0, 0.4, false, false, true)

func _check_champion_budget() -> void:
	var stage := arcade.stage
	var horde := Arcade.Horde.new(42)
	for index in stage.MAX_RIGGED_CHAMPIONS - 1:
		horde.spawn(&"goose", Vector2(0, index * 0.3), 20, true)
	var west := horde.spawn(&"boss", Vector2(-6, 0), 20, true)
	var east := horde.spawn(&"boss", Vector2(6, 0), 20, true)
	for mob: Arcade.Horde.Mob in horde.mobs: mob.born = 1.0
	var delta := 1.0 / 60.0
	stage.sync(horde.mobs, [], Vector2(-0.09, 0.0), Vector2.DOWN, 2.0, delta, false, false, true)
	var incumbent: Node3D = stage.champion_visuals.get(west)
	var steady := incumbent != null
	for frame in 12:
		var point := Vector2(0.09 if frame % 2 == 0 else -0.09, 0.0)
		stage.sync(horde.mobs, [], point, Vector2.DOWN, 2.0 + frame * delta, delta, false, false, true)
		steady = steady and stage.champion_visuals.get(west) == incumbent and not stage.champion_visuals.has(east)
	_check(steady and stage.pools[&"boss"].visible_instance_count == 1,
		"small player movements keep the same champion rig at the animation budget boundary")
	stage.sync(horde.mobs, [], Vector2(1.5, 0.0), Vector2.DOWN, 2.3, delta, false, false, true)
	_check(stage.champion_visuals.has(east) and not stage.champion_visuals.has(west)
		and stage.champion_visuals.size() == stage.MAX_RIGGED_CHAMPIONS,
		"a clearly closer champion can still take the animation slot")
	stage.sync([], [], Vector2.ZERO, Vector2.DOWN, 2.5, delta, false, false, true)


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
	await _select(app.buttons, "Survival Mode")
	arcade = app.arcade
	if not _check(is_instance_valid(arcade) and arcade.state == "lobby" and not app.canvas.visible,
			"Survival Mode opens the lobby from the title"):
		return
	arcade.profile = Profile.new(profile_path)
	arcade.settings.volume = 0.0
	arcade.settings.bob = 1.0
	arcade.hud.show_lobby(arcade.profile.snapshot(), arcade.profile.shop())
	await _frames()
	await _check_locked_starter_navigation()
	seed(0x84A5)
	await _select(arcade.hud._buttons, "Start run")
	if not _check(arcade.state == "run" and arcade.arena.arena_name != "" and arcade.rewards.ranks == {"lantern": 1},
			"the lobby starts a generated arena with the default weapon"):
		return
	var mage_model := arcade.stage.mage.get_child(0) as Node3D
	var staff_flare := mage_model.find_child("StaffFlare", true, false) as MeshInstance3D
	var grip := staff_flare.get_parent().get_parent() as BoneAttachment3D if staff_flare != null else null
	_check(mage_model.scene_file_path == "res://assets/kaykit/Mage.glb" and grip != null and grip.bone_idx >= 0
		and not staff_flare.visible,
		"the survival run starts with the mage model and a staff attached to its rig")
	_check_actor_material_copies()
	var aligned := ActorMaterials.align_for_renderer()
	var matched := true
	for part: MeshInstance3D in mage_model.find_children("*", "MeshInstance3D", true, false):
		if part == staff_flare: continue
		for surface in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(surface) as StandardMaterial3D
			var material := part.get_active_material(surface) as StandardMaterial3D
			matched = matched and (material != source and material.vertex_color_use_as_albedo
				and _same_actor_appearance(source, material, true) if aligned else material == source)
	_check(matched and staff_flare != null and staff_flare.material_override.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA,
		"Mac alignment covers the Mage and staff but preserves the independent staff glow")
	_check(_crystal_hint_is_visible(), "the initial run HUD explains XP crystals immediately")
	await _check_controller_disconnect()

	await _tap(KEY_ESCAPE)
	var paused_at := arcade.elapsed
	await _frames(12)
	_check(arcade.state == "pause" and arcade.elapsed == paused_at, "pause freezes the run clock")
	await _select(arcade.hud._buttons, "End run")
	var early_payout := arcade.hud.find_child("EndRunPayout", true, false) as Label
	_check(early_payout != null and early_payout.text == "No tickets earned yet.",
		"ending before earning tickets previews the zero payout")
	await _tap(KEY_ESCAPE)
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
	_check(staff_flare != null and staff_flare.visible
		and arcade.stage.spells._traces.visible_instance_count > 0,
		"a normal hit pulses the mage staff and puts spell effects on the arena")
	_check(arcade.rewards.xp == 0 and arcade.rewards.level == 1, "a defeat grants no XP until its crystal is collected")
	while arcade.state == "run" and arcade.elapsed < 5.25:
		await physics_frame
	_check(arcade.rewards.xp == 0 and _crystal_hint_is_visible(),
		"the crystal hint stays visible beyond five seconds before the first pickup")
	if crystal != null:
		await _approach_gems(crystal)
		_check(crystal not in arcade.drops and (arcade.rewards.xp >= crystal.value or arcade.rewards.level > 1),
			"moving onto a crystal removes it and credits its XP")
		await _frames()
		_check(not _crystal_hint_is_visible(), "collecting the first crystal dismisses the opening hint")
	await _approach_gems()
	if not _check(arcade.state == "upgrade" and arcade.rewards.level == 2 and arcade.rewards.choices().size() == 3,
			"collecting early gems offers three choices at level two"):
		return
	await _check_upgrade_navigation()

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
	_check(arcade.stage.champion_visuals.has(boss),
		"the scheduled crowned goose renders with its royal model in a normal run")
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
	var previous_device: int = arcade.router.active_device
	var device := maxi(0, previous_device)
	_stick_y(device, 0.77)
	arcade.player = cache.point
	await _frames(24)
	if _check(arcade.state == "upgrade" and arcade.ticket_drops == cache.value,
			"collecting the champion cache grants tickets and a bonus upgrade"):
		_check(_upgrade_preview_matches(arcade.rewards.choices()[0]),
			"holding a movement tilt as the picker opens leaves focus on the first offer")
		_stick_y(device, 0.0)
		await _frames()
		_stick_y(device, 0.77)
		await _frames()
		_check(_upgrade_preview_matches(arcade.rewards.choices()[1]),
			"releasing and tilting the stick again moves the preview")
		_stick_y(device, 0.0)
		arcade.router.active_device = previous_device
		await _check_upgrade_pointer()
		if _check(arcade.state == "upgrade" and arcade.rewards.choices().size() >= 2,
				"the champion pickup leaves another banked draft to preview by touch"):
			await _check_upgrade_touch()
	else:
		_stick_y(device, 0.0)
		arcade.router.active_device = previous_device
	for index in 6:
		if arcade.state != "upgrade":
			break
		await _tap(KEY_ENTER)
	if not _check(arcade.state == "cashout" and arcade.profile.runs == 0,
			"the cache offers cash out or overtime after its upgrades"):
		return
	var overtime_at := arcade.elapsed
	await _select(arcade.hud._buttons, "Keep fighting")
	_check(arcade.state == "run" and arcade.elapsed > overtime_at and arcade.horde.wave > 10
		and is_equal_approx(arcade.bounty_deadline, overtime_at + Arcade.OVERTIME_BOUNTY_SECONDS)
		and arcade._run_objective().contains("Bounty"),
		"overtime continues the same arena and starts its timed bounty")

	await _check_hot_sauce_status()
	await _tap(KEY_ESCAPE)
	var bounty_paused_at := arcade.elapsed
	await _frames(12)
	_check(arcade.elapsed == bounty_paused_at and arcade.bounty_tickets == 0,
		"pausing freezes the active bounty clock")
	arcade.kills = arcade.bounty_start_kills + Arcade.OVERTIME_BOUNTY_KOS
	arcade.drops.append(Arcade.Pickup.new(&"ticket", arcade.player, 1))
	arcade.banner = "Overtime wave"
	arcade.banner_time = 3.0
	await _select(arcade.hud._buttons, "Resume run")
	_check(arcade.bounty_tickets == Arcade.OVERTIME_BOUNTY_TICKETS
		and arcade.hud._notice.text == "Overtime wave" and arcade.hud._objective.text.contains("Bounty complete"),
		"the timed bounty credits its bonus and announces it alongside a wave banner and pickup")
	await _tap(KEY_ESCAPE)
	_check_pause_perks()
	var projected := arcade._available_tickets()
	await _select(arcade.hud._buttons, "End run")
	_check(arcade.state == "pause" and arcade.profile.runs == 0, "ending a paused run asks for confirmation")
	var payout := arcade.hud.find_child("EndRunPayout", true, false) as Label
	_check(projected > 0 and payout != null and payout.text == "Bank %d tickets and end the run." % projected,
		"confirming an overtime stop previews the exact number of tickets")
	_check(DirAccess.make_dir_recursive_absolute(profile_path) == OK, "fixture blocks the profile publish")
	await _select(arcade.hud._buttons, "End run")
	_check(arcade.state == "results" and arcade.run_earned < 0 and arcade.profile.runs == 0
		and _offers("Retry saving rewards") and not _offers("New run"),
		"a failed profile publish keeps the reward pending before another run can start")
	await _check_discard_cancel(KEY_ESCAPE)
	await _tap(KEY_F8)
	await _check_discard_cancel(KEY_L)
	await _tap(KEY_F8)
	_check(DirAccess.remove_absolute(profile_path) == OK, "fixture unblocks the profile publish")
	await _select(arcade.hud._buttons, "Retry saving rewards")
	var awarded := arcade.run_earned
	_check(awarded == projected and awarded >= Profile.COSTS["cheese"] and arcade.profile.tickets == awarded
		and arcade.profile.settled_ticket_breakdown.bonus == Arcade.OVERTIME_BOUNTY_TICKETS
		and arcade.profile.runs == 1, "retry banks the previewed tickets and bounty with the completed run")
	_check(_offers("Play The Jam Orchard") and not _offers("Retry saving rewards"),
		"saved results offer the newly unlocked stage once the reward is banked")
	arcade.hud.action_requested.emit("save_rewards", null)
	var saved := Profile.new(profile_path)
	var saved_setup := arcade.run_setup.duplicate(true)
	_check(_offers("Retry seed") and saved.seed_record(saved_setup).get("runs") == 1,
		"settling a run unlocks exact retry and saves its matching record")
	_check(saved.tickets == awarded and saved.runs == 1 and is_equal_approx(saved.best_time, arcade.elapsed)
		and saved.best_kills == arcade.kills, "repeated save keeps one reward and records reload from disk")

	await _select(arcade.hud._buttons, "Back to lobby")
	await _select(arcade.hud._buttons, "Starter spells")
	var cheese_price: int = Profile.COSTS["cheese"]
	await _select(arcade.hud._buttons, "%d tickets" % cheese_price, "cheese")
	_check(arcade.profile.tickets == awarded - cheese_price and arcade.profile.starter == "cheese",
		"the prize counter buys and equips an alternate starter")
	await _select(arcade.hud._buttons, "Equip", "lantern")
	_check(arcade.profile.starter == "lantern", "the original starter can be re-equipped")
	await _select(arcade.hud._buttons, "Equip", "cheese")
	_check(Profile.new(profile_path).starter == "cheese", "equipped starter persists across profile reload")
	await _tap(KEY_ESCAPE)
	await _select(arcade.hud._buttons, "Records")
	_check(arcade.profile.last_seed_record().setup == saved_setup and _offers("Retry last seed · %08X" % int(saved_setup.seed)),
		"buying a starter leaves the prior seed setup and exact replay action intact")
	await _tap(KEY_ESCAPE)
	await _select(arcade.hud._buttons, "Start run")
	_check(arcade.state == "run" and arcade.rewards.ranks == {"cheese": 1} and arcade.kills == 0,
		"the next run starts fresh with the equipped weapon")
	_check_overlapping_goose_health()
	_check_pot_attack_preview()
	_check_champion_models()
	_check_champion_budget()
	await _tap(KEY_ESCAPE)
	await _select(arcade.hud._buttons, "End run")
	await _select(arcade.hud._buttons, "End run")
	await _select(arcade.hud._buttons, "Back to lobby")
	await _select(arcade.hud._buttons, "Start run")
	arcade.profile = Profile.new(discard_path)
	_check(DirAccess.make_dir_recursive_absolute(discard_path) == OK, "fixture blocks the second reward publish")
	arcade.health = 1
	var potshot := Arcade.Horde.Potshot.new()
	potshot.point = arcade.player
	potshot.heading = Vector2.RIGHT
	potshot.damage = 9
	arcade.horde.potshots.append(potshot)
	await _frames()
	var final_hit := arcade.hud.find_child("FinalHit", true, false) as Label
	_check(arcade.state == "results" and arcade.health == 0 and final_hit != null
		and final_hit.text == "Pot shot · Dash to deflect", "a fatal projectile names the final hit and how to counter it")
	await _select(arcade.hud._buttons, "Discard unsaved rewards")
	_check(arcade.state == "results" and arcade.run_earned < 0 and _offers("Keep pending rewards"),
		"discarding requires a separate confirmation")
	await _select(arcade.hud._buttons, "Discard and return to lobby")
	_check(arcade.state == "lobby" and arcade.profile.runs == 0 and arcade.profile.tickets == 0
		and Profile.new(profile_path).runs == 2, "confirming discard returns to the lobby without recording the run")
	await _select(arcade.hud._buttons, "Back to title")
	_check(app.arcade == null and app.modal == "Embervale 2" and app.canvas.visible and app.session == null,
		"back restores the title without starting or changing a campaign")
	var selected := root.gui_get_focus_owner() as Button
	_check(selected != null and selected.text == "Survival Mode", "back restores focus to Survival Mode")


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
		if offer.id == "lantern":
			_check(offer.gain == 4 and offer.description.contains("+24 damage") and offer.description.contains("3 mobs"),
				"a bundled weapon preview shows the damage and target count it will grant")
	if not _check(carried > 5 and not endless.is_empty() and endless.gain == carried,
			"an XP burst offers a way to spend all carried levels at once"):
		return
	_check(rewards.choose(endless.id) and rewards.ranks[endless.id] == carried and rewards.pending == 0,
		"choosing the bundled perk clears the draft backlog")
	var bonus := 5 * 12 + (carried - 5) * 4
	var actual := rewards.max_health() - 100 if endless.id == "seconds" else roundi((rewards.damage_multiplier() - 1.0) * 100)
	_check(actual == bonus and endless.description.contains(str(bonus)),
		"bundled endless ranks preview and apply the diminishing health or damage gains")


func _check_crystal_cap() -> void:
	var fixture := Arcade.new()
	for source_attracted: bool in [false, true]:
		fixture.drops.clear()
		var source := Arcade.Pickup.new(&"xp", Vector2(-4.0, 0), 1)
		var recipient := Arcade.Pickup.new(&"xp", Vector2(-5.25, 0), 1)
		source.attracted = source_attracted
		recipient.attracted = not source_attracted
		fixture._add_drop(source)
		fixture._add_drop(recipient)
		for index in Arcade.MAX_XP_DROPS - 2:
			var point := Vector2(-36.0 + 1.2 * (index % 15), -8.0 + 1.2 * floori(index / 15.0))
			fixture._add_drop(Arcade.Pickup.new(&"xp", point, 1))
		fixture._add_drop(Arcade.Pickup.new(&"xp", source.point + Vector2(0.2, 0), 3))
		_check(fixture.drops.size() == Arcade.MAX_XP_DROPS and source.value == 4,
			"a nearby crystal still joins the local stack at the field cap")
		var newest := Arcade.Pickup.new(&"xp", Vector2(32.0, 0), 3)
		fixture._add_drop(newest)
		var total := 0
		for drop in fixture.drops:
			total += drop.value
		_check(fixture.drops.size() == Arcade.MAX_XP_DROPS and newest in fixture.drops
			and newest.point == Vector2(32.0, 0) and total == Arcade.MAX_XP_DROPS + 6,
			"a capped field conserves XP and leaves the new crystal at its distant defeat")
		_check(source not in fixture.drops and recipient in fixture.drops and recipient.value == 5 and recipient.attracted,
			"consolidating older XP preserves attraction from either stack")
	fixture.free()


func _fill_treat_field(fixture: Arcade, kind: StringName, count: int) -> void:
	for index in count:
		var point := Vector2(-32.0 + index % 10, -8.0 + floori(index / 10.0))
		var drop := Arcade.Pickup.new(kind, point, 1)
		if kind == &"cache":
			drop.drafts = 2
		fixture._add_drop(drop)


func _treat_total(fixture: Arcade, kind: StringName, field: String) -> int:
	var total := 0
	for drop in fixture.drops:
		if drop.kind == kind:
			total += drop[field]
	return total


func _check_treat_cap() -> void:
	var fixture := Arcade.new()
	var cap := Arcade.MAX_TREAT_DROPS
	var earned_at := Vector2(32.0, 0.0)
	for old_food: int in [0, 1]:
		fixture.drops.clear()
		_fill_treat_field(fixture, &"ticket", cap - old_food)
		_fill_treat_field(fixture, &"feast", old_food)
		var feast := Arcade.Pickup.new(&"feast", earned_at, 1)
		fixture._add_drop(feast)
		_check(feast in fixture.drops and feast.point == earned_at and fixture.drops.size() == cap
			and _treat_total(fixture, &"ticket", "value") == cap - old_food
			and _treat_total(fixture, &"feast", "value") == old_food + 1,
			"a fresh feast stays at the defeat when a full field has %d older feasts" % old_food)
	fixture.drops.clear()
	_fill_treat_field(fixture, &"ticket", cap)
	var invitation := Arcade.Pickup.new(&"cache", earned_at, 5)
	invitation.invitation = true
	fixture._add_drop(invitation)
	var regular := Arcade.Pickup.new(&"cache", Vector2(23.0, 0.0), 1)
	fixture._add_drop(regular)
	_check(fixture.drops.size() == cap and invitation in fixture.drops and invitation.invitation
		and invitation.point == earned_at and invitation.value == 5 and invitation.drafts == 1
		and regular in fixture.drops and regular.point == Vector2(23.0, 0.0)
		and _treat_total(fixture, &"ticket", "value") == cap,
		"a protected boss invitation and a later regular cache both fit without deleting held tickets")
	fixture.drops.clear()
	_fill_treat_field(fixture, &"cache", cap)
	var cache_only_invite := Arcade.Pickup.new(&"cache", earned_at, 5)
	cache_only_invite.invitation = true
	fixture._add_drop(cache_only_invite)
	_check(fixture.drops.size() == cap and cache_only_invite in fixture.drops and cache_only_invite.point == earned_at
		and cache_only_invite.value == 5 and cache_only_invite.drafts == 1
		and _treat_total(fixture, &"cache", "value") == cap + 5 and _treat_total(fixture, &"cache", "drafts") == cap * 2 + 1,
		"a full field of caches preserves tickets and drafts without folding into the boss invitation")
	fixture.free()


func _check_damage_sources() -> void:
	var horde := Arcade.Horde.new(42)
	var skull := horde.spawn(&"skull", Vector2.ZERO, 11)
	skull.born = 1.0
	var boss := horde.spawn(&"boss", Vector2(0, 4), 11, true)
	boss.honk_hit = true
	var shot := Arcade.Horde.Potshot.new()
	shot.damage = boss.damage + 6
	horde.potshots.append(shot)
	_check(horde.contact_damage(Vector2.ZERO) == shot.damage and horde.last_impact_source == &"honk"
		and horde.potshots.is_empty(), "the honk beats contact and keeps priority over a tied pot shot")
	shot.damage += 1
	horde.potshots.append(shot)
	_check(horde.contact_damage(Vector2.ZERO) == shot.damage and horde.last_impact_source == &"potshot"
		and horde.potshots.is_empty(), "a strictly stronger projectile wins the same mixed hit")
	var charger := horde.spawn(&"goose", Vector2.ZERO, 11, true)
	charger.born = 1.0
	charger.phase = 0.2
	boss.honk_hit = false
	_check(horde.contact_damage(Vector2.ZERO) == charger.damage and horde.last_impact_source == &"goose_rush",
		"contact during an active goose rush names the charge")
	_check(horde.contact_damage(Vector2(30, 30)) == 0 and horde.last_impact_source == &"",
		"contact evaluation with no hit clears the previous source")


func _check_second_iteration_runtime() -> void:
	var fixture := Arcade.new()
	fixture.configure(Router.new(), {"volume": 0.0, "bob": 0.0}, scratch.path_join("tactics.json"))
	root.add_child(fixture)
	fixture.set_physics_process(false)
	fixture.start_run(541)
	fixture._collect(Arcade.Pickup.new(&"cache", Vector2.ZERO, 1))
	fixture._open_reward_menu()
	fixture.hud.action_requested.emit("cache_meal", null)
	_check(fixture.state == "upgrade" and fixture.rewards.pending == 1 and fixture.cache_drafts == 0,
		"at full HP the cache opens the draft directly and a stray meal action cannot waste it")
	fixture.start_run(541)
	fixture.health = 24
	var cache := Arcade.Pickup.new(&"cache", Vector2.ZERO, 2)
	cache.drafts = 2
	fixture._collect(cache)
	fixture.rewards.add_choice()
	fixture._open_reward_menu()
	_check(fixture.state == "upgrade" and fixture.ticket_drops == 2 and fixture.cache_drafts == 2,
		"the cache credits guaranteed tickets and waits behind an independent draft")
	fixture._choose_upgrade(fixture.rewards.choices()[0].id)
	var before_heal := fixture.health
	fixture.hud.action_requested.emit("cache_meal", null)
	fixture.hud.action_requested.emit("cache_draft", null)
	_check(fixture.state == "run" and fixture.health == mini(fixture.rewards.max_health(), before_heal + 70)
		and fixture.cache_drafts == 0 and fixture.rewards.pending == 0,
		"a merged cache meal heals once and spends all bundled drafts")
	fixture._collect(Arcade.Pickup.new(&"cache", Vector2.ZERO, 1))
	fixture._open_reward_menu()
	fixture.hud.action_requested.emit("cache_draft", null)
	_check(fixture.state == "upgrade" and fixture.rewards.pending == 1 and fixture.cache_drafts == 0,
		"the other cache action grants its draft and clears the choice")

	fixture.start_run(541)
	fixture.horde.next_spawn = 100.0
	fixture.cooldowns.lantern = 100.0
	var prey := fixture.horde.spawn(&"skull", Vector2(4, 0), 1)
	prey.born = 1.0
	prey.speed = 0.0
	fixture.rewards.ranks[Rewards.DASH_SPARK] = 2
	for position: float in [0.2, 0.3]:
		var projectile := Arcade.Horde.Potshot.new()
		projectile.point = Vector2(position, 0.0)
		fixture.horde.potshots.append(projectile)
	fixture._dash(Vector2.RIGHT)
	fixture.step(1.0 / 60.0, Vector2.ZERO)
	_check(fixture.dash_deflected and fixture.horde.potshots.size() == 1 and prey.hp > 0.0,
		"passing through a volley removes one shot before the dash lands")
	fixture.step(Arcade.DASH_DURATION, Vector2.ZERO)
	_check(fixture.horde.potshots.size() == 1 and fixture.spell_kills.get(Rewards.DASH_SPARK) == 1
		and fixture.spell_damage.get(Rewards.DASH_SPARK) == prey.max_hp,
		"the dash landing triggers one attributed Spark KO while leaving the second shot")

	fixture.start_run(541)
	fixture.player = Vector2(350, 470)
	fixture.elapsed = Arcade.FieldWard.OPENS_AT
	fixture.horde.next_spawn = 100.0
	fixture.horde.next_champion = 240.0
	fixture.step(0.01, Vector2.ZERO)
	_check(is_equal_approx(fixture.ward.point.distance_to(fixture.player), 18.0),
		"the timed ward opens within reach of a distant explorer")
	fixture.player = fixture.ward.point
	for tick in int(Arcade.FieldWard.HOLD_SECONDS) + 1:
		fixture.step(1.0, Vector2.ZERO)
	_check(fixture.ward.completed and fixture.ticket_drops == Arcade.FieldWard.TICKETS
		and fixture.drops.any(func(drop: Arcade.Pickup) -> bool: return drop.kind == &"feast"),
		"holding the ward grants its supplies and credits the tickets once")

	fixture.start_run(541, Profile.RELAXED)
	fixture._take_damage(24)
	_check(fixture.health == 84 and is_equal_approx(fixture.invulnerable, Arcade.RELAXED_RECOVERY)
		and not fixture.horde.crossfire, "Relaxed reduces damage and increases recovery on the Standard waves")
	fixture.start_run(541, Profile.SPECIALIST)
	_check(fixture.rewards.spell_limit == 3 and fixture.rewards.spell_count() == 1,
		"the Three-spell setup starts the real run with a capped draft")
	fixture.free()


func _check_exploration_runtime() -> void:
	var path := scratch.path_join("shrines.json")
	var game := Arcade.new()
	game.configure(Router.new(), {"volume": 0.0}, path)
	root.add_child(game)
	game.set_physics_process(false)
	game.start_run(193)
	var opening := game.run_setup.duplicate(true)
	var initial_sites := game.exploration.sites.duplicate(true)
	var first_draft := -1.0
	var farthest := 0.0
	# Take the first offered upgrade and follow the actual guide's destinations.
	for tick in 3600:
		if game.state == "upgrade":
			if first_draft < 0.0:
				first_draft = game.elapsed
				_check(game.kills < 10 and game._available_tickets() == 0,
					"the opening draft alone cannot farm tickets")
			game._choose_upgrade(game.rewards.choices()[0].id)
		elif game.state == "run":
			var site := game.exploration.nearest(game.player, true)
			var heading := Vector2.RIGHT if site.is_empty() else game.player.direction_to(site.point)
			game.step(1.0 / 60.0, heading)
			farthest = maxf(farthest, game.player.length())
		else:
			break
	_check(first_draft > 0 and first_draft < 5 and farthest > 100 and game.rewards.level > 2,
		"following the opening star and subsequent shrines carries the mage and XP well beyond the old rail")
	_check(game.exploration.hatched and game.exploration.count >= 3 and game.stage.gosling.is_finite()
		and game.spell_damage.get("gosling", 0.0) > 0.0 and game.ticket_drops >= Arcade.Exploration.EGG_TICKETS,
		"the third shrine leads to a golden egg, a fighting companion and bankable tickets")
	game._finish("You cashed out")
	var restored := Profile.new(path)
	_check(not restored.snapshot().stages[0].secret.is_empty() and restored.tickets == game.run_earned,
		"the stage discovery and tickets survive reload")
	game._start_setup(opening)
	_check(not game.exploration.hatched and game.exploration.sites == initial_sites
		and not game.stage.gosling.is_finite() and game.ticket_drops == 0,
		"exact retry restores seeded shrines but no temporary rewards")
	var rival := game.horde.spawn(&"goose", Vector2.LEFT * 10.02, 1, true)
	game._update_hud()
	rival.point = Vector2.LEFT * 9.98
	game._update_hud()
	_check(game.wayfinder.visible and game.wayfinder.accessibility_name.begins_with("Champion"),
		"crossing the edge of a champion encounter does not reverse the arrow toward a shrine")
	rival.point = Vector2.LEFT * 7.0
	game._update_hud()
	_check(not game.wayfinder.visible, "a close champion keeps the field clear of shrine arrows")
	game.horde.mobs.erase(rival)
	game.player = Vector2(-1040, 530)
	game.horde.next_spawn = INF
	var defeat := game.player + Vector2.LEFT * 5
	game.horde.spawn(&"goose", defeat, 1, true).hp = 0
	game._collect_defeats()
	_check(game.drops.size() == 2 and game.drops.all(func(drop): return drop.point == defeat),
		"XP and champion caches stay where the foe fell, even kilometres from spawn")
	game._update_hud()
	_check(game.wayfinder.visible and game.wayfinder.accessibility_name.begins_with("Cache"),
		"a newly dropped chest takes priority over the shrine arrow")
	var crown := game.horde.spawn(&"boss", game.player + Vector2.RIGHT * 16, 11, true)
	game._update_hud()
	_check(game.wayfinder.accessibility_name.begins_with("Crown"),
		"an offscreen Crown takes priority over loot")
	game.horde.mobs.erase(crown)
	game.step(1.0 / 60.0, Vector2.RIGHT)
	var far_shrine := game.exploration.nearest(game.player)
	game.player = far_shrine.point
	game.step(1.0 / 60.0, Vector2.ZERO)
	_check(game.drops.all(func(drop): return drop.kind != &"xp" or drop.attracted),
		"a shrine recalls XP left behind along the route")
	for region in 4:
		game.exploration = Arcade.Exploration.new(193, region)
		game.player = Vector2.ZERO
		var hunt := game.exploration
		for shrine in 3 + 2 * region:
			var point: Vector2 = hunt.nearest(game.player, true).point
			hunt.follow(point)
			_check(hunt.collect(point).kind != "relic", "the egg waits for the required shrines")
			game.player = point
		var egg := hunt.nearest(game.player, true)
		_check(egg.kind == "relic" and hunt.collect(egg.point).kind == "relic" and hunt.rank == 1,
			"each stage reveals its egg at the intended threshold")
		for shrine in 8:
			var point: Vector2 = hunt.nearest(game.player).point
			hunt.follow(point)
			hunt.collect(point)
			game.player = point
		_check(hunt.rank == 2 and hunt.hunt().contains("+50%"), "eight more shrines grow the companion")
		game.horde.mobs.clear()
		game.cooldowns.erase("gosling")
		game.health = 50
		game.elapsed = 0.0
		for i in 3:
			game.horde.spawn(&"pot", game.player + Vector2.RIGHT * (2.0 + i), 11, true).born = 1.0
		game._tick_gosling(0.1)
		var hits := game.horde.mobs.filter(func(mob): return mob.hp < mob.max_hp).size()
		var damage := game.horde.mobs[0].max_hp - game.horde.mobs[0].hp
		_check(hits == [3, 2, 3, 3][region] and game.health == (52 if region == 2 else 50)
			and is_equal_approx(damage, [42.0, 33.0, 48.0, 117.0][region]),
			"the grown companion uses the correct attacks, healing and champion damage in stage %d" % region)
	game.free()
	DirAccess.remove_absolute(path)


func _check_evolution_rules() -> void:
	var spread := Rewards.new(541)
	var focused := Rewards.new(541)
	for model: Rewards in [spread, focused]:
		for index in 6:
			model.add_choice()
		_check(model.choose("lantern") and model.evolved_spell == "lantern" and model.pending == 3
			and model.weapon("lantern").pattern == "nearest",
			"a bundled max-rank upgrade queues one fork before changing the spell")
	var rival := spread.choices()
	_check(rival == focused.choices() and rival.size() == 2 and rival[0].id == "wide_sweep"
		and rival[1].id == "focused_bolt" and rival[0].evolves == "lantern"
		and rival[0].description.contains("Gives up Focused Bolt"),
		"identical setups and draft actions produce the same ordered evolution preview")
	_check(spread.choose("wide_sweep") and focused.choose("focused_bolt")
		and spread.pending == 2 and focused.pending == 2 and not spread.choose("focused_bolt")
		and not focused.choose("wide_sweep"), "each evolution consumes one choice and closes the other for the run")
	_check(spread.choices() == focused.choices() and not spread.choices()[0].has("evolves"),
		"ordinary queued drafts resume with the same offers after either fork")

	var fixture := Arcade.new()
	fixture.configure(Router.new(), {"volume": 0.0, "bob": 0.0}, scratch.path_join("evolution-combat.json"))
	root.add_child(fixture)
	fixture.set_physics_process(false)
	fixture.start_run(541)
	var near := fixture.horde.spawn(&"goose", Vector2(4, 0), 11)
	var other := fixture.horde.spawn(&"goose", Vector2(0, -6), 11)
	var far := fixture.horde.spawn(&"goose", Vector2(20, 0), 11)
	for mob in [near, other, far]:
		mob.born = 1.0
	_check(fixture._fire("lantern", spread.weapon("lantern")) and near.hp < near.max_hp and other.hp < other.max_hp
		and far.hp == far.max_hp and fixture.stage.spells._casts.back().spell == "wide_sweep",
		"Wide Sweep damages the entire nearby group and projects a pulse effect")
	var damage: float = fixture.spell_damage.get("lantern", 0.0)
	_check(is_equal_approx(damage, near.max_hp - near.hp + other.max_hp - other.hp),
		"area damage is credited to the evolved spell across its targets")
	near.hp = 1.0
	fixture._hit("bell", near, 8.0, Vector2.ZERO, 0.0, 1.0)
	fixture._hit("lantern", near, 8.0, Vector2.ZERO, 0.0, 1.0)
	_check(fixture.spell_damage.get("bell") == 1.0 and fixture.spell_kills.get("bell") == 1
		and fixture.spell_damage.get("lantern") == damage and not fixture.spell_kills.has("lantern"),
		"overkill and a second hit do not inflate credited damage or KOs")
	fixture.horde.mobs.clear()
	var farther := fixture.horde.spawn(&"goose", Vector2(21, 0), 11)
	farther.born = 1.0
	fixture.horde.mobs.append(far)
	_check(fixture._fire("lantern", focused.weapon("lantern")) and far.hp < far.max_hp and farther.hp == farther.max_hp
		and fixture.stage.spells._casts.back().spell == "focused_bolt", "Focused Bolt reaches one enemy beyond the original range")
	fixture.bounty_deadline = 345.0
	fixture.elapsed = 345.01
	fixture.kills = Arcade.OVERTIME_BOUNTY_KOS
	fixture._check_bounty(1.0 / 60.0)
	_check(fixture.bounty_tickets == 0 and fixture._bounty_result().contains("expired"),
		"a target met after the deadline yields no bounty")
	fixture._start_setup(fixture.run_setup)
	_check(fixture.spell_damage.is_empty() and fixture.spell_kills.is_empty() and fixture.bounty_deadline == 0.0,
		"retrying the same seed clears spell credits and the overtime bounty")
	fixture.queue_free()


func _check_crossfire() -> void:
	var rules := Arcade.Horde
	var disabled := rules.new(193)
	var horde := rules.new(193, true)
	var start := rules.WAVE_SECONDS + rules.CROSSFIRE_START
	disabled.advance(0.0, start + rules.CROSSFIRE_WARNING + 0.1, Vector2.ZERO)
	horde.advance(0.0, rules.CROSSFIRE_START + rules.CROSSFIRE_WARNING, Vector2.ZERO)
	_check(disabled.lane_phase == rules.CrossfirePhase.OFF and horde.lane_phase == rules.CrossfirePhase.OFF,
		"standard runs never strike and Crossfire leaves the opening wave alone")
	horde.advance(0.0, start + 0.1, Vector2.ZERO)
	var heading: Vector2 = horde.lane_direction
	_check(horde.lane_phase == rules.CrossfirePhase.WARNING and is_equal_approx(horde.lane_seconds, 2.4)
		and horde.contact_damage(Vector2.ZERO) == 0, "Crossfire warns before damage and leaves the countdown visible")
	horde.advance(0.0, start + rules.CROSSFIRE_WARNING + 0.1, Vector2.ZERO)
	var outside := heading.orthogonal() * (rules.CROSSFIRE_HALF_WIDTH + 0.1)
	_check(horde.lane_phase == rules.CrossfirePhase.ACTIVE and horde.lane_direction.is_equal_approx(heading)
		and horde.contact_damage(Vector2.ZERO) == rules.CROSSFIRE_DAMAGE and horde.last_impact_source == &"crossfire"
		and horde.contact_damage(outside) == 0 and horde.contact_damage(heading.orthogonal() * 40) == 0,
		"the live lane matches its warning and a player on either side or the safe rim avoids damage")
	horde.advance(0.0, start + rules.CROSSFIRE_WARNING + rules.CROSSFIRE_ACTIVE + 0.1, Vector2.ZERO)
	_check(horde.lane_phase == rules.CrossfirePhase.OFF and horde.contact_damage(Vector2.ZERO) == 0,
		"the lane expires after one brief strike")
	horde.advance(0.0, start + rules.WAVE_SECONDS + 0.1, Vector2.ZERO)
	_check(horde.lane_phase == rules.CrossfirePhase.WARNING and not horde.lane_direction.is_equal_approx(heading),
		"the next wave warns along a different lane")


func _check_challenge_menus() -> void:
	var previous_size := root.content_scale_size
	root.content_scale_size = Vector2i(960, 540)
	app.settings.text_scale = 1.4
	await _select(app.buttons, "Survival Mode")
	arcade = app.arcade
	if arcade == null:
		root.content_scale_size = previous_size
		return
	arcade.profile = Profile.new(scratch.path_join("challenge.json"))
	arcade.settings.volume = 0.0
	arcade.settings.bob = 0.0
	arcade._show_lobby()
	await _frames()
	var launch := root.gui_get_focus_owner() as Button
	_check(launch != null and launch.text == "Start run", "Survival Mode retains default focus on a compact 140% lobby")
	await _select(arcade.hud._buttons, "Challenges")
	var challenge := root.gui_get_focus_owner() as Button
	_check(challenge != null and challenge.text == "Crossfire challenge"
		and root.get_visible_rect().encloses(challenge.get_global_rect()),
		"Crossfire is reachable from standard start without clipping")
	await _tap(KEY_ENTER)
	if not _check(arcade.state == "run" and arcade.run_setup.challenge == Profile.CROSSFIRE and arcade.horde.crossfire,
		"the opt-in lobby action starts the real Crossfire challenge"):
		root.content_scale_size = previous_size
		return
	var initial_setup := arcade.run_setup.duplicate(true)
	var initial_arena := arcade.arena.arena_name
	await _check_evolution_menu()
	# The lane fixture uses an unmodified starting health and a reset timer.
	arcade._start_setup(initial_setup)
	var rules := Arcade.Horde
	var lane_start := rules.WAVE_SECONDS + rules.CROSSFIRE_START
	arcade.elapsed = lane_start + 0.1
	await _frames()
	var lane: MultiMesh = arcade.stage.pools.crossfire
	var initial_lane := arcade.horde.lane_direction
	_check(lane.visible_instance_count == 1 + 2 * arcade.stage.LANE_DASHES
		and arcade.hud._lane_label.visible and arcade.hud._lane_label.text.contains("Leave lane"),
		"the real scene displays the dashed warning and readable countdown with motion and sound disabled")
	var warning_at := arcade.elapsed
	await _tap(KEY_ESCAPE)
	var paused_at := arcade.elapsed
	await _frames(12)
	_check(arcade.state == "pause" and arcade.elapsed == paused_at and paused_at - warning_at < 0.1,
		"pausing freezes the crossfire countdown")
	await _tap(KEY_ESCAPE)
	arcade.elapsed = lane_start + rules.CROSSFIRE_WARNING + 0.1
	await _frames()
	_check(lane.visible_instance_count == 3 and arcade.health == arcade.rewards.max_health() - rules.CROSSFIRE_DAMAGE
		and arcade.hud._lane_label.text == "Crossfire · lane live",
		"solid borders and the active status accompany actual damage in the lane")
	await _tap(KEY_ESCAPE)
	await _select(arcade.hud._buttons, "End run")
	var profile_path := scratch.path_join("challenge.json")
	var profile_owner := ""
	if OS.get_name() == "macOS":
		profile_owner = PublicationLock.acquire(profile_path)
		_check(not profile_owner.is_empty(), "the compact results fixture holds the live profile publication lock")
	await _select(arcade.hud._buttons, "End run")
	if not profile_owner.is_empty():
		await _check_pending_save_reason()
		PublicationLock.release(profile_path, profile_owner)
		await _select(arcade.hud._buttons, "Retry saving rewards")
		_check(arcade.hud.find_child("ArcadePendingSaveReason", true, false) == null,
			"retry success replaces the pending reason with the settled results")
	_check(arcade.state == "results" and arcade.profile.seed_record(initial_setup).get("runs") == 1,
		"ending the challenge banks one record for this exact seed and challenge setup")
	var first_result := root.gui_get_focus_owner() as Button
	_check(first_result != null and first_result.text == "New Crossfire run"
		and arcade.hud._buttons.all(func(button: Button) -> bool:
			return arcade.hud._results_scroll.is_ancestor_of(button) or root.get_visible_rect().encloses(button.get_global_rect())),
		"compact 140% results open with all fixed actions fully visible")
	await _tap(KEY_DOWN)
	var lobby := root.gui_get_focus_owner() as Button
	var lobby_rect := lobby.get_global_rect() if lobby != null else Rect2()
	await _tap(KEY_DOWN)
	_check(lobby != null and lobby.text == "Back to lobby" and root.gui_get_focus_owner() == lobby
		and arcade.hud._results_scroll.scroll_vertical > 0 and lobby.get_global_rect() == lobby_rect,
		"keyboard can scroll the recap from the fixed action row without moving the actions or focus")
	await _select(arcade.hud._buttons, "Retry seed")
	_check(arcade.state == "run" and arcade.run_setup == initial_setup and arcade.arena.arena_name == initial_arena
		and arcade.horde.lane_phase == rules.CrossfirePhase.OFF and arcade.health == 100,
		"Retry seed restores the same challenge, arena and starter on a fresh timeline")
	arcade.elapsed = lane_start + 0.1
	await _frames()
	_check(arcade.horde.lane_direction.is_equal_approx(initial_lane), "the first warning lane matches on exact retry")
	await _tap(KEY_ESCAPE)
	await _select(arcade.hud._buttons, "End run")
	await _select(arcade.hud._buttons, "End run")
	await _select(arcade.hud._buttons, "New Crossfire run")
	_check(arcade.state == "run" and arcade.run_setup.challenge == Profile.CROSSFIRE and arcade.horde.crossfire,
		"a new Crossfire run preserves the challenge rules")
	await _tap(KEY_ESCAPE)
	await _select(arcade.hud._buttons, "End run")
	await _select(arcade.hud._buttons, "End run")
	await _select(arcade.hud._buttons, "Back to lobby")
	await _select(arcade.hud._buttons, "Back to title")
	root.content_scale_size = previous_size


func _check_pending_save_reason() -> void:
	var reason := arcade.hud.find_child("ArcadePendingSaveReason", true, false) as Label
	var retry := root.gui_get_focus_owner() as Button
	if not _check(reason != null and retry != null and retry.text == "Retry saving rewards"
			and reason.text.contains("profile is busy") and root.get_visible_rect().encloses(reason.get_global_rect())
			and reason.get_parent() == retry.get_parent(),
			"compact 140% results show why saving is blocked beside the focused Retry button"):
		return
	var position := reason.get_global_rect()
	await _tap(KEY_DOWN)
	var discard := root.gui_get_focus_owner() as Button
	_check(discard != null and discard.text == "Discard unsaved rewards" and reason.get_global_rect() == position,
		"moving focus to the discard action leaves the save reason visible")
	await _tap(KEY_UP)
	await _tap(KEY_ENTER)
	reason = arcade.hud.find_child("ArcadePendingSaveReason", true, false) as Label
	_check(arcade.run_earned < 0 and arcade.profile.runs == 0 and reason != null
		and reason.get_global_rect() == position and root.get_visible_rect().encloses(reason.get_global_rect()),
		"retry while locked keeps rewards pending and the same reason visible")


func _check_evolution_menu() -> void:
	for index in 4:
		arcade.rewards.add_choice()
	arcade._show_upgrades()
	await _frames()
	for button in arcade.hud._buttons:
		if button.get_meta("upgrade_id") == "lantern":
			button.grab_focus()
			await _tap(KEY_ENTER)
			break
	var offers := arcade.rewards.choices()
	if not _check(arcade.state == "upgrade" and offers.size() == 2 and offers[0].has("evolves"),
		"the live rank picker immediately opens the evolution at the safe draft boundary"):
		return
	var second := arcade.hud._buttons[1]
	_check(root.get_visible_rect().encloses(second.get_global_rect()),
		"both evolution choices fit the compact 140%% picker (%s in %s)" % [
			second.get_global_rect(), root.get_visible_rect()])
	await _touch_upgrade_row(second)
	_check(_upgrade_preview_matches(offers[1]) and arcade.rewards.evolution.is_empty(),
		"touch previews the actual spell evolution without taking it")
	app._handle_lifecycle_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	app._handle_lifecycle_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await _touch_upgrade_row(second)
	_check(arcade.state == "upgrade" and arcade.rewards.evolution.is_empty(),
		"focus interruption clears the pending touch confirmation on the evolution")
	await _touch_upgrade_row(second)
	_check(arcade.state == "run" and arcade.rewards.evolution == "focused_bolt"
		and arcade.rewards.pending == 0, "a fresh touch confirmation takes the evolution exactly once")
	_check(arcade.hud._ability_label.text.contains("Focused Bolt 5"),
		"the live spell list updates immediately after evolution")


func _check_stale_profile() -> void:
	var shared_path := scratch.path_join("shared.json")
	var first := Profile.new(shared_path)
	var initial := first.finish_run(640.0, 60, 1, 15)
	var second := Profile.new(shared_path)
	_check(initial > 0 and first.purchase("cheese"), "the first profile buys a starter after the second profile opens")
	var added := second.finish_run(80.0, 0, 0, 0)
	var restored := Profile.new(shared_path)
	_check(added > 0 and restored.starter == "cheese" and "cheese" in restored.unlocked
		and restored.tickets == initial - Profile.COSTS.cheese + added and restored.runs == 2,
		"settling through a stale profile preserves another session's starter purchase")
	_check(first.purchase("bell") and second.equip("cheese"), "each session can update the shared profile")
	restored = Profile.new(shared_path)
	_check("bell" in restored.unlocked and restored.starter == "cheese" and restored.runs == 2,
		"equipping through a stale profile preserves the other session's unlock")
	if FileAccess.file_exists(shared_path):
		DirAccess.remove_absolute(shared_path)


func _check_seed_records() -> void:
	var path := scratch.path_join("seed-records.json")
	if not _check(DirAccess.make_dir_recursive_absolute(scratch) == OK, "fixture creates its isolated Arcade directory"):
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "tickets": 80, "runs": 7, "best_time": 350.0,
		"best_kills": 120, "unlocked": ["lantern", "cheese"], "starter": "cheese"}))
	file.close()
	var profile := CompetingProfile.new(path)
	var original := profile.run_setup(0xffffffff, Profile.STANDARD)
	_check(profile.tickets == 80 and profile.runs == 7 and profile.best_time == 350.0
		and profile.best_kills == 120 and profile.starter == "cheese" and profile.last_seed_record().is_empty()
		and Profile.can_retry(original), "legacy profile preserves wallet, lifetime records and starter with no seeded history")
	var competing := Profile.new(path)
	profile.after_temporary_write = func(): _check(competing.purchase("bell"),
		"the other profile publishes its starter purchase before settlement")
	_check(profile.finish_run(80.0, 9, 0, 0, original) == -1 and profile.seed_record(original).is_empty()
		and profile.runs == 7 and profile.tickets == 56 and profile.starter == "bell",
		"a competing write rejects both the run record and the reward")
	_check(profile.finish_run(80.0, 9, 0, 0, original) == 2, "retry settles the same setup after the other write")
	var restored := Profile.new(path)
	var record := restored.seed_record(original)
	_check(record.get("runs") == 1 and record.get("best_time") == 80.0 and record.get("best_kills") == 9
		and restored.runs == 8 and restored.tickets == 58 and restored.best_time == 350.0
		and restored.best_kills == 120 and restored.starter == "bell",
		"one atomic settlement migrates the profile and retains the competing purchase and lifetime records")

	var different_starter := restored.run_setup(0xffffffff, Profile.STANDARD)
	var challenge := restored.run_setup(0xffffffff, Profile.CROSSFIRE)
	var retired := original.duplicate(true)
	retired.rules = Profile.RULES_VERSION + 1
	_check(restored.finish_run(65.0, 11, 0, 0, original) >= 0
		and restored.finish_run(90.0, 5, 0, 0, different_starter) >= 0
		and restored.finish_run(100.0, 20, 0, 0, challenge) >= 0
		and restored.finish_run(110.0, 25, 0, 0, retired) >= 0,
		"seed aggregation accepts distinct loadouts, challenge rules and historical rules versions")
	restored = Profile.new(path)
	record = restored.seed_record(original)
	_check(record.runs == 2 and record.best_time == 80.0 and record.best_kills == 11
		and restored.seed_record(different_starter).best_time == 90.0 and restored.seed_record(challenge).best_time == 100.0
		and restored.last_seed_record().setup == retired and not Profile.can_retry(retired),
		"records keep independent bests for matching setups and retired rules remain readable")
	for seed_value in Profile.MAX_RECORDS:
		var setup := restored.run_setup(seed_value, Profile.STANDARD)
		restored.finish_run(40, 0, 0, 0, setup)
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(raw.seed_records.size() == Profile.MAX_RECORDS and restored.seed_record(original).is_empty()
		and restored.last_seed_record().setup.seed == Profile.MAX_RECORDS - 1 and restored.best_time == 350.0,
		"seed history evicts the least recently played setup without truncating lifetime bests")
	raw.version = 2
	raw.seed_records[0].setup.rules = 1.0
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()
	restored = Profile.new(path)
	var legacy_setup: Dictionary = restored.last_seed_record().get("setup", {})
	_check(restored.tickets == raw.tickets and legacy_setup.get("seed") == Profile.MAX_RECORDS - 1
		and legacy_setup.get("rules") == 1 and not Profile.can_retry(legacy_setup) and "cheese" in restored.unlocked,
		"version two migration keeps the wallet, unlocked starter and earlier-rules setup")
	var republished := restored.equip("cheese")
	var migrated: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(republished and migrated.version == Profile.VERSION and migrated.seed_records == raw.seed_records,
		"publishing the new schema retains the version two history")
	DirAccess.remove_absolute(path)


func _check_profile_recovery() -> void:
	var folder := scratch.path_join("profile-recovery")
	if not _check(DirAccess.make_dir_recursive_absolute(folder) == OK, "fixture creates an isolated profile directory"):
		return
	var path := folder.path_join("arcade.json")
	_check(Profile.new(path).notice.is_empty(), "a missing profile starts fresh without a warning")
	var original := '{"version":1,"tickets":123,"runs":7'.to_utf8_buffer()
	original.append_array(PackedByteArray([0, 255]))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(original)
	file.close()
	var damaged := RecoveryFixture.new(path)
	_check(damaged.notice.contains("starts fresh") and FileAccess.get_file_as_bytes(path) == original,
		"opening a malformed profile announces recovery and leaves the original bytes in place")
	damaged.block_archive = true
	_check(damaged.finish_run(80.0, 0, 0, 0) == -1 and damaged.runs == 0
		and FileAccess.get_file_as_bytes(path) == original,
		"a failed recovery copy cannot replace the original profile or settle the run")
	damaged.block_archive = false
	_check(damaged.finish_run(80.0, 0, 0, 0) == 2 and damaged.notice.contains("Started a fresh profile"),
		"retry archives the damage and saves the new run once")
	var archives := DirAccess.get_files_at(folder)
	archives = Array(archives).filter(func(name: String) -> bool: return name.ends_with(".recovery"))
	_check(archives.size() == 1 and FileAccess.get_file_as_bytes(folder.path_join(archives[0])) == original,
		"the recovery sibling preserves every original byte")
	var restored := Profile.new(path)
	_check(restored.notice.is_empty() and restored.tickets == 2 and restored.runs == 1,
		"the rebuilt profile reloads the newly saved run")
	var future_path := folder.path_join("future.json")
	var future := JSON.stringify({"version": Profile.VERSION + 1, "tickets": 123}).to_utf8_buffer()
	file = FileAccess.open(future_path, FileAccess.WRITE)
	file.store_buffer(future)
	file.close()
	var newer := Profile.new(future_path)
	_check(newer.notice.contains("newer game version") and newer.finish_run(80.0, 0, 0, 0) == -1
		and FileAccess.get_file_as_bytes(future_path) == future,
		"a newer profile warns before play and refuses to overwrite its data when banking")
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)


func _run() -> void:
	_check_upgrade_burst()
	_check_crystal_cap()
	_check_treat_cap()
	_check_damage_sources()
	_check_second_iteration_runtime()
	_check_exploration_runtime()
	_check_evolution_rules()
	_check_crossfire()
	_check_stale_profile()
	_check_seed_records()
	_check_profile_recovery()
	await _play()
	if is_instance_valid(app) and app.arcade == null:
		await _check_challenge_menus()
	if is_instance_valid(app):
		app.queue_free()
		await process_frame
	if FileAccess.file_exists(profile_path) or DirAccess.dir_exists_absolute(profile_path):
		DirAccess.remove_absolute(profile_path)
	if FileAccess.file_exists(discard_path) or DirAccess.dir_exists_absolute(discard_path):
		DirAccess.remove_absolute(discard_path)
	if DirAccess.dir_exists_absolute(scratch):
		DirAccess.remove_absolute(scratch)
	print("Arcade · %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
