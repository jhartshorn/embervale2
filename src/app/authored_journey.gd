extends Node

signal settings_changed
signal return_to_title
signal first_field_ready

const Almanac := preload("res://src/game/authored_almanac.gd")
const CampVignette := preload("res://src/app/camp_vignette.gd")
const Geography = preload("res://src/world/authored_geography.gd")
const Harbour := preload("res://src/world/authored_harbour.gd")
const World = preload("res://src/world/authored_world.gd")
const KeeperMenu = preload("res://src/app/keeper_menu.gd")
const Tales = preload("res://src/game/keeper_tales.gd")
const Quest = preload("res://src/game/authored_quest.gd")
const Keepsakes = preload("res://src/game/authored_keepsakes.gd")
const StoryPoints := preload("res://src/world/authored_story_points.gd")
const SideQuests = preload("res://src/game/authored_side_quests.gd")
const Session = preload("res://src/game/authored_session.gd")
const Roads = preload("res://src/world/authored_road_network.gd")
const Guide = preload("res://src/app/quest_guide.gd")
const CombatHud = preload("res://src/app/combat_hud.gd")
const Atlas = preload("res://src/app/authored_atlas.gd")
const FastTravel := preload("res://src/app/fast_travel.gd")
const InteriorMap = preload("res://src/app/authored_interior_map.gd")
const AudioSettings = preload("res://src/app/audio_settings.gd")
const Soundscape = preload("res://src/audio/soundscape.gd")
const Ambience = preload("res://src/audio/authored_ambience.gd")
const UI := preload("res://src/app/journey_ui.gd")
const Glyphs := preload("res://src/input/glyphs.gd")
const Minimap := preload("res://src/app/authored_minimap.gd")
const Hearts := preload("res://src/app/heart_meter.gd")
const PAPER := UI.IVORY
const GOLD := UI.GOLD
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
var loading_screen: ColorRect
var world: Node3D
var audio_warning: Label
var audio: Soundscape
var ambience := Ambience.new()
var camp_rng := RandomNumberGenerator.new()
var geography := Geography.new()
var roads := Roads.new(geography.roads())
var canvas: CanvasLayer
var field: Control
var guide: Control
var reading_scroll: ScrollContainer
var minimap: Control
var region: Label
var conditions: Label
var region_card: PanelContainer
var hearts: Control
var page_title: Label
var page_hints: Label
var advance: Button
var page_back := Callable()
var journal_back := Callable()
var atlas_back := Callable()
var hints: Label
var nearby: Label
var notification: Label
var combat_hud: PanelContainer
var ward_card: PanelContainer
var ward_title: Label
var ward_health: Label
var ward_meter: ProgressBar
var combat_status: Label
var hurt_overlay: ColorRect
var overlay: Control
var map_view: Control
var atlas_caption: Label
var atlas_extent: Button
var travel: FastTravel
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
	var staged := is_instance_valid(loading_screen)
	if staged:
		await loading_screen.wait_for_frame()
		if not is_inside_tree(): return
	_build_field()
	if staged: canvas.hide()
	audio = Soundscape.new()
	audio.app = self
	audio.effects_only = true
	add_child(audio)
	ambience.bus = audio.bus
	add_child(ambience)
	_mount_world(staged)
	if staged and not world.construction_complete:
		await world.construction_finished
		if not is_inside_tree(): return
	_chart_job = ChartJob.new()
	_chart_task = WorkerThreadPool.add_task(_chart_job.prepare.bind(geography), false, "Authored atlas")
	get_tree().paused = suspended


func _exit_tree() -> void:
	if _chart_task != -1: WorkerThreadPool.wait_for_task_completion(_chart_task)


func playing() -> bool:
	return not is_instance_valid(loading_screen) and modal.is_empty() and not suspended and is_instance_valid(world) and world.spawn_checked \
		and not (world.sluice and world.sluice.crossing)


func toast(message: String) -> void:
	Glyphs.plain(notification, message)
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


func _mount_world(staged_start := false) -> void:
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
	world = World.new()
	world.staged_start = staged_start
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.app = self
	world.router = router
	world.session = session
	world.geography = geography
	world.roads = roads
	add_child(world)


func _watching_fleet() -> bool:
	return world.active_area == "surface" and world.surface.harbour.lookout.current


func interact() -> void:
	if not playing(): return
	if _watching_fleet():
		world.player.camera.make_current()
		return
	var target: Dictionary = world.focused()
	if target.is_empty(): return
	var id: String = target.id
	if id.begins_with("depth_"):
		world.depths.interact(id)
		return
	if id in [Quest.MIRECROSS_PILOT, "tale_family", "tale_punt_w", "tale_punt_e"]:
		if id == Quest.MIRECROSS_PILOT: world.sluice.operate()
		else: world.sluice.interact(id)
		return
	if id.begins_with("road_") or id.begins_with("echo_"):
		world.roads_scene.interact(id)
		return
	if id.begins_with("tale_"):
		world.homeward.interact(id)
		return
	if id == Harbour.SPYGLASS:
		world.surface.harbour.lookout.make_current()
		return
	if id == Harbour.BELL:
		if world.surface.harbour.ring(session.data.tick):
			ambience.bell()
			world.daylight.scatter_gulls(Harbour.LIGHT + Vector3(-8, 1, -3))
			toast("The little bell rings out. Six gulls answer at once.")
		return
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
		if id == "local_wayfarers_rest" and Quest.passed(session.quest.stage, Quest.HUSH_KEEPER):
			chat.message = Tales.mara(session)
		if Quest.finished(session.quest):
			var ending := Quest.homecoming(id, session.quest.charter)
			if not ending.is_empty(): chat.message = ending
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
		if id == "region_star_ring" and SideQuests.step(session.side_quests, "first_frost") > 0:
			# Use the live front over the destination, including midnight rollover.
			var fold: Vector2 = world.surface.places.cloudfold
			var arrival: float = session.minutes() + 60.0
			var weather := Almanac.weather(arrival, fold, geography.biome_at(fold.x, fold.y))
			_dialogue(reading.speaker, "%s\n\nCloudfold in one hour  ·  %s  ·  %s" % [
				reading.message, Almanac.time_label(arrival), Almanac.NAMES[weather]])
		else:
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
	if id == "iven_on_watch":
		_dialogue("Iven", "Mara’s bringing supper up the pass. I’ve lit both lamps so she can see the turn.")
		return
	_commit_interaction(id)


