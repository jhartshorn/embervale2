extends Node

const Router = preload("res://src/input/router.gd")
const CampaignSession = preload("res://src/game/campaign_session.gd")
const CampaignStore = preload("res://src/save/campaign_store.gd")
const CoastalPlan = preload("res://src/world/coastal_plan.gd")
const CampaignWorld = preload("res://src/world/campaign_world.gd")
const Soundscape = preload("res://src/audio/soundscape.gd")
const HeartMeter = preload("res://src/app/heart_meter.gd")
const BODY_FONT = preload("res://assets/fonts/Barlow-Regular.ttf")
const TITLE_FONT = preload("res://assets/fonts/CrimsonText-Regular.ttf")
const INK = Color("f5efdc")
const MUTED = Color("c5cabd")
const GOLD = Color("f0d28b")

var settings = {"glyphs": "south_a", "volume": 0.5, "bob": 1.0, "fov": 78, "sensitivity": 1.0, "invert_y": false}
var router: RefCounted
var store: RefCounted
var session: RefCounted
var world: Node3D
var audio: Node
var canvas: CanvasLayer
var panel: Control
var menu_theme: Theme
var back_action: Callable
var menu_hints: Label
var menu_back: Button
var hud_root: Control
var hud: Label
var hearts: Control
var resource_label: Label
var interaction_prompt: Label
var pause_hint: Label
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
var stick_action = ""
var stick_repeat = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	qa_mode = "--qa-local" in OS.get_cmdline_user_args()
	router = Router.new(settings)
	store = CampaignStore.new("user://qa_campaign_saves" if qa_mode else "user://campaign_saves")
	canvas = CanvasLayer.new()
	add_child(canvas)
	menu_theme = _create_theme()
	_build_hud()
	_title()

func _surface(colour: Color, border: Color, padding: Vector2) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = colour
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		style.set_content_margin(side, padding.x)
	for side in [SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(side, padding.y)
	return style

func _create_theme() -> Theme:
	var theme = Theme.new()
	theme.default_font = BODY_FONT
	theme.default_font_size = 31
	theme.set_color("font_color", "Label", INK)
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_focus_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", GOLD)
	theme.set_color("font_pressed_color", "Button", Color("171c18"))
	theme.set_color("font_disabled_color", "Button", Color("8f9689"))
	var padding = Vector2(18, 8)
	theme.set_stylebox("normal", "Button", _surface(Color("252e27"), Color("465146"), padding))
	theme.set_stylebox("hover", "Button", _surface(Color("303c32"), GOLD, padding))
	theme.set_stylebox("pressed", "Button", _surface(GOLD, GOLD, padding))
	theme.set_stylebox("disabled", "Button", _surface(Color("202620"), Color("394138"), padding))
	var focus = _surface(Color.TRANSPARENT, GOLD, padding)
	focus.set_border_width_all(2)
	focus.border_width_left = 6
	focus.draw_center = false
	theme.set_stylebox("focus", "Button", focus)
	return theme

func _hud_card(parent: Node, preset: Control.LayoutPreset, offset: Vector2) -> PanelContainer:
	var card = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _surface(Color(0.06, 0.085, 0.07, 0.91), Color("515c4d"), Vector2(14, 7)))
	parent.add_child(card)
	card.set_anchors_and_offsets_preset(preset)
	if card.anchor_left == 0.5:
		card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	elif card.anchor_left == 1.0:
		card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	if card.anchor_top == 1.0:
		card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.position += offset
	return card

func _build_hud() -> void:
	hud_root = Control.new()
	hud_root.theme = menu_theme
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(hud_root)
	hud = _text(_hud_card(hud_root, Control.PRESET_TOP_LEFT, Vector2(24, 20)), "")
	var vitals = VBoxContainer.new()
	vitals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_card(hud_root, Control.PRESET_TOP_RIGHT, Vector2(-24, 20)).add_child(vitals)
	hearts = HeartMeter.new()
	vitals.add_child(hearts)
	resource_label = _text(vitals, "", 26, MUTED)
	resource_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	interaction_prompt = _text(_hud_card(hud_root, Control.PRESET_CENTER_BOTTOM, Vector2(0, -24)), "", 28, GOLD)
	pause_hint = _text(_hud_card(hud_root, Control.PRESET_BOTTOM_RIGHT, Vector2(-24, -24)), "", 26, MUTED)
	var notice_card = _hud_card(canvas, Control.PRESET_CENTER_BOTTOM, Vector2(0, -92))
	notice_card.theme = menu_theme
	notice_card.z_index = 1
	notification = _text(notice_card, "", 28)
	notification.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notification.custom_minimum_size.x = 620
	notification.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func playing() -> bool:
	return modal.is_empty() and not system_paused and session != null

