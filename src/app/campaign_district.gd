extends "res://src/app/main.gd"

const Finale = preload("res://src/game/campaign_finale.gd")
const Festival = preload("res://src/game/festival_emergency.gd")
const CampaignStory = preload("res://src/game/campaign_story.gd")
const HushWorld = preload("res://src/world/hush_world.gd")
const LootDisplay = preload("res://src/app/loot_display.gd")
const RespawnRefuges = preload("res://src/game/respawn_refuges.gd")
const MainQuestNavigation = preload("res://src/app/main_quest_navigation.gd")

var campaign: Node
var main_quest_navigation := MainQuestNavigation.new()
var inline_surface := false
var hush_transitioning = false
var hush_interrupted = false
var hush_source_world: Node3D
var surface_return_ground: Dictionary = {}
var hush_loading: Control
var hush_was_in_village = false
var quit_after_hush_transition := false
var checkpoint_history_back: Callable
var warden_victory_pending := false
var tracked_neighbour := ""
var tracked_market_group := ""

func _ready() -> void:
	settings = campaign.settings
	router = campaign.router
	store = campaign.store
	slot = campaign.slot
	session.enable_hush()
	super._ready()

func _hosted() -> bool:
	return true

func _new_world(_seed_text: String, _calling: String, _new_session: bool = true) -> void:
	warden_victory_pending = false
	if inline_surface and session.data.space == "dungeon":
		surface_return_ground = campaign.world.terrain.capture_return_ground()
	var source: Node3D = campaign.detach_district_space()
	# Portals and defeat recovery create a replacement. They never remount this detached world.
	if is_instance_valid(source): source.free()
	campaign.session.capture_district(session)
	campaign.mount_district_space(session)
	if inline_surface: surface_return_ground = {}
	_update_hud_visibility()

func death_gold_position() -> Vector3:
	return campaign.session.death_gold_position(session.data.space)

func death_gold_amount() -> int:
	return campaign.session.death_gold_amount()

func death_gold_waypoint() -> Dictionary:
	if session.data.space == "hush" and death_gold_amount() > 0 and not death_gold_position().is_finite():
		return {"position": world.hush_anchor("return_threshold"), "via": "Return threshold"}
	return super.death_gold_waypoint()

func _collect_death_gold() -> void:
	if world.player.death_gold_focus("death_gold").is_empty(): return
	campaign.session.data.coin = session.data.coin
	var message: String = campaign.session.recover_death_gold(world.player.position, session.data.space)
	if message.is_empty(): return
	session.data.coin = campaign.session.data.coin
	autosave_pending = true
	if world.player.safe_to_save(): _save(false)
	_interaction_feedback(message, true)

func defeat(point: Vector3 = Vector3.INF) -> void:
	if defeat_pending: return
	defeat_pending = true
	var fallen: Vector3 = point if point.is_finite() else world.player.position
	campaign.session.data.coin = session.data.coin
	var gold: String = campaign.session.drop_death_gold(fallen, session.data.space)
	session.data.coin = campaign.session.data.coin
	session.last_message = session.revive_at_checkpoint()
	if not gold.is_empty(): session.last_message += " " + gold
	call_deferred("_restore_after_defeat")

func _save_defeat_checkpoint() -> bool:
	if not campaign.save_district(session): return false
	autosave_pending = false
	return true

func _add_chronicle_actions(column: VBoxContainer) -> void:
	var visited: bool = session.data.hush.evidence.has("visit")
	_text(column, "A report from the east bank says the village bell has gone quiet." if visited else "Visit Miri in Mere’s End. She saw what happened after the grain arrived.", 23)
	_button(column, "Follow the lead to Mere’s End", func():
		_close()
		if visited and session.data.hush.site == "present": _take_village())
	_button(column, "Return to the road", _close)

func _interact(focus: Dictionary = {}) -> void:
	if focus.is_empty(): focus = world.focused()
	if focus.is_empty(): return
	var id: String = focus.get("id", "")
	if id in ["ascend", "archive_stair"] and _uncommitted_victory():
		_commit_warden_victory()
		if _uncommitted_victory(): return
	if id == "innkeeper" and CampaignStory.finished(_road_story()):
		_road_epilogue()
	elif id in ["festival_workbench", "festival_refuge"] and market_accounting_available():
		_market_accounting(id == "festival_workbench")
	elif id.begins_with("festival_"):
		var group := id.trim_prefix("festival_")
		if Festival.RESCUE_GOALS.has(group):
			_festival_help(group)
		else:
			_festival_menu(id)
	elif id.begins_with("hush_"):
		_interact_hush(id)
	else:
		super._interact(focus)
	if inline_surface: campaign.session.commit_surface_district()

func _pause_state() -> void:
	super._pause_state()
	_update_hud_visibility()

func _update_hud_visibility() -> void:
	canvas.visible = not inline_surface or not modal.is_empty() or hush_transitioning
	hud.visible = not inline_surface and modal.is_empty()

func _close() -> void:
	if inline_surface and campaign.session.surface_district == session:
		campaign.session.commit_surface_district()
	super._close()

func toast(message: String, accepted: Variant = null) -> void:
	if inline_surface and modal.is_empty():
		campaign.toast(message, accepted)
	else:
		super.toast(message, accepted)

func _input(event: InputEvent) -> void:
	if inline_surface and modal.is_empty(): return
	super._input(event)

func _menu_player() -> CharacterBody3D:
	return campaign.world.player if inline_surface else super._menu_player()

func _character_menu(tab: int = 0, feedback: String = "") -> void:
	if inline_surface and posmod(tab, TABS.size()) == 4:
		_close()
		campaign._map_menu()
		return
	super._character_menu(tab, feedback)

func _save_settings() -> void:
	campaign._save_settings()

func _settings_menu(from_title: bool = false) -> void:
	if inline_surface:
		_close()
		campaign._settings_menu(true)
	else:
		super._settings_menu(from_title)

func _pause_menu() -> void:
	modal = "pause"
	var column := _page("Paused", "%s  ·  %s" % [_location_name(), session.time_text()])
	_button(column, "Resume", _close)
	_button(column, "Save Game", _save.bind(true))
	_button(column, "Load Game", _load_menu)
	if campaign.has_yard_lessons():
		_button(column, "Yard combat lessons", _yard_lessons_menu).name = "YardLessonsButton"
	_button(column, "Settings", _settings_menu)
	_button(column, "Return to title", request_exit)
	_button(column, "Quit Game", request_exit.bind(true))

func _yard_lessons_menu() -> void:
	modal = "yard_lessons"
	var column := _page("Yard combat lessons")
	for line: String in campaign.yard_lesson_reference(_menu_player().combat_resource()):
		_text(column, line)


