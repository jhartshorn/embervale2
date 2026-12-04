extends SceneTree

const Campaign = preload("res://src/app/campaign_app.gd")
const Session = preload("res://src/game/campaign_session.gd")
const Coast = preload("res://src/world/campaign_coast.gd")
const Generator = preload("res://src/world/generator.gd")
const Soundscape = preload("res://src/audio/soundscape.gd")
const CameraRouteInput = preload("res://tests/camera_route_input.gd")

class AudioCampaign extends Campaign:
	func _load_settings() -> void: pass
	func _save_settings() -> void: pass

var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(condition: bool, description: String) -> void:
	checks += 1
	if condition: return
	failures.append(description)
	printerr("FAIL · " + description)

func noon(seed: String, rainy: bool) -> int:
	for day in 30:
		if (Generator.draw(seed, "events", "weather", day) % 3 == 0) == rainy:
			return day * Session.DAY_TICKS + 720 * 90
	return Session.START_TICK

func begin_at(app: AudioCampaign, seed: String, geography: String, point: Vector3) -> void:
	app.session = Session.new(seed, "Fighter", geography)
	app.session.data.campaign_space = "overland"
	app.session.data.origin_chunk = [0, 0]
	app.session.data.tick = noon(seed, false)
	app.session.data.position = [point.x, point.y, point.z]
	app.session.data.last_safe_position = app.session.data.position.duplicate()
	app._resume_journey()
	for i in 14: await physics_frame

func layer(audio: Node, index: int) -> AudioStreamPlayer:
	return audio.ambient_players[index] as AudioStreamPlayer

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func run() -> void:
	const SEED = "00000000"
	var app := AudioCampaign.new()
	root.add_child(app)
	var coast := Coast.new(SEED)
	var bridge := coast.bridge_coordinates()
	await begin_at(app, SEED, Session.PRIMARY_GEOGRAPHY, Vector3(bridge.x - 5.0, Coast.CoastalPlan.ROAD_HEIGHT + 0.15, bridge.y))
	var world: Node3D = app.world
	var audio: Node = app.audio
	var river := layer(audio, Soundscape.AmbientLayer.RIVER)
	var ocean := layer(audio, Soundscape.AmbientLayer.OCEAN)
	var forest := layer(audio, Soundscape.AmbientLayer.FOREST)
	var wind := layer(audio, Soundscape.AmbientLayer.WIND)
	var rain := layer(audio, Soundscape.AmbientLayer.RAIN)
	check(world.spawn_checked and river.playing and not ocean.playing and not forest.playing and not wind.playing,
		"the seeded coastal bridge hears river with no shore or land layer")
	var deck_steps: Array[AudioStream] = []
	var track_steps := func(node: Node):
		if node is AudioStreamPlayer and (node.stream in Soundscape.HARD_STEPS or node.stream in Soundscape.GROUND_STEPS):
			deck_steps.append(node.stream)
	audio.child_entered_tree.connect(track_steps)
	CameraRouteInput.use_for(world.player)
	key(KEY_D, true)
	for i in 38: await physics_frame
	key(KEY_D, false)
	audio.child_entered_tree.disconnect(track_steps)
	check(not deck_steps.is_empty() and deck_steps.all(func(stream): return stream in Soundscape.HARD_STEPS),
		"walking on the actual collidable coastal deck makes hard steps")

	var terrain: Node3D = world.terrain
	var attachment: RefCounted = terrain.district_attachment
	var land := Vector3(bridge.x, 0, bridge.y)
	var before: Vector4 = audio._sample_overland(land, false)
	terrain.origin_chunk_x += 1
	terrain.origin_chunk_z += 1
	var shift := Vector3(terrain.CHUNK_SIZE, 0, terrain.CHUNK_SIZE)
	check(before.is_equal_approx(audio._sample_overland(land - shift, false)),
		"floating origin does not change the mix at the same global coordinates")
	terrain.origin_chunk_x -= 1
	terrain.origin_chunk_z -= 1
	var channel_z: float = attachment.offset.y
	var channel := Vector3(attachment.valley.channel_center(channel_z), 0.0, channel_z)
	var spring: Vector2 = attachment.valley.spring_center
	var lake: Vector2 = attachment.valley.lake_center
	check(audio._sample_overland(channel, false).x > 0.9
		and audio._sample_overland(Vector3(spring.x, 0.0, spring.y), false).x > 0.9
		and audio._sample_overland(Vector3(lake.x, 0.0, lake.y), false).x > 0.9,
		"the generated opening river, spring and lake all contribute water")

	world.set_physics_process(false)
	world.player.set_physics_process(false)
	terrain.set_process(false)
	var shore_z: float = coast.plan.shore_z(-75.0)
	world.player.position = Vector3(coast.CENTER.x - 75.0, 0, coast.CENTER.y + shore_z - 7.0)
	await create_timer(1.9).timeout
	check(ocean.playing and ocean.stream.loop and not river.playing and not forest.playing and not wind.playing,
		"the actual shore crossfades to one looping surf layer")

	var meadow := Vector3.INF
	var woodland := Vector3.INF
	for x in range(-440, -80, 20):
		var point := Vector3(x, 0.0, -260.0)
		var mix: Vector4 = audio._sample_overland(point, false)
		if mix.w > 0.98: meadow = point
		if mix.z > 0.98: woodland = point
	check(meadow != Vector3.INF and woodland != Vector3.INF, "seed supplies both open and wooded terrain")
	if meadow != Vector3.INF and woodland != Vector3.INF:
		world.player.position = meadow
		await create_timer(1.9).timeout
		check(wind.playing and wind.stream.loop and not ocean.playing and not forest.playing,
			"open land hears light wind without surf or birds")
		world.player.position = woodland
		await create_timer(0.85).timeout
		check(forest.playing and forest.stream.loop and forest.volume_db > wind.volume_db,
			"daytime woodland brings in birds above the wind")
		app.session.data.tick = noon(SEED, true)
		await create_timer(1.9).timeout
		check(rain.playing and not forest.playing, "rain replaces birds while it is wet")
		app._map_menu()
		check(audio.bed.stream_paused and rain.stream_paused, "the world map pauses active ambience")
		app._close()
		check(not rain.stream_paused, "closing the map resumes environmental audio")
		app.settings.volume = 0.0
		await process_frame
		await process_frame
		check(AudioServer.is_bus_mute(AudioServer.get_bus_index(audio.bus)) and rain.stream_paused,
			"zero volume mutes and pauses the streamed layers")

	app.settings.volume = 0.5
	await begin_at(app, SEED, Session.PRIMARY_GEOGRAPHY, Vector3(1024.0, 0.12, -32.0))
	app.session.data.tick = noon(SEED, true)
	await create_timer(0.85).timeout
	var hearth := layer(app.audio, Soundscape.AmbientLayer.HEARTH)
	check(app.world.is_indoors() and hearth.playing and not layer(app.audio, Soundscape.AmbientLayer.RAIN).playing,
		"a generated inn plays the sheltered hearth during rain")

	app.queue_free()
	await create_timer(0.2, true).timeout
	print("OVERLAND_AUDIO_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
