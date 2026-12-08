extends "res://tests/road_story_suite.gd"

const WARM_TRIPS := 10


class ProfileCampaign extends HushCampaign:
	func _handle_lifecycle_notification(what: int) -> void:
		if what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_OUT]: return
		super._handle_lifecycle_notification(what)


func observe_main_quest(stage: String, target: String = "") -> void:
	if recording_frames:
		super.observe_main_quest(stage, target)
		return
	# The accelerated approach can advance several physics ticks between HUD
	# updates. Check the live target here and sample rendering at normal speed.
	var host: Node = campaign if app.inline_surface else app
	var marker: Dictionary = host.main_quest_marker()
	var point: Vector3 = marker.get("position", Vector3.INF)
	check(point.is_finite() and not str(marker.get("action", "")).is_empty()
		and (target.is_empty() or marker.get("id") == target), stage + " has an actionable live objective")

func focus_target(id: String, offset: Vector2 = Vector2(0, 2.25)) -> bool:
	if not recording_frames:
		for frame in 8:
			if target_area(id) != null: break
			await process_frame
	return await super.focus_target(id, offset)


func run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("The Dawnfire crossing profile requires a graphical Mac session.")
		quit(2)
		return
	native_profile = true
	campaign = ProfileCampaign.new()
	campaign.legacy_quest = false
	root.add_child(campaign)
	var directory := OS.get_cache_dir().path_join("embervale-dawnfire-profile-%d" % OS.get_process_id())
	campaign.store = HushStore.new(directory)
	Engine.max_fps = 60
	Engine.physics_ticks_per_second = 240
	Engine.max_physics_steps_per_frame = 16
	Engine.time_scale = 4.0
	label = "Dawnfire profile / Fighter / seed 00000000"
	section_start = Session.START_TICK
	var prepared := await start_calling("Fighter", 0) and await play_dawn_opening(0)
	check(prepared, "the current Dawnfire route reaches the Fane threshold")
	if prepared:
		Engine.time_scale = 1.0
		Engine.physics_ticks_per_second = 60
		RenderingServer.frame_post_draw.connect(sample_draw)
		recording_frames = true
		var rescued := await enter_once() and await complete_rescue(0)
		check(rescued, "the current crossing returns with the residents")
		if rescued:
			for trip in WARM_TRIPS:
				var returned := await enter_once() and await return_once()
				check(returned, "completes warm crossing round trip %d" % (trip + 1))
				if not returned: break
		recording_frames = false
		RenderingServer.frame_post_draw.disconnect(sample_draw)
		print_profile()
	release_all()
	for id in campaign.store.slots():
		var folder := directory.path_join(id)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(directory)
	campaign.queue_free()
	await settle_menu()
	print("DAWNFIRE_PROFILE_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