func request_exit(quit_game: bool = false) -> void:
	if hush_transitioning:
		hush_interrupted = true
		quit_after_hush_transition = quit_game
		return
	modal = "exit_confirmation"
	var column := _page("Quit Game" if quit_game else "Exit to title", "Save your progress before leaving?")
	_button(column, "Save and Exit" if quit_game else "Save and Return", func():
		if _save(true): _finish_exit(quit_game))
	_button(column, "Exit Without Saving" if quit_game else "Return Without Saving", _finish_exit.bind(quit_game))
	_button(column, "Cancel", _pause_menu)

func _finish_exit(quit_game: bool) -> void:
	if quit_game: get_tree().quit.call_deferred()
	else: _show_title()

func _back() -> void:
	if modal == "load_confirmation":
		if not system_paused: checkpoint_history_back.call()
		return
	if modal == "journey_history":
		if not system_paused: _load_menu()
		return
	if not system_paused and modal == "exit_confirmation":
		_pause_menu()
	elif not system_paused and modal == "yard_lessons":
		_pause_menu()
		var lessons := modal_root.find_child("YardLessonsButton", true, false) as Button
		if lessons != null: call_deferred("_focus_button", lessons)
	elif not system_paused and modal == "weapons":
		_character_menu()
	else:
		super._back()

func _save(manual: bool) -> bool:
	# A manual, suspend or periodic save can be the first successful write
	# after a failed victory checkpoint. Include the whole reward in it.
	if _uncommitted_victory(): return _commit_trial_action("warden_victory", manual)
	return _write_district_save(manual)

func _write_district_save(manual: bool) -> bool:
	var active_world: Node3D = campaign.world if inline_surface else world
	if hush_transitioning or not is_instance_valid(active_world) or not active_world.spawn_checked or not active_world.player.safe_to_save():
		store.error = "Reach safe, solid ground away from a fight before saving."
		if manual: toast(store.error)
		return false
	if session.data.space == "hush":
		for anchor in ["hush_entry", "hush_gather"]:
			var safe: Vector3 = world.hush_anchor(anchor)
			if world.player.position.distance_to(safe) <= 5.0:
				session.hush_checkpoint(anchor, safe)
				break
	var saved: bool = campaign.save_district(session, "manual" if manual else "auto")
	if saved:
		autosave_pending = false
		_save_settings()
		if manual: toast("Game saved · " + session.time_text())
	elif manual:
		toast(store.error)
	return saved

func _load_menu() -> void:
	load_from_title = false
	modal = "load"
	var column := _page("Load Game")
	campaign.populate_save_library(column, _button, _text, _load_slot_history)


func _load_slot_history(id: String, show_autosaves := false, focus_id := "") -> void:
	modal = "journey_history"
	var column := _page("Journey checkpoints")
	campaign.populate_save_history(column, _button, _text, id, show_autosaves, _load_slot_history,
		func(checkpoint_id: String): _confirm_checkpoint_load(id, checkpoint_id, show_autosaves))
	campaign.focus_checkpoint_row(menu_buttons, focus_id)


func _confirm_checkpoint_load(id: String, checkpoint: String, show_autosaves: bool) -> void:
	modal = "load_confirmation"
	var column := _page("Load this checkpoint?")
	_text(column, "Loading another checkpoint discards unsaved progress in this session.")
	checkpoint_history_back = _load_slot_history.bind(id, show_autosaves, checkpoint)
	_button(column, "Cancel", checkpoint_history_back)
	_button(column, "Load checkpoint", func(): campaign.call_deferred("load_journey", id, self, checkpoint))


func _show_title() -> void:
	campaign.call_deferred("return_from_district", self)

func playing() -> bool:
	return not hush_transitioning and not campaign.checkpoint_loading and super.playing() and (not inline_surface or campaign.modal.is_empty())

func _route(action: String) -> void:
	if hush_transitioning or campaign.checkpoint_loading: return
	if action == "lantern" and playing():
		_use_lantern(world.focused())
	else:
		super._route(action)

func _process(delta: float) -> void:
	if hush_transitioning: return
	if inline_surface and modal.is_empty():
		if session.last_message != last_message_seen:
			last_message_seen = session.last_message
			toast(last_message_seen)
		return
	super._process(delta)

func _physics_process(delta: float) -> void:
	if hush_transitioning or not is_instance_valid(world): return
	if playing() and world.spawn_checked:
		if warden_victory_pending and world.player.safe_to_save():
			_commit_warden_victory()
		var reached: Dictionary = world.hush_reached_anchors()
		for id in reached:
			if session.hush_gather(id, reached[id]): autosave_pending = true
		var hush: Dictionary = session.data.hush
		if session.data.space == "surface" and hush.site == "present" and hush.evidence.has("visit") and session.data.get("completed", false):
			var inside: bool = world.hush_in_village(world.traveller_position())
			if inside:
				hush_was_in_village = true
			elif hush_was_in_village and world.player.safe_to_save():
				hush_was_in_village = false
				_take_village()
	if not inline_surface and not hush_transitioning: super._physics_process(delta)

func _autosave(delta: float) -> void:
	if playing() and campaign.tick_autosave(delta, autosave_pending, world.player.safe_to_save()):
		_save(false)

func _add_inventory_actions(column: VBoxContainer) -> void:
	if not Loot.owned_gear(session.data).is_empty():
		_button(column, "Weapons · " + LootDisplay.weapon_name(session.data), _loot_weapons)
	LootDisplay.add_draught_actions(column, session.data, _text, _button, _use_loot_draught)
	var hush: Dictionary = session.data.hush
	if Session.HushRescue.connection_known(hush.evidence):
		_text(column, "Miri’s pendant", 24)
	elif hush.evidence.has("mending_box"):
		_text(column, "Pendant from Lysa’s mending box", 24)
	if session.data.lantern:
		if hush.capability == "hush": _text(column, "Second lens fitted", 21)
		_button(column, "Raise surveyor’s lantern · " + router.hint("lantern"), func():
			_close()
			_use_lantern(world.focused()))


func _use_loot_draught(id: String) -> void:
	if not Loot.drink(session.data, id): return
	autosave_pending = true
	_close()
	toast("%s takes effect." % Loot.item(id).name)


func _equip_loot_weapon(id: String) -> void:
	if not Loot.equip(session.data, id): return
	autosave_pending = true
	_loot_weapons()


func _loot_weapons() -> void:
	modal = "weapons"
	var column := _page("Weapons")
	LootDisplay.add_weapon_options(column, session.data, _text, _button, _equip_loot_weapon)


func _location_name() -> String:
	if inline_surface and not is_instance_valid(world):
		var point: Vector3 = campaign.world.player.position
		return campaign.world.terrain.region_at(point.x, point.z)
	if session.data.space == "hush": return "Mere’s End · The Hush"
	return super._location_name()

