extends "res://src/app/main.gd"

const ONWARD_TARGET = "campaign/river_march_road"

var campaign: Node
var onward_post: Node3D

func _ready() -> void:
	settings = campaign.settings
	router = campaign.router
	store = campaign.store
	slot = campaign.slot
	super._ready()

func _hosted() -> bool:
	return true

func onward_ready() -> bool:
	return session != null and session.data.space == "surface" and session.data.get("completed", false)

func _new_world(seed_text: String, calling: String, new_session: bool = true) -> void:
	super._new_world(seed_text, calling, new_session)
	onward_post = null
	_add_onward_post()

func _add_onward_post() -> void:
	if not onward_ready() or is_instance_valid(onward_post): return
	var approach = Session.Generator.position(session.manifest, "inn") + Vector3(-7, 0, 8)
	approach.y = world.terrain_height(approach.x, approach.z)
	onward_post = Node3D.new()
	onward_post.name = "RiverMarchRoad"
	onward_post.position = approach
	world.geometry.add_child(onward_post)
	world.box(onward_post, Vector3(0, 0.9, 0), Vector3(0.18, 1.8, 0.18), Color("62533c"), false)
	world.box(onward_post, Vector3(0, 1.65, 0), Vector3(2.6, 0.58, 0.18), Color("796344"), false)
	world.sign_text(onward_post, Vector3(0, 2.03, 0), "THE RIVER MARCH ROAD", 22)
	world.target(onward_post, Vector3.UP * 1.4, ONWARD_TARGET, "Take the road to the wider valley", "portal")

func _add_chronicle_actions(column: VBoxContainer) -> void:
	if onward_ready():
		_add_onward_post()
		_text(column, "The road sign outside the Wayfarer’s Rest leads into the wider valley.", 23)
		_button(column, "Take the road to the wider valley", _request_onward)
	_button(column, "Stay in the district", _close)

func _interact() -> void:
	var focus: Dictionary = world.focused()
	if focus.get("id") == ONWARD_TARGET:
		_request_onward()
	else:
		super._interact()

func _request_onward() -> void:
	if not onward_ready() or not world.spawn_checked or not world.player.safe_to_save():
		_interaction_feedback("Reach safe ground before taking the road.", false)
		return
	campaign.call_deferred("leave_district", self)

func _save_settings() -> void:
	campaign._save_settings()

func _save(manual: bool) -> bool:
	if not is_instance_valid(world) or not world.spawn_checked or not world.player.safe_to_save():
		store.error = "Reach safe, solid ground away from a fight before saving."
		if manual: toast(store.error)
		return false
	var saved: bool = campaign.save_district(session)
	if saved:
		autosave_pending = false
		_save_settings()
		if manual: toast("Checkpoint saved · " + session.time_text())
	elif manual:
		toast(store.error)
	return saved

func _load_menu() -> void:
	load_from_title = false
	modal = "load"
	var column = _page("Saved journeys")
	var slots: Array[String] = store.slots()
	for id in slots:
		var preview = store.load_session(id)
		if preview == null:
			_text(column, "Unavailable journey · " + store.error, 18)
			continue
		_button(column, campaign.journey_label(preview), func():
			campaign.call_deferred("load_journey", id, self))
	if slots.is_empty(): _text(column, "No saved journeys")

func _show_title() -> void:
	campaign.call_deferred("return_from_district", self)
