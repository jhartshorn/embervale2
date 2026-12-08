extends SceneTree

const Campaign = preload("res://src/app/campaign_app.gd")
const CampaignSession = preload("res://src/game/campaign_session.gd")
const Coast = preload("res://src/world/campaign_coast.gd")
const Generator = preload("res://src/world/generator.gd")
const SEED := "00000000"
const SAMPLE_FRAMES := 240

class ProfileSoundscape extends "res://src/audio/soundscape.gd":
	var process_ms := 0.0

	func _process(delta: float) -> void:
		var began := Time.get_ticks_usec()
		super._process(delta)
		process_ms = (Time.get_ticks_usec() - began) / 1000.0

class ProfileCampaign extends Campaign:
	func _load_settings() -> void: pass
	func _save_settings() -> void: pass
	func tick_autosave(_delta: float, _pending: bool, _safe: bool) -> bool: return false

	func _start_audio(host: Node) -> void:
		audio = ProfileSoundscape.new()
		audio.app = host
		add_child(audio)
		if is_instance_valid(district): district.audio = audio

	func _handle_lifecycle_notification(what: int) -> void:
		if what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_OUT]: return
		super._handle_lifecycle_notification(what)

var campaign: Node
var capture_dir := ""
var requested := PackedStringArray()
var map_draws := 0
var inn_frames := SAMPLE_FRAMES
var road_ticks := 180
var fps_cap := 0
var use_vsync := false
var trace_frames := false
var start_minute := -1
var inset_rendered := false
var stream_stages: Array[Dictionary] = []

func _initialize() -> void: run.call_deferred()

func settle(frames: int = 60) -> void:
	for frame in frames: await RenderingServer.frame_post_draw
	await process_frame

func place(point: Vector3) -> void:
	var terrain: Node3D = campaign.world.terrain
	var player: CharacterBody3D = campaign.world.player
	var local := point - Vector3(terrain._global_x(0.0), 0.0, terrain._global_z(0.0))
	local.y = terrain.height_at(local.x, local.z) + 0.25
	terrain.update_chunks(local)
	player.position = local
	player.velocity = Vector3.ZERO
	player.last_ground = local
	player.reset_physics_interpolation()
	for frame in 35: await physics_frame

func emit(record: Dictionary) -> void:
	print("CAMPAIGN_PROFILE ", JSON.stringify(record))

func summarise(samples: PackedFloat64Array) -> Dictionary:
	samples.sort()
	var total := 0.0
	var over_60 := 0
	var over_30 := 0
	for sample in samples:
		total += sample
		over_60 += int(sample > 1000.0 / 60.0)
		over_30 += int(sample > 1000.0 / 30.0)
	return {"mean_fps": snappedf(1000.0 * samples.size() / total, 0.1),
		"p50_ms": percentile(samples, 0.5), "p95_ms": percentile(samples, 0.95),
		"p99_ms": percentile(samples, 0.99), "max_ms": snappedf(samples[-1], 0.01),
		"over_16_67_ms": over_60, "over_33_33_ms": over_30}

func percentile(sorted: PackedFloat64Array, fraction: float) -> float:
	return snappedf(sorted[ceili(fraction * sorted.size()) - 1], 0.01)

func count_map_draw() -> void: map_draws += 1

func before_draw() -> void:
	var inset: Control = campaign.minimap
	# UPDATE_ONCE resets in the renderer, while the node keeps its assigned value.
	inset_rendered = inset.is_visible_in_tree() and inset._refresh_in == inset.MAP_REFRESH

func record_stream_stage(stage: StringName, key: Vector2i, elapsed_usec: int) -> void:
	stream_stages.append({"stage": stage, "chunk": [key.x, key.y], "ms": elapsed_usec / 1000.0})

