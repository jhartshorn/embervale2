extends SceneTree

const Campaign = preload("res://scenes/campaign.tscn")
const Session = preload("res://src/game/campaign_session.gd")
const Store = preload("res://src/save/campaign_store.gd")
const MapExploration = preload("res://src/game/map_exploration.gd")
const CircleInterior = preload("res://src/world/split_crown_interior.gd")
const MineInterior = preload("res://src/world/abandoned_mine_interior.gd")
const Trial = preload("res://src/game/split_crown_trial.gd")
const Vent = preload("res://src/world/mine_steam_vent.gd")

class Dungeon extends Node3D:
	var session := Session.new("00000000", "Fighter", Session.PRIMARY_GEOGRAPHY)
	var player := Node3D.new()
	var trial_guardian := Node3D.new()
	var guards := {"pump_a": Node3D.new(), "pump_b": Node3D.new()}
	var layout: Dictionary
	var spawn_checked := false

	func _ready() -> void:
		add_child(player)
		add_child(trial_guardian)
		for guard in guards.values(): add_child(guard)

var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, description: String) -> void:
	if condition: return
	failures += 1
	printerr("FAIL · " + description)


func frames(count: int) -> void:
	for frame in count: await process_frame


func wait_for_preview(atlas: Control) -> void:
	await frames(2)
	for frame in 180:
		if not atlas._preview_pending: return
		await physics_frame
	check(false, "the latest atlas preview finishes preparing its visible tiles")


func wheel(button: MouseButton, point: Vector2) -> void:
	var pointer := InputEventMouseMotion.new()
	pointer.position = point
	pointer.global_position = point
	root.push_input(pointer, true)
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = point
	event.global_position = point
	event.pressed = true
	root.push_input(event, true)