func _road_story() -> Dictionary:
	return campaign.road_story_record() if campaign.has_method("road_story_record") else {}

func _finale_record() -> Dictionary:
	return campaign.finale_record() if campaign.has_method("finale_record") else {}

func hush_crossing_sealed() -> bool:
	return CampaignStory.sealed(_road_story())

func hush_crossing_prompt() -> String:
	match Finale.ending(_finale_record(), _road_story()):
		"restore": return "Enter the stabilised crossing"
		"open":
			match Finale.hush_watchers(session.data).size():
				2: return "Cross to Mere’s End · Both on watch"
				1: return "Cross to Mere’s End · One on watch"
				0: return "Cross to Mere’s End · Far side unguarded"
		"bargain": return "Enter the Listener’s passage"
	return "Enter the Hollow Road to Mere’s End"

func hush_person_on_watch(id: String) -> bool:
	return Finale.ending(_finale_record(), _road_story()) == "open" and id in Finale.hush_watchers(session.data)

func hush_miri_at_inn() -> bool:
	return session.data.get("dawn_quest", false) and CampaignStory.finished(_road_story())

func _miri_reunion() -> String:
	var varek: String = campaign.session.data.get("court_breach", {}).get("method", "")
	return "“Dad held the gate? I knew he’d listen.”" if varek == "persuade" else (
		"“Dad ran? If he comes back, save him a chair.”")

func _district_objective() -> Dictionary:
	if session.data.space == "hush" and not tracked_neighbour.is_empty():
		var person: Dictionary = session.data.hush.people[tracked_neighbour]
		if person.space == "hush" and person.status != "follow":
			return {"id": "hush_person/" + tracked_neighbour, "space": "hush", "name": person.name,
				"action": "Find " + person.name, "input": "interact"}
	var objective: Dictionary = campaign.session.main_quest_objective(session)
	if not tracked_market_group.is_empty() and objective.get("id", "") in ["festival_family", "festival_workers", "festival_volunteers"]:
		return {"id": "festival_" + tracked_market_group, "space": "surface", "name": Festival.GROUPS[tracked_market_group].name,
			"action": Festival.RESCUE_GOALS[tracked_market_group], "input": "interact", "pinned": true}
	return objective

func main_quest_marker() -> Dictionary:
	if inline_surface: return campaign.main_quest_marker()
	if not is_instance_valid(world) or not is_instance_valid(world.player): return {}
	var objective := _district_objective()
	if _uncommitted_victory():
		# If the automatic victory checkpoint failed, show the retry at the seal.
		objective = {"id": "hush_warden_seal", "name": "Warden’s seal",
			"action": "Save the Warden’s defeat", "input": "interact", "requires_focus": true}
	return main_quest_navigation.district_interior(objective, world)

func _news_from_the_road() -> String:
	var fort: Dictionary = campaign.session.data.get("fort_relief", {})
	var work: Dictionary = campaign.session.data.get("thornrest_work", {})
	var news: PackedStringArray = []
	match fort.get("resolution", ""):
		"resolved":
			news.append("Nessa’s watch still holds the gate." if fort.plan == "defend" else
				"Nessa’s crew reached the watchtower with their supplies.")
		"failed":
			news.append("Nessa’s watch held the gate after you fell." if fort.plan == "defend" else
				"Nessa’s crew found cover short of the watchtower.")
		"withdrawn": news.append("Nessa’s guards fell back to shelter.")
	match work.get("outcome", ""):
		"completed":
			news.append("The families you led out of Thornrest are safe." if work.plan == "refuge" else
				"Thornrest’s crew crossed the road you mended.")
		"failed", "withdrawn": news.append("Thornrest’s crew had to turn back when the road split.")
	return " ".join(news)

func _road_epilogue() -> void:
	if not _road_story().has("wayfarers_rest") and not world.player.safe_to_save():
		_interaction_feedback("Reach safe ground before reporting to the innkeeper.", false)
		return
	modal = "road_epilogue"
	var record := _road_story()
	var ending := Finale.ending(_finale_record(), record)
	var column := _page(Finale.TITLES[ending])
	if session.data.get("dawn_quest", false):
		page_scroll.follow_focus = false
		_text(column, "Miri pulls up a chair. " + _miri_reunion(), 24)
		_add_epilogue_actions(column)
		var court_choice: String = campaign.court_choice_summary()
		if not court_choice.is_empty(): _text(column, court_choice, 22)
		if ending == "open":
			var guard := Finale.watch_name(_finale_record().preparation.surface_watch)
			_text(column, "You left the valley side in the care of " + guard + ". " + Finale.hush_watch_summary(session.data), 22)
		else:
			_text(column, Finale.summary(_finale_record(), record).trim_prefix(Finale.TITLES[ending] + " · "), 23)
		_text(column, CampaignStory.survivor_summary(session.data), 23)
		var news := _news_from_the_road()
		if not news.is_empty(): _text(column, news, 22)
		if market_accounting_available(): _text(column, CampaignStory.MARKET_ROLL_LEAD, 22)
		call_deferred("_initialise_journal_scroll", page_scroll)
		return
	_text(column, CampaignStory.BRIEFS[4], 24)
	_text(column, Finale.summary(_finale_record(), record), 23)
	_text(column, CampaignStory.survivor_summary(session.data), 23)
	var festival: Dictionary = session.data.get("festival", {})
	if Festival.finished(festival): _text(column, Festival.summary(festival), 22)
	if campaign.has_method("fort_relief_summary"):
		var fort_summary: String = campaign.fort_relief_summary()
		if not fort_summary.is_empty(): _text(column, fort_summary, 22)
	if campaign.has_method("court_breach_summary"):
		var court_summary: String = campaign.court_breach_summary()
		if not court_summary.is_empty(): _text(column, court_summary, 22)
	_add_epilogue_actions(column)

func _add_epilogue_actions(column: VBoxContainer) -> void:
	if not _road_story().has("wayfarers_rest"):
		_button(column, CampaignStory.ACTIONS[4].report, func():
			if campaign.complete_road_story(session):
				if market_accounting_available(): world.refresh_hush()
				_road_epilogue()
			else:
				_close()
				_interaction_feedback(store.error, false))
	else:
		_text(column, CampaignStory.RESULTS.report, 24)
	_button(column, "Back to the inn", _close)

func market_accounting_available() -> bool:
	return CampaignStory.market_roll_available(session.data, _road_story())