func _page(title: String, back: Callable = Callable()) -> VBoxContainer:
	modal = title
	back_action = back
	if is_instance_valid(panel):
		panel.hide()
		panel.queue_free()
	panel = Control.new()
	panel.theme = menu_theme
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(panel)
	var shade = ColorRect.new()
	shade.color = Color(0.04, 0.055, 0.045, 0.84)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(shade)
	var frame = PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _surface(Color("171f1a"), Color("465044"), Vector2(28, 20)))
	panel.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.anchor_left = 0.19
	frame.anchor_right = 0.81
	frame.offset_top = 44
	frame.offset_bottom = -44
	var body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	frame.add_child(body)
	var heading = _text(body, title, 56)
	heading.add_theme_font_override("font", TITLE_FONT)
	var scroll = ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	var footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	body.add_child(footer)
	menu_hints = _text(footer, "", 26, MUTED)
	menu_hints.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_hints.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_back = Button.new()
	menu_back.focus_mode = Control.FOCUS_NONE
	menu_back.size_flags_vertical = Control.SIZE_SHRINK_END
	menu_back.visible = back.is_valid()
	if back.is_valid(): menu_back.pressed.connect(back)
	footer.add_child(menu_back)
	buttons.clear()
	_update_menu_hints()
	get_tree().paused = true
	router.clear()
	return column

func _text(parent: Node, value: String, font_size: int = 30, colour: Color = INK) -> Label:
	var label = Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	parent.add_child(label)
	return label

func _wrapped_text(parent: Node, value: String) -> Label:
	var label = _text(parent, value)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _button(parent: Container, title: String, action: Callable, disabled: bool = false) -> Button:
	var button = Button.new()
	button.text = title
	button.custom_minimum_size.y = 60
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.disabled = disabled
	button.pressed.connect(action)
	parent.add_child(button)
	if not disabled:
		buttons.append(button)
		if buttons.size() == 1: button.call_deferred("grab_focus")
	return button

func _update_menu_hints() -> void:
	menu_hints.text = notification.text if notice_time > 0.0 else ("" if buttons.is_empty() else "%s  Select" % router.hint("ui_accept"))
	var glyph: String = router.hint("ui_cancel")
	menu_back.text = "%s  %s" % [glyph.replace("Escape", "Esc"), "Resume" if modal == "Paused" else "Back"]

func _title() -> void:
	if audio != null: audio.update_pause()
	var column = _page("The wider world")
	if not store.slots().is_empty():
		_button(column, "Continue", _load_menu)
	_button(column, "Begin exploration", _begin)
	_button(column, "Advanced", _advanced_menu)
	_button(column, "Return to demo", _return_to_demo)

func _advanced_menu() -> void:
	var column = _page("Advanced", _title)
	var calling = _button(column, "Calling · " + chosen_calling, func():
		chosen_calling = "Mage" if chosen_calling == "Fighter" else "Fighter"
	)
	calling.pressed.connect(func(): calling.text = "Calling · " + chosen_calling)
	var seed = _button(column, "World seed · " + chosen_seed, _seed_menu)
	_button(column, "Random seed", func():
		chosen_seed = Crypto.new().generate_random_bytes(4).hex_encode().to_upper()
		seed.text = "World seed · " + chosen_seed)
	_button(column, "Explore the coast prototype", _begin.bind(CampaignSession.COASTAL_GEOGRAPHY))

func _seed_menu(index: int = 0) -> void:
	var column = _page("World seed", _advanced_menu)
	var seed_display = ""
	for position in chosen_seed.length():
		seed_display += "[%s]" % chosen_seed[position] if position == index else " %s " % chosen_seed[position]
	_text(column, seed_display, 34, GOLD)
	var grid = GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	for digit in "0123456789ABCDEF":
		var button = _button(grid, digit, func():
			chosen_seed = chosen_seed.substr(0, index) + digit + chosen_seed.substr(index + 1)
			if index == 7: _advanced_menu()
			else: _seed_menu(index + 1))
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(column, "Done", _advanced_menu)
	buttons["0123456789ABCDEF".find(chosen_seed[index])].call_deferred("grab_focus")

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
	var back := _title if session == null else _pause_menu
	var column = _page("Load exploration", back)
	if store.slots().is_empty():
		_text(column, "No saved explorations.", 30, MUTED)
	for id in store.slots():
		var saved = store.load_session(id)
		if saved == null:
			_wrapped_text(column, store.error)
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

func _close() -> void:
	if is_instance_valid(panel):
		panel.hide()
		panel.queue_free()
		panel = null
	menu_hints = null
	modal = ""
	get_tree().paused = system_paused
	router.clear()
	if audio != null: audio.update_pause()

func _pause_menu() -> void:
	var column = _page("Paused", _close)
	if audio != null: audio.update_pause()
	_button(column, "Resume", _close)
	_button(column, "World map", _map_menu.bind(true))
	_button(column, "Supplies", _inventory_menu.bind(true))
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

func _map_menu(from_pause: bool = false) -> void:
	var back := _pause_menu if from_pause else _close
	var column = _page("World map", back)
	if audio != null: audio.update_pause()
	var p: Vector3 = world.player.position
	_text(column, world.terrain.region_at(p.x, p.z), 34, GOLD)
	_text(column, "East %d   North %d" % _world_coordinates(p))
	_text(column, "%s · %s" % [session.time_text(), "Indoors" if world.is_indoors() else session.weather()], 24, MUTED)
	var plan: RefCounted = world.terrain.coastal_plan
	if plan != null:
		var bridge: Vector2 = plan.bridge_center
		_text(column, "Wagon bridge", 30, GOLD)
		_text(column, "East %d   North %d" % [roundi(bridge.x), -roundi(bridge.y)])
		_text(column, "Tributary ↑   Sea ↓", 24, MUTED)
	else:
		_text(column, "Main road  ↔", 30, GOLD)
		_wrapped_text(column, "Western Hearths  →  River March  →  Eastern Holds  →  Pale Reach")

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