func sample(label: String, frames: int = SAMPLE_FRAMES, action: Callable = Callable(), travel_ticks: int = 0,
		finished: Callable = Callable()) -> void:
	var times := PackedFloat64Array()
	var draws := PackedFloat64Array()
	var primitives := PackedFloat64Array()
	var process_times := PackedFloat64Array()
	var physics_times := PackedFloat64Array()
	var audio_times := PackedFloat64Array()
	var was_rebased := false
	var rebase_frame_ms := 0.0
	var origin: Array = campaign.session.data.origin_chunk.duplicate()
	var live_session: RefCounted = campaign.district.session if campaign._district_handles_input() else campaign.session
	var tick: int = live_session.data.tick
	var map: Control = campaign.current_map if is_instance_valid(campaign.current_map) else campaign.minimap
	var terrain: Node
	var inset_times := PackedFloat64Array()
	var main_times := PackedFloat64Array()
	var slow_frames: Array[Dictionary] = []
	map_draws = 0
	map.draw.connect(count_map_draw)
	if trace_frames:
		RenderingServer.frame_pre_draw.connect(before_draw)
		if (label.begins_with("road_") or label.begins_with("inn_")) and campaign.world.terrain.has_signal("stream_stage_timed"):
			terrain = campaign.world.terrain
			terrain.connect("stream_stage_timed", record_stream_stage)
	await RenderingServer.frame_post_draw
	stream_stages.clear()
	var previous := Time.get_ticks_usec()
	for frame in frames:
		if action.is_valid(): action.call(frame)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var elapsed := (now - previous) / 1000.0
		previous = now
		times.append(elapsed)
		draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		primitives.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if trace_frames:
			if inset_rendered: inset_times.append(elapsed)
			else: main_times.append(elapsed)
			if not stream_stages.is_empty() or elapsed > 25.0:
				slow_frames.append({"frame": frame, "ms": snappedf(elapsed, 0.01), "draw_calls": draws[-1],
					"inset_refresh": inset_rendered, "stages": stream_stages.duplicate()})
			stream_stages.clear()
		process_times.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		physics_times.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		if is_instance_valid(campaign.audio): audio_times.append(campaign.audio.process_ms)
		if not was_rebased and origin != campaign.session.data.origin_chunk:
			was_rebased = true
			rebase_frame_ms = snappedf(elapsed, 0.01)
		if finished.is_valid() and finished.call(): break
		if travel_ticks > 0 and int(live_session.data.tick) - tick >= travel_ticks: break
	map.draw.disconnect(count_map_draw)
	if trace_frames:
		RenderingServer.frame_pre_draw.disconnect(before_draw)
		if is_instance_valid(terrain): terrain.disconnect("stream_stage_timed", record_stream_stage)
	draws.sort()
	primitives.sort()
	process_times.sort()
	physics_times.sort()
	audio_times.sort()
	var record := summarise(times)
	record.merge({"scenario": label, "frames": times.size(), "start_tick": tick,
		"ticks": int(live_session.data.tick) - tick, "map_draws": map_draws,
		"draw_calls_p50": percentile(draws, 0.5), "draw_calls_p95": percentile(draws, 0.95),
		"primitives_p50": percentile(primitives, 0.5), "primitives_p95": percentile(primitives, 0.95),
		"process_ms_p95": percentile(process_times, 0.95), "physics_ms_p95": percentile(physics_times, 0.95),
		"audio_ms_p95": percentile(audio_times, 0.95) if not audio_times.is_empty() else null,
		"static_mib": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1)})
	if label == "inn" or label.begins_with("inn_"):
		var world: Node3D = campaign.world
		var district: Node3D = world.district_content
		var player: Vector3 = campaign_position()
		record.position = [snappedf(player.x, 0.01), snappedf(player.z, 0.01)]
		record.weather = campaign.session.weather()
		record.district_active = world.opening_sites_active()
		record.chunks = world.terrain.chunks.size()
		record.guards = world.guard_manager.guards.size()
		record.enemies = world.enemies.size()
		record.opening_patrols = district.district_encounters.active.size() if is_instance_valid(district) else 0
	if label.begins_with("road_"):
		if label == "road_rebase": record.rebase_frame_ms = rebase_frame_ms
		record.end_origin = campaign.session.data.origin_chunk
		var player: CharacterBody3D = campaign.world.player
		record.end_world_x = snappedf(campaign.world.terrain._global_x(player.position.x), 0.01)
		record.on_floor = player.is_on_floor()
	emit(record)
	if trace_frames:
		var trace := {"scenario": label, "stream_frames": slow_frames}
		if not inset_times.is_empty(): trace.inset_refresh = summarise(inset_times)
		if not main_times.is_empty(): trace.main_only = summarise(main_times)
		trace.inset_frames = inset_times.size()
		print("CAMPAIGN_PROFILE_TRACE ", JSON.stringify(trace))
	if not capture_dir.is_empty():
		var path := capture_dir.path_join(label + ".png")
		if root.get_texture().get_image().save_png(path) != OK: push_error("Could not save " + path)

func wants(label: String) -> bool:
	return requested.is_empty() or label in requested

func sample_surface(label: String, point: Vector3) -> void:
	if not wants(label): return
	await place(point)
	await settle()
	await sample(label)

func campaign_position() -> Vector3:
	var world: Node3D = campaign.world
	return world.player.position + Vector3(world.terrain._global_x(0.0), 0.0, world.terrain._global_z(0.0))

