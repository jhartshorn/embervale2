extends Node

signal return_to_title

const Almanac := preload("res://src/game/authored_almanac.gd")
const Geography = preload("res://src/world/authored_geography.gd")
const World = preload("res://src/world/authored_world.gd")
const Quest = preload("res://src/game/authored_quest.gd")
const Keepsakes = preload("res://src/game/authored_keepsakes.gd")
const SideQuests = preload("res://src/game/authored_side_quests.gd")
const Session = preload("res://src/game/authored_session.gd")
const Roads = preload("res://src/world/authored_road_network.gd")
const Guide = preload("res://src/app/quest_guide.gd")
const CombatHud = preload("res://src/app/combat_hud.gd")
const Atlas = preload("res://src/app/authored_atlas.gd")
const InteriorMap = preload("res://src/app/authored_interior_map.gd")
const Ambience = preload("res://src/audio/authored_ambience.gd")
const BODY_FONT = preload("res://assets/fonts/Barlow-Regular.ttf")
const TITLE_FONT = preload("res://assets/fonts/CrimsonText-Regular.ttf")
const PAPER := Color("f5edcf")
const GOLD := Color("ffce76")
const DARK := Color("19241fe8")
const TRAVEL := {
	"fane_entry": ["fane", "entry"], "fane_exit": ["surface", "sunken_fane"],
	"fane_threshold": ["hush", "entry"], "hush_exit": ["fane", "fane_threshold"],
	"hush_return": ["fane", "entry"],
	"sea_gate_entry": ["sea_gate", "entry"], "sea_gate_exit": ["surface", "sea_gate"],
	"sea_gate_stairs_exit": ["surface", "sea_gate"],
	"pressure_gallery_entry": ["pressure_gallery", "entry"], "pressure_gallery_exit": ["surface", "stillmere_outlook"],
	"gallery_stairs_exit": ["surface", "stillmere_outlook"],
	"headworks_entry": ["headworks", "entry"], "headworks_exit": ["surface", "headworks"],
	"headworks_threshold": ["headworks_hush", "entry"],
	"headworks_hush_exit": ["headworks", "headworks_threshold"],
	"headworks_return": ["headworks", "headworks_threshold"],
	"headworks_watch_crossing": ["headworks_hush", "entry"],
}
const STATIC_INTERACTIONS := {
	"fane_arch_closed": "The Fane arch is quiet. Iven shut it from the Hush.",
	"sea_gate_locked": "The stair is barred for the rising tide. Captain Rusk has the key.",
	"headworks_locked": "The sluice is locked. Its countermark matches a gate downriver.",
	"headworks_arch_retired": "Iven barred the arch after the flood. The spillway still carries the river to sea.",
}

var router: RefCounted
var store: RefCounted
var session: RefCounted
var settings: Dictionary
var slot := ""
var menu_theme: Theme
var world: Node3D
var audio: Node
var ambience := Ambience.new()
var geography := Geography.new()
var roads := Roads.new(geography.roads())
var canvas: CanvasLayer
var field: Control
var guide: Control
var reading_scroll: ScrollContainer
var region: Label
var hints: Label
var nearby: Label
var notification: Label
var combat_hud: PanelContainer
var combat_status: Label
var hurt_overlay: ColorRect
var overlay: Control
var map_view: Control
var modal := ""
var notice_seconds := 0.0
var suspended := false
var hide_overland_guide := false
var _chart_task := -1
var _chart := ImageTexture.new()


class ChartJob extends RefCounted:
	var image: Image

	func prepare(geography: RefCounted) -> void:
		image = Atlas.render_chart(geography)


var _chart_job: ChartJob


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_field()
	add_child(ambience)
	_mount_world()
	_chart_job = ChartJob.new()
	_chart_task = WorkerThreadPool.add_task(_chart_job.prepare.bind(geography), false, "Authored atlas")
	get_tree().paused = false


func _exit_tree() -> void:
	if _chart_task != -1: WorkerThreadPool.wait_for_task_completion(_chart_task)


func playing() -> bool:
	return modal.is_empty() and not suspended and is_instance_valid(world) and world.spawn_checked


func toast(message: String) -> void:
	notification.text = message
	notice_seconds = maxf(5.0, float(message.split(" ", false).size()) / 3.0 + 1.0)
	notification.get_parent().show()


