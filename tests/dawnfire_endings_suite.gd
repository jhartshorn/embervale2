extends "res://tests/road_story_suite.gd"

const ENDING_SEEDS := {"seal": 0, "restore": 1, "open": 1, "bargain": 0}


func run() -> void:
	var requested: Array[String] = []
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--ending="):
			var ending := argument.trim_prefix("--ending=")
			if not ENDING_SEEDS.has(ending):
				printerr("Unknown Dawnfire ending: " + ending)
				quit(2)
				return
			if ending not in requested: requested.append(ending)
	if requested.is_empty(): requested.assign(ENDING_SEEDS.keys())
	campaign = HushCampaign.new()
	campaign.legacy_quest = false
	root.add_child(campaign)
	Engine.max_fps = 0
	var directory := OS.get_cache_dir().path_join("embervale-dawnfire-endings-%d" % OS.get_process_id())
	campaign.store = ReplayStore.new(directory)
	for id in requested:
		check(await play_road(ENDING_SEEDS[id], id, true), label + " reaches " + Finale.TITLES[id] + " through ordinary input")
		release_all()
		campaign._unload_space()
		campaign.session = null
		campaign._title()
	for slot in campaign.store.slots():
		var folder := directory.path_join(slot)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(directory)
	campaign.queue_free()
	await settle_menu()
	print("DAWNFIRE_ENDINGS_RESULT ", JSON.stringify({"endings": requested, "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
