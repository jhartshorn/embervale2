extends "res://tests/primary_campaign_suite.gd"

const Session = preload("res://src/game/campaign_session.gd")
const Supplies = preload("res://src/world/campaign_supplies.gd")


func run() -> void:
	campaign = ReplayCampaign.new()
	root.add_child(campaign)
	var path := OS.get_cache_dir().path_join("embervale-supplies-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(path)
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
	var supplies := 3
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
		campaign.store.fail_write = true
		tap(KEY_E)
		check(campaign.session.data.potions == supplies and not world.supply_caches[id].opened,
			seed + " failed write restores supplies and the closed lid " + id)
		campaign.store.fail_write = false
		tap(KEY_E)
		supplies += 1
		check(campaign.session.data.potions == supplies and world.supply_caches[id].opened,
			seed + " opening the chest adds exactly one draught " + id)
		tap(KEY_E)
		check(campaign.session.data.potions == supplies and (campaign.get("notification") as Label).text.contains("empty"),
			seed + " repeat inspection offers no second draught " + id)
		campaign.load_journey(campaign.slot)
		await frames(16)
		check(campaign.session.data.potions == supplies and campaign.world.supply_caches[id].opened,
			seed + " saved supplies and open lid reconstruct after reload " + id)