func hurt_flash() -> void:
	hurt_overlay.color.a = 0.19


func defeat(_last_ground: Vector3) -> void:
	_recover.call_deferred()


func _recover() -> void:
	if not playing(): return
	_restore_combat_resources()
	_mount_world()
	toast("You return to your last checkpoint.")


func _restore_combat_resources() -> void:
	session.data.hp = Session.MAX_HP
	session.data.stamina = 100
	session.data.magicka = 100


func _mount_world() -> void:
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
	world = World.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.app = self
	world.router = router
	world.session = session
	world.geography = geography
	world.roads = roads
	add_child(world)


func interact() -> void:
	if not playing(): return
	var target: Dictionary = world.focused()
	if target.is_empty(): return
	var id: String = target.id
	if session.area != "surface" and _dungeon_control(target): return
	if id.begins_with("door_") or id == "home_exit":
		router.clear()
		notice_seconds = 0.0
		if id == "home_exit": world.exit_home()
		else: world.enter_home(id.trim_prefix("door_"))
		return
	if id.begins_with("home_note_"):
		_dialogue(target.speaker, target.message)
		return
	if id.begins_with("local_"):
		var chat: Dictionary = world.routines.act(id)
		_dialogue(chat.speaker, chat.message)
		return
	var side_target := SideQuests.target(session.side_quests, id)
	if not side_target.is_empty():
		_side_interact(id, side_target.site)
		return
	if id.begins_with("wayside_"):
		_help_at_wayside(id.trim_prefix("wayside_"))
		return
	if id in ["alder_hollow", "cinder_overlook"]:
		var reading: Dictionary = world.valley_sites.act(id)
		_dialogue(reading.speaker, reading.message)
		return
	if id.begins_with("region_"):
		var reading: Dictionary = world.regional_sites.act(id)
		_dialogue(reading.speaker, reading.message)
		return
	if STATIC_INTERACTIONS.has(id):
		toast(STATIC_INTERACTIONS[id])
		return
	if id.begins_with("brine_"):
		_coastal_interact(id)
		return
	if id.begins_with("rest_"):
		_rest_at(id.trim_prefix("rest_"))
		return
	if id == Quest.HEADWORKS_CHARTER:
		_choose_charter()
		return
	_commit_interaction(id)


func _commit_interaction(id: String, charter: String = "") -> void:
	var previous_quest: Dictionary = session.quest
	var previous_area: String = session.area
	var previous_anchor: String = session.checkpoint
	var next_quest := previous_quest.duplicate(true)
	var destination := previous_area
	var checkpoint := id
	var event := {"speaker": "", "message": ""}
	if TRAVEL.has(id):
		destination = TRAVEL[id][0]
		checkpoint = TRAVEL[id][1]
		if next_quest.stage == id: event = Quest.act(next_quest, id)
	else:
		if previous_area == "surface":
			checkpoint = world.surface_site(Quest.objective(previous_quest))
		event = Quest.act(next_quest, id, charter)
		if not event.accepted: return
		checkpoint = event.get("checkpoint", checkpoint)
	session.quest = next_quest
	session.enter_area(destination, checkpoint)
	if not store.save_session(session, slot):
		session.quest = previous_quest
		session.enter_area(previous_area, previous_anchor)
		toast("Checkpoint could not be saved. Try again.")
		return
	if World.HUSH_WARDS.has(next_quest.stage) or World.HUSH_WARDS.has(id):
		_restore_combat_resources()
	if destination != previous_area:
		_mount_world()
		router.clear()
	else:
		world.update_quest()
	if id == "tidewatch": ambience.bell()
	if not event.speaker.is_empty():
		_dialogue(event.speaker, event.message)
	elif not event.message.is_empty():
		toast(event.message)



func _dungeon_control(target: Dictionary) -> bool:
	var id: String = target.id
	if world.ward_blocks(id): return true
	var interior: Node3D = world.interior
	if not interior.has_method("ready_for"): return false
	var message: String = interior.ready_for(id) if id == session.quest.stage else interior.act_control(id)
	if message.is_empty(): return false
	if id.ends_with("_plate") or id.ends_with("_clue"):
		_dialogue(target.get("speaker", Session.AREA_NAMES[session.area]), message)
	else:
		toast(message)
	return true