func _commit_interaction(id: String, charter: String = "", changes: Dictionary = {}) -> void:
	if Quest.automatic(id) and not (world.retry_checkpoint or world.completed_room()): return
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
	var previous_tales: Dictionary = session.tales
	if not changes.is_empty(): session.tales = previous_tales.merged(changes, true)
	session.quest = next_quest
	session.enter_area(destination, checkpoint)
	if not store.save_session(session, slot):
		session.quest = previous_quest
		session.tales = previous_tales
		session.enter_area(previous_area, previous_anchor)
		if Quest.automatic(id): world.retry_checkpoint = true
		toast("Checkpoint could not be saved. Try again.")
		return
	world.retry_checkpoint = false
	if World.HUSH_WARDS.has(next_quest.stage) or World.HUSH_WARDS.has(id):
		_restore_combat_resources()
	elif Quest.GUARDS.has(id):
		session.data.hp = mini(Session.MAX_HP, int(session.data.hp) + 2)
	if destination != previous_area:
		_mount_world()
		router.clear()
	else:
		world.update_quest()
	# The event is only real once the checkpoint sticks. Re-entering an arch
	# or failing a save must not replay a beat or dismiss an error.
	if not event.get("accepted", false): return
	notice_seconds = 0.0
	match id:
		Quest.WAYFARERS_REST, Quest.HUSH_SHADOW_GUARD, Quest.LARCHGLASS_FEEDER, Quest.HEADWORKS_SLUICE_TEST:
			ambience.call_home()
		Quest.HUSH_LAMP_FOCUS: ambience.bell(0.57)
		Quest.TIDEWATCH:
			ambience.bell()
			create_tween().tween_interval(0.66).finished.connect(ambience.bell)
		Quest.MIRECROSS_PILOT:
			if session.tales.get("flood") == "wide":
				event.message = "That’s the last of them down. Saltfen’s gone under. Look for the red flags. I’ll keep the punt running."
		Quest.REEDHARBOR_SOUNDING:
			ambience.call_home(true)
			create_tween().tween_interval(1.1).finished.connect(ambience.knock.bind(1.17))
			if session.tales.has("post"):
				event.message = "One tap answers Iven’s two.\n\n‘Your pigeon got here soaked. I’ve tied a spoon to every bucket in the yard. Go on. I can hear him now.’"
		Quest.HEADWORKS_SLUICE: ambience.release_flood()
		Quest.HEADWORKS_CHARTER:
			if charter == "watch":
				ambience.call_home()
				create_tween().tween_interval(1.0).finished.connect(ambience.knock.bind(1.18))
			else:
				ambience.knock()
	if session.skip_quest_text:
		if id == Quest.HEADWORKS_CHARTER: toast(Quest.ENDING_TITLE)
		return
	if id == Quest.SUNKEN_FANE:
		event.message = "%s  ·  %s" % [router.hint("lantern"), event.message]
	if not event.speaker.is_empty():
		_dialogue(event.speaker, event.message, true)
	elif not event.message.is_empty():
		toast(event.message)


# Optional discoveries keep the last safe spawn. Publish a replacement
# ledger only after the checkpoint write, like the main and regional stories.
func save_tales(changes: Dictionary) -> bool:
	var previous: Dictionary = session.tales
	session.tales = previous.merged(changes, true)
	if not store.save_session(session, slot):
		session.tales = previous
		toast("Could not save. Try that action again.")
		return false
	world.homeward.refresh()
	return true


func story_choice(title: String, body: String, options: Dictionary) -> void:
	var column := _page(title, "choice", true, true)
	_text(column, body, 23, PAPER)
	var first := true
	for label: String in options:
		_button(column, label, _take_choice.bind(options[label]), first)
		first = false
	_button(column, "Decide later", dismiss_dialogue)


func _take_choice(callback: Callable) -> void:
	dismiss_dialogue()
	if callback.is_valid(): callback.call()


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
	toast("New journal note  ·  " + site.title)


func _rest_at(id: String) -> void:
	var previous: String = session.checkpoint
	session.checkpoint = id
	if not store.save_session(session, slot):
		session.checkpoint = previous
		toast("Checkpoint could not be saved. Try again.")
		return
	_restore_combat_resources()
	world.reset_patrols()
	toast("Rested and saved at " + Session.TOWNS[id] + ".")


func _choose_charter() -> void:
	var stage: Dictionary = Quest.STAGES[Quest.HEADWORKS_CHARTER]
	var column := _page(stage.speaker, "charter", true)
	var words: String = stage.message
	if session.tales.has("post"):
		words = "Mara’s pigeon came back. ‘I’ll share the watch.’"
	elif session.tales.has("well"):
		words = "I heard you at the well. No one keeps watch alone."
	_text(column, words, 22, PAPER)
	var choices := _scroll_body(column)
	_button(choices, "Keep the crossing under watch", _accept_charter.bind("watch"), true)
	_button(choices, "Retire the crossing", _accept_charter.bind("seal"))
	_button(choices, "Decide later", dismiss_dialogue)
	if overlay.size.y < 320 * settings.text_scale:
		choices.add_theme_constant_override("separation", 4)
		for button: Button in choices.get_children():
			button.add_theme_font_size_override("font_size", roundi(22 * settings.text_scale))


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


func _physics_process(_delta: float) -> void:
	# Analogue guard is held state. Clear it on pause and wait for neutral on resume.
	if not playing(): return
	if _watching_fleet() and router.movement().length() > 0.1:
		world.player.camera.make_current()
	router.triggers()
	if session.area != "surface" and world.completed_room():
		_commit_interaction(session.quest.stage)


