extends SceneTree

const CampaignDistrict = preload("res://src/app/campaign_district.gd")
const Session = preload("res://src/game/session.gd")
const Router = preload("res://src/input/router.gd")

class DistrictHost extends Node:
	var settings = {"glyphs": "south_a", "volume": 0.5, "bob": 1.0, "fov": 78,
		"sensitivity": 1.0, "invert_y": false, "text_scale": 1.0}
	var router = Router.new(settings)
	var store = DistrictStore.new()
	var slot = "district_test"
	var saved_session: RefCounted
	var save_kinds: Array[String] = []
	var save_failure = false
	var autosave_due = false
	var saved_settings = 0
	var leave_requests = 0
	var title_requests = 0
	var loaded_slot = ""
	var loaded_checkpoint = ""

	func save_district(value: RefCounted, kind: String = "auto") -> bool:
		if save_failure:
			store.error = "Could not write the game."
			return false
		saved_session = value
		save_kinds.append(kind)
		autosave_due = false
		return true

	func tick_autosave(_delta: float, pending: bool, safe: bool) -> bool:
		return safe and (pending or autosave_due)

	func _save_settings() -> void:
		saved_settings += 1

	func leave_district(_source: Node) -> void:
		leave_requests += 1

	func return_from_district(_source: Node) -> void:
		title_requests += 1

	func load_journey(id: String, _source: Node, checkpoint: String = "") -> void:
		loaded_slot = id
		loaded_checkpoint = checkpoint

	func save_entries() -> Array[Dictionary]:
		return [{"slot": "existing_journey", "id": "existing_checkpoint", "label": "The Hollow Road · 00000001"}]

class DistrictStore extends RefCounted:
	var error = ""

var failures: Array[String] = []
var checks = 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	checks += 1
	if condition: return
	failures.append(description)
	printerr("FAIL · " + description)

func frames(count: int) -> void:
	for i in count: await physics_frame

func key(code: Key, pressed: bool) -> void:
	var input = InputEventKey.new()
	input.physical_keycode = code
	input.pressed = pressed
	Input.parse_input_event(input)
	Input.flush_buffered_events()

func run() -> void:
	var host = DistrictHost.new()
	root.add_child(host)
	var district = CampaignDistrict.new()
	district.campaign = host
	var session = Session.new("00000000", "Fighter")
	district.session = session
	host.add_child(district)
	await frames(12)
	check(district.playing() and district.session == session and district.slot == host.slot, "district resumes the owner's session without a separate title")
	check(district.router == host.router and district.store == host.store, "district uses the owner's input router and save store")
	check(district.world.spawn_checked and district.world.player.is_on_floor(), "district opening spawns on solid ground")
	check(not district.onward_ready() and district.onward_post == null, "unfinished case has no onward road")
	district._settings_menu()
	district.menu_buttons[0].pressed.emit()
	check(is_equal_approx(host.settings.volume, 0.4) and host.saved_settings == 1, "district applies settings to the entire journey")
	district._back()
	district._load_menu()
	check(district.modal == "load" and district.menu_buttons.size() == 1 and district.menu_buttons[0].text == "The Hollow Road · 00000001", "district lists the owner's journeys using the shared labels")
	district._back()
	check(district.modal == "pause" and host.loaded_slot.is_empty(), "cancelling load returns to the active district pause menu")
	district._load_menu()
	district.menu_buttons[0].pressed.emit()
	await process_frame
	check(host.loaded_slot == "existing_journey" and host.loaded_checkpoint == "existing_checkpoint", "the selected save is sent to the campaign owner")
	district._close()
	host.autosave_due = true
	await frames(2)
	check(host.save_kinds == ["auto"] and host.saved_session == session, "periodic autosave uses the hosted district session")
	district._pause_menu()
	check(district.menu_buttons[1].text == "Save Game" and district.menu_buttons[2].text == "Load Game", "pause menu offers saving and loading")
	district.menu_buttons[1].pressed.emit()
	check(host.save_kinds == ["auto", "manual"], "manual save is routed to the owner")
	district.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(host.save_kinds == ["auto", "manual"] and district.system_paused, "focus loss pauses without writing another save")
	district.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(host.save_kinds == ["auto", "manual", "auto"], "application suspension writes a recovery save")
	district.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	district.request_exit()
	check(district.modal == "exit_confirmation" and host.title_requests == 0, "return to title asks whether to save")
	host.save_failure = true
	district.menu_buttons[0].pressed.emit()
	await process_frame
	check(district.modal == "exit_confirmation" and host.title_requests == 0, "a failed save keeps the exit confirmation open")
	district.menu_buttons[2].pressed.emit()
	check(district.modal == "pause" and host.title_requests == 0, "cancelling exit keeps the district active")
	host.save_failure = false
	session.data.delivered = true
	session.data.cargo = "recipient"
	session.data.case_outcome = "publish"
	session.command("finish")
	district._chronicle_end()
	check(district.onward_ready() and is_instance_valid(district.onward_post), "completion makes the River March road available")
	var epilogue_actions = district.menu_buttons.map(func(button: Button): return button.text)
	check(epilogue_actions == ["Follow the lead to Mere’s End", "Take the road to the wider valley", "Stay in the district"], "receipt epilogue offers the rescue lead, the route onward and an option to stay")
	district._new_world(session.manifest.seed, session.data.calling, false)
	district._close()
	await frames(12)
	var player: CharacterBody3D = district.world.player
	player.position = district.onward_post.global_position + Vector3(0, 0.15, 2.3)
	player.rotation.y = 0.0
	player.velocity = Vector3.ZERO
	await frames(12)
	check(player.safe_to_save() and district.world.focused().get("id") == CampaignDistrict.ONWARD_TARGET, "road sign can be focused on safe ground after the district rebuilds")
	key(KEY_E, true)
	await process_frame
	key(KEY_E, false)
	check(host.leave_requests == 1, "normal interact input hands the road transition to the campaign owner")
	var saves_before_exit: int = host.save_kinds.size()
	district.request_exit()
	district.menu_buttons[1].pressed.emit()
	await process_frame
	check(host.title_requests == 1 and host.save_kinds.size() == saves_before_exit, "return without saving hands control to the campaign owner without writing a save")
	district.request_exit()
	district.menu_buttons[0].pressed.emit()
	await process_frame
	check(host.title_requests == 2 and host.save_kinds.size() == saves_before_exit + 1 and host.save_kinds.back() == "manual", "save and return writes a manual save before the handoff")
	host.queue_free()
	await process_frame
	print("CAMPAIGN DISTRICT · %d checks, %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