func _side_interact(id: String, site: String) -> void:
	var previous: Dictionary = session.side_quests
	var draft := previous.duplicate(true)
	var reply := SideQuests.act(draft, id)
	if reply.is_empty(): return
	if reply.changed:
		var old_checkpoint: String = session.checkpoint
		session.side_quests = draft
		if not Session.checkpoint_label("surface", site).is_empty(): session.checkpoint = site
		if not store.save_session(session, slot):
			session.side_quests = previous
			session.checkpoint = old_checkpoint
			toast("Checkpoint could not be saved. Try again.")
			return
		world.update_quest()
	if reply.get("sound") == "bell": ambience.bell()
	if not reply.speaker.is_empty(): _dialogue(reply.speaker, reply.message)
	elif not reply.message.is_empty(): toast(reply.message)


func _help_at_wayside(id: String) -> void:
	var site: Dictionary = Keepsakes.SITES[id]
	if session.keepsakes.has(id):
		_read_note(id, false)
		return
	# Record the repair without moving the last safe checkpoint.
	session.keepsakes[id] = true
	if not store.save_session(session, slot):
		session.keepsakes.erase(id)
		toast("Could not save this wayside note. Try again.")
		return
	world.waysides.update_nearby(world.global_map_point(), session.keepsakes)
	if id in ["chimes", "harp", "orrery"]: ambience.bell()
	var button: String = router.hint("pause") + " → " if router.uses_controller() else router.hint("journal") + "  "
	toast("New note  ·  %s  ·  %sJournal" % [site.title, button])


func _rest_at(id: String) -> void:
	var previous: String = session.checkpoint
	session.checkpoint = id
	if not store.save_session(session, slot):
		session.checkpoint = previous
		toast("Checkpoint could not be saved. Try again.")
		return
	toast("Journey saved at " + Session.TOWNS[id] + ".")


func _choose_charter() -> void:
	var stage: Dictionary = Quest.STAGES[Quest.HEADWORKS_CHARTER]
	var column := _page(stage.speaker, "charter", true)
	_text(column, stage.message, 25, PAPER)
	var choices := _scroll_body(column)
	_button(choices, "Keep the crossing under watch", _accept_charter.bind("watch"), true)
	_button(choices, "Retire the crossing", _accept_charter.bind("seal"))
	_button(choices, "Decide later", dismiss_dialogue)


func _accept_charter(choice: String) -> void:
	dismiss_dialogue()
	_commit_interaction(Quest.HEADWORKS_CHARTER, choice)


func _coastal_interact(id: String) -> void:
	var previous: String = session.coast_story
	var old_checkpoint: String = session.checkpoint
	var reply: Dictionary = world.coast.act(previous, id)
	if reply.state != previous:
		session.coast_story = reply.state
		session.checkpoint = "tidewatch" if id == "brine_crew" else "brine_head"
		if not store.save_session(session, slot):
			session.coast_story = previous
			session.checkpoint = old_checkpoint
			toast("Checkpoint could not be saved. Try again.")
			return
		world.update_quest()
	if not reply.speaker.is_empty(): _dialogue(reply.speaker, reply.message)
	elif not reply.message.is_empty(): toast(reply.message)


