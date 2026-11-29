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
	var saved_settings = 0
	var leave_requests = 0
	var title_requests = 0
	var loaded_slot = ""

	func save_district(value: RefCounted) -> bool:
		saved_session = value
		return true

	func _save_settings() -> void:
		saved_settings += 1

	func leave_district(_source: Node) -> void:
		leave_requests += 1

	func return_from_district(_source: Node) -> void:
		title_requests += 1

	func load_journey(id: String, _source: Node) -> void:
		loaded_slot = id

	func journey_label(value: RefCounted) -> String:
		return "The Hollow Road · " + value.manifest.seed

class DistrictStore extends RefCounted:
	var error = ""

	func slots() -> Array[String]:
		return ["existing_journey"]

	func load_session(_slot: String) -> RefCounted:
		return Session.new("00000001", "Mage")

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
	check(host.loaded_slot == "existing_journey", "load selection is sent to the campaign owner")
	district._close()
	check(district._save(true) and host.saved_session == session, "checkpoint is routed to the owner with the district session")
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
	district._show_title()
	await process_frame
	check(host.title_requests == 1, "return to title hands control to the campaign owner")
	host.queue_free()
	await process_frame
	print("CAMPAIGN DISTRICT · %d checks, %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