func _process(delta: float) -> void:
	if is_instance_valid(loading_screen):
		if not is_instance_valid(world) or not world.spawn_checked: return
		loading_screen = null
		router.clear()
		canvas.show()
		first_field_ready.emit()
	if _chart_task != -1 and WorkerThreadPool.is_task_completed(_chart_task):
		WorkerThreadPool.wait_for_task_completion(_chart_task)
		_chart_task = -1
		_chart = ImageTexture.create_from_image(_chart_job.image)
		_chart_job = null
		minimap.chart = _chart
		if map_view is Atlas:
			map_view.chart = _chart
			map_view.queue_redraw()
			if travel:
				travel.chart.chart = _chart
				travel.chart.queue_redraw()
	var visible_field: bool = is_instance_valid(world) and world.spawn_checked and modal.is_empty()
	field.visible = visible_field
	# The shared effects bus controls existing one-shots and loops, too.
	ambience.volume = 1.0 if audio.volume_level > 0.0 else 0.0
	var listener: Vector2
	if session.area == "surface":
		listener = world.global_map_point()
	elif is_instance_valid(world.player):
		var position: Vector3 = world.player.global_position
		listener = Vector2(position.x, position.z)
	ambience.update("camp" if modal == "camp" else session.area, listener, geography,
		delta, (visible_field or modal == "camp") and not suspended,
		session.sky, world.is_indoors(), Almanac.daylight(session.minutes()))
	if not visible_field:
		if not modal.is_empty():
			_update_page_hints()
			if map_view is Atlas and not travel:
				if not suspended: _navigate_atlas(delta)
			else:
				var direction: String = router.menu_stick(delta, modal in ["atlas", "audio"], not suspended)
				if not direction.is_empty(): _move_focus(direction)
		return
	if _watching_fleet():
		# This is a live view. Keep time, surf and the fleet running.
		guide.hide()
		minimap.hide()
		region_card.hide()
		hearts.hide()
		hints.get_parent().hide()
		notification.get_parent().hide()
		nearby.get_parent().show()
		Glyphs.prompt(nearby, "%s  Lower the spyglass" % router.hint("interact"), router.uses_controller())
		var card := nearby.get_parent_control()
		card.position = Vector2(roundf((field.size.x - card.size.x) * 0.5), field.size.y - card.size.y - 18)
		return
	_update_combat_field()
	var objective := Quest.objective(session.quest)
	# Keep the road and destination on the minimap while escaping a patrol.
	var wandering: bool = ward_card.visible or (hide_overland_guide and session.area == "surface")
	var marker: Dictionary = {} if wandering else world.guide_target(objective)
	if ward_card.visible: minimap.hide()
	else: minimap.track(world, marker)
	if combat_hud.visible and field.size.y < 540 * settings.text_scale: marker = {}
	var focus: Dictionary = world.focused()
	var matches_guide: bool = not focus.is_empty() and focus.id == marker.get("id")
	var binding: String = router.hint("interact") if matches_guide else ""
	if matches_guide: marker.prompt = focus.prompt
	var controller: bool = router.uses_controller()
	# On small screens a second row can hide the junction ahead of the player.
	var compact_interior: bool = session.area != "surface" and not marker.is_empty() and (
		field.size.x < 720.0 * settings.text_scale or
		(matches_guide and field.size.y < Guide.COMPACT_HEIGHT * settings.text_scale))
	region_card.visible = not ward_card.visible and not compact_interior
	if region_card.visible:
		region.text = world.surface_region(world.global_map_point()) if session.area == "surface" else Session.AREA_NAMES[session.area]
		conditions.visible = session.area == "surface"
		if conditions.visible:
			var minutes: float = session.minutes()
			var caption := "%s  ·  %s" % [Almanac.time_label(minutes), session.weather()]
			# Widening this card pushes the guide over the player on a small screen.
			var compact: bool = field.size.x < 780 * settings.text_scale
			if session.patrol_night():
				caption += "\nNight patrols" if compact else "  ·  Night"
			elif fposmod(minutes, Almanac.DAY) >= 19 * 60 + 40:
				caption += "\nDusk soon" if compact else "\nDusk soon. Packs hunt at night."
			conditions.text = caption
	guide.controller = controller
	guide.update_target(world.player.global_position, world.player.camera, marker, settings.text_scale,
		binding, focus.get("id", ""), region_card.get_rect() if region_card.visible else Rect2(),
		minimap.get_rect() if minimap.visible else Rect2())
	var keys := "%s  Atlas     %s  Pause" % [router.hint("map"), router.hint("pause")]
	if combat_hud.visible:
		keys = "%s  Sprint" % router.hint("sprint")
		if controller or field.size.x >= 600.0 * settings.text_scale:
			keys = "%s  Guard     " % router.hint("guard") + keys
		if world.player.keeper:
			var skill: String = world.player.keeper.hint()
			if not skill.is_empty(): keys = skill
	elif session.data.lantern and field.size.x >= 600 * settings.text_scale:
		keys = "%s  %s     " % [router.hint("lantern"), "Lower lamp" if world.lamp_raised else "Lamp"] + keys
	elif not controller and field.size.x >= 960.0 * settings.text_scale:
		keys = "%s  Journal     " % router.hint("journal") + keys
	Glyphs.prompt(hints, keys, controller)
	nearby.get_parent().visible = not focus.is_empty() and (binding.is_empty() or guide.use_nearby_prompt())
	if nearby.get_parent().visible:
		Glyphs.prompt(nearby, "%s  %s" % [router.hint("interact"), focus.prompt], controller)
	notice_seconds = maxf(0.0, notice_seconds - delta)
	notification.get_parent().visible = notice_seconds > 0.0
	_layout_prompts()
	guide.cover_pin(nearby.get_parent(), notification.get_parent())
	hurt_overlay.color.a = move_toward(hurt_overlay.color.a, 0.0, delta * 0.9)


func _patrol_danger() -> bool:
	return session.area == "surface" and world.home == null and world.patrol_danger()


func _update_combat_field() -> void:
	var ward: Node3D = world.hush_ward
	ward_card.visible = is_instance_valid(ward) and ward.engaged()
	var guard: Node3D = world.dungeon_guard
	var fighting: bool = is_instance_valid(guard) and guard.hp > 0 and guard.phase not in ["idle", "return"]
	combat_hud.visible = ward_card.visible or fighting or _patrol_danger()
	hearts.visible = combat_hud.visible or session.data.hp < Session.MAX_HP
	if hearts.visible: hearts.set_health(session.data.hp, Session.MAX_HP)
	if not combat_hud.visible: return
	var calling: String = session.data.calling
	var resource: String = "magicka" if calling == "Mage" else "stamina"
	combat_hud.controller = router.uses_controller()
	combat_hud.update_status(calling, int(session.data[resource]), 100,
		router.hint("primary"), router.hint("heavy"), world.player.combat_cost("heavy"), settings.text_scale)
	if not ward_card.visible: return
	ward_title.text = ward.display_name()
	ward_health.text = "%d / %d" % [ward.hp, ward.max_hp]
	ward_meter.max_value = ward.max_hp
	ward_meter.value = ward.hp
	combat_status.text = ward.status()