func _process(delta: float) -> void:
	if _chart_task != -1 and WorkerThreadPool.is_task_completed(_chart_task):
		WorkerThreadPool.wait_for_task_completion(_chart_task)
		_chart_task = -1
		_chart = ImageTexture.create_from_image(_chart_job.image)
		_chart_job = null
		if map_view is Atlas:
			map_view.chart = _chart
			map_view.queue_redraw()
	var visible_field: bool = is_instance_valid(world) and world.spawn_checked and modal.is_empty()
	field.visible = visible_field
	ambience.volume = float(settings.get("volume", 0.65))
	ambience.update(session.data.space, world.global_map_point(), geography, delta, visible_field and not suspended,
		session.sky, world.is_indoors(), Almanac.daylight(session.minutes()))
	if not visible_field:
		if not modal.is_empty():
			var direction: String = router.menu_stick(delta, modal == "atlas", not suspended)
			if not direction.is_empty(): _move_focus(direction)
		return
	var objective := Quest.objective(session.quest)
	var wandering: bool = hide_overland_guide and session.area == "surface"
	var marker: Dictionary = {} if wandering else world.guide_target(objective)
	var focus: Dictionary = world.focused()
	var matches_guide: bool = focus.get("id") == marker.get("id") and not marker.has("via")
	var binding: String = router.hint("interact") if matches_guide else ""
	_update_combat_field()
	var status_card := combat_status.get_parent() as Control
	var status_bounds := status_card.get_global_rect() if status_card.visible else Rect2()
	guide.update_target(world.player.global_position, world.player.camera, marker, settings.text_scale,
		binding, focus.get("id", ""), status_bounds)
	var point: Vector2 = world.global_map_point()
	region.text = world.surface_region(point) if session.area == "surface" else Session.AREA_NAMES[session.area]
	var roomy: bool = field.size.x >= 960.0 * settings.text_scale
	if Quest.finished(session.quest) and roomy: region.text += "  ·  The flood is stopped"
	if session.area == "surface":
		region.text += "\n%s  ·  %s" % [Almanac.time_label(session.minutes()), session.weather()]
	hints.text = "%s  Atlas     %s  Pause" % [router.hint("map"), router.hint("pause")]
	if roomy and not router.uses_controller():
		hints.text = "%s  Journal     " % router.hint("journal") + hints.text
	nearby.text = "%s   %s" % [router.hint("interact"), focus.prompt] if not focus.is_empty() else ""
	nearby.get_parent().visible = not focus.is_empty() and binding.is_empty()
	notice_seconds = maxf(0.0, notice_seconds - delta)
	notification.get_parent().visible = notice_seconds > 0.0
	guide.cover_pin(nearby.get_parent(), notification.get_parent())
	hurt_overlay.color.a = move_toward(hurt_overlay.color.a, 0.0, delta * 0.9)


func _update_combat_field() -> void:
	var ward: Node3D = world.hush_ward
	var visible: bool = is_instance_valid(ward) and ward.engaged()
	combat_hud.visible = visible
	combat_status.get_parent().visible = visible
	if not visible: return
	var calling: String = session.data.calling
	var resource: String = "magicka" if calling == "Mage" else "stamina"
	combat_hud.update_status(calling, int(session.data[resource]), 100,
		router.hint("primary"), router.hint("heavy"), world.player.combat_cost("heavy"), settings.text_scale)
	combat_status.text = "%s  %d/%d
%s
Health  %d/%d" % [
		ward.display_name(), ward.hp, ward.max_hp, ward.status(), session.data.hp, Session.MAX_HP,
	]


func _input(event: InputEvent) -> void:
	if suspended or not is_instance_valid(world): return
	var action: String = router.parse(event, not modal.is_empty())
	if action.is_empty(): return
	var viewport := get_viewport()
	if not modal.is_empty():
		match action:
			"ui_cancel", "pause", "map":
				if modal == "leave": _pause()
				else: dismiss_dialogue()
			"ui_accept":
				var button := viewport.gui_get_focus_owner() as Button
				if button != null and overlay.is_ancestor_of(button): button.pressed.emit()
			"ui_up", "ui_down", "ui_left", "ui_right":
				_move_focus(action)
			_:
				return
	elif playing():
		match action:
			"interact": interact()
			"map": _atlas()
			"pause", "inventory": _pause()
			"journal": _journal()
			_: world.player.action(action)
	else:
		return
	viewport.set_input_as_handled()


func _move_focus(action: String) -> void:
	if is_instance_valid(reading_scroll):
		var signum := -1 if action in ["ui_up", "ui_left"] else 1
		reading_scroll.scroll_vertical += signum * roundi(62 * settings.text_scale)
		return
	var focused := get_viewport().gui_get_focus_owner()
	if not is_instance_valid(focused) or not overlay.is_ancestor_of(focused): return
	var next := focused.find_prev_valid_focus() if action in ["ui_up", "ui_left"] else focused.find_next_valid_focus()
	if is_instance_valid(next) and overlay.is_ancestor_of(next): next.grab_focus()


