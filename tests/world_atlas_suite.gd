extends SceneTree

const Campaign = preload("res://scenes/campaign.tscn")
const Session = preload("res://src/game/campaign_session.gd")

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
	app.session = Session.new("00000000", "Fighter", Session.PRIMARY_GEOGRAPHY)
	app.session.data.campaign_space = "overland"
	app.session.data.position = [530.0, 0.1, 8.0]
	app._start_world()
	await frames(20)
	var player_point := Vector3(530.0, 0.0, 8.0)
	check(app.minimap.is_visible_in_tree() and app.minimap.world_to_map(player_point).is_equal_approx(app.minimap.size / 2.0),
		"the wider campaign minimap is visible and tracks the player's live position")
	check(app.minimap._viewport.world_3d == app.world.get_world_3d(), "the minimap camera sees resident gameplay scenery")
	await capture("overland-minimap")

	var gameplay_inns := get_nodes_in_group("campaign_inn")
	app._map_menu()
	await frames(30)
	var atlas = app.current_map
	var gameplay_chunks: Array = app.world.terrain.chunks.keys()
	check(atlas._viewport.find_world_3d() != app.world.get_world_3d() and not atlas._preview.chunks.is_empty(),
		"the full map loads the seeded scenery in an independent world")
	check(get_nodes_in_group("campaign_inn") == gameplay_inns, "map copies stay out of gameplay scenery queries")
	check(atlas.world_to_map(player_point).is_equal_approx(atlas.size / 2.0), "the full map initially centres on the player")
	await capture("overland-full")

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

	print("World atlas · %d failures" % failures)
	quit(0 if failures == 0 else 1)