func _layout_prompts() -> void:
	var action := nearby.get_parent_control()
	var message := notification.get_parent_control()
	var keys := hints.get_parent_control()
	# Keep situational actions, toasts and resources legible on short displays.
	var bottom := field.size.y - 18.0
	if combat_hud.visible:
		hearts.position = Vector2(combat_hud.position.x, combat_hud.position.y - 36)
		# Reserve the middle of the arena for attacks and their floor markings.
		keys.visible = not ward_card.visible and not message.visible and not action.visible \
			and keys.position.x > combat_hud.get_rect().end.x + 8
		notification.custom_minimum_size.x = clampf(field.size.x - combat_hud.size.x - 92, 1, 530)
		if message.visible:
			message.position = Vector2(field.size.x - 18 - message.size.x, bottom - message.size.y)
			bottom = message.position.y - 8
		if action.visible:
			action.position = Vector2(field.size.x - 18 - action.size.x, minf(hearts.position.y - 8, bottom) - action.size.y)
		return
	notification.custom_minimum_size.x = clampf(field.size.x - 64.0, 0.0, 620.0)
	if action.visible:
		action.position = Vector2(roundf((field.size.x - action.size.x) * 0.5), bottom - action.size.y)
		bottom = action.position.y - 8
	if message.visible:
		message.position = Vector2(roundf((field.size.x - message.size.x) * 0.5), bottom - message.size.y)
		bottom = message.position.y - 8
	if hearts.visible: hearts.position = Vector2(18, bottom - Hearts.ROW_HEIGHT)
	keys.visible = not (action.visible and action.get_rect().intersects(keys.get_rect().grow(10))) \
		and not (message.visible and message.get_rect().intersects(keys.get_rect().grow(10)))


func _navigate_atlas(delta: float) -> void:
	map_view.pan_by(router.movement() * delta * 0.85)
	var steps: Array[String] = router.triggers(true)
	if not steps.is_empty():
		map_view.zoom_by(Atlas.ZOOM_STEP if steps[0] == "zoom_in" else 1.0 / Atlas.ZOOM_STEP)
	elif not router.triggers_need_neutral and router.trigger_state[0] != router.trigger_state[1]:
		map_view.zoom_by(exp(delta * (1.5 if router.trigger_state[1] else -1.5)))


func _update_page_hints() -> void:
	var pad: bool = router.uses_controller()
	if travel:
		var caption := "%s  Select     %s  Back" % [router.hint("ui_accept"), router.hint("ui_cancel")]
		if not travel.confirmation.visible and travel.rows.size() > 1:
			var browse := "%s / %s" % [router.hint("ui_prev"), router.hint("ui_next")]
			browse = browse.replace("BracketLeft", "[").replace("BracketRight", "]")
			var label := "Page" if travel.scroll.get_v_scroll_bar().visible else "Cycle"
			caption = "%s  %s     " % [browse, label] + caption
		Glyphs.prompt(page_hints, caption, pad)
		return
	if modal == "atlas" and map_view is Atlas and is_instance_valid(atlas_caption):
		if is_instance_valid(atlas_extent):
			atlas_extent.text = "Nearby" if map_view.overview else "World"
			page_title.text = "World" if map_view.overview else "Nearby roads"
		var pan := "     Left stick  Pan" if pad else "     WASD  Pan"
		var wide: bool = overlay.size.x >= 870.0 * settings.text_scale
		if map_view.inspected.is_empty():
			var places := "%s / %s  Places" % [router.hint("ui_prev"), router.hint("ui_next")]
			if not wide and atlas_caption.size.x >= 340.0 * settings.text_scale: places += pan
			Glyphs.prompt(atlas_caption, places, pad)
		else:
			Glyphs.plain(atlas_caption, map_view.inspected)
		var zoom := "L2 / R2" if pad else "− / +"
		var controls := zoom + "  Zoom"
		if wide: controls += pan
		Glyphs.prompt(page_hints, controls + "     %s  Back" % router.hint("ui_cancel"), pad)
		return
	var caption := "%s  Select" % router.hint("ui_accept")
	if modal == "dialogue":
		if is_instance_valid(advance):
			Glyphs.shortcut(advance, router.hint("ui_accept"), pad)
		page_hints.visible = is_instance_valid(reading_scroll) and reading_scroll.get_v_scroll_bar().visible
		if not page_hints.visible: return
		caption = "Left stick  Scroll" if pad else "Arrow keys  Scroll"
	else:
		caption += "     %s  %s" % [router.hint("ui_cancel"), "Resume" if modal == "pause" else "Back"]
	Glyphs.prompt(page_hints, caption, pad)


func _back() -> void:
	if page_back.is_valid(): page_back.call()
	else: dismiss_dialogue()


func _input(event: InputEvent) -> void:
	if suspended or is_instance_valid(loading_screen) or not is_instance_valid(world): return
	var action: String = router.parse(event, not modal.is_empty())
	if action.is_empty(): return
	var viewport := get_viewport()
	if not modal.is_empty():
		match action:
			"zoom_in", "zoom_out":
				if travel or not map_view is Atlas: return
				map_view.zoom_by(Atlas.ZOOM_STEP if action == "zoom_in" else 1.0 / Atlas.ZOOM_STEP)
			"ui_prev", "ui_next":
				if modal != "atlas" or not map_view is Atlas: return
				if travel: travel.navigate(action)
				else: map_view.browse(1 if action == "ui_next" else -1)
			"ui_cancel": _back()
			"pause", "map": dismiss_dialogue()
			"ui_accept":
				var button := viewport.gui_get_focus_owner() as Button
				if button != null and overlay.is_ancestor_of(button): UI.activate(button)
			"ui_up", "ui_down", "ui_left", "ui_right":
				_move_focus(action)
			_:
				return
	elif playing():
		if _watching_fleet() and action != "interact":
			world.player.camera.make_current()
		match action:
			"interact": interact()
			"map": _atlas()
			"pause", "inventory": _pause()
			"journal": _journal()
			"lantern": world.toggle_lamp()
			_: world.player.action(action)
	else:
		return
	viewport.set_input_as_handled()


func _move_focus(action: String) -> void:
	if travel and not travel.confirmation.visible:
		travel.navigate(action)
		return
	if is_instance_valid(reading_scroll):
		var signum := -1 if action in ["ui_up", "ui_left"] else 1
		reading_scroll.scroll_vertical += signum * roundi(62 * settings.text_scale)
		return
	var focused := get_viewport().gui_get_focus_owner()
	if not is_instance_valid(focused) or not overlay.is_ancestor_of(focused): return
	if action in ["ui_left", "ui_right"] and AudioSettings.adjust(focused, -1 if action == "ui_left" else 1): return
	if action in ["ui_up", "ui_down"]: focused = AudioSettings.row_edge(focused, -1 if action == "ui_up" else 1)
	var next := focused.find_prev_valid_focus() if action in ["ui_up", "ui_left"] else focused.find_next_valid_focus()
	if is_instance_valid(next) and overlay.is_ancestor_of(next): next.grab_focus()