func lifecycle(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		suspended = true
		get_tree().paused = true
		router.clear()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
		suspended = false
		get_tree().paused = not modal.is_empty()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if modal.is_empty() or modal == "leave": _pause()
		else: dismiss_dialogue()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		get_tree().quit()


func dismiss_dialogue() -> void:
	if is_instance_valid(overlay):
		overlay.hide()
		overlay.queue_free()
		overlay = null
		map_view = null
		reading_scroll = null
	modal = ""
	router.clear()
	get_tree().paused = suspended


func _dialogue(speaker: String, message: String) -> void:
	var small: bool = get_viewport().get_visible_rect().size.y < 540.0 * settings.text_scale
	var column := _page(speaker, "dialogue", small)
	# Keep the action fixed. Focusing Continue must never scroll past the
	# first line. The same stick and arrows that move menu focus page the text.
	var body := _scroll_body(column)
	reading_scroll = body.get_parent()
	_text(body, message, 27, PAPER)
	_button(column, "Continue", dismiss_dialogue, true)


func _journal() -> void:
	var objective := Quest.objective(session.quest)
	var ending: String = Quest.CHARTERS.get(session.quest.get("charter", ""), "")
	var compact: bool = get_viewport().get_visible_rect().size.y < 540.0 * settings.text_scale
	var column := _page(objective.get("chapter_name", "The Absent Keeper"), "journal", compact, true)
	_text(column, objective.get("action", ending), 27, PAPER)
	_button(column, "Regional stories", _regional_journal, true)
	_button(column, "Wayside notes", _wayside_journal)
	if not objective.is_empty():
		_button(column, "Show outdoor guide" if hide_overland_guide else "Hide outdoor guide", _toggle_guide)
	if session.area == "surface": _button(column, "Wait for a while", _wait_menu)
	_button(column, "Back", dismiss_dialogue)


func _wait_menu() -> void:
	var column := _page("Wait for a while", "journal", true, true)
	_text(column, "Day %d  ·  %s  ·  %s" % [1 + floori(session.minutes() / Almanac.DAY),
		Almanac.time_label(session.minutes()), session.weather()], 25, GOLD)
	_text(column, "Time passes here. Continue will still return you to %s." % session.checkpoint_name(), 22, PAPER)
	_button(column, "One hour", _wait_until.bind(-1), true)
	var times := [6, 8, 12, 18, 22]
	var ticks: int = session.valley_ticks
	times.sort_custom(func(a: int, b: int): return Almanac.until(ticks, a) < Almanac.until(ticks, b))
	for hour: int in times:
		var label := "Tomorrow" if floori(session.minutes()) % Almanac.DAY >= hour * 60 else "Today"
		_button(column, "%s  ·  %02d:00" % [label, hour], _wait_until.bind(hour))
	_button(column, "Back to journal", _journal)


func _wait_until(hour: int) -> void:
	var previous: int = session.valley_ticks
	session.valley_ticks = Almanac.until(previous, hour)
	if not store.save_session(session, slot):
		session.valley_ticks = previous
		dismiss_dialogue()
		toast("Could not save. The time has not changed.")
		return
	world.refresh_sky(world.global_map_point())
	world.refresh_life(world.global_map_point())
	dismiss_dialogue()
	toast("Day %d  ·  %s  ·  %s" % [1 + floori(session.minutes() / Almanac.DAY),
		Almanac.time_label(session.minutes()), session.weather()])


func _toggle_guide() -> void:
	hide_overland_guide = not hide_overland_guide
	dismiss_dialogue()


func _wayside_journal(selected := "") -> void:
	var column := _page("Wayside notes", "journal", true, true)
	_text(column, "Follow the stones by a forked red ribbon to find a wayside story.", 23, PAPER)
	if session.keepsakes.is_empty():
		_text(column, "Look just past the market at Wayfarer’s Rest.", 23, GOLD)
	var first := true
	for id: String in Keepsakes.SITES:
		if not session.keepsakes.has(id): continue
		_button(column, Keepsakes.SITES[id].title, _read_note.bind(id, true), id == selected or (first and selected.is_empty()))
		first = false
	_button(column, "Back to journal", _journal, first)


func _read_note(id: String, from_journal: bool) -> void:
	var site: Dictionary = Keepsakes.SITES[id]
	var column := _page(site.title, "journal", true, true)
	_text(column, geography.region_at(site.point.x, site.point.y), 20, GOLD)
	_text(column, site.note, 22, PAPER)
	if from_journal: _button(column, "Back to wayside notes", _wayside_journal.bind(id), true)
	else: _button(column, "Continue", dismiss_dialogue, true)


func _regional_journal() -> void:
	var column := _page("Regional stories", "journal", false, true)
	var stories := SideQuests.journal(session.side_quests)
	var brine := {
		"briefed": "Follow the coast road east to inspect the signal.",
		"inspected": "Replace the wick and light the signal.",
		"lit": "Return to Iona by the shore trail.",
		"complete": "The signal is burning and the boats are home.",
	}
	if brine.has(session.coast_story):
		var finished: bool = session.coast_story == "complete"
		var site := "tidewatch" if session.coast_story == "lit" else "brine_head"
		stories.append({"title": "Brine Head", "action": brine[session.coast_story],
			"site": site, "complete": finished})
	if stories.is_empty():
		_text(column, "Ask around the settlements to find local stories.", 23, PAPER)
	for index in stories.size():
		var story: Dictionary = stories[index]
		_button(column, story.title, _side_journal.bind(story), index == 0)
	_button(column, "Back to journal", _journal, stories.is_empty())


func _side_journal(story: Dictionary) -> void:
	var column := _page(story.title, "journal", false, true)
	_text(column, story.action, 25, PAPER)
	if story.complete:
		_text(column, "Story complete", 21, GOLD)
	else:
		_button(column, "Show on atlas", _atlas.bind(true, story), true)
	_button(column, "Back to regional stories", _regional_journal, story.complete)


func _pause() -> void:
	var compact: bool = get_viewport().get_visible_rect().size.y < 620.0 * settings.text_scale
	var column := _page("Journey paused", "pause", compact, true)
	_button(column, "Resume", dismiss_dialogue, true)
	_button(column, "Atlas", _atlas)
	_button(column, "Journal", _journal)
	var save_hint := "Save at objectives, dungeon entrances and town rests."
	if world.home: save_hint = "This visit keeps your checkpoint at %s." % session.checkpoint_name()
	_text(column, save_hint, 21, PAPER)
	_button(column, "Return to title", _confirm_leave)


func _confirm_leave() -> void:
	var compact: bool = get_viewport().get_visible_rect().size.y < 540.0 * settings.text_scale
	var column := _page("Return to title?", "leave", compact, true)
	_text(column, "Continue will resume at %s." % session.checkpoint_name(), 26, PAPER)
	_button(column, "Keep playing", dismiss_dialogue, true)
	_button(column, "Return to title", func(): return_to_title.emit())


func _atlas(show_valley: bool = false, story: Dictionary = {}) -> void:
	var local: bool = session.area != "surface" and not show_valley
	var title := "Embervale atlas"
	if not story.is_empty(): title = story.title
	elif local: title = Session.AREA_NAMES[session.area]
	var column := _page(title, "atlas", true)
	var objective := Quest.objective(session.quest)
	if local:
		map_view = InteriorMap.new()
		map_view.floors = world.interior.map_floors()
		var point: Vector3 = world.player.position
		map_view.player_point = Vector2(point.x, point.z)
		var exit: Vector3 = world.anchor(session.area + "_exit")
		map_view.exit = Vector2(exit.x, exit.z)
		if not objective.is_empty():
			var target: Vector3 = world.anchor(world.guide_target(objective).id)
			if not target.is_equal_approx(exit): map_view.objective = Vector2(target.x, target.z)
	else:
		map_view = Atlas.new()
		map_view.geography = geography
		map_view.chart = _chart if _chart_task == -1 else null
		map_view.player_point = world.global_map_point()
		map_view.overview = show_valley
		if session.coast_story in ["lit", "complete"]:
			map_view.shore_trail = PackedVector2Array(World.CoastStory.SHORE_TRAIL)
		if not objective.is_empty():
			map_view.objective_id = world.surface_site(objective)
		if not story.is_empty(): map_view.side_id = story.site
	map_view.text_scale = float(settings.get("text_scale", 1.0))
	map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(map_view)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)
	if not story.is_empty():
		_button(row, "Back to story", _side_journal.bind(story), true)
	elif session.area != "surface":
		_button(row, "Whole valley" if local else "Local map", _atlas.bind(local), true)
	else:
		var extent := _button(row, "Nearby roads" if map_view.overview else "Whole valley", Callable(), true)
		extent.pressed.connect(func():
			map_view.overview = not map_view.overview
			extent.text = "Nearby roads" if map_view.overview else "Whole valley"
			map_view.queue_redraw()
		)
	_button(row, "Close atlas", dismiss_dialogue)