func _inventory_menu(from_pause: bool = false) -> void:
	var back := _pause_menu if from_pause else _close
	var column = _page("Supplies", back)
	if audio != null: audio.update_pause()
	_text(column, "Healing potions ×%d" % int(session.data.potions))
	_button(column, "Use healing potion", func():
		if int(session.data.potions) <= 0: toast("No healing potions remain.")
		elif int(session.data.hp) >= session.max_hp(): toast("Your health is already full.")
		else:
			session.data.potions -= 1
			session.data.hp = mini(session.max_hp(), int(session.data.hp) + 6)
			autosave_pending = true
			toast("You use a healing potion.")
		back.call())

func _interact() -> void:
	var target: Dictionary = world.focused()
	if not target.is_empty(): toast("%s: %s" % [target.get("title", "Traveller"), target.get("message", "")])

func _input(event: InputEvent) -> void:
	var action: String = router.parse(event, not modal.is_empty())
	if action.is_empty(): return
	if not modal.is_empty() and event is InputEventMouseButton: return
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
			"ui_cancel":
				if back_action.is_valid(): back_action.call()
			"pause":
				if session != null: _close()
				elif back_action.is_valid(): back_action.call()
			"ui_up", "ui_left", "ui_down", "ui_right":
				_move_focus(action)
	get_viewport().set_input_as_handled()

func _move_focus(action: String) -> void:
	if buttons.is_empty(): return
	var selected = buttons.find(get_viewport().gui_get_focus_owner())
	if selected < 0:
		buttons[0].grab_focus()
		return
	var step = -1 if action in ["ui_up", "ui_left"] else 1
	var next := posmod(selected + step, buttons.size())
	if modal == "World seed" and selected < 16 and action in ["ui_up", "ui_down"]:
		next = posmod(selected + step * 8, buttons.size())
		if selected >= 8 and action == "ui_down": next = 16
		elif selected < 8 and action == "ui_up": next = 16
	buttons[next].grab_focus()

func _physics_process(_delta: float) -> void:
	if not playing(): return
	session.advance()
	if autosave_pending and world.spawn_checked and world.player.safe_to_save():
		if store.save_session(session, slot): autosave_pending = false
	for action in router.triggers(): world.player.action(action)

func _process(delta: float) -> void:
	notice_time = maxf(0.0, notice_time - delta)
	notification.get_parent().visible = modal.is_empty() and notice_time > 0.0
	if is_instance_valid(panel):
		_update_menu_hints()
		_navigate_with_stick(delta)
	hud_root.visible = session != null and modal.is_empty()
	if not hud_root.visible or not is_instance_valid(world): return
	var p: Vector3 = world.player.position
	hud.text = world.terrain.region_at(p.x, p.z)
	if world.is_indoors(): hud.text += " · Indoors"
	var resource = "Magicka" if session.data.calling == "Mage" else "Stamina"
	var amount = int(session.data[resource.to_lower()])
	resource_label.visible = amount < 100
	resource_label.text = "%s %d" % [resource, amount]
	var target: Dictionary = world.focused()
	interaction_prompt.get_parent().visible = not target.is_empty()
	if not target.is_empty():
		interaction_prompt.text = "%s  Speak to %s" % [router.hint("interact"), target.get("title", "traveller")]
	pause_hint.text = "%s  Pause" % router.hint("pause")
	hearts.set_health(int(session.data.hp), session.max_hp())
	var count := ceili(session.max_hp() / 4.0)
	hearts.custom_minimum_size = Vector2(mini(count, HeartMeter.PER_ROW) * HeartMeter.STEP, ceili(float(count) / HeartMeter.PER_ROW) * HeartMeter.ROW_HEIGHT)

func _navigate_with_stick(delta: float) -> void:
	var action := ""
	if not system_paused and router.active_device >= 0:
		var x := Input.get_joy_axis(router.active_device, JOY_AXIS_LEFT_X)
		var y := Input.get_joy_axis(router.active_device, JOY_AXIS_LEFT_Y)
		if modal == "World seed" and absf(x) > absf(y) and absf(x) > 0.45:
			action = "ui_left" if x < 0 else "ui_right"
		elif absf(y) > 0.45:
			action = "ui_up" if y < 0 else "ui_down"
	if action.is_empty():
		stick_action = ""
		return
	if action != stick_action:
		stick_action = action
		stick_repeat = 0.32
		_move_focus(action)
	else:
		stick_repeat -= delta
		if stick_repeat <= 0:
			stick_repeat = 0.12
			_move_focus(action)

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
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if playing(): _pause_menu()
		elif back_action.is_valid(): back_action.call()