func _market_accounting(with_halia: bool) -> void:
	modal = "market_accounting"
	var column := _page("Halia’s roll call" if with_halia else "Market refuge roll call")
	if with_halia: _text(column, "“I’m checking who made it to shelter. Here’s what we know.”", 23)
	var record: Dictionary = session.data.festival
	if Festival.finished(record):
		var groups := Festival.outcomes(record)
		for id: String in Festival.GROUPS:
			var status := "Reached the market refuge" if groups[id].status == "safe" else "Still missing"
			_text(column, Festival.GROUPS[id].name + " · " + status, 22)
	else:
		_text(column, "The old roll doesn’t say who made it to shelter.", 23)
	match Finale.ending(_finale_record(), _road_story()):
		"seal":
			_text(column, "The Fane crossing is sealed. The market stewards are checking names at the valley shelters and repairing the stalls.", 22)
		"restore":
			_text(column, "The relays hold the Fane crossing steady. It still leads to Mere’s End. There’s no known route from there to the missing market groups.", 22)
		"open":
			_text(column, Finale.hush_watch_summary(session.data), 22)
			_text(column, "We’re keeping the names here. If anyone comes through the Fane, send word to the market.", 22)
		"bargain":
			_text(column, "The Listener still has a way through the Fane. The bargain brought back the person named at the relay. It gave us no word of the missing market groups.", 22)


func _objective_text() -> String:
	if session.data.has("dawn_quest"):
		var next := _district_objective()
		return next.get("action", "Explore the valley" if _road_story().has("wayfarers_rest") else "")
	if _festival_pending():
		if session.data.space == "dungeon": return "Take the entrance stair back to the western market."
		return Festival.objective(session.data.festival)
	var record := _road_story()
	if record.has("wayfarers_rest"): return Finale.TITLES[record.last_relay] + " · Explore the valley"
	if CampaignStory.finished(record) and session.data.space == "surface": return CampaignStory.LEADS[4]
	var lead: Dictionary = session.hush_objective()
	if session.data.get("completed", false) and not lead.is_empty(): return lead.get("text", "")
	return super._objective_text()

func _journal_content(column: VBoxContainer) -> void:
	if session.data.has("dawn_quest"):
		_dawn_journal(column)
		return
	if Festival.ready(session.data) and session.data.has("festival"):
		var festival: Dictionary = session.data.festival
		_text(column, "The Night of Bells", 28, Color("ffe1a2"))
		var lead := "Halia’s evidence leads to the Sunken Fane." if Festival.finished(festival) else Festival.objective(festival)
		_text(column, lead, 23)
		if not festival.is_empty(): _text(column, Festival.summary(festival), 21)
	var record := _road_story()
	if CampaignStory.finished(record):
		_text(column, Finale.TITLES[record.last_relay], 28, Color("ffe1a2"))
		_text(column, Finale.summary(_finale_record(), record), 21)
		_text(column, _objective_text(), 23)
		_text(column, CampaignStory.survivor_summary(session.data), 21)
		super._journal_content(column)
		return
	if CampaignStory.ready(session.data):
		_text(column, "The King’s Road", 28, Color("ffe1a2"))
		_text(column, "Follow the road from Wayfarer’s Rest to the King’s Road. Nessa’s fort lies to the east.", 23)
	var lead: Dictionary = session.hush_objective()
	if session.data.get("completed", false) and not lead.is_empty():
		_text(column, "Mere’s End · The Hollow Road", 28, Color("ffe1a2"))
		_text(column, lead.get("text", ""), 23)
		var hush: Dictionary = session.data.hush
		if Session.HushRescue.connection_known(hush.evidence):
			_text(column, "Miri’s pendant · " + ("Lysa says Miri left it with her for mending." if hush.evidence.has("lysa") else "Miri’s note describes it. The carter’s log says Lysa took it for mending."), 21)
		if session.data.lantern:
			_text(column, "%s  Raise surveyor’s lantern at a mark or threshold" % router.hint("lantern"), 21)
		_add_rescue_status(column)
	super._journal_content(column)


func _dawn_journal(column: VBoxContainer) -> void:
	_text(column, "Steal Back the Dawn", 28, Color("ffe1a2"))
	var recap: String = campaign.session.dawn_quest_recap(session.data)
	if not recap.is_empty(): _text(column, recap, 23)
	var action := _objective_text()
	if not action.is_empty(): _text(column, action, 25)
	if _festival_pending() and not session.data.festival.is_empty():
		var market: Dictionary = session.data.festival
		if market.has("escort"):
			_text(column, "Still outside · " + Festival.at_risk(market), 22)
		elif not Festival.volunteer_choices(market).is_empty():
			_text(column, "At the refuge, ask the volunteers to bring one group in or go yourself.", 22)
		elif market.steps.is_empty():
			_text(column, "Only two groups can get out. Free the volunteers first and they can lead the second group.", 22)
		else:
			_text(column, "One trip left. The rift will take everyone still outside.", 22)
		if not market.has("escort"):
			var groups := Festival.outcomes(market)
			for group: String in Festival.RESCUE_GOALS:
				if groups[group].status != "present": continue
				var verb := "Stop tracking " if tracked_market_group == group else "Track "
				_button(column, verb + Festival.GROUPS[group].name, _track_market_group.bind(group))
	_add_rescue_status(column)
	var people: Dictionary = session.hush_people()
	if session.data.space == "hush":
		for id: String in Finale.HUSH_WATCH:
			var person: Dictionary = people[id]
			if person.known_alive and person.space == "hush" and person.status != "follow":
				var label := "Stop tracking " if tracked_neighbour == id else "Find "
				_button(column, label + person.name, _track_neighbour.bind(id))
	var ending := Finale.ending(_finale_record(), _road_story())
	if ending == "open":
		_text(column, Finale.hush_watch_summary(session.data), 22)
	elif ending.is_empty() and people.tavin.known_alive and people.elin.known_alive \
			and people.tavin.space == "hush" and people.elin.space == "hush":
		_text(column, "Tavin and Elin could keep watch together if you find a guard on the valley side.", 22)
	var shown := false
	for quest: Dictionary in session.quest_entries():
		if quest.kind != "side": continue
		if not shown:
			shown = true
			_text(column, "Side quests", 26, Color("ffe1a2"))
		var id: String = quest.id
		if quest.state == "completed":
			_text(column, quest.title + " · Completed", 23)
		else:
			_button(column, quest.title + (" · Tracked" if quest.tracked else ""), _select_quest.bind(id))
			if quest.tracked: _text(column, quest.objective, 22)


func _track_market_group(group: String) -> void:
	tracked_market_group = "" if tracked_market_group == group else group
	_close()


func _track_neighbour(id: String) -> void:
	tracked_neighbour = "" if tracked_neighbour == id else id
	_close()


func _festival_unfinished() -> bool:
	return session.data.has("festival") and not Festival.finished(session.data.festival)


func _festival_pending() -> bool:
	return _festival_unfinished() and Festival.ready(session.data)