func _build_field() -> void:
	canvas = CanvasLayer.new()
	add_child(canvas)
	field = Control.new()
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(field)
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hurt_overlay = ColorRect.new()
	hurt_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hurt_overlay.color = Color(0.8, 0.20, 0.17, 0.0)
	field.add_child(hurt_overlay)
	hurt_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	guide = Guide.new()
	field.add_child(guide)
	region = _field_card(Vector2.ZERO, Vector2(18, 18), 22, GOLD)
	hints = _field_card(Vector2(1, 0), Vector2(-18, 18), 21, PAPER)
	nearby = _field_card(Vector2(0.5, 1), Vector2(0, -22), 24, GOLD)
	notification = _field_card(Vector2(0.5, 1), Vector2(0, -79), 22, PAPER)
	notification.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notification.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.resized.connect(_size_notification)
	_size_notification()
	nearby.get_parent().hide()
	notification.get_parent().hide()
	combat_status = _field_card(Vector2.ZERO, Vector2(18, 60), 21, PAPER)
	combat_status.get_parent().hide()
	combat_hud = CombatHud.new()
	field.add_child(combat_hud)
	combat_hud.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	combat_hud.offset_left = 18
	combat_hud.offset_top = -76
	combat_hud.hide()



func _size_notification() -> void:
	notification.custom_minimum_size.x = clampf(field.size.x - 56.0, 0.0, 620.0)