func lifecycle(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		suspended = true
		get_tree().paused = true
		router.clear()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
		suspended = false
		get_tree().paused = not modal.is_empty() or (is_instance_valid(loading_screen)
			and (not is_instance_valid(world) or not world.construction_complete))
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and router.accept_system_back(Time.get_ticks_msec()):
		if is_instance_valid(loading_screen): return
		if modal.is_empty(): _pause()
		else: _back()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		get_tree().quit()


func dismiss_dialogue() -> void:
	if is_instance_valid(overlay):
		overlay.hide()
		overlay.queue_free()
		overlay = null
		map_view = null
		atlas_caption = null
		atlas_extent = null
		travel = null
		reading_scroll = null
		page_title = null
		page_hints = null
		advance = null
		page_back = Callable()
	modal = ""
	router.clear()
	get_tree().paused = suspended


func _dialogue(speaker: String, message: String, main_quest := false) -> void:
	var small: bool = get_viewport().get_visible_rect().size.y < 540.0 * settings.text_scale
	var column := _page(speaker, "dialogue", small)
	# Keep the action fixed. Focusing Continue must never scroll past the
	# first line. The same stick and arrows that move menu focus page the text.
	var body := _scroll_body(column)
	reading_scroll = body.get_parent()
	if small and main_quest:
		_text(body, message.replace("\n\n", " "), 24, PAPER)
	else:
		_text(body, message, 27, PAPER)
	advance = _button(page_hints.get_parent(), "Continue", _back, true)
	advance.autowrap_mode = TextServer.AUTOWRAP_OFF
	advance.add_theme_font_size_override("font_size", roundi(21.0 * settings.text_scale))
	advance.size_flags_horizontal = Control.SIZE_SHRINK_END
	advance.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_update_page_hints()


func _journal(selected := "Regional stories") -> void:
	if modal not in ["journal", "camp", "dialogue"]:
		journal_back = _pause.bind("", "Journal") if modal == "pause" else dismiss_dialogue
	var objective := Quest.objective(session.quest)
	var action: String = objective.get("action", "")
	if objective.is_empty():
		action = Tales.Epilogue.notes(session)
	var height: float = get_viewport().get_visible_rect().size.y / settings.text_scale
	var column := _page(objective.get("chapter_name", Quest.ENDING_TITLE), "journal", height < 540, true)
	page_back = journal_back
	# Leave space for the first focused button without scrolling past the objective.
	_text(column, action, 22 if height < 350 else 26, PAPER)
	if not objective.is_empty() and not session.skip_quest_text:
		var note := Quest.reminder(objective.id)
		if not note.is_empty(): _text(column, note, 19 if height < 350 else 21, UI.MUTED)
	_button(column, "Regional stories", _regional_journal, selected == "Regional stories")
	_button(column, "Wayside notes", _wayside_journal, selected == "Wayside notes")
	_button(column, "Keeper training", KeeperMenu.open.bind(self, false), selected == "Keeper training")
	_button(column, "Keeper’s notebook", _notebook, selected == "Keeper’s notebook")
	if not objective.is_empty() or session.tales.get("coda") != "supper":
		_button(column, "Show outdoor guide" if hide_overland_guide else "Hide outdoor guide", _toggle_guide)
	if not objective.is_empty():
		_button(column, "Show main quest text" if session.skip_quest_text else "Skip main quest text", _toggle_quest_text)
	else:
		_button(column, "Read the ending", _read_ending, selected == "Read the ending")
	if session.area == "surface":
		if _patrol_danger():
			_text(column, "Lose the patrol before waiting or camping.", 22, UI.MUTED)
		else:
			var reason := _camp_blocked()
			if reason.is_empty():
				_button(column, "Set up camp", _camp_menu, selected == "Set up camp")
			elif not world.home:
				_text(column, reason, 22, UI.MUTED)
			_button(column, "Wait for a while", _wait_menu, selected == "Wait for a while")
	_button(column, "Back", journal_back)


func _notebook() -> void:
	_dialogue("Keeper’s notebook", Tales.notes(session, router.hint("lantern")))
	page_back = _journal.bind("Keeper’s notebook")


func _read_ending() -> void:
	var ending: String = Quest.CHARTERS[session.quest.charter]
	if session.tales.get("coda") == "supper": ending = Tales.Epilogue.ending(session)
	_dialogue(Quest.ENDING_TITLE, ending, true)
	page_back = _journal.bind("Read the ending")


func _camp_blocked() -> String:
	if world.is_indoors() or world.patrols.in_shelter(world.player.global_position):
		return "You can set up camp out in the wilderness."
	if not world.player.is_on_floor() or world.terrain.is_submerged(world.player.position, 0.0):
		return "Find dry, level ground to set up camp."
	if session.data.hp <= 0 or world.player.attack_tick >= 0 or not world.projectiles.is_empty():
		return "Finish fighting before setting up camp."
	return ""


func _camp_menu() -> void:
	var column := _page("Set up camp", "camp", false, true)
	page_back = _journal.bind("Set up camp")
	var height: float = overlay.size.y / settings.text_scale
	var compact := height < 410
	if not compact:
		var scene := CampVignette.new()
		scene.custom_minimum_size.y = clampf(height * 0.20, 72, 160)
		column.add_child(scene)
	_text(column, "Fully restore health and %s for free." % world.player.combat_resource(), 22 if compact else 25, PAPER)
	_text(column, "1 in 6 chance of a night attack.", 25, GOLD)
	var checkpoint := "Same checkpoint" if compact else "Checkpoint stays at %s" % session.checkpoint_name()
	_text(column, "Dawn at 06:00  ·  " + checkpoint, 21, UI.MUTED)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	column.add_child(actions)
	_button(actions, "Sleep until dawn", _camp, true)
	_button(actions, "Train", KeeperMenu.open.bind(self, true))
	_button(actions, "Back to journal", page_back)
	if compact:
		for button: Button in actions.get_children():
			button.add_theme_font_size_override("font_size", roundi(22 * settings.text_scale))


func _camp() -> void:
	if modal != "camp": return
	if _patrol_danger() or not _camp_blocked().is_empty():
		_journal()
		return
	var approaches: Array[Vector3] = world.patrols.camp_approaches()
	if approaches.is_empty():
		dismiss_dialogue()
		toast("No room for camp here. Try a more open spot.")
		return
	var previous_state := camp_rng.state
	var interrupted := camp_rng.randi_range(1, 6) == 1
	var wake := Almanac.until(session.valley_ticks, 6)
	if interrupted:
		# Halfway through the remaining night, even if we arrived after midnight.
		var night_start := maxi(session.valley_ticks, wake - 10 * 60 * Almanac.TICKS_PER_MINUTE)
		wake = night_start + (wake - night_start) / 2
	if not _advance_time(wake):
		camp_rng.state = previous_state
		return
	_restore_combat_resources()
	world.player.velocity = Vector3.ZERO
	world.player.ward_ticks = 0
	if interrupted:
		notice_seconds = 0.0
		session.data.weapon_ready = true
		world.patrols.ambush_camp(approaches)
		var warning := "Two Hollowed are closing in." if approaches.size() == 2 else "A Hollowed hunter is closing in."
		_dialogue("Camp under attack", warning + " You wake at full health. Continue to fight.")
	else:
		dismiss_dialogue()
		toast("You wake fully rested at dawn.")


func _wait_menu() -> void:
	var column := _page("Wait for a while", "journal", true, true)
	page_back = _journal.bind("Wait for a while")
	_text(column, "Day %d  ·  %s  ·  %s" % [1 + floori(session.minutes() / Almanac.DAY),
		Almanac.time_label(session.minutes()), session.weather()], 25, GOLD)
	_text(column, "Checkpoint stays at %s." % session.checkpoint_name(), 22, PAPER)
	_text(column, "Packs hunt the roads from 20:00 to 06:00.", 20, UI.MUTED)
	_button(column, "One hour", _wait_until.bind(-1), true)
	var times := [6, 8, 12, 18, 22]
	var ticks: int = session.valley_ticks
	times.sort_custom(func(a: int, b: int): return Almanac.until(ticks, a) < Almanac.until(ticks, b))
	for hour: int in times:
		var label := "Tomorrow" if floori(session.minutes()) % Almanac.DAY >= hour * 60 else "Today"
		_button(column, "%s  ·  %02d:00" % [label, hour], _wait_until.bind(hour))
	_button(column, "Back to journal", page_back)


func _wait_until(hour: int) -> void:
	if _patrol_danger():
		_journal()
		return
	if not _advance_time(Almanac.until(session.valley_ticks, hour)): return
	dismiss_dialogue()
	toast("Day %d  ·  %s  ·  %s" % [1 + floori(session.minutes() / Almanac.DAY),
		Almanac.time_label(session.minutes()), session.weather()])


func _advance_time(ticks: int) -> bool:
	var previous: int = session.valley_ticks
	session.valley_ticks = ticks
	if not store.save_session(session, slot):
		session.valley_ticks = previous
		dismiss_dialogue()
		toast("Could not save. The time has not changed.")
		return false
	world.reset_patrols()
	if world.player.has_method("reset_keeper_effects"): world.player.reset_keeper_effects()
	world.refresh_sky(world.global_map_point())
	world.refresh_life(world.global_map_point())
	return true


func _toggle_guide() -> void:
	hide_overland_guide = not hide_overland_guide
	dismiss_dialogue()


func _toggle_quest_text() -> void:
	session.skip_quest_text = not session.skip_quest_text
	dismiss_dialogue()
	toast("Main quest text off. The final choice still appears." if session.skip_quest_text else "Main quest text on.")


func _wayside_journal(selected := "") -> void:
	var column := _page("Wayside notes", "journal", true, true)
	page_back = _journal.bind("Wayside notes")
	_text(column, "Follow the stones by a forked red ribbon to find a wayside story.", 23, PAPER)
	if session.keepsakes.is_empty():
		_text(column, "Look just past the market at Wayfarer’s Rest.", 23, GOLD)
	var first := true
	for id: String in Keepsakes.SITES:
		if not session.keepsakes.has(id): continue
		_button(column, Keepsakes.SITES[id].title, _read_note.bind(id, true), id == selected or (first and selected.is_empty()))
		first = false
	_button(column, "Back to journal", page_back, first)


func _read_note(id: String, from_journal: bool) -> void:
	var site: Dictionary = Keepsakes.SITES[id]
	var column := _page(site.title, "journal", true, true)
	_text(column, geography.region_at(site.point.x, site.point.y), 20, GOLD)
	_text(column, site.note, 22, PAPER)
	if from_journal:
		page_back = _wayside_journal.bind(id)
		_button(column, "Back to wayside notes", page_back, true)
	else: _button(column, "Continue", dismiss_dialogue, true)


func _regional_journal(selected := "") -> void:
	var column := _page("Regional stories", "journal", false, true)
	page_back = _journal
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
		_text(column, "Ask around town or try Thornapple Press on the road to Saltfen.", 23, PAPER)
	for index in stories.size():
		var story: Dictionary = stories[index]
		_button(column, story.title, _side_journal.bind(story), story.title == selected or (selected.is_empty() and index == 0))
	var leads := SideQuests.leads(session.side_quests)
	if not leads.is_empty():
		_text(column, "Roadside leads", 22, GOLD)
		for index in leads.size():
			var lead: Dictionary = leads[index]
			var first := stories.is_empty() and index == 0 and selected.is_empty()
			_button(column, lead.title, _side_journal.bind(lead), first or lead.title == selected)
	_button(column, "Back to journal", _journal, stories.is_empty() and leads.is_empty())


func _side_journal(story: Dictionary) -> void:
	var column := _page(story.title, "journal", false, true)
	page_back = _regional_journal.bind(story.title)
	_text(column, story.action, 25, PAPER)
	if story.complete:
		_text(column, "Story complete", 21, GOLD)
	else:
		_button(column, "Show on atlas", _atlas.bind(true, story), true)
	_button(column, "Back to regional stories", page_back, story.complete)


func _pause(message := "", selected := "Resume") -> void:
	var column := _page("Paused", "pause", false, true)
	if not message.is_empty(): _text(column, message, 22, GOLD)
	_button(column, "Resume", dismiss_dialogue, selected == "Resume")
	_button(column, "Atlas", _atlas, selected == "Atlas")
	_button(column, "Journal", _journal, selected == "Journal")
	_button(column, "Audio settings", _audio_settings, selected == "Audio settings")
	UI.rule(column)
	_text(column, "Checkpoint  ·  " + session.checkpoint_name(), 22, GOLD)
	_text(column, "This visit keeps your checkpoint." if world.home else "Save at objectives, dungeon entrances and town rests.", 20, UI.MUTED)
	_button(column, "Return to title", _confirm_leave, selected == "Return to title")


func _audio_settings() -> void:
	var column := _page("Audio settings", "audio", false, true)
	page_back = _pause.bind("", "Audio settings")
	audio_warning = AudioSettings.save_warning(column)
	var first := AudioSettings.build(column, settings, settings_changed.emit, _button, audio)
	_button(column, "Back to pause", page_back)
	_focus_button.call_deferred(first)


func _confirm_leave() -> void:
	var compact: bool = get_viewport().get_visible_rect().size.y < 540.0 * settings.text_scale
	var column := _page("Return to title?", "leave", compact, true)
	page_back = _pause.bind("", "Return to title")
	if world.retry_checkpoint:
		_text(column, "This room hasn’t saved. Keep playing and retry the checkpoint to keep your progress.", 24, GOLD)
	_text(column, "Resume at %s." % session.checkpoint_name(), 26, PAPER)
	_button(column, "Keep playing", dismiss_dialogue, true)
	_button(column, "Return to title", func(): return_to_title.emit())


func _atlas(show_world: bool = false, story: Dictionary = {}) -> void:
	var local: bool = session.area != "surface" and not show_world
	if session.area == "surface" and not world.home:
		world.record_visit(world.global_map_point())
	if modal != "atlas":
		atlas_back = _pause.bind("", "Atlas") if modal == "pause" else dismiss_dialogue
		if not story.is_empty(): atlas_back = _side_journal.bind(story)
	var title := "World" if show_world else "Embervale atlas"
	if local: title = "Floor plan"
	var column := _page(title, "atlas", true)
	page_back = atlas_back
	var objective := Quest.objective(session.quest)
	if local:
		map_view = InteriorMap.new()
		map_view.floors = world.interior.map_floors()
		map_view.gates = world.interior.closed_gates()
		var point: Vector3 = world.player.position
		map_view.player_point = Vector2(point.x, point.z)
		map_view.exits = world.exit_points()
		var local_marker: Dictionary = world.guide_target(objective)
		if not local_marker.is_empty():
			var target: Vector3 = local_marker.position
			map_view.objective = Vector2(target.x, target.z)
	else:
		map_view = Atlas.new()
		map_view.geography = geography
		map_view.details = minimap.details
		map_view.exploration = session.exploration
		map_view.visited = session.visited
		map_view.chart = _chart if _chart_task == -1 else null
		map_view.player_point = world.global_map_point()
		map_view.overview = show_world
		if session.coast_story in ["lit", "complete"]:
			map_view.shore_trail = PackedVector2Array(World.CoastStory.SHORE_TRAIL)
		if not objective.is_empty():
			map_view.objective_id = world.surface_site(objective)
			map_view.objective_point = world.surface_objective_point(objective)
		if not story.is_empty():
			map_view.side_id = story.site
			map_view.side_points = StoryPoints.for_story(world, story)
	map_view.region = Session.AREA_NAMES[session.area] if local else world.surface_region(world.global_map_point())
	if not story.is_empty(): map_view.region = story.title
	map_view.player_yaw = world.player.rotation.y
	map_view.text_scale = float(settings.get("text_scale", 1.0))
	map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(map_view)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	var compact: bool = overlay.size.x < 830.0 * settings.text_scale
	if not story.is_empty():
		_button(row, "Back to story", _side_journal.bind(story), true)
	elif session.area != "surface":
		_button(row, "World" if local else "Local map", _atlas.bind(local), true)
	else:
		atlas_extent = _button(row, "World", func(): map_view.overview = not map_view.overview, true)
	if map_view is Atlas:
		var travel_button := _button(row, "Fast travel", Callable())
		travel_button.pressed.connect(_travel_menu.bind(travel_button))
		for sign_text in ["−", "+"]:
			var factor := Atlas.ZOOM_STEP if sign_text == "+" else 1.0 / Atlas.ZOOM_STEP
			var zoom := _button(row, sign_text, map_view.zoom_by.bind(factor))
			zoom.tooltip_text = "Zoom in" if factor > 1.0 else "Zoom out"
			zoom.accessibility_name = zoom.tooltip_text
		# Keep a fixed caption slot so names never move the map under the pointer.
		var caption_slot := Control.new()
		if compact:
			column.add_child(caption_slot)
			column.move_child(caption_slot, row.get_index())
			caption_slot.custom_minimum_size.y = ceilf(29 * map_view.text_scale)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
		else:
			caption_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			caption_slot.custom_minimum_size.y = ceilf(51 * map_view.text_scale)
			row.add_child(caption_slot)
		atlas_caption = _text(caption_slot, "", 19, PAPER)
		atlas_caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		atlas_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		atlas_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_update_page_hints()
	_button(row, "Close" if map_view is Atlas else "Close atlas", dismiss_dialogue)
	if map_view is Atlas:
		for control in row.get_children():
			if not control is Button: continue
			control.autowrap_mode = TextServer.AUTOWRAP_OFF
			control.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			control.custom_minimum_size.x = 52
			control.add_theme_font_size_override("font_size", roundi((18 if compact else 20) * map_view.text_scale))


func _travel_blocked() -> String:
	if world.is_indoors(): return "Go outside to fast travel."
	if _patrol_danger() or session.data.hp <= 0: return "Lose the patrol before fast travelling."
	return ""


func _travel_menu(button: Button) -> void:
	var title := page_title.text
	page_title.text = "Fast travel"
	var hint_size := page_hints.get_theme_font_size("font_size")
	if overlay.size.x < 800 * settings.text_scale:
		page_hints.add_theme_font_size_override("font_size", mini(hint_size, 18))
	map_view.hide()
	atlas_caption.get_parent().hide()
	button.get_parent().hide()
	travel = FastTravel.new()
	map_view.get_parent().add_child(travel)
	travel.open(self, map_view, _travel_blocked())
	page_back = func():
		if travel.confirmation.visible:
			travel.cancel()
			return
		travel.hide()
		travel.queue_free()
		travel = null
		page_title.text = title
		page_hints.add_theme_font_size_override("font_size", hint_size)
		page_back = atlas_back
		map_view.show()
		atlas_caption.get_parent().show()
		button.get_parent().show()
		button.grab_focus()


func _fast_travel(id: String) -> void:
	if not travel or not travel.confirmation.visible or suspended: return
	var site := travel.chart.places[travel.chart.selection]
	if site.id != id or not session.visited.has(id) or session.near_site(id, world.global_map_point()): return
	var blocked := _travel_blocked()
	if not blocked.is_empty():
		travel.details.text = blocked
		return
	var previous: String = session.checkpoint
	session.checkpoint = id
	if not store.save_session(session, slot):
		session.checkpoint = previous
		travel.details.text = "Could not save. You haven’t moved. Try again."
		return
	dismiss_dialogue()
	_mount_world()
	toast("Arrived and saved at %s." % site.title)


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
	guide.story_mode = true
	guide.top_inset = 18.0
	field.add_child(guide)
	minimap = Minimap.new()
	minimap.name = "Minimap"
	minimap.geography = geography
	field.add_child(minimap)
	minimap.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	region_card = PanelContainer.new()
	region_card.add_theme_stylebox_override("panel", UI.panel(Vector2(15, 6)))
	region_card.position = Vector2(18, 18)
	region_card.minimum_size_changed.connect(region_card.reset_size, CONNECT_DEFERRED)
	field.add_child(region_card)
	var place := VBoxContainer.new()
	place.add_theme_constant_override("separation", 0)
	region_card.add_child(place)
	region = _text(place, "", 26, GOLD)
	region.add_theme_font_override("font", UI.DISPLAY)
	region.autowrap_mode = TextServer.AUTOWRAP_OFF
	conditions = _text(place, "", 19, PAPER)
	conditions.autowrap_mode = TextServer.AUTOWRAP_OFF
	hints = _field_card(Vector2.ONE, Vector2(-18, -18), 20, PAPER)
	nearby = _field_card(Vector2(0.5, 1), Vector2(0, -18), 24, GOLD)
	notification = _field_card(Vector2(0.5, 1), Vector2(0, -80), 22, PAPER)
	for label in [notification, nearby]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.get_parent().hide()
	field.resized.connect(_size_field)
	_size_field()
	_build_ward_card()
	hearts = Hearts.new()
	hearts.left_aligned = true
	field.add_child(hearts)
	hearts.hide()
	combat_hud = CombatHud.new()
	field.add_child(combat_hud)
	combat_hud.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	combat_hud.grow_vertical = Control.GROW_DIRECTION_BEGIN
	combat_hud.offset_left = 18
	combat_hud.offset_top = -18
	combat_hud.offset_bottom = -18
	combat_hud.hide()


func _build_ward_card() -> void:
	ward_card = PanelContainer.new()
	ward_card.add_theme_stylebox_override("panel", UI.panel(Vector2(16, 6)))
	field.add_child(ward_card)
	ward_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	ward_card.offset_top = 14
	ward_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ward_card.minimum_size_changed.connect(ward_card.reset_size, CONNECT_DEFERRED)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 3)
	ward_card.add_child(rows)
	var header := HBoxContainer.new()
	rows.add_child(header)
	ward_title = _text(header, "", 24, GOLD)
	ward_title.add_theme_font_override("font", UI.DISPLAY)
	ward_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ward_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	ward_health = _text(header, "", 18, PAPER)
	ward_health.autowrap_mode = TextServer.AUTOWRAP_OFF
	ward_health.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ward_meter = ProgressBar.new()
	ward_meter.show_percentage = false
	ward_meter.custom_minimum_size = Vector2(ceilf(370 * settings.text_scale), 8)
	ward_meter.add_theme_stylebox_override("background", UI.surface(Color("271d1a"), UI.BRASS, Vector2.ZERO))
	ward_meter.add_theme_stylebox_override("fill", UI.surface(Color("de7860"), Color("f4af82"), Vector2.ZERO))
	rows.add_child(ward_meter)
	combat_status = _text(rows, "", 19, PAPER)
	combat_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ward_card.hide()