func _festival_help(group: String) -> void:
	if not _festival_pending(): return
	var record: Dictionary = session.data.festival
	var choices := Festival.group_choices(record, session.data.authority, group)
	var dawn: bool = session.data.get("dawn_quest", false)
	if choices.size() == 1 and not dawn:
		_festival_act(choices.keys()[0])
	elif not choices.is_empty():
		modal = "festival"
		var column := _page(Festival.GROUPS[group].name)
		if dawn:
			if record.steps.is_empty():
				_text(column, "You have time for two trips. Lead this group to the refuge along the marked lane.", 23)
				_text(column, "Free the volunteers first and they can make the second trip for you.", 22)
			else:
				_text(column, "Last trip. The rift will take the other group.", 23)
				_text(column, "Left behind · " + Festival.at_risk(record, group), 22)
			if group == "volunteers":
				_text(column, "“Get us out and we can stand guard at the crossing.”", 22)
		for action: String in choices:
			_button(column, choices[action], _festival_act.bind(action))
		_button(column, "Back to the market", _close)


func _market_refuge(column: VBoxContainer, record: Dictionary) -> void:
	_text(column, Festival.objective(record), 24)
	if record.has("escort"):
		if world.hush_world.festival_escort_ready():
			if not record.steps.is_empty():
				_text(column, "Last trip. Left behind · " + Festival.at_risk(record, Festival.escort_group(record)), 22)
			_button(column, "Bring the group into shelter", _festival_act.bind(record.escort, "arrive"))
		else:
			_text(column, "The group is still outside. Walk back along the marked lane if they have stopped.", 22)
	var volunteers := Festival.volunteer_choices(record)
	if not volunteers.is_empty():
		_text(column, "“We know a way through the stalls. Who should we bring back?”", 23)
		_text(column, "The rift will take the other group. You can still go yourself.", 22)
		for action: String in volunteers:
			_button(column, volunteers[action], _festival_act.bind(action, "send"))
	_button(column, "Back to the market", _close)
	_text(column, "Withdrawing ends the rescue. Everyone still outside goes missing.", 22)
	_text(column, "Still outside · " + Festival.at_risk(record), 22)
	_button(column, "Get yourself to safety", _festival_act.bind(Festival.WITHDRAW))


func _festival_menu(id: String) -> void:
	if not Festival.ready(session.data) or not session.data.has("festival"): return
	var record: Dictionary = session.data.festival
	var dawn: bool = session.data.get("dawn_quest", false)
	modal = "festival"
	var column := _page("The market rift" if dawn else "The Night of Bells")
	if Festival.finished(record):
		_text(column, Festival.summary(record), 24)
		_text(column, Festival.objective(record), 24)
	elif id != Festival.station(record):
		_text(column, Festival.objective(record), 24)
	elif dawn and record.is_empty():
		_text(column, "Halia points across the river. “Mere’s End vanished. Our scout Miri followed the cracks to the Sunken Fane. Now the market’s splitting too.”", 23)
		_text(column, "“We can get two groups out before the road goes. Families at the stalls, workers at the fountain, volunteers by the stones.”", 23)
		_text(column, "“Free the volunteers first and they can make the second trip. Get two groups here and I can light the Western Road relay.”", 22)
		_button(column, Festival.BRIEFINGS.halia, _festival_act.bind("halia"))
	elif dawn:
		page_scroll.follow_focus = false
		_market_refuge(column, record)
		call_deferred("_initialise_journal_scroll", page_scroll)
		return
	else:
		if record.is_empty():
			_text(column, "The ground shakes. Halia waves you over.", 24)
		else:
			_text(column, Festival.objective(record), 24)
		var choices := Festival.choices(record, session.data.authority)
		for action in choices:
			_button(column, choices[action], _festival_act.bind(action))
	_button(column, "Back to the market", _close)


func _festival_act(action: String, method: String = "") -> void:
	if not _festival_pending(): return
	var previous: Dictionary = session.data.festival
	var candidate := previous.duplicate(true)
	var result: Dictionary
	if method == "arrive":
		result = Festival.complete_escort(candidate, session.data.authority, world.hush_world.festival_escort_ready())
	elif method == "send":
		result = Festival.send_volunteers(candidate, action)
	elif session.data.get("dawn_quest", false) and Festival.TASKS.has(action):
		result = Festival.begin_escort(candidate, action, session.data.authority)
	else:
		result = Festival.act(candidate, action, session.data.authority)
	if not result.accepted:
		_interaction_feedback(result.message, false)
		return
	var previous_progress: Dictionary = session.data.progression.duplicate(true)
	session.data.festival = candidate
	var fitted := Session.HushRescue.fit_earned_lens(session.data)
	if Festival.finished(candidate):
		if session.data.get("dawn_quest", false) and action != Festival.WITHDRAW:
			if method == "send":
				var rescued := "families" if action == "family_foot" else "workers"
				result.message = "The volunteers bring the %s to shelter." % rescued
			else:
				result.message = Festival.TASKS[action].message
			result.message += " Halia can light the Western Road relay. Follow Miri’s trail to the Sunken Fane."
		if fitted: result.message += " The Warden’s lens lights up. Take it to the arch outside the Fane."
		result.message += Session.milestone_note(session.data, "festival")
	if not _save(false):
		session.data.festival = previous
		if fitted: session.data.hush.capability = "survey"
		session.data.progression = previous_progress
		_close()
		_interaction_feedback(store.error, false)
		return
	tracked_market_group = ""
	world.refresh_hush()
	if method == "arrive" and not Festival.volunteer_choices(candidate).is_empty():
		_festival_menu("festival_refuge")
		return
	_close()
	if session.data.get("dawn_quest", false) and audio != null and (previous.is_empty() or Festival.finished(candidate)):
		audio.tone(185.0 if previous.is_empty() else 138.6, 0.52, 0.35)
	_interaction_feedback(result.message, true)


func _add_rescue_status(column: VBoxContainer) -> void:
	if not session.data.hush.entered: return
	var people: Dictionary = session.hush_people()
	for id: String in people:
		var person: Dictionary = people[id]
		if not person.known_alive and person.status != "returned": continue
		var status: String = {
			"follow": "Following",
			"wait": "Waiting",
			"returned": "Safe at the Sunken Fane refuge",
		}.get(person.status, "In Mere’s End")
		if id == "miri" and person.status == "returned" and hush_miri_at_inn():
			status = "Safe at Wayfarer’s Rest"
		elif hush_person_on_watch(id):
			status = "On watch at the gathering point"
		_text(column, "%s · %s" % [person.name, status], 22)

func _hush_action(action: String, person: String = "") -> Dictionary:
	var result: Dictionary = session.hush_action(action, person)
	if result.accepted:
		autosave_pending = true
		world.refresh_hush()
	_interaction_feedback(result.message, result.accepted)
	return result