func walk_toward(waypoints: Array[Vector2]) -> void:
	var here := campaign_position()
	var position := Vector2(here.x, here.z)
	while not waypoints.is_empty() and position.distance_squared_to(waypoints[0]) <= 0.5 * 0.5:
		waypoints.pop_front()
	if waypoints.is_empty(): return
	var offset := (waypoints[0] - position).normalized()
	var direction := Vector3(offset.x, 0.0, offset.y)
	var right: Vector3 = campaign.world.player.camera.global_basis.x
	var input := Vector2(direction.dot(right), direction.dot(right.cross(Vector3.UP)))
	var keys: Dictionary = campaign.router.emulated_keys
	keys[KEY_D] = input.x > 0.45
	keys[KEY_A] = input.x < -0.45
	keys[KEY_S] = input.y > 0.45
	keys[KEY_W] = input.y < -0.45

func walk_inn_leg(label: String, route: Array[Vector2]) -> bool:
	var waypoints := route.duplicate()
	var world: Node3D = campaign.world
	var finished := func() -> bool: return waypoints.is_empty() or campaign.world != world
	campaign.router.emulation = true
	await sample(label, 18000, func(_frame: int): walk_toward(waypoints), 1700, finished)
	campaign.router.clear()
	campaign.router.emulation = false
	if campaign.world != world:
		push_error("The campaign world changed while walking during " + label)
		return false
	if waypoints.is_empty(): return true
	push_error("The inn fixture stalled on the way to %s during %s" % [waypoints[0], label])
	return false

func profile_inn_walk() -> void:
	var world: Node3D = campaign.world
	var district: Node3D = world.district_content
	var spawn := campaign_position()
	var road: PackedVector2Array = world.terrain.district_attachment.connection_points(campaign.district.session.manifest)
	var previous := Vector2(spawn.x, spawn.z)
	var route: Array[Vector2] = [previous]
	var distance := 100.0
	for point: Vector2 in road:
		var segment := previous.distance_to(point)
		route.append(previous.move_toward(point, distance))
		if segment >= distance: break
		distance -= segment
		previous = point
	if not await walk_inn_leg("inn_outbound", route): return
	route.reverse()
	if not await walk_inn_leg("inn_approach", route): return
	if campaign.world != world or world.district_content != district or not world.player.is_on_floor():
		push_error("The inn fixture did not walk back to the same opening district, grounded")
		return
	# Match the starting camera position for the stationary comparison.
	await place(spawn)
	await settle()
	await sample("inn_walk_return", inn_frames)

func profile_inn_return() -> void:
	var world: Node3D = campaign.world
	var terrain: Node3D = world.terrain
	var spawn := campaign_position()
	var district: Node3D = world.district_content
	var road: Vector2 = terrain.district_attachment.HIGHWAY_CONNECTION
	await place(Vector3(road.x, 0.0, road.y))
	await settle()
	if world.opening_sites_active():
		push_error("The inn fixture did not leave the active opening district")
		return
	await sample("inn_away", inn_frames)
	await place(spawn)
	await settle()
	if campaign.world != world or world.district_content != district or not world.opening_sites_active() \
			or not world.player.is_on_floor():
		push_error("The inn fixture did not return to the same opening district, grounded")
		return
	await sample("inn_return", inn_frames)

func profile_road(label: String, start_x: float, rebase: bool) -> void:
	# Use an old origin so player input can cross either a plain seam or the
	# 1,024 m rebase point under the same camera and streaming logic.
	var active := CampaignSession.new(SEED, "Fighter", CampaignSession.PRIMARY_GEOGRAPHY)
	active.data.origin_chunk = [0, 0]
	active.data.position = [start_x, 0.25, 1.0]
	active.data.last_safe_position = active.data.position.duplicate()
	campaign.session = active
	campaign._resume_journey()
	Engine.max_fps = fps_cap
	await place(Vector3(start_x, 0.0, 1.0))
	await settle()
	campaign.router.emulation = true
	campaign.router.emulated_keys[KEY_D] = true
	await sample(label, road_ticks * 10, Callable(), road_ticks)
	campaign.router.clear()
	campaign.router.emulation = false
	if (campaign.session.data.origin_chunk != [0, 0]) != rebase or not campaign.world.player.is_on_floor():
		push_error("Road fixture did not finish grounded at the expected origin")