func _size_field() -> void:
	var extent := clampf(roundf(field.size.y * 0.24), 116.0, 186.0)
	minimap.size = Vector2.ONE * extent
	minimap.position = Vector2(field.size.x - extent - 15, 12)
	notification.custom_minimum_size.x = clampf(field.size.x - 64.0, 0.0, 620.0)
	nearby.custom_minimum_size.x = minf(field.size.x - 64.0, 440.0)


func _field_card(anchor: Vector2, inset: Vector2, font_size: int, colour: Color) -> Label:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UI.panel(Vector2(12, 7)))
	field.add_child(card)
	card.anchor_left = anchor.x
	card.anchor_right = anchor.x
	card.anchor_top = anchor.y
	card.anchor_bottom = anchor.y
	var label := _text(card, "", font_size, colour)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	card.minimum_size_changed.connect(card.reset_size, CONNECT_DEFERRED)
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
	overlay.color = Color("04121157") if mode == "dialogue" else Color("04121191")
	overlay.theme = menu_theme
	canvas.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var compact: bool = overlay.size.y < 550 * settings.text_scale or overlay.size.x < 900 * settings.text_scale
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UI.panel(Vector2(16, 9) if compact else Vector2(24, 16)))
	overlay.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inset := 0.026 if wide or compact else 0.18
	frame.anchor_left = inset
	frame.anchor_right = 1.0 - inset
	frame.anchor_top = 0.025 if wide or compact else 0.105
	frame.anchor_bottom = 1.0 - frame.anchor_top
	if not compact:
		if mode == "dialogue":
			frame.anchor_left = 0.1
			frame.anchor_right = 0.9
			# Reserve room for two short paragraphs even at the top text scale.
			frame.anchor_top = minf(0.63, 0.958 - 290.0 * settings.text_scale / overlay.size.y)
			frame.anchor_bottom = 0.958
		elif mode == "pause":
			frame.anchor_left = 0.055
			frame.anchor_right = 0.465
			frame.anchor_top = 0.15
			frame.anchor_bottom = 0.85
		elif mode == "leave":
			frame.anchor_top = 0.23
			frame.anchor_bottom = 0.77
		elif mode == "camp" and overlay.size.y >= 680 * settings.text_scale:
			frame.anchor_top = 0.18
			frame.anchor_bottom = 0.82
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5 if compact else 10)
	frame.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	column.add_child(header)
	page_title = _text(header, title, 29 if compact else (36 if mode in ["atlas", "dialogue"] else 42), GOLD)
	page_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	page_title.add_theme_font_override("font", UI.DISPLAY)
	page_hints = _text(header, "", 18 if compact else 20, PAPER)
	page_hints.autowrap_mode = TextServer.AUTOWRAP_OFF
	page_hints.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_update_page_hints()
	UI.rule(column)
	return _scroll_body(column) if scroll else column


func _scroll_body(column: VBoxContainer) -> VBoxContainer:
	var viewport := ScrollContainer.new()
	viewport.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	viewport.follow_focus = true
	viewport.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(viewport)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 9)
	viewport.add_child(body)
	return body


func _text(parent: Control, text: String, font_size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UI.BODY)
	label.add_theme_font_size_override("font_size", roundi(font_size * float(settings.get("text_scale", 1.0))))
	label.add_theme_color_override("font_color", colour)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _button(parent: Control, title: String, callback: Callable, focus: bool = false) -> Button:
	var button := Button.new()
	button.text = title
	UI.option(button)
	if parent is HBoxContainer or title == "Continue": button.alignment = HORIZONTAL_ALIGNMENT_CENTER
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