func _hush_reading(title: String, description: String) -> void:
	modal = "hush_reading"
	var column = _page(title)
	_text(column, description, 25)
	_button(column, "Back to the road", _close)

func _use_lantern(focus: Dictionary) -> void:
	if not session.data.lantern:
		_interaction_feedback("The surveyor’s lantern is in the second chamber of the Sunken Fane.", false)
		return
	if focus.get("id") in ["hush_threshold", "hush_enter"] and hush_crossing_sealed():
		_interaction_feedback("The final relay sealed this crossing.", false)
		return
	match focus.get("id", ""):
		"hush_mark":
			_hush_action("read_mark")
		"stone", "hush_waystone":
			_hush_action("waystone")
		"hush_threshold", "hush_enter":
			if _festival_unfinished():
				_interaction_feedback("Follow the western market lead before opening the Hollow Road.", false)
			else:
				_hush_action("reveal")
		_:
			var hint := "Raise the lantern while facing a survey mark, waystone or threshold."
			if session.data.has("dawn_quest"):
				hint = "Face the stone arch outside the Fane to light it." if session.data.hush.capability == "hush" else _objective_text()
			_interaction_feedback(hint, false)

func _interact_hush(id: String) -> void:
	if id.begins_with("hush_person/"):
		_hush_person_menu(id.trim_prefix("hush_person/"))
		return
	match id:
		"hush_visit":
			_visit_meres_end()
		"hush_sketch":
			_hush_action("route_sketch")
		"hush_transfer":
			_take_village()
		"hush_boundary":
			_hush_action("boundary")
		"hush_lysa":
			_hush_lysa_menu()
		"hush_mending_box":
			_hush_action("mending_box")
		"hush_miri_note":
			_hush_action("miri_note")
		"hush_handover":
			_hush_action("handover")
		"hush_waystone":
			_interaction_feedback("Face the waystone and raise the lantern (%s)." % router.hint("lantern"), false)
		"hush_diagram":
			_hush_action("route_diagram")
		"hush_mark":
			_interaction_feedback("Face the survey mark and raise the lantern (%s)." % router.hint("lantern"), false)
		"hush_sluice":
			if session.data.get("dawn_quest", false) and session.data.hush.evidence.has("read_mark") \
					and not Session.HushRescue.trial_drained(session.data.hush):
				_commit_trial_action("drain_sluice")
			else:
				_sluice_menu()
		"hush_sluice_release":
			if world.hush_world.sluice.can_release_from(world.player.position):
				_commit_trial_action("release_sluice")
		"hush_fane_prep":
			_fane_rest_menu()
		"hush_warden_seal":
			if _warden_fallen(): _commit_warden_victory()
		"hush_upgrade":
			if _festival_unfinished():
				_interaction_feedback("Investigate Mere’s End and follow Halia’s market lead before fitting the second lens.", false)
			elif Session.HushRescue.trial_active(session.data.hush):
				if _warden_fallen(): _commit_warden_victory()
				if Session.HushRescue.trial_won(session.data.hush): _commit_trial_action("upgrade")
				else: _interaction_feedback("The Bell Warden guards the second lens.", false)
			else:
				_hush_action("upgrade")
		"hush_threshold":
			if hush_crossing_sealed():
				_interaction_feedback("The final relay sealed this crossing.", false)
				return
			if session.data.get("dawn_quest", false):
				_use_lantern({"id": id})
			else:
				_hush_reading("The threshold inscription", "A breach. A remembered road. A tie to someone on the other side. Bring all three and hold up a surveyor’s lantern fitted with the Fane lens (%s)." % router.hint("lantern"))
		"hush_enter":
			_request_hush_crossing("hush", "hush_entry")
		"hush_return":
			_hush_return_menu()
		"hush_roster":
			_hush_action("roster")
		"hush_message":
			_hush_action("witnessed_message")
		"hush_gather":
			_hush_gather_menu()
		"hush_refuge":
			modal = "hush_refuge"
			var column = _page("Refuge at the Sunken Fane")
			_add_rescue_status(column)
			if Finale.ending(_finale_record(), _road_story()) == "open":
				_text(column, Finale.hush_watch_summary(session.data), 22)
			_button(column, "Back to the road", _close)

func _hush_gather_menu() -> void:
	modal = "hush_reading"
	var column := _page("Gathering point")
	_text(column, "Ask each person to follow, then lead them to the road arch. They can wait here while you check the way out.", 25)
	if Finale.ending(_finale_record(), _road_story()) == "open":
		_text(column, Finale.hush_watch_summary(session.data), 22)
		_text(column, "To put a watcher back on duty, bring them here and ask them to take their post.", 22)
	var preparations := Finale.preparation(_finale_record(), "hush_notice", _road_story(), session.data)
	for action in preparations:
		_button(column, preparations[action], func():
			_close()
			if not world.player.safe_to_save():
				_interaction_feedback("Reach solid ground before making a commitment.", false)
				return
			var result: Dictionary = campaign.prepare_hush_finale(session, action)
			_interaction_feedback(result.message, result.accepted))
	_button(column, "Back to the road", _close)


func _sluice_menu() -> void:
	modal = "hush_reading"
	var column := _page("Archive sluice")
	if Session.HushRescue.trial_drained(session.data.hush):
		_text(column, "The water is below the archive grate. The way to the Bell Warden runs north.", 24)
		if not Session.HushRescue.trial_won(session.data.hush) and world.hush_world.sluice.can_reset_from(world.player.position):
			_button(column, "Flood the archive", func(): _close(); _commit_trial_action("reset_sluice"))
	else:
		_text(column, "The water covers the archive channel. The lantern inscription identifies the drain setting.", 24)
		_button(column, "Drain the archive", func(): _close(); _commit_trial_action("drain_sluice"))
	_button(column, "Back to the passage", _close)


func _fane_rest_menu() -> void:
	modal = "hush_reading"
	var column := _page("Archive landing")
	_text(column, "Rest here before the Bell Warden. Step clear when it raises its bell, then strike while it recovers.", 24)
	_button(column, "Rest and save at the landing", _rest_at_fane)
	_button(column, "Continue", _close)


func _rest_at_fane() -> void:
	var previous: Dictionary = session.data.duplicate(true)
	session.data.hp = session.max_hp()
	session.data.stamina = 100
	session.data.magicka = 100
	session.data.last_safe_space = "dungeon"
	session.data.last_safe_position = session.data.position.duplicate()
	session.data.fane_checkpoint = session.data.last_safe_position.duplicate()
	_close()
	if not _save(false):
		session.data.assign(previous)
		_interaction_feedback(store.error, false)
	else:
		_interaction_feedback("You recover at the archive landing.", true)


func _warden_fallen() -> bool:
	return is_instance_valid(world) and is_instance_valid(world.bell_warden) and world.bell_warden.hp <= 0