func profile_district() -> void:
	for space in ["dungeon", "hush"]:
		var label: String = "fane" if space == "dungeon" else "hush"
		if not wants(label): continue
		var active := CampaignSession.new(SEED, "Fighter", CampaignSession.PRIMARY_GEOGRAPHY)
		var state: Dictionary = active.data.district.state
		state.space = space
		var entry := Vector3(0, 0.15, 5) if space == "dungeon" else Generator.position(active.data.district.manifest, "recipient") + Vector3(-24, 0.25, 4)
		state.position = [entry.x, entry.y, entry.z]
		state.last_safe_position = state.position.duplicate()
		state.last_safe_space = space
		active.data.campaign_space = "district"
		campaign.session = active
		campaign._resume_journey()
		Engine.max_fps = fps_cap
		for frame in 35: await physics_frame
		await settle()
		if not campaign.district.world.spawn_checked or campaign.district.session.data.space != space:
			push_error("District fixture did not load " + space)
			continue
		await sample(label)

func run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("The frame-rate profile requires a graphical Mac session.")
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scenarios="): requested = arg.trim_prefix("--scenarios=").split(",", false)
		if arg.begins_with("--capture-dir="): capture_dir = arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--inn-frames="): inn_frames = maxi(1, arg.trim_prefix("--inn-frames=").to_int())
		if arg.begins_with("--road-ticks="): road_ticks = maxi(90, arg.trim_prefix("--road-ticks=").to_int())
		if arg.begins_with("--fps-cap="): fps_cap = maxi(0, arg.trim_prefix("--fps-cap=").to_int())
		if arg == "--trace-frames": trace_frames = true
		if arg == "--vsync": use_vsync = true
		if arg.begins_with("--start-minute="): start_minute = arg.trim_prefix("--start-minute=").to_int()
	if not capture_dir.is_empty(): DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(capture_dir))
	campaign = ProfileCampaign.new()
	root.add_child(campaign)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if use_vsync else DisplayServer.VSYNC_DISABLED)
	emit({"viewport": str(root.get_visible_rect().size), "gpu": RenderingServer.get_video_adapter_name(),
		"model": OS.get_model_name(), "os": OS.get_version(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"engine": Engine.get_version_info().string, "vsync": DisplayServer.window_get_vsync_mode(),
		"fps_cap": fps_cap, "seed": SEED, "start_minute": start_minute})
	var began := Time.get_ticks_usec()
	campaign._begin(CampaignSession.PRIMARY_GEOGRAPHY, SEED)
	Engine.max_fps = fps_cap
	for frame in 60:
		if campaign.world.spawn_checked: break
		await physics_frame
	if not campaign.world.spawn_checked:
		printerr("Campaign did not find a playable spawn.")
		quit(1)
		return
	if start_minute >= 0:
		var day_ticks := 1440 * 90
		campaign.session.advance(posmod(start_minute * 90 - int(campaign.session.data.tick), day_ticks))
	await RenderingServer.frame_post_draw
	emit({"scenario": "spawn", "ready_ms": (Time.get_ticks_usec() - began) / 1000.0})
	await settle()
	if wants("inn"): await sample("inn", inn_frames)
	if "inn_walk" in requested: await profile_inn_walk()
	if "inn_return" in requested: await profile_inn_return()
	var route: Dictionary = campaign.session.manifest.route
	var river_anchor := Campaign.CampaignRoute.position(route, "footbridge_west") + Vector3(-8, 0, 6)
	await sample_surface("river", river_anchor)
	if wants("atlas") or wants("atlas_pan") or wants("atlas_zoom"):
		if not wants("river"): await place(river_anchor)
		campaign.district._close()
		var opening_atlas := Time.get_ticks_usec()
		campaign._map_menu()
		await RenderingServer.frame_post_draw
		emit({"scenario": "atlas_open", "ready_ms": (Time.get_ticks_usec() - opening_atlas) / 1000.0})
		await settle(100)
		if wants("atlas"): await sample("atlas")
		if wants("atlas_pan"):
			await sample("atlas_pan", SAMPLE_FRAMES, func(frame: int):
				if frame % 2 == 0: campaign.current_map.pan_by(Vector2(-2.5, 0.5)))
		if wants("atlas_zoom"):
			await sample("atlas_zoom", SAMPLE_FRAMES, func(frame: int):
				if frame % 10 == 0:
					var factor := 1.18 if frame % 20 == 0 else 1.0 / 1.18
					campaign.current_map.zoom_by(factor, campaign.current_map.size * 0.47))
		campaign._close()
	var coast := Coast.new(SEED)
	var bridge := coast.bridge_coordinates()
	await sample_surface("coast", Vector3(bridge.x - 27.0, 0.0, coast.road_south_at(bridge.x - 27.0)))
	await sample_surface("fort", campaign.CampaignRoute.position(route, "nessa_fort") + Vector3(1, 0, 22))
	if wants("road_seam"): await profile_road("road_seam", 892.0, false)
	if wants("road_rebase"): await profile_road("road_rebase", 1020.0, true)
	await profile_district()
	quit()
