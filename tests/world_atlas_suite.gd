extends SceneTree

const Campaign = preload("res://scenes/campaign.tscn")
const Session = preload("res://src/game/campaign_session.gd")
const Store = preload("res://src/save/campaign_store.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, description: String) -> void:
	if condition: return
	failures += 1
	printerr("FAIL · " + description)


func frames(count: int) -> void:
	for frame in count: await process_frame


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


func capture(name: String) -> void:
	if "--atlas-capture" not in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/atlas-%s.png" % name)


func run() -> void:
	var app := Campaign.instantiate()
	root.add_child(app)
	var directory := OS.get_cache_dir().path_join("embervale-world-atlas-" + str(OS.get_process_id()))
	app.store = Store.new(directory)
	app._begin(Session.PRIMARY_GEOGRAPHY, "A186FA43")
	await frames(20)
	var player_point: Vector3 = app.world.player.position
	check(app.minimap.is_visible_in_tree() and app.minimap.world_to_map(player_point).is_equal_approx(app.minimap.size / 2.0),
		"the campaign minimap tracks the player's live position from the seeded inn")
	check(app.minimap._viewport.world_3d == app.world.get_world_3d(), "the minimap camera sees resident gameplay scenery")
	check(app.hud.text.begins_with("Wayfarer’s Rest · ") and app.minimap.area_name == "Wayfarer’s Rest",
		"the edge HUD names the starting settlement and the minimap can avoid repeating it")
	var inn_sign := app.world.district_content.find_child("InnSign", true, false) as Node3D
	check(is_instance_valid(inn_sign) and inn_sign.get_child(-1) is Label3D
		and inn_sign.get_child(-1).billboard == BaseMaterial3D.BILLBOARD_DISABLED,
		"the inn name is mounted on the building")
	check(is_instance_valid(inn_sign) and app.minimap.landmarks.any(func(marker: Dictionary) -> bool:
		return marker.get("kind") == "inn" and app.minimap.world_to_map(marker.position).is_equal_approx(
			app.minimap.world_to_map(inn_sign.get_parent().global_position))),
		"the minimap marks the discovered inn at the building")
	await capture("campaign-minimap")

	var opening: RefCounted = app.district.session
	var carter: Node3D = app.world.district_content.npcs[opening.lead_target()].node
	var player: CharacterBody3D = app.world.player
	player.global_position = carter.global_position + Vector3(0.0, 0.15, 5.0)
	player.reset_physics_interpolation()
	await frames(20)
	player_point = player.position
	check(opening.marker_target() == opening.lead_target(), "the receipt target becomes trackable when the player approaches")
	var gameplay_inns := get_nodes_in_group("campaign_inn")
	app._map_menu()
	await frames(30)
	var atlas = app.current_map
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
	var target_world := carter.global_position
	var tracked: Array = atlas.landmarks.filter(func(marker: Dictionary) -> bool:
		return marker.get("tracked", false) and atlas.world_to_map(marker.position).distance_to(atlas.world_to_map(target_world)) < 2.0)
	check(not tracked.is_empty(), "the first receipt objective appears at the generated quest position on the full map")
	await capture("campaign-full")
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

	trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0)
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
	await frames(24)
	var remote := Vector2i(floori(atlas.centre.x / 128.0), floori(atlas.centre.y / 128.0))
	check(atlas._preview.chunks.has(remote) and remote not in gameplay_chunks, "panning reveals terrain outside the active gameplay window")
	check(app.world.terrain.chunks.keys() == gameplay_chunks, "panning leaves gameplay chunk residency intact")
	var chunk: Node3D = atlas._preview.chunks.get(remote)
	check(is_instance_valid(chunk) and chunk.has_node("Terrain") and not chunk.find_children("*", "MultiMeshInstance3D", true, false).is_empty(),
		"distant map chunks contain generated terrain and scenery")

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
	await frames(8)
	check(app.world.district_content == null, "opening props can unload from the campaign scene")
	check(app.minimap.area_name != "Wayfarer’s Rest", "the local heading clears on the road away from the settlement")
	var target := Session.Generator.position(opening.manifest, opening.lead_target())
	var absolute: Vector3 = terrain.district_attachment.world_position(target)
	var markers: Array = app._map_landmarks([], "")
	var has_main_quest := markers.any(func(marker: Dictionary) -> bool:
		if marker.get("kind") != "main_quest": return false
		var destination: Vector3 = marker.destination + app._map_origin()
		return Vector2(destination.x, destination.z).is_equal_approx(Vector2(absolute.x, absolute.z)))
	check(has_main_quest,
		"the main quest keeps its generated destination when a route marker guides players back to the unloaded district")

	for slot in app.store.slots():
		var folder := directory.path_join(slot)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(directory)
	print("World atlas · %d failures" % failures)
	quit(0 if failures == 0 else 1)