func _uncommitted_victory() -> bool:
	return session.data.space == "dungeon" and _warden_fallen() and not Session.HushRescue.trial_won(session.data.hush)


func on_bell_warden_defeated() -> void:
	warden_victory_pending = true


func _commit_warden_victory() -> void:
	warden_victory_pending = false
	if _uncommitted_victory():
		_commit_trial_action("warden_victory")


func _commit_trial_action(action: String, manual := false) -> bool:
	if not world.player.safe_to_save():
		_interaction_feedback("Stand on solid ground away from a fight before committing.", false)
		return false
	var previous: Dictionary = session.data.duplicate(true)
	var result: Dictionary = session.hush_action(action)
	if not result.accepted:
		_interaction_feedback(result.message, false)
		return false
	if action == "warden_victory":
		if session.grant_hearts() > 0: result.message += " Your maximum health grows by one heart."
		result.message += Session.milestone_note(session.data, "bell_warden")
	if not _write_district_save(manual):
		session.data.assign(previous)
		_interaction_feedback(store.error, false)
		return false
	if action == "warden_victory":
		world.bell_warden.seal.collision_layer = 0
		world.bell_warden.seal.hide()
	world.refresh_hush()
	_interaction_feedback(result.message, true)
	return true


func _hush_lysa_menu() -> void:
	if not _hush_action("lysa").accepted: return
	modal = "hush_reading"
	var column = _page("Lysa and Miri’s pendant")
	_text(column, "‘Miri asked me to mend the clasp.’ Lysa puts the pendant in your hand. ‘Take it to the Fane. Fit the second lens to your lantern and hold it up where the old road meets the breach.’", 25)
	if session.data.delivered and not session.data.reward_claimed:
		_text(column, "Lysa has the payment for the grain delivery on the storekeeper’s account.", 22)
		_button(column, "Collect the grain payment", func(): _execute("reward"); _close())
	_button(column, "Back to the road", _close)

func _visit_meres_end() -> void:
	if _hush_action("visit").accepted:
		_hush_reading("Miri at the bell", "Miri points out the square, the storehouse and the bell. ‘Lysa is mending my pendant at the inn. If you’re ever looking for me, start at the bell.’ Leave by the west road when you’re ready.")

func _hush_person_menu(id: String) -> void:
	var person: Dictionary = session.hush_people().get(id, {})
	if person.is_empty(): return
	if id == tracked_neighbour: tracked_neighbour = ""
	var dawn: bool = session.data.get("dawn_quest", false)
	if person.status == "present":
		if id == "miri": _visit_meres_end()
		else: _hush_reading(person.name, "‘You’ll find Miri in the square, just past the bell.’")
		return
	if session.data.space == "hush" and id == "miri" and not session.data.hush.evidence.has("miri_witness"):
		_hush_action("miri_witness")
	person = session.hush_people()[id]
	modal = "hush_person"
	var column = _page(person.name)
	if person.status == "returned":
		if dawn and id == "miri":
			_text(column, _miri_reunion() if hush_miri_at_inn() else "“Dad thinks I’m still trapped. Tell Varek I made it.”", 25)
		else:
			_text(column, "Safe at the Fane refuge.", 25)
	else:
		var on_watch := hush_person_on_watch(id)
		var pledged := id in Finale.HUSH_WATCH and Finale.ending(_finale_record(), _road_story()) == "open"
		var at_post: bool = pledged and world.hush_world.survivor_at_gathering_point(id)
		if person.status == "follow": _text(column, "Following you", 22)
		if person.status == "wait": _text(column, "Waiting here", 22)
		if id == "miri" and dawn:
			_text(column, "“I’m Miri, the scout. I followed the road through the Fane arch. Mere’s End fell into the Hush. Your lantern can get us home!”", 23)
			if session.data.hush.people.tavin.status == "missing" and session.data.hush.people.elin.status == "missing":
				_text(column, "“Tavin and Elin took shelter at the storehouse. Can we bring them too?”", 23)
			_text(column, "Open the Journal to find anyone still waiting here.", 21)
		elif id == "miri":
			_text(column, "‘The old road still leads past the bell. Show me the way back.’", 25)
		elif on_watch:
			_text(column, "“I’m on watch here. I can come home with you when you’re ready.”", 25)
		elif pledged:
			_text(column, "“I can take my post again.”" if at_post else "“Lead me back to the gathering point if you need me back on watch.”", 25)
		elif dawn and id == "tavin":
			if session.data.hush.people.elin.status == "returned":
				_text(column, "“Elin made it? Then I can stop listening for her footsteps. Take me home.”", 25)
			else:
				_text(column, "“Elin and I can watch this side together if someone can hold the valley end. Or we can head home with you.”", 25)
		elif dawn and id == "elin":
			if session.data.hush.people.tavin.status == "returned":
				_text(column, "“Tavin’s safe? He’ll be wearing a path in the floor waiting for me. Let’s go.”", 25)
			else:
				_text(column, "“Tavin and I can keep watch here together. Or I’ll follow your light home.”", 25)
		else:
			_text(column, "“The way out is clear? I’ll follow you.”", 25)
		_button(column, "Follow me", func(): _hush_action("follow", id); _close())
		if at_post and not on_watch:
			_button(column, "Take your post", func(): _hush_action("watch", id); _close())
		if not on_watch:
			_button(column, "Wait here", func(): _hush_action("wait", id); _close())
	_button(column, "Close", _close)

func _hush_return_menu() -> void:
	var ready: Array = world.hush_survivors_at_return()
	var coming: PackedStringArray
	var approaching: PackedStringArray
	var elsewhere: PackedStringArray
	var people: Dictionary = session.hush_people()
	for id: String in people:
		var person: Dictionary = people[id]
		if id in ready: coming.append(person.name)
		elif person.status == "follow": approaching.append(person.name)
		elif person.known_alive and person.status != "returned": elsewhere.append(person.name)
	modal = "hush_return"
	var column = _page("The road back")
	var dawn: bool = session.data.get("dawn_quest", false)
	var miri: Dictionary = people.miri
	_text(column, "At the crossing · " + (", ".join(coming) if not coming.is_empty() else "No one"), 25)
	if not approaching.is_empty(): _text(column, "On the way to the arch · " + ", ".join(approaching), 24)
	if not elsewhere.is_empty(): _text(column, "Elsewhere in the Hush · " + ", ".join(elsewhere), 24)
	var ending := Finale.ending(_finale_record(), _road_story())
	var watch_notice := Finale.hush_watch_departure(session.data, ready, ending) if dawn or ending == "open" else ""
	if not watch_notice.is_empty(): _text(column, watch_notice, 23)
	var cross_label := "Return to the surface"
	var stay_label := "Stay in the Hush" if approaching.is_empty() else "Wait for arrivals"
	var would_leave_miri: bool = dawn and miri.status != "returned" and "miri" not in ready
	if dawn and "miri" in ready:
		_text(column, "“Tell my dad I’m safe. His name is Varek.”", 23)
		_text(column, "“Nessa or the Thornrest crew can help you find him.”", 23)
		_text(column, "Once home, open the Journal for Miri’s shortcut east.", 21)
		cross_label = "Bring Miri to safety"
	elif would_leave_miri:
		if miri.status == "follow":
			stay_label = "Wait for Miri"
		else:
			_text(column, "Miri is still here. You can come back for her.", 22)
		cross_label = "Cross without Miri"
	else:
		_text(column, "You can cross again for anyone who stays here.", 22)
	if dawn and not ready.is_empty() and ready != ["miri"]:
		cross_label = "Return with those at the arch"
	if not watch_notice.is_empty(): stay_label = "Change who comes with you"
	var reconsider := would_leave_miri or not watch_notice.is_empty()
	if reconsider: _button(column, stay_label, _close)
	_button(column, cross_label, _request_hush_crossing.bind("surface", "surface_refuge"))
	if not reconsider: _button(column, stay_label, _close)

