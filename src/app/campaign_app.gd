extends Node

const Router = preload("res://src/input/router.gd")
const CampaignSession = preload("res://src/game/campaign_session.gd")
const CampaignStore = preload("res://src/save/campaign_store.gd")
const CoastalPlan = preload("res://src/world/coastal_plan.gd")
const CampaignWorld = preload("res://src/world/campaign_world.gd")
const Soundscape = preload("res://src/audio/soundscape.gd")
const HeartMeter = preload("res://src/app/heart_meter.gd")

var settings = {"glyphs": "south_a", "volume": 0.5, "bob": 1.0, "fov": 78, "sensitivity": 1.0, "invert_y": false}
var router: RefCounted
var store: RefCounted
var session: RefCounted
var world: Node3D
var audio: Node
var canvas: CanvasLayer
var panel: Control
var hud: Label
var hearts: Control
var notification: Label
var modal = "title"
var buttons: Array[Button] = []
var chosen_seed = "00000000"
var chosen_calling = "Fighter"
var slot = ""
var notice_time = 0.0
var system_paused = false
var autosave_pending = false
var qa_mode = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	qa_mode = "--qa-local" in OS.get_cmdline_user_args()
	router = Router.new(settings)
	store = CampaignStore.new("user://qa_campaign_saves" if qa_mode else "user://campaign_saves")
	canvas = CanvasLayer.new()
	add_child(canvas)
	hud = Label.new()
	hud.position = Vector2(24, 20)
	hud.add_theme_font_size_override("font_size", 22)
	canvas.add_child(hud)
	hearts = HeartMeter.new()
	hearts.position = Vector2(950, 20)
	hearts.size = Vector2(300, 50)
	canvas.add_child(hearts)
	notification = Label.new()
	notification.position = Vector2(280, 630)
	notification.size = Vector2(720, 50)
	notification.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notification.add_theme_font_size_override("font_size", 22)
	canvas.add_child(notification)
	_title()

func playing() -> bool:
	return modal.is_empty() and not system_paused and session != null

func _page(title: String) -> VBoxContainer:
	modal = title
	if is_instance_valid(panel):
		panel.queue_free()
	panel = Control.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(panel)
	var shade = ColorRect.new()
	shade.color = Color(0.025, 0.07, 0.055, 0.92)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(shade)
	var column = VBoxContainer.new()
	column.position = Vector2(190, 60)
	column.size = Vector2(900, 600)
	column.add_theme_constant_override("separation", 9)
	panel.add_child(column)
	var heading = Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 36)
	column.add_child(heading)
	buttons.clear()
	get_tree().paused = true
	router.clear()
	return column

func _text(column: VBoxContainer, value: String) -> void:
	var label = Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 20)
	column.add_child(label)

func _button(column: VBoxContainer, title: String, action: Callable, disabled: bool = false) -> void:
	var button = Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(400, 43)
	button.disabled = disabled
	button.pressed.connect(action)
	column.add_child(button)
	if not disabled:
		buttons.append(button)
		if buttons.size() == 1: button.call_deferred("grab_focus")

func _title() -> void:
	if audio != null: audio.update_pause()
	var column = _page("The wider world")
	_text(column, "Explore a seeded world that continues beyond the four heartland regions.")
	_button(column, "Begin exploration", _begin)
	_button(column, "Explore the coast prototype", _begin.bind(CampaignSession.COASTAL_GEOGRAPHY))
	_button(column, "Calling · " + chosen_calling, func():
		chosen_calling = "Mage" if chosen_calling == "Fighter" else "Fighter"
		_title())
	_button(column, "World seed · " + chosen_seed, _seed_menu)
	_button(column, "Roll a new world", func():
		chosen_seed = Crypto.new().generate_random_bytes(4).hex_encode().to_upper()
		_title())
	_button(column, "Continue exploration", _load_menu, store.slots().is_empty())
	_button(column, "Return to demo", _return_to_demo)

