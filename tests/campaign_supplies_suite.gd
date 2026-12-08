extends "res://tests/primary_campaign_suite.gd"

const Session = preload("res://src/game/campaign_session.gd")
const Supplies = preload("res://src/world/campaign_supplies.gd")
const Loot = preload("res://src/game/loot.gd")
const INTERACT_KEY := KEY_U

class PromptCampaign extends ReplayCampaign:
	func _load_settings() -> void:
		super._load_settings()
		settings.text_scale = 1.4


func run() -> void:
	root.size = Vector2i(960, 540)
	campaign = PromptCampaign.new()
	root.add_child(campaign)
	var path := OS.get_cache_dir().path_join("embervale-supplies-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(path)
	var input := InputEventKey.new()
	input.physical_keycode = INTERACT_KEY
	input.pressed = true
	campaign.router.pending_rebind = "interact"
	check(campaign.router.parse(input, true) == "rebind_candidate" and campaign.router.confirm_rebind() == "interact",
		"the prompt fixture uses a real custom interaction binding")
	for seed in ["00000000", "00000001"]:
		await check_chests(seed)
	for slot in campaign.store.slots():
		var folder := path.path_join(slot)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(path)
	campaign.queue_free()
	await settle_menu()
	print("CAMPAIGN_SUPPLIES_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func check_chests(seed: String) -> void:
	campaign.session = Session.new(seed, "Fighter", Session.PRIMARY_GEOGRAPHY)
	campaign.session.data.campaign_space = "overland"
	var opening: Dictionary = campaign.session.data.district.state
	opening.completed = true
	opening.delivered = true
	opening.cargo = "recipient"
	opening.case_outcome = "publish"
	campaign.slot = campaign.store.new_slot()
	for id: String in Supplies.SITES:
		var anchor := Supplies.world_position(campaign.session.manifest.route, id)
		var origin := Vector2i(floori(anchor.x / 128.0), floori(anchor.z / 128.0))
		campaign.session.data.origin_chunk = [origin.x, origin.y]
		# Approach from the centre of the apron rather than a possible shoulder obstacle.
		var approach_x := anchor.x + (1.4 if id == "court_supplies" else 0.0)
		campaign.session.data.position = [approach_x - origin.x * 128.0, 0.15, anchor.z + 2.7 - origin.y * 128.0]
		campaign.session.data.last_safe_position = campaign.session.data.position.duplicate()
		campaign.session.data.yaw = 0.0
		campaign._resume_journey()
		await frames(16)
		var world: Node3D = campaign.world
		check(world.player.is_on_floor() and world.focused().get("id") == id,
			 "%s physically faces the chest from solid ground %s (player %s, target %s, focus %s)" % [seed, id, world.player.position, world.supply_caches[id].position, world.focused()])
		check(world.supply_caches.size() == 1 and not world.supply_caches[id].opened,
			seed + " only the nearby chest is resident and it starts closed " + id)
		await check_supply_prompt(world, id)
		var previous: Dictionary = campaign.session.data.duplicate(true)
		var expected := previous.duplicate(true)
		var rewards := Loot.grant(expected, Loot.roll(seed, id, Supplies.SITES[id].loot_profile))
		campaign.store.fail_write = true
		tap(INTERACT_KEY)
		check(_same_supplies(previous) and not world.supply_caches[id].opened,
			seed + " failed write restores supplies and the closed lid " + id)
		campaign.store.fail_write = false
		tap(INTERACT_KEY)
		check(_same_supplies(expected) and world.supply_caches[id].opened,
			seed + " opening the chest immediately grants the seeded loot " + id)
		check(campaign.modal.is_empty() and campaign.loot_receipt.get_child_count() == rewards.size(),
			seed + " opening shows a receipt and keeps play active " + id)
		for row: HBoxContainer in campaign.loot_receipt.get_children():
			check(row.get_child(0).texture != null, seed + " the receipt row loads its icon " + id)
		tap(INTERACT_KEY)
		check(_same_supplies(expected) and (campaign.get("notification") as Label).text.contains("empty"),
			seed + " repeat inspection offers no second reward " + id)
		campaign.load_journey(campaign.slot)
		await frames(16)
		check(_same_supplies(expected) and campaign.world.supply_caches[id].opened,
			seed + " saved supplies and open lid reconstruct after reload " + id)


func check_supply_prompt(world: Node3D, id: String) -> void:
	var expected_prompt: String = world.focused().get("prompt", "")
	var objective: String = campaign.main_quest_marker().get("id", "")
	var hint: Label = campaign.interaction_hint
	var card := hint.get_parent() as Control
	var notice := (campaign.get("notification") as Label).get_parent() as Control
	check(not expected_prompt.is_empty() and card.is_visible_in_tree() and hint.text == "U  " + expected_prompt,
		"a compact 140% HUD shows the actual keyboard binding and named supply action")
	campaign.router.source = "controller"
	await frames(2)
	check(card.is_visible_in_tree() and hint.text == campaign.router.hint("interact") + "  " + expected_prompt,
		"the controller prompt also names the same live target")
	campaign.router.source = "keyboard"
	campaign.toast("The crate remains beside the main road.")
	await frames(2)
	check(card.get_global_rect().position.x >= 0.0 and card.get_global_rect().end.x <= root.get_visible_rect().end.x
		and notice.get_global_rect().end.y < card.get_global_rect().position.y,
		"the compact field prompt wraps inside the viewport below a simultaneous notice")
	check(not objective.is_empty() and campaign.quest_guide.marker_id == objective,
		"showing an optional target leaves the current gold objective in place")
	var target: Area3D = world.supply_caches[id].target
	target.collision_layer = 0
	await frames(2)
	check(world.focused().get("id") != id and (not card.is_visible_in_tree() or not hint.text.contains(expected_prompt)),
		"an inactive target clears its prompt")
	target.collision_layer = 8
	await frames(2)


func _same_supplies(expected: Dictionary) -> bool:
	var state: Dictionary = campaign.session.data
	return state.coin == expected.coin and state.potions == expected.potions and state.loot == expected.loot