func trigger(axis: JoyAxis, strength: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 0
	event.axis = axis
	event.axis_value = strength
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func capture(name: String) -> Image:
	if DisplayServer.get_name() == "headless" or "--atlas-capture" not in OS.get_cmdline_user_args(): return null
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png("res://build/atlas-%s.png" % name)
	return image


func is_black_at(image: Image, atlas: Control, position: Vector3) -> bool:
	var point := Vector2i(atlas.get_global_transform_with_canvas() * atlas.world_to_map(position))
	for y in range(point.y - 1, point.y + 2):
		for x in range(point.x - 1, point.x + 2):
			var colour := image.get_pixel(x, y)
			if maxf(colour.r, maxf(colour.g, colour.b)) > 1.0 / 255.0: return false
	return true


func check_dungeon_guides() -> void:
	var app := Campaign.instantiate()
	var dungeon := Dungeon.new()
	root.add_child(dungeon)
	app.session = dungeon.session
	app.world = dungeon
	var state := dungeon.session.data
	state.road_story = {"wayfarers_rest": "report"}
	state.active_stone_circle = "circle/0/0"
	state.active_abandoned_mine = "mine/1/0"
	for interior in [CircleInterior, MineInterior]:
		var mine: bool = interior == MineInterior
		state.campaign_space = "abandoned_mine" if mine else "split_crown"
		var layouts := {}
		for index in 384:
			var seed := "%08X" % ((index * 2654435761) & 0xffffffff)
			var plan: Dictionary = interior.layout(seed)
			var label := "%s · %d" % [plan.recipe_id, signf(plan.gate_directions.return.x)]
			if layouts.has(label): continue
			layouts[label] = true
			dungeon.layout = plan
			dungeon.player.position = interior.ENTRY_POSE
			state.kills = {}
			var saved := {"shortcut_open": false}
			if mine:
				state.abandoned_mines = {"mine/1/0": saved}
				for room in dungeon.guards:
					saved[room] = false
					dungeon.guards[room].position = plan.rooms[room].center
				check(app.main_quest_marker().position == plan.rooms.junction.center, label + " leads to the junction")
				for room in dungeon.guards:
					dungeon.player.position = plan.rooms[room].center
					var mark: Dictionary = app.main_quest_marker()
					check(mark.destination == dungeon.player.position and not mark.has("input"),
						label + " follows either live guard")
				saved.pump_b = true
				check(app.main_quest_marker().destination == plan.rooms.pump_a.center, label + " tracks the remaining guard")
				saved.pump_a = true
				dungeon.player.position = plan.rooms.junction.center
				var grate: Vector3 = plan.rooms.flooded.center + Vector3.BACK * 0.42
				for step in 180:
					var marker: Dictionary = app.main_quest_marker()
					if not marker.has("via"): break
					dungeon.player.position = dungeon.player.position.move_toward(marker.position, 0.65)
					var delta := (dungeon.player.position - grate).abs()
					check(delta.x > Vent.HALF_ZONE.x or delta.z > Vent.HALF_ZONE.y, label + " stays off the steam grate")
				check(not app.main_quest_marker().has("via"), label + " reaches the terminal")
			else:
				state.stone_circles = {"circle/0/0": saved}
				saved.trial = Trial.new_record()
				dungeon.trial_guardian.position = plan.rooms.finale.center + Vector3.RIGHT
				var mark: Dictionary = app.main_quest_marker()
				check(mark.position == plan.rooms.practice.center and mark.destination == dungeon.trial_guardian.position,
					label + " follows the outward route to the guardian after the epilogue")
				dungeon.player.position = plan.rooms.ossuary.center
				check(app.main_quest_marker().has("via"), label + " routes back from the ossuary")
				dungeon.player.position = plan.rooms.return.center
				check(app.main_quest_marker().position != Vector3.ZERO, label + " avoids the barred return gate")
				state.kills[Trial.guardian_id(state.active_stone_circle)] = true
			dungeon.player.position = plan.targets.complete.approach
			var claim: Dictionary = app.main_quest_marker()
			check(claim.id == state.campaign_space + "/complete" and claim.input == "interact",
				label + " offers the reward after combat")
			saved.shortcut_open = true
			dungeon.player.position = plan.return_path[0]
			var exit: Dictionary = app.main_quest_marker()
			check(exit.position == plan.return_path[1] and exit.id == state.campaign_space + "/ascend",
				label + " switches to the open return passage")
		check(layouts.size() == 2 * interior.LAYOUT_COUNT, "the guide covers every mirrored layout")
	app.free()
	dungeon.free()


func run() -> void:
	check_dungeon_guides()
	var app := Campaign.instantiate()
	root.add_child(app)
	app.settings.volume = 0.0
	var directory := OS.get_cache_dir().path_join("embervale-world-atlas-" + str(OS.get_process_id()))
	app.store = Store.new(directory)
	app._begin(Session.PRIMARY_GEOGRAPHY, "A186FA43")
	await frames(20)
	var player_point: Vector3 = app.world.player.position
	var starting_origin := MapExploration.origin(app.world)
	var start := Vector2(player_point.x, player_point.z) + starting_origin
	var minimap_fog := player_point + Vector3.LEFT * 39.0
	check(MapExploration.is_revealed(app.world, player_point) and not MapExploration.is_revealed(app.world, minimap_fog),
		"a fresh journey discovers the starting ground and leaves distant terrain unexplored")
	check(app.minimap.is_visible_in_tree() and app.minimap.world_to_map(player_point).is_equal_approx(app.minimap.size / 2.0),
		"the campaign minimap tracks the player's live position from the seeded inn")
	check(app.minimap._viewport.world_3d == app.world.get_world_3d(), "the minimap camera sees resident gameplay scenery")
	check(app.hud.text.begins_with("Wayfarer’s Rest · "),
		"the edge HUD names the starting settlement")
	var inn_sign := app.world.district_content.find_child("InnSign", true, false) as Node3D
	check(is_instance_valid(inn_sign) and inn_sign.get_child(-1) is MeshInstance3D
		and app.world.find_children("*", "Label3D", true, false).is_empty(),
		"the starting yard has a physical inn sign and no floating names")
	check(app.minimap._camera.cull_mask & app.minimap.InteractionCue.SCENE_LAYER == 0,
		"scene-only focus cues and timed warnings stay off the minimap")
	check(is_instance_valid(inn_sign) and app.minimap.landmarks.any(func(marker: Dictionary) -> bool:
		return marker.get("kind") == "inn" and app.minimap.world_to_map(marker.position).is_equal_approx(
			app.minimap.world_to_map(inn_sign.get_parent().global_position))),
		"the minimap marks the discovered inn at the building")
	check(app.minimap.inspection == null, "the minimap leaves all names to the HUD")
	check(app.quest_guide.shows_prompt("dawn_alarm", app.router.hint("interact") + "  Sound the alarm")
		and not app.interaction_hint.get_parent().visible, "the alarm action appears only once when focused")
	var image := await capture("campaign-minimap")
	if image != null:
		check(is_black_at(image, app.minimap, minimap_fog), "the rendered minimap blacks out undiscovered terrain")
		check(not is_black_at(image, app.minimap, player_point + Vector3(-12, 0, 8)),
			"the rendered minimap shows the terrain around the player")

	var opening: RefCounted = app.district.session
	var alarm: Area3D = app.world.district_content.dawn_alarm_target
	var player: CharacterBody3D = app.world.player
	player.global_position = alarm.global_position + Vector3(0.0, -0.95, 3.0)
	player.reset_physics_interpolation()
	await frames(20)
	player_point = player.position
	check(app.main_quest_marker().get("id") == "dawn_alarm", "the new journey points to the inn alarm")
	var gameplay_inns := get_nodes_in_group("campaign_inn")
	app.settings.text_scale = 1.4
	app._map_menu()
	var atlas = app.current_map
	await wait_for_preview(atlas)
	check(is_equal_approx(atlas.text_scale, 1.4), "the full atlas uses enlarged text from Settings")
	var gameplay_chunks: Array = app.world.terrain.chunks.keys()
	check(atlas._viewport.find_world_3d() != app.world.get_world_3d() and not atlas._preview.chunks.is_empty(),
		"the full map loads the seeded scenery in an independent world")
	check(get_nodes_in_group("campaign_inn") == gameplay_inns, "map copies stay out of gameplay scenery queries")
	check(atlas.world_to_map(player_point).is_equal_approx(atlas.size / 2.0), "the full map initially centres on the player")
	var terrain: Node3D = app.world.terrain
	var key := Vector2i(floori(player_point.x / 128.0), floori(player_point.z / 128.0))
	var live: Node3D = terrain.chunks.get(key)
	var preview: Node3D = atlas._preview.chunks.get(key)
	check(is_instance_valid(live) and is_instance_valid(preview) and live.has_node("Terrain") and preview.has_node("Terrain")
		and live.get_node("Terrain").mesh.surface_get_arrays(0) == preview.get_node("Terrain").mesh.surface_get_arrays(0),
		"the atlas renders the same seeded terrain as the ground beneath the inn")
	var target_world := alarm.global_position
	var tracked: Array = atlas.landmarks.filter(func(marker: Dictionary) -> bool:
		return marker.get("tracked", false) and marker.get("id") == "dawn_alarm" \
			and atlas.world_to_map(marker.position).distance_to(atlas.world_to_map(target_world)) < 2.0)
	check(not tracked.is_empty(), "the inn alarm appears at its generated quest position on the full map")
	image = await capture("campaign-full")
	if image != null:
		check(is_black_at(image, atlas, player_point + Vector3.LEFT * 70.0), "the rendered world map blacks out undiscovered terrain")
		check(not is_black_at(image, atlas, player_point + Vector3(-15, 0, 8)),
			"the rendered world map shows the same discovered ground as the minimap")
	var caption: Label = atlas.inspection
	check(caption.text == caption.HINT and caption.get_global_rect().position.y >= atlas.get_global_rect().end.y,
		"the map starts with a single inspection hint beneath the terrain")
	var pointer := InputEventMouseMotion.new()
	var alarm_icon: Vector2 = atlas._marker_position(atlas.world_to_map(target_world),
		[atlas.world_to_map(player_point)] as Array[Vector2], atlas._map_rect().grow(-11))
	check(alarm_icon.distance_to(atlas.world_to_map(player_point)) >= 22.0, "the alarm clears the player arrow")
	pointer.position = atlas.get_global_transform_with_canvas() * alarm_icon
	pointer.global_position = pointer.position
	root.push_input(pointer, true)
	await frames(3)
	check(caption.text == tracked[0].name, "hover identifies the tracked alarm outside the map")
	await capture("campaign-hover")
	var normal_min: float = atlas.min_span
	atlas.min_span = atlas.span
	app._map_action("zoom_in")
	await frames(3)
	check(caption.text == caption.HINT, "a zoom key at the limit still clears mouse focus")
	atlas.min_span = normal_min
	pointer.position += Vector2.RIGHT
	pointer.global_position = pointer.position
	root.push_input(pointer, true)
	await frames(3)
	check(caption.text == tracked[0].name, "pointing brings the inspected name back")
	pointer.position = atlas.get_global_transform_with_canvas() * Vector2(45, 60)
	pointer.global_position = pointer.position
	root.push_input(pointer, true)
	await frames(3)
	check(caption.text == caption.HINT, "empty ground clears the inspection caption")
	var original_centre: Vector2 = atlas.centre
	app._map_action("ui_up")
	await frames(3)
	check(caption.text == tracked[0].name, "a single D-pad step reaches the alarm above the starting player")
	app._map_action("ui_accept")
	await frames(3)
	var inn_position := inn_sign.get_parent_node_3d().global_position
	atlas.pan_by(atlas.size / 2.0 - atlas.world_to_map(inn_position))
	await frames(4)
	check(caption.text.replace("’", "'") == "Wayfarer's Rest", "centring a known building identifies the inn without a mouse")
	await capture("campaign-pan")
	atlas.centre_player()
	await frames(4)
	check(atlas.centre.is_equal_approx(original_centre), "recentring after inspection returns to the player")
	var discovery_before_pan := MapExploration.cells(app.world).duplicate()
	var redraws := [0]
	atlas.draw.connect(func(): redraws[0] += 1)
	var original_landmarks: Array[Dictionary] = atlas.landmarks
	atlas.landmarks = original_landmarks.duplicate(true)
	await frames(4)
	check(redraws[0] == 0, "an unchanged atlas keeps its existing annotation draw commands")
	var heading := player.rotation.y
	player.rotation.y = heading + 0.4
	await frames(4)
	check(redraws[0] > 0, "a heading change redraws the player pointer without panning the atlas")
	player.rotation.y = heading
	await frames(4)
	redraws[0] = 0
	var moved_landmarks: Array[Dictionary] = original_landmarks.duplicate(true)
	for marker in moved_landmarks:
		if marker.get("tracked", false): marker.position += Vector3.RIGHT
	atlas.landmarks = moved_landmarks
	await frames(4)
	check(redraws[0] > 0, "a moving tracked landmark redraws without changing the map or player pose")
	atlas.landmarks = original_landmarks

	var anchor: Vector2 = atlas.size * Vector2(0.68, 0.65)
	var anchor_world: Vector2 = atlas.centre + (anchor - atlas.size / 2.0) * atlas.span / atlas._map_rect().size.y
	var zoom_position := Vector3(anchor_world.x, 0.0, anchor_world.y)
	var original_span: float = atlas.span
	wheel(MOUSE_BUTTON_WHEEL_UP, atlas.get_global_transform_with_canvas() * anchor)
	await frames(1)
	check(atlas.span < original_span and atlas.world_to_map(zoom_position).is_equal_approx(anchor),
		"wheel up zooms in while keeping the terrain under the cursor fixed")
	wheel(MOUSE_BUTTON_WHEEL_DOWN, atlas.get_global_transform_with_canvas() * anchor)
	await frames(1)
	check(is_equal_approx(atlas.span, original_span), "wheel down zooms out")

	# Select the simulated controller while its trigger is below the neutral threshold.
	trigger(JOY_AXIS_TRIGGER_RIGHT, 0.3)
	await frames(2)
	trigger(JOY_AXIS_TRIGGER_RIGHT, 0.9)
	await frames(2)
	check(atlas.span < original_span, "the right gamepad trigger zooms in")
	trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	trigger(JOY_AXIS_TRIGGER_LEFT, 0.9)
	await frames(2)
	check(is_equal_approx(atlas.span, original_span), "the left gamepad trigger zooms out")
	trigger(JOY_AXIS_TRIGGER_LEFT, 0.0)

	atlas.pan_by(Vector2(-1200.0, 0.0))
	await wait_for_preview(atlas)
	var remote := Vector2i(floori(atlas.centre.x / 128.0), floori(atlas.centre.y / 128.0))
	check(atlas._preview.chunks.has(remote) and remote not in gameplay_chunks, "panning can reach terrain outside the active gameplay window")
	check(app.world.terrain.chunks.keys() == gameplay_chunks, "panning leaves gameplay chunk residency intact")
	var chunk: Node3D = atlas._preview.chunks.get(remote)
	check(is_instance_valid(chunk) and chunk.has_node("Terrain") and not chunk.find_children("*", "MultiMeshInstance3D", true, false).is_empty(),
		"distant map chunks contain generated terrain and scenery")
	check(MapExploration.cells(app.world) == discovery_before_pan, "opening, zooming and panning the world map cannot discover terrain")
	check(caption.text == caption.HINT, "inspection never names an undiscovered site in the fog")
	image = await capture("campaign-unexplored")
	if image != null:
		check(is_black_at(image, atlas, Vector3(atlas.centre.x, 0.0, atlas.centre.y)),
			"the rendered map stays black when panned into undiscovered chunks")

	# Start a tile, then move to an unrelated view before that tile may install.
	atlas.pan_by(Vector2(-1800, 500))
	atlas._process(0.0)
	var pending: RefCounted = atlas._preview._preview_job
	check(pending != null, "panning outside the prepared area queues one background tile")
	if pending != null:
		atlas.pan_by(Vector2(3600, -1000))
		atlas.zoom_by(1.3, atlas.size * 0.55)
		var main_before: Dictionary = app.main_quest_marker()
		await wait_for_preview(atlas)
		check(not atlas._preview.chunks.has(pending.key) and not atlas._preview.wanted.has(pending.key)
			and atlas._preview.chunks.size() == atlas._preview.wanted.size(),
			"a late result cannot repopulate terrain discarded by a rapid pan and zoom")
		check(not main_before.is_empty() and atlas.world_to_map(main_before.position).is_finite()
			and app.main_quest_marker() == main_before
			and MapExploration.cells(app.world) == discovery_before_pan,
			"replacing preview tiles preserves fog and the gameplay objective")

	app._close()
	await frames(4)
	var attack_serial: int = app.session.data.attack_serial
	trigger(JOY_AXIS_TRIGGER_RIGHT, 0.9)
	await frames(4)
	check(app.session.data.attack_serial == attack_serial, "the right trigger does not attack after closing the atlas")
	trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	var far: Vector3 = player.position + Vector3.LEFT * (app.world.OPENING_RELEASE_DISTANCE + 256.0)
	far.y = terrain.height_at(far.x, far.z) + 0.15
	player.position = far
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	terrain.update_chunks(far)
	for frame in 8: await physics_frame
	await process_frame
	check(app.world.district_content == null, "opening props can unload from the campaign scene")
	check(not app.hud.text.begins_with("Wayfarer’s Rest · "), "the local heading clears on the road away from the settlement")
	var target := Session.DistrictSession.dawn_opening_position(opening.manifest, "dawn_alarm")
	var absolute: Vector3 = terrain.district_attachment.world_position(target)
	var markers: Array = app._map_landmarks([], "")
	var has_main_quest := markers.any(func(marker: Dictionary) -> bool:
		if marker.get("kind") != "main_quest": return false
		var destination: Vector3 = marker.destination + app._map_origin()
		return Vector2(destination.x, destination.z).is_equal_approx(Vector2(absolute.x, absolute.z)))
	check(has_main_quest,
		"the main quest keeps its generated destination when a route marker guides players back to the unloaded district")
	var rebased_origin := MapExploration.origin(app.world)
	var original_ground := start - rebased_origin
	var original_point := Vector3(original_ground.x, 0.0, original_ground.y)
	var new_ground: Vector3 = player.position
	check(rebased_origin != starting_origin and MapExploration.is_revealed(app.world, original_point)
		and MapExploration.is_revealed(app.world, new_ground), "discovery keeps its world coordinates when the origin rebases")
	check(not MapExploration.is_revealed(app.world, original_point.lerp(new_ground, 0.5)),
		"distant travel does not uncover the intervening terrain")
	var fog_history: Dictionary = app.session.data[MapExploration.FIELD].surface.duplicate()
	for z in range(-50, 50):
		for x in range(4100, 4200):
			fog_history["%d,%d" % [x, z]] = true
	app.session.data[MapExploration.FIELD].surface = fog_history
	var explored_before_save := MapExploration.cells(app.world).duplicate()
	for revisit in 3:
		app._map_menu()
		await frames(2)
		var preview_atlas: Control = app.current_map
		preview_atlas.pan_by(Vector2(-1200, 500))
		preview_atlas.zoom_by(1.3, preview_atlas.size * 0.6)
		preview_atlas._process(0.0)
		check(preview_atlas._preview._preview_job != null, "the reopened atlas has terrain work when interrupted")
		app._close()
		await frames(2)
		check(not is_instance_valid(preview_atlas) and app.current_map == null,
			"an interrupted map pan and zoom retires the preview before the next atlas opens")
	check(explored_before_save.size() >= 10000 and MapExploration.cells(app.world) == explored_before_save,
		"quick map reopens with a long rebased history leave fog discovery intact")
	check(app.store.save_session(app.session, app.slot), "the explored journey saves")
	app.load_journey(app.slot)
	for frame in 8: await physics_frame
	var restored := MapExploration.cells(app.world)
	check(app.world.spawn_checked and not explored_before_save.is_empty() and explored_before_save.keys().all(func(cell: Vector2i) -> bool:
		return restored.has(cell)), "reloading a checkpoint preserves all previously discovered terrain")

	var slots: Array[String] = app.store.slots()
	app.queue_free()
	await process_frame
	for slot in slots:
		var folder := directory.path_join(slot)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(directory)
	print("World atlas · %d failures" % failures)
	quit(0 if failures == 0 else 1)
