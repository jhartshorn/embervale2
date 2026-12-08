extends SceneTree

const District = preload("res://src/app/main.gd")
const Campaign = preload("res://src/app/campaign_app.gd")
const Store = preload("res://src/save/store.gd")
const CampaignStore = preload("res://src/save/campaign_store.gd")
const Progression = preload("res://src/game/progression.gd")

class HudDistrict extends District:
	func _load_settings() -> void: settings.volume = 0.0
	func _save_settings() -> void: pass

class HudCampaign extends Campaign:
	func _load_settings() -> void: settings.volume = 0.0
	func _save_settings() -> void: pass

class FailingStore extends Store:
	var fail_write := false
	func save_session(session: RefCounted, slot: String) -> bool:
		if fail_write:
			error = "Injected training write failure."
			return false
		return super.save_session(session, slot)

class FailingCampaignStore extends CampaignStore:
	var fail_write := false
	func save_session(session: RefCounted, slot: String) -> bool:
		if fail_write:
			error = "Injected training write failure."
			return false
		return super.save_session(session, slot)

var checks := 0
var failures: Array[String] = []
var app: Node
var cache := OS.get_cache_dir().path_join("embervale-combat-hud-%d" % OS.get_process_id())

func _initialize() -> void: call_deferred("run")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(description)
		printerr("FAIL · " + description)

func frames(count: int = 5) -> void:
	for i in count: await physics_frame
	await process_frame
	await process_frame
	if app.system_paused: app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)