func _seed_menu(index: int = 0) -> void:
	var column = _page("Choose a world seed")
	_text(column, chosen_seed + " · digit %d of 8" % (index + 1))
	var grid = GridContainer.new()
	grid.columns = 8
	column.add_child(grid)
	for digit in "0123456789ABCDEF":
		var button = Button.new()
		button.text = digit
		button.custom_minimum_size = Vector2(60, 43)
		grid.add_child(button)
		button.pressed.connect(func():
			chosen_seed = chosen_seed.substr(0, index) + digit + chosen_seed.substr(index + 1)
			if index == 7: _title()
			else: _seed_menu(index + 1))
		buttons.append(button)
	_button(column, "Keep this seed", _title)
	buttons[0].call_deferred("grab_focus")

func _begin(geography: String = "") -> void:
	session = CampaignSession.new(chosen_seed, chosen_calling, geography)
	if geography == CampaignSession.COASTAL_GEOGRAPHY:
		var plan := CoastalPlan.create(session.manifest.seed)
		var z: float = plan.road_z(0.0)
		var start := Vector3(0.0, CoastalPlan.ROAD_HEIGHT + 0.15, z)
		session.data.position = [start.x, start.y, start.z]
		session.data.last_safe_position = session.data.position.duplicate()
		session.data.origin_chunk = [0, 0]
	slot = store.new_slot()
	_start_world()

func _start_world() -> void:
	if is_instance_valid(world): world.queue_free()
	world = CampaignWorld.new()
	world.app = self
	world.session = session
	world.router = router
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	if audio == null:
		audio = Soundscape.new()
		audio.app = self
		add_child(audio)
	_close()

func _load_menu() -> void:
	var column = _page("Saved explorations")
	for id in store.slots():
		var saved = store.load_session(id)
		if saved == null:
			_text(column, "Unavailable save · " + store.error)
			continue
		var name_prefix := "Coast · " if saved.manifest.has("geography") else ""
		_button(column, name_prefix + "%s · %s · %s" % [saved.manifest.seed, saved.data.calling, saved.time_text()], func():
			var loaded = store.load_session(id)
			if loaded == null:
				toast(store.error)
				return
			session = loaded
			slot = id
			_start_world())
	_button(column, "Back", _title if session == null else _pause_menu)

func _close() -> void:
	if is_instance_valid(panel):
		panel.queue_free()
		panel = null
	modal = ""
	get_tree().paused = system_paused
	router.clear()
	if audio != null: audio.update_pause()

func _pause_menu() -> void:
	var column = _page("Paused")
	if audio != null: audio.update_pause()
	_button(column, "Resume", _close)
	_button(column, "Save exploration", func():
		if world.player.safe_to_save() and store.save_session(session, slot): toast("Exploration saved.")
		else: toast(store.error if not store.error.is_empty() else "Stand on solid ground before saving."))
	_button(column, "Load exploration", _load_menu)
	_button(column, "Return to title", func():
		if not world.player.safe_to_save() or not store.save_session(session, slot):
			toast(store.error if not store.error.is_empty() else "Stand on solid ground before leaving.")
			return
		world.queue_free()
		world = null
		session = null
		_title())

func _map_menu() -> void:
	var column = _page("World map")
	if audio != null: audio.update_pause()
	var p: Vector3 = world.player.position
	_text(column, "Your position · East %d   North %d" % _world_coordinates(p))
	var plan: RefCounted = world.terrain.coastal_plan
	if plan != null:
		var bridge: Vector2 = plan.bridge_center
		_text(column, "Wagon bridge · East %d   North %d" % [roundi(bridge.x), -roundi(bridge.y)])
		_text(column, "Follow the river north to the tributary or south to the sea.")
	else:
		_text(column, "Western Hearths     →     River March     →     Eastern Holds     →     Pale Reach")
		_text(column, "The main road runs east and west through the heartlands and beyond.")
	_button(column, "Return to exploration", _close)

func _world_coordinates(position: Vector3) -> Array:
	var origin: Array = session.data.get("origin_chunk", [0, 0])
	return [int(origin[0]) * 128 + roundi(position.x), -(int(origin[1]) * 128 + roundi(position.z))]

func _return_to_demo() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func toast(message: String, _accepted: Variant = null) -> void:
	notification.text = message
	notice_time = 4.0

func hurt_flash() -> void:
	pass

