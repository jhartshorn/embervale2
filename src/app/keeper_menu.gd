extends RefCounted
## Reuse the journal's scroll, input routing and large-text theme.

const Training := preload("res://src/game/keeper_training.gd")
const UI := preload("res://src/app/journey_ui.gd")
const Glyphs := preload("res://src/input/glyphs.gd")
const CATEGORIES := {"slot_1": "First ability", "slot_2": "Second ability", "path": "Specialisation", "gear": "Equipment"}


static func open(app: Node, camping: bool, selected := "slot_1") -> void:
	var session: RefCounted = app.session
	var earned := Training.progress(session)
	var active := Training.loadout(session, earned)
	var body: VBoxContainer = app._page("Keeper training", "camp" if camping else "journal", false, true)
	app.page_back = app._camp_menu if camping else app._journal.bind("Keeper training")
	var level: int = earned.level
	var summary := "%s   ·   Level %d" % [earned.calling, level]
	if level < Training.STEPS.size():
		summary += "   ·   %d / %d marks" % [earned.marks, Training.STEPS[level]]
	else:
		summary += "   ·   Master"
	app._text(body, summary, 24, UI.GOLD)
	var hints: Label = app._text(body, "", 20, UI.IVORY)
	Glyphs.prompt(hints, "%s / %s  Select     %s  Use" % [app.router.hint("slot_1"),
		app.router.hint("slot_2"), app.router.hint("ability")], app.router.uses_controller())
	for key: String in CATEGORIES:
		var title := "%s   ·   %s" % [CATEGORIES[key], _name(key, active[key], earned.calling)]
		app._button(body, title, _choose.bind(app, camping, key), selected == key)
	app._text(body, "Earn marks on the main journey. Each wayside, lamp echo or finished road encounter adds one. A regional story adds two.", 20, UI.MUTED)
	app._button(body, "Back to camp" if camping else "Back to journal", app.page_back)


static func _name(key: String, id: String, calling: String) -> String:
	if key == "gear": return "Starter" if id.is_empty() else Training.Loot.item(id, calling).name
	if key == "path": return Training.PATHS[id][0]
	return Training.SKILLS[id][0]


static func _choose(app: Node, camping: bool, key: String) -> void:
	var earned := Training.progress(app.session)
	var active := Training.loadout(app.session, earned)
	var body: VBoxContainer = app._page(CATEGORIES[key], "journal", false, true)
	app.page_back = open.bind(app, camping, key)
	var options: Array
	match key:
		"gear": options = [""] + Training.Loot.GEAR_IDS
		"path": options = Training.PATHS.keys()
		_: options = ["shove", "ward"] + Training.MOVES[earned.calling]
	for id: String in options:
		var title := _name(key, id, earned.calling)
		var description: String
		var icon := ""
		if key == "gear":
			description = "Standard weapon damage."
			if not id.is_empty():
				var item := Training.Loot.item(id, earned.calling)
				description = item.description
				icon = item.icon
		elif key == "path":
			description = Training.PATHS[id][1]
		else:
			description = Training.SKILLS[id][2]
			title += "   ·   %d %s" % [Training.cost(active, id), app.world.player.combat_resource()]
		var lock := Training.requirement(earned, key, id)
		if not lock.is_empty(): title += "   ·   " + lock
		elif active[key] == id: title += "   ·   Equipped"
		elif key in Training.SLOTS and id in [active.slot_1, active.slot_2]: title += "   ·   Swap"
		if id in ["whirlwind", "frost"] and earned.taught:
			description = "Iven’s lesson. " + description
		# Leave locked rows focusable so the last unlock is readable on a pad.
		var button: Button = app._button(body, title + "\n" + description,
			_equip.bind(app, camping, key, id), active[key] == id)
		button.add_theme_font_size_override("font_size", roundi(21 * app.settings.text_scale))
		if not lock.is_empty(): button.add_theme_color_override("font_color", UI.MUTED)
		if not icon.is_empty():
			button.icon = load(icon)
			button.add_theme_constant_override("icon_max_width", 48)
	app._button(body, "Back to training", app.page_back)


static func _equip(app: Node, camping: bool, key: String, id: String) -> void:
	var earned := Training.progress(app.session)
	var active := Training.loadout(app.session, earned)
	var lock := Training.requirement(earned, key, id)
	if active[key] == id:
		open(app, camping, key)
		return
	if app.world.hostiles_near(app.world.player.global_position, 15) or app._patrol_danger() \
			or app.world.player.attack_tick >= 0 or not app.world.projectiles.is_empty():
		lock = "Finish the fight before changing your training."
	if not lock.is_empty():
		app._dialogue(_name(key, id, earned.calling), lock)
		app.page_back = _choose.bind(app, camping, key)
		return
	var previous: Dictionary = app.session.training
	app.session.training = Training.changed(active, key, id)
	if not app.store.save_session(app.session, app.slot):
		app.session.training = previous
		app._dialogue("Training unchanged", "Could not save at your checkpoint. Try again.")
		app.page_back = _choose.bind(app, camping, key)
		return
	app.world.player.refresh_training()
	if is_instance_valid(app.audio): app.audio.feedback(true)
	open(app, camping, key)