func key_state(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(key: Key) -> void:
	for down: bool in [true, false]: key_state(key, down)
	await frames()

func tap_joy(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = maxi(app.router.active_device, 0)
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await frames()

func choose(contents: Array[Button], text: String, key: Key = KEY_ENTER) -> void:
	for button in contents:
		if button.text != text: continue
		button.grab_focus()
		await tap(key)
		return
	check(false, "menu offers " + text)

func capture(title: String) -> void:
	if DisplayServer.get_name() == "headless" or not "--capture-combat-hud" in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("build/combat-hud-" + title + ".png") == OK,
		"captures " + title)

func label_in(parent: Control, text: String) -> bool:
	return parent.find_children("*", "Label", true, false).any(func(node): return node.text.contains(text))

func visit_district() -> void:
	app = HudDistrict.new()
	root.add_child(app)
	await frames()
	app.store = FailingStore.new(cache.path_join("district"))
	app._begin()
	await frames(15)
	check(app.combat_hud.is_visible_in_tree()
		and app.combat_hud.resource_title.text == "Focus"
		and app.combat_hud.meter.value == 100,
		"full Fighter focus remains visible under hearts")
	check(app.combat_hud.quick_control.text == "X / LMB Quick"
		and app.combat_hud.special_control.text == "Q Special",
		"default keyboard quick and special hints")
	await capture("fighter-full")
	app.session.data.stamina = 5
	app.session.data.last_resource_spend = app.session.data.tick
	await frames()
	check(not app.combat_hud.special_available
		and app.combat_hud.special_control.get_theme_color("font_color") != app.combat_hud.quick_control.get_theme_color("font_color"),
		"low Focus dims only Special")
	app.settings.keys = {"heavy": KEY_U}
	await frames()
	check(app.combat_hud.special_control.text == "U Special", "remapped special gets a matching live hint")
	await tap(KEY_I)
	check(not app.combat_hud.is_visible_in_tree(), "inventory hides the district combat HUD")
	await tap(KEY_BRACKETRIGHT)
	check(app.modal == "character"
		and label_in(app.modal_root, "Heavy cleave"),
		"keyboard reaches the summary and fighter moves")
	app.session.data.progression.xp = Progression.xp_for_level(2)
	app.session.data.checks.reeve = {"roll": 12, "modifier": 1}
	await choose(app.menu_buttons, "Character details")
	check(app.modal == "character_details"
		and app.menu_buttons.size() == 6
		and label_in(app.modal_root, "Strength  15  (+2)"),
		"six numeric scores and six choices appear only in details")
	check(app.page_scroll.scroll_vertical == 0
		and app.menu_buttons.all(func(button): return button.size.x > 120.0 and button.size.y < 80.0),
		"details initial focus keeps top visible and training buttons fit")
	check(label_in(app.modal_root, "Guard cost 12 → 10")
		and label_in(app.modal_root, "No immediate effect. The modifier rises at 16."),
		"details previews an immediate guard change and the next Constitution breakpoint")
	check(label_in(app.modal_root, "150/450 XP")
		and label_in(app.modal_root, "d20 12 +1 = 13 against 13"),
		"details shows earned XP, next threshold and stored check")
	await capture("details")
	app.settings.text_scale = 1.4
	app._theme()
	app._character_details()
	await frames()
	check(app.page_scroll.scroll_vertical == 0
		and app.menu_buttons.all(func(button): return button.size.x > 150.0 and button.size.y < 100.0),
		"large text leaves the initial XP and training buttons reachable")
	await capture("details-large")
	app.settings.text_scale = 1.0
	app._theme()
	app._character_details()
	await frames()
	app.store.fail_write = true
	await choose(app.menu_buttons, "Raise Dexterity")
	check(app.session.data.progression.attributes.dex == 11
		and Progression.unspent(app.session.data.progression, "Fighter") == 1
		and label_in(app.modal_root, "Injected training write failure"),
		"failed district training restores score and point")
	app.store.fail_write = false
	await tap(KEY_F8)
	await choose(app.menu_buttons, "Raise Dexterity", KEY_K)
	check(app.session.data.progression.attributes.dex == 12
		and app.menu_buttons.is_empty(),
		"emulated controller allocates final point")
	var restored = app.store.load_session(app.slot)
	check(restored != null
		and restored.data.progression.attributes.dex == 12,
		"trained district score persists to checkpoint")
	await tap(KEY_L)
	check(app.modal == "character", "controller Back returns to character summary")
	app._close()
	app.settings.text_scale = 1.4
	app._new_world("00000001", "Mage", true)
	app.session.data.max_hearts = 20
	app.session.data.hp = 72
	app.session.data.magicka = 31
	app.session.data.last_resource_spend = app.session.data.tick
	await frames(10)
	check(app.combat_hud.resource_title.text == "Mana"
		and app.combat_hud.meter.value == 31,
		"Mage Mana bar reflects resource amount")
	check(app.combat_hud.quick_control.text == "X Quick"
		and app.combat_hud.special_control.text == "Y Special"
		and app.combat_hud.quick_control.get_theme_font_size("font_size") == 25,
		"controller can read both bindings with increased text")
	check(app.hearts.get_global_rect().end.y <= app.combat_hud.get_global_rect().position.y,
		"twenty hearts leave two rows above the meter")
	await capture("mage-large")
	app.queue_free()
	await process_frame

func visit_overland() -> void:
	app = HudCampaign.new()
	root.add_child(app)
	await frames()
	app.store = FailingCampaignStore.new(cache.path_join("campaign"))
	app.chosen_calling = "Mage"
	app._begin()
	await frames(15)
	check(app.combat_hud.is_visible_in_tree()
		and app.combat_hud.resource_title.text == "Mana"
		and app.combat_hud.meter.value == 100,
		"overland keeps full Mana readable")
	await capture("overland")
	await tap(KEY_I)
	check(not app.combat_hud.is_visible_in_tree(), "supplies hides overland combat HUD")
	await choose(app.buttons, "Character")
	check(label_in(app.panel, "Charged bolt"), "overland inventory opens shared summary")
	app.session.data.progression.xp = Progression.xp_for_level(2)
	app._character_menu(app._inventory_menu)
	await frames()
	check(label_in(app.panel, "Training available")
		and not label_in(app.panel, "150/450 XP"),
		"plain training signal in summary without exposing XP")
	await choose(app.buttons, "Character details")
	check(app.buttons.size() == 6
		and label_in(app.panel, "Intelligence  15  (+2)"),
		"overland pulls Mage scores from the shared progression record")
	check(label_in(app.panel, "Ward duration 3.0 s → 3.5 s")
		and label_in(app.panel, "Charged bolt damage 36 → 38"),
		"Mage previews the actual Ward and bolt improvements")
	check(app.menu_scroll.scroll_vertical == 0, "overland details keeps XP at top when opening")
	check(label_in(app.panel, "24 Mana")
		and label_in(app.panel, "18 Mana"),
		"optional details show actual special and ability costs")
	app.store.fail_write = true
	await choose(app.buttons, "Raise Intelligence")
	check(app.session.data.progression.attributes.int == 15
		and Progression.unspent(app.session.data.progression, "Mage") == 1
		and label_in(app.panel, "Injected training write failure"),
		"failed overland training restores score and point")
	app.store.fail_write = false
	await choose(app.buttons, "Raise Intelligence")
	var restored = app.store.load_session(app.slot)
	check(restored != null and restored.data.progression.attributes.int == 16, "overland checkpoints attribute allocation")
	await tap(KEY_ESCAPE)
	check(app.modal == "Character", "overland details returns to its summary")
	app.session.data.progression.xp = Progression.xp_for_level(3)
	app._character_menu(app._inventory_menu)
	await frames()
	await choose(app.buttons, "Build endurance")
	var guided = app.store.load_session(app.slot)
	check(app.modal == "Character"
		and label_in(app.panel, "Constitution increased")
		and guided != null and guided.data.progression.attributes.con == 12,
		"guided training spends and saves a point without opening details")
	app.queue_free()
	await process_frame

func visit_inline_district() -> void:
	app = HudCampaign.new()
	root.add_child(app)
	await frames()
	app.store = FailingCampaignStore.new(cache.path_join("inline-district"))
	app.chosen_calling = "Mage"
	app._begin(Campaign.CampaignSession.PRIMARY_GEOGRAPHY)
	await frames(15)
	var district: Node = app.district
	check(district.inline_surface and app.world.player.safe_to_save(), "training and dialogue run on the continuous campaign surface")
	check(app.main_quest_marker().get("id") == "dawn_alarm", "the Mage guidance fixture begins before ringing the alarm")
	await check_yard_lessons("Mana")
	var state: Dictionary = district.session.data
	state.progression.xp = Progression.xp_for_level(2)
	var original_hearts: int = state.max_hearts
	district._character_details()
	await frames()
	app.store.fail_write = true
	await choose(district.menu_buttons, "Raise Constitution")
	check(is_same(app.session.data.district.state, district.session.data)
		and label_in(district.modal_root, "Injected training write failure"),
		"failed inline training retains the live district checkpoint")
	district._close()
	var tick: int = app.session.data.tick
	await frames()
	check(app.session.data.tick > tick and app.session.data.max_hearts == original_hearts
		and Progression.score(app.session.data.progression, "con") == 11
		and Progression.unspent(app.session.data.progression, "Mage") == 1,
		"resuming after failed inline training preserves the heart capacity, score and point")
	app.store.fail_write = false
	district._character_details()
	await frames()
	await choose(district.menu_buttons, "Raise Constitution")
	district._close()
	await frames()
	var restored: RefCounted = app.store.load_session(app.slot)
	check(restored != null and restored.data.max_hearts == original_hearts + 1
		and Progression.score(restored.data.progression, "con") == 12,
		"retrying inline training writes one Constitution point and one heart")

	Progression.award_milestone(district.session.data.progression, "inn_defence")
	app.store.fail_write = true
	district._character_menu(1)
	await choose(district.menu_buttons, "Use Quick ward")
	check(district.session.data.selected_ability == 0 and not district.session.data.progression.has("technique"),
		"a rejected technique checkpoint preserves both the live slot and the starter technique")
	app.store.fail_write = false
	district._character_menu(1)
	await choose(district.menu_buttons, "Use Quick ward")
	var saved_technique: RefCounted = app.store.load_session(app.slot)
	check(saved_technique != null and saved_technique.data.selected_ability == 1
		and saved_technique.data.progression.get("technique") == "quick_ward",
		"equipping Quick ward publishes the technique and its equipped slot together")
	district._close()
	await frames()
	await tap(KEY_F)
	check(app.world.player.combat_name("ability") == "Quick ward" and app.world.player.ward_ticks > 0
		and app.world.player.ward_ticks <= 108 and app.session.data.magicka == 89,
		"the selected Mage technique is used through the ordinary ability action")
	var coin: int = district.session.data.coin
	district._dialogue("innkeeper")
	app.store.fail_write = true
	await choose(district.menu_buttons, "Buy a stone draught · 10 gold")
	check(district.session.data.coin == coin and Campaign.Loot.draught_count(district.session.data, "stone_draught") == 0,
		"a rejected purchase preserves gold and the empty pouch")
	app.store.fail_write = false
	await choose(district.menu_buttons, "Buy a stone draught · 10 gold")
	check(district.session.data.coin == coin - 10 and district.session.data.loot.draughts.stone_draught == 1,
		"retrying buys one draught for the advertised price")
	district._close()
	await frames()

	var evidence: Dictionary = district.session.data.evidence.duplicate(true)
	district._dialogue("reeve")
	app.store.fail_write = true
	district._execute("persuade")
	check(is_same(app.session.data.district.state, district.session.data)
		and not district.session.data.checks.has("reeve"),
		"failed inline persuasion retains the live district checkpoint without recording a roll")
	district._close()
	tick = app.session.data.tick
	await frames()
	check(app.session.data.tick > tick and not district.session.data.checks.has("reeve")
		and district.session.data.evidence == evidence,
		"resuming after failed inline persuasion leaves the roll and evidence unrecorded")
	app.store.fail_write = false
	district._dialogue("reeve")
	district._execute("persuade")
	district._close()
	await frames()
	restored = app.store.load_session(app.slot)
	var roll: Dictionary = district.session.data.checks.get("reeve", {})
	var saved_roll: Dictionary = restored.data.district.state.checks.get("reeve", {}) if restored != null else {}
	check(not roll.is_empty() and not saved_roll.is_empty()
		and int(saved_roll.roll) == int(roll.roll) and int(saved_roll.modifier) == int(roll.modifier),
		"retrying inline persuasion persists its first roll")
	district._close()
	await frames()
	var serial: int = app.session.data.attack_serial
	await tap(KEY_X)
	if app.session.data.attack_serial == serial: await tap(KEY_X)
	check(app.session.data.attack_serial == serial + 1 and not app.world.player.attack_heavy,
		"the default quick key starts the ordinary campaign attack")
	await frames(45)
	var avatar: CharacterBody3D = app.world.player
	var hp: int = app.session.data.hp
	key_state(KEY_TAB, true)
	await frames(2)
	avatar.receive_damage(4, avatar.global_position - avatar.global_basis.z * 2.0)
	check(app.router.guard_held and avatar.guard_flash_ticks == 10 and app.session.data.hp < hp,
		"the held keyboard key blocks a frontal hit in the ordinary campaign")
	app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await frames()
	check(not app.router.guard_held, "focus loss clears keyboard guard even before a release")
	key_state(KEY_TAB, false)
	app.queue_free()
	await process_frame

func check_yard_lessons(resource: String) -> void:
	var previous_view := root.content_scale_size
	root.content_scale_size = Vector2i(960, 540)
	app.settings.text_scale = 1.4
	for binding in [["primary", KEY_U], ["guard", KEY_N]]:
		app.router.pending_rebind = binding[0]
		var candidate := InputEventKey.new()
		candidate.physical_keycode = binding[1]
		candidate.pressed = true
		check(app.router.parse(candidate, true) == "rebind_candidate" and app.router.confirm_rebind() == binding[0],
			"the lesson fixture remaps " + binding[0])
	var lesson_stage: int = app.opening_lesson
	await tap(KEY_ESCAPE)
	await choose(app.buttons, "Yard combat lessons")
	if app.modal != "Yard combat lessons":
		root.content_scale_size = previous_view
		return
	var tick: int = app.session.data.tick
	check(label_in(app.panel, "Keyboard/mouse  ·  U / LMB\nController  ·  X")
		and label_in(app.panel, "Keyboard/mouse  ·  N / RMB\nController  ·  L2")
		and label_in(app.panel, resource + " refills") and label_in(app.panel, "follow the gold guide"),
		"the pause reference labels both control layouts and includes the resource and continuation")
	var topics: Array[Node] = app.panel.find_children("*", "Label", true, false).filter(func(node):
		return node.text.contains("Quick attack.") or node.text.contains("Guard while") or node.text.contains("refills"))
	check(root.get_visible_rect().size == Vector2(960, 540) and topics.size() == 3 and topics.all(func(node):
		return (node.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and node.get_theme_font_size("font_size") == 42
			and node.size.x <= app.menu_scroll.size.x)), "all three 140% lesson rows wrap within the compact panel")
	check(app.menu_back.text == "Esc  Back", "the lesson footer initially follows the keyboard")
	check(app._yard_lesson_text(0, resource).begins_with("U / LMB  Quick attack"),
		"the live lesson text follows the remapped keyboard and mouse")
	var topic_text := topics.map(func(node): return node.text)
	await tap_joy(JOY_BUTTON_DPAD_DOWN)
	check(app.menu_back.text == "B  Back" and app.menu_scroll.scroll_vertical > 0
		and topics.map(func(node): return node.text) == topic_text,
		"the D-pad scrolls the lesson and switches the footer while both bindings stay visible in the reference")
	check(app._yard_lesson_text(0, resource).begins_with("X  Quick attack"),
		"the live lesson text follows the current controller layout")
	check(paused and app.session.data.tick == tick and app.opening_lesson == lesson_stage,
		"reading the lessons advances neither the clock nor the field lesson")
	await tap_joy(JOY_BUTTON_B)
	var focus := root.gui_get_focus_owner() as Button
	check(app.modal == "Paused" and focus != null and focus.text == "Yard combat lessons",
		"controller Back restores focus to the lesson row in the pause menu")
	await tap(KEY_ESCAPE)
	check(app.playing(), "leaving the pause menu resumes the current world")
	app.router.reset_bindings()
	app.settings.text_scale = 1.0
	root.content_scale_size = previous_view


func visit_after_yard() -> void:
	app = HudCampaign.new()
	root.add_child(app)
	await frames()
	app.store = FailingCampaignStore.new(cache.path_join("after-yard"))
	app.chosen_calling = "Fighter"
	app._begin(Campaign.CampaignSession.PRIMARY_GEOGRAPHY, "00000000")
	await frames(15)
	# Stage the completed yard so this fixture only exercises recall and return.
	var district: Node = app.district
	check(district.session.dawn_opening_action("dawn_alarm").accepted, "the Fighter can start the yard fight")
	district.session.data.enemy_hp["dawn/raider"] = 0
	district.session.data.kills["dawn/raider"] = true
	check(district.session.dawn_opening_action("dawn_ward").accepted, "the Fighter fixture advances beyond the ward")
	app.opening_lesson = 3
	await frames()
	check(not app.opening_tip.get_parent().visible, "the timed field prompt is no longer available")
	await check_yard_lessons("Focus")
	app.queue_free()
	await process_frame


func check_field_prompt_layout() -> void:
	var previous_view := root.content_scale_size
	root.content_scale_size = Vector2i(960, 540)
	app = HudCampaign.new()
	root.add_child(app)
	app.set_process(false)
	app.hud_root.show()
	var pause_label: Label = app.pause_hint
	pause_label.add_theme_font_size_override("font_size", 36)
	pause_label.text = "%s  Pause" % app.router.hint("pause")
	var pause_card := pause_label.get_parent() as Control
	var target := {"id": "carter", "kind": "npc", "title": "Hale · Carter"}
	var hint: Label = app.interaction_hint
	var card := hint.get_parent() as Control
	app._update_interaction_hint(target)
	await frames()
	var regular_width := hint.custom_minimum_size.x

	hint.add_theme_font_size_override("font_size", 39)
	app._update_interaction_hint(target)
	await frames()
	check(hint.text == "E  Speak to Hale · Carter" and hint.custom_minimum_size.x > regular_width,
		"the named prompt remeasures the same target when the font size increases")
	check(not card.get_global_rect().intersects(pause_card.get_global_rect()),
		"the larger name stays clear of the Pause cue")
	root.content_scale_size = Vector2i(1280, 720)
	app._update_interaction_hint(target)
	await frames()
	check(is_equal_approx(card.get_global_rect().end.y, root.get_visible_rect().end.y - 24.0),
		"widening the viewport restores the bottom margin with the same prompt and font size")
	root.content_scale_size = Vector2i(960, 540)
	target.title = "Hale of Wayfarer’s Rest · Supply carter"
	app._update_interaction_hint(target)
	await frames()
	var compact := root.get_visible_rect()
	var prompt := card.get_global_rect()
	check(hint.get_line_count() > 1 and compact.encloses(prompt) and compact.encloses(hint.get_global_rect())
		and is_equal_approx(prompt.get_center().x, compact.get_center().x),
		"the wrapped 140% prompt and text stay centered inside the compact viewport")
	check(prompt.end.y <= pause_card.get_global_rect().position.y - 8.0,
		"the wide optional prompt clears the actual Pause hint by a gutter")

	var notice := (app.get("notification") as Label).get_parent() as Control
	app.toast("Watch the alarm in the inn yard.")
	notice.show()
	await frames()
	check(notice.get_global_rect().end.y < prompt.position.y,
		"a story notice stays above the expanded optional prompt")

	root.content_scale_size = Vector2i(720, 405)
	app._update_interaction_hint(target)
	await frames()
	var resized := root.get_visible_rect()
	check(resized.encloses(card.get_global_rect()) and resized.encloses(hint.get_global_rect())
		and is_equal_approx(card.get_global_rect().get_center().x, resized.get_center().x)
		and not card.get_global_rect().intersects(pause_card.get_global_rect()),
		"the same prompt rewraps and stays clear of Pause after a viewport resize")
	root.content_scale_size = Vector2i(960, 540)
	app._update_interaction_hint(target)
	await frames()
	resized = root.get_visible_rect()
	app._update_interaction_hint({"id": "alarm", "kind": "object", "title": "Alarm"})
	await frames()
	check(card.size.x < prompt.size.x and is_equal_approx(card.get_global_rect().end.y, resized.end.y - 24.0),
		"switching to a short action shrinks the prompt without moving its bottom edge")
	app._update_interaction_hint({})
	await frames()
	check(not card.is_visible_in_tree() and is_equal_approx(notice.offset_bottom, -Campaign.NOTICE_BOTTOM_INSET),
		"clearing the focused target hides the prompt and restores the ordinary notice position")
	app.queue_free()
	await process_frame
	root.content_scale_size = previous_view


func check_compact_quest_guide() -> void:
	var previous_view := root.content_scale_size
	root.content_scale_size = Vector2i(960, 540)
	app = HudCampaign.new()
	root.add_child(app)
	app.set_process(false)
	var camera := Camera3D.new()
	app.add_child(camera)
	await frames()
	var guide: Control = app.quest_guide
	var marker := {"id": "dawn/raider", "action": "Drive off the Hollowed", "position": Vector3(0, 0, -7)}
	var status := Rect2(24, 20, 488, 65)
	var vitals := Rect2(652, 20, 284, 282)
	guide.update_target(Vector3.ZERO, camera, marker, 1.4, "", "", status, vitals)
	var card: Rect2 = guide._card_rect(Vector2(400, 84))
	check(guide.action_text == marker.action and card.end.x <= vitals.position.x - 8.0
		and card.position.y == 104.0,
		"at 140% an opening objective stays clear of the wider vitals without losing its text")
	status.size.y = 120.0
	guide.update_target(Vector3.ZERO, camera, marker, 1.4, "", "", status, vitals)
	card = guide._card_rect(Vector2(400, 84))
	check(card.position.y == status.end.y + 8.0 and not card.intersects(vitals),
		"a two-line status leaves clear space for the main objective")
	card = guide._card_rect(Vector2(700, 84))
	check(card.position.y == vitals.end.y + 8.0 and root.get_visible_rect().encloses(card),
		"a wider objective moves below the vitals with its original width")
	app.queue_free()
	await process_frame
	root.content_scale_size = previous_view


func run() -> void:
	await check_field_prompt_layout()
	await check_compact_quest_guide()
	await visit_district()
	await visit_overland()
	await visit_inline_district()
	await visit_after_yard()
	paused = false
	remove_cache(cache)
	print("COMBAT_HUD_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

func remove_cache(directory: String) -> void:
	for file in DirAccess.get_files_at(directory): DirAccess.remove_absolute(directory.path_join(file))
	for child in DirAccess.get_directories_at(directory): remove_cache(directory.path_join(child))
	DirAccess.remove_absolute(directory)