func defeat() -> void:
	if not is_instance_valid(world): return
	var saved: Array = session.data.last_safe_position
	var safe = Vector3(saved[0], saved[1], saved[2])
	world.terrain.update_chunks(safe)
	world.player.position = safe + Vector3.UP * 0.2
	world.player.velocity = Vector3.ZERO
	world.player.last_ground = safe
	world.player.camera.global_position = world.player.global_position
	world.player.reset_physics_interpolation()
	if int(session.data.hp) <= 0: session.data.hp = session.max_hp()
	session.data.position = [world.player.position.x, world.player.position.y, world.player.position.z]
	autosave_pending = true
	toast("You recover at the last safe ground.")

func _inventory_menu() -> void:
	var column = _page("Supplies")
	_text(column, "Healing potions · %d" % int(session.data.potions))
	_button(column, "Use healing potion", func():
		if int(session.data.potions) <= 0: toast("No healing potions remain.")
		elif int(session.data.hp) >= session.max_hp(): toast("Your health is already full.")
		else:
			session.data.potions -= 1
			session.data.hp = mini(session.max_hp(), int(session.data.hp) + 6)
			autosave_pending = true
			toast("You use a healing potion.")
		_close())
	_button(column, "Return to exploration", _close)

func _interact() -> void:
	var target: Dictionary = world.focused()
	if not target.is_empty(): toast("%s: %s" % [target.get("title", "Traveller"), target.get("message", "")])

func _input(event: InputEvent) -> void:
	var action: String = router.parse(event, not modal.is_empty())
	if action.is_empty(): return
	if playing():
		if action == "pause": _pause_menu()
		elif action == "map": _map_menu()
		elif action == "interact": _interact()
		elif action == "inventory": _inventory_menu()
		elif action != "journal": world.player.action(action)
	else:
		match action:
			"ui_accept":
				var focus = get_viewport().gui_get_focus_owner()
				if focus is Button: focus.pressed.emit()
			"ui_cancel", "pause":
				if session == null: _title()
				else: _close()
			"ui_up", "ui_left", "ui_down", "ui_right":
				if not buttons.is_empty():
					var selected = buttons.find(get_viewport().gui_get_focus_owner())
					var step = -1 if action in ["ui_up", "ui_left"] else 1
					buttons[posmod(selected + step, buttons.size())].grab_focus()
	get_viewport().set_input_as_handled()

func _physics_process(_delta: float) -> void:
	if not playing(): return
	session.advance()
	if autosave_pending and world.spawn_checked and world.player.safe_to_save():
		if store.save_session(session, slot): autosave_pending = false
	for action in router.triggers(): world.player.action(action)

func _process(delta: float) -> void:
	notice_time = maxf(0.0, notice_time - delta)
	notification.visible = notice_time > 0.0
	hud.visible = session != null and modal.is_empty()
	hearts.visible = hud.visible
	if not hud.visible or not is_instance_valid(world): return
	var p: Vector3 = world.player.position
	hud.text = "%s\n%s · %s\nEast %d  North %d\n[%s] Map   [%s] Pause" % [world.terrain.region_at(p.x, p.z), session.time_text(), "Indoors" if world.is_indoors() else session.weather(), _world_coordinates(p)[0], _world_coordinates(p)[1], router.hint("map"), router.hint("pause")]
	var resource = "Magicka" if session.data.calling == "Mage" else "Stamina"
	hud.text += "\n%s %d · [%s] Supplies" % [resource, int(session.data[resource.to_lower()]), router.hint("inventory")]
	var target: Dictionary = world.focused()
	if not target.is_empty(): hud.text += "\n[%s] Speak to %s" % [router.hint("interact"), target.get("title", "traveller")]
	hearts.set_health(int(session.data.hp), session.max_hp())

func _notification(what: int) -> void:
	if router == null: return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		system_paused = true
		if session != null and is_instance_valid(world) and world.player.safe_to_save(): store.save_session(session, slot)
		get_tree().paused = true
		router.clear()
		if audio != null: audio.update_pause()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
		system_paused = false
		get_tree().paused = not modal.is_empty()
		if audio != null: audio.update_pause()