func _field_card(anchor: Vector2, inset: Vector2, font_size: int, colour: Color) -> Label:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _panel_style(12, 7))
	field.add_child(card)
	card.anchor_left = anchor.x
	card.anchor_right = anchor.x
	card.anchor_top = anchor.y
	card.anchor_bottom = anchor.y
	var label := _text(card, "", font_size, colour)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	card.resized.connect(func():
		card.position = field.size * anchor + inset - card.size * anchor
	)
	field.resized.connect(func():
		card.position = field.size * anchor + inset - card.size * anchor
	)
	return label


func _page(title: String, mode: String, wide: bool = false, scroll: bool = false) -> VBoxContainer:
	dismiss_dialogue()
	modal = mode
	get_tree().paused = true
	router.clear()
	overlay = ColorRect.new()
	overlay.color = Color("101913bf")
	overlay.theme = menu_theme
	canvas.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _panel_style(24, 20))
	overlay.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.anchor_left = 0.04 if wide else 0.23
	frame.anchor_right = 0.96 if wide else 0.77
	frame.anchor_top = 0.035 if wide else 0.17
	frame.anchor_bottom = 0.965 if wide else 0.83
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	frame.add_child(column)
	_text(column, title, 42, GOLD).add_theme_font_override("font", TITLE_FONT)
	return _scroll_body(column) if scroll else column


func _scroll_body(column: VBoxContainer) -> VBoxContainer:
	var viewport := ScrollContainer.new()
	viewport.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	viewport.follow_focus = true
	viewport.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(viewport)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	viewport.add_child(body)
	return body


func _panel_style(horizontal: float, vertical: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = DARK
	style.border_color = Color("90805e")
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left = horizontal
	style.content_margin_right = horizontal
	style.content_margin_top = vertical
	style.content_margin_bottom = vertical
	return style


func _text(parent: Control, text: String, font_size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", BODY_FONT)
	label.add_theme_font_size_override("font_size", roundi(font_size * float(settings.get("text_scale", 1.0))))
	label.add_theme_color_override("font_color", colour)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _button(parent: Control, title: String, callback: Callable, focus: bool = false) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 48
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if callback.is_valid(): button.pressed.connect(callback)
	parent.add_child(button)
	if focus: _focus_button.call_deferred(button)
	return button


func _focus_button(button: Button) -> void:
	if is_instance_valid(button) and button.is_visible_in_tree() and is_instance_valid(overlay) and overlay.is_ancestor_of(button):
		button.grab_focus()
		# The first layout pass still has the scroll area's old dimensions.
		# Reconcile once the text has wrapped, unless the player already moved.
		var scroll := button.get_parent().get_parent() as ScrollContainer
		if scroll == null: return
		await get_tree().process_frame
		if is_instance_valid(button) and button.has_focus() and button.is_visible_in_tree():
			scroll.scroll_vertical = 0
			await get_tree().process_frame
			if is_instance_valid(button) and button.has_focus() and button.is_visible_in_tree():
				scroll.ensure_control_visible(button)