func _take_village() -> void:
	if hush_transitioning or not world.spawn_checked or not world.player.safe_to_save(): return
	if world.hush_in_village(world.traveller_position()):
		_interaction_feedback("Follow the west road past the edge of the village.", false)
		return
	campaign.sync_opening_pose()
	var previous: Dictionary = session.data.duplicate(true)
	var result: Dictionary = session.hush_action("take_village")
	if not result.accepted:
		_interaction_feedback(result.message, false)
		return
	if not _save(false):
		session.data.assign(previous)
		_interaction_feedback(store.error, false)
		return
	world.take_surface_village()
	if not modal.is_empty(): _close()
	_interaction_feedback(result.message, true)

func _request_hush_crossing(destination: String, anchor: String) -> void:
	if destination == "hush":
		if hush_crossing_sealed():
			_interaction_feedback("The final relay sealed this crossing.", false)
			return
		if _festival_unfinished():
			_interaction_feedback("Follow the western market lead before crossing.", false)
			return
	if hush_transitioning or not world.spawn_checked or not world.player.safe_to_save():
		_interaction_feedback("Stand on safe ground before crossing.", false)
		return
	if inline_surface: campaign.sync_opening_pose()
	var pose: Vector3 = world.hush_anchor(anchor)
	var candidate: RefCounted = Store.new().restore_snapshot(session.snapshot())
	var brought: Array = world.hush_survivors_at_return() if destination == "surface" else []
	for id in brought: candidate.hush_gather(id, "hush_entry")
	var result: Dictionary = candidate.hush_transfer(destination, pose, brought)
	if not result.accepted:
		_interaction_feedback(result.message, false)
		return
	candidate.data.yaw = -PI / 2.0 if destination == "hush" else PI / 2.0
	_queue_hush_transition(candidate, result.message, anchor)

func _queue_hush_transition(candidate: RefCounted, message: String, anchor: String = "") -> void:
	if hush_transitioning: return
	hush_transitioning = true
	hush_interrupted = false
	router.clear()
	get_tree().paused = false
	if audio != null: audio.update_pause()
	hush_loading = ColorRect.new()
	hush_loading.color = Color("101918")
	canvas.show()
	canvas.add_child(hush_loading)
	hush_loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var label := Label.new()
	hush_loading.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text = "Finding solid ground…"
	label.add_theme_font_size_override("font_size", 32)
	_prepare_hush_destination.call_deferred(candidate, message, anchor)

func _prepare_hush_destination(candidate: RefCounted, message: String, anchor: String) -> void:
	if not is_inside_tree(): return
	# Validate the destination physics before committing this crossing.
	var source_session := session
	var previous: Dictionary = campaign.session.data.duplicate(true)
	var surface_ground: Dictionary = campaign.world.terrain.capture_return_ground() if inline_surface else {}
	hush_source_world = campaign.detach_district_space()
	campaign.session.capture_district(candidate)
	campaign.mount_district_space(candidate, null, true)
	var destination: Node3D = campaign.world if inline_surface else world
	if not anchor.is_empty():
		var landing: Vector3 = world.hush_anchor(anchor)
		if candidate.hush_checkpoint(anchor, landing):
			candidate.data.position = [landing.x, landing.y, landing.z]
			if inline_surface:
				var local: Vector3 = world.to_global(landing)
				campaign.session.data.position = [local.x, local.y, local.z]
				campaign.session.data.last_safe_position = campaign.session.data.position.duplicate()
			destination.player.restore_pose()
		else:
			destination.spawn_failed = true

	var tree := get_tree()
	for frame in 45:
		await tree.physics_frame
		if not is_inside_tree(): return
		if hush_interrupted or destination.spawn_failed or destination.spawn_checked: break

	var problem := ""
	if hush_interrupted:
		problem = "Journey paused before the crossing. You are still at the previous approach."
	elif not destination.spawn_checked or destination.spawn_failed:
		problem = "The far approach could not be reached. You can try the crossing again."
	else:
		if inline_surface and anchor == Session.HushRescue.REFUGE:
			campaign.session.activate_surface_refuge(RespawnRefuges.FANE_REFUGE)
		if not campaign.save_district(candidate): problem = store.error

	if problem.is_empty():
		hush_source_world.free()
		tracked_neighbour = ""
		surface_return_ground = surface_ground
		destination.hush_staging = false
		autosave_pending = false
		recovery_attempt = 0
	else:
		var rejected: Node3D = campaign.detach_district_space()
		rejected.queue_free()
		campaign.session.data = previous
		campaign.mount_district_space(source_session, hush_source_world)
	hush_source_world = null
	hush_transitioning = false
	canvas.remove_child(hush_loading)
	hush_loading.queue_free()
	hush_loading = null
	_close()
	_interaction_feedback(message if problem.is_empty() else problem, problem.is_empty())
	if quit_after_hush_transition:
		quit_after_hush_transition = false
		request_exit(true)

func _exit_tree() -> void:
	if is_instance_valid(hush_source_world): hush_source_world.free()

func _handle_lifecycle_notification(what: int) -> void:
	if router == null or campaign.checkpoint_loading: return
	if hush_transitioning:
		if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
			system_paused = true
			hush_interrupted = true
		elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
			system_paused = false
		return
	if inline_surface and modal.is_empty():
		if what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED] and system_paused:
			system_paused = false
			if not campaign.system_paused: _pause_state()
		return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		if what == NOTIFICATION_APPLICATION_PAUSED and modal != "exit_confirmation":
			_save(false)
		system_paused = true
		_pause_state()
	else:
		super._handle_lifecycle_notification(what)
