extends SceneTree

const App = preload("res://src/app/main.gd")
const Generator = preload("res://src/world/generator.gd")
var app: Node

class MeasuredSoundscape extends "res://src/audio/soundscape.gd":
	var process_ms = 0.0
	func _process(delta: float) -> void:
		var start = Time.get_ticks_usec()
		super._process(delta)
		process_ms = (Time.get_ticks_usec() - start) / 1000.0

func _initialize() -> void: call_deferred("run")

func percentile(sorted: Array[float], p: float) -> float:
	return snappedf(sorted[ceili(p * sorted.size()) - 1], 0.001)

func sample(name: String, camera_anchor: Vector3, volume: float, capture: bool = false) -> void:
	app.settings.volume = volume
	app.world.player.position = camera_anchor
	app.world.player.velocity = Vector3.ZERO
	for index in 25: await RenderingServer.frame_post_draw
	var frame_ms: Array[float] = []
	var audio_ms: Array[float] = []
	var draws: Array[float] = []
	var triangles: Array[float] = []
	var previous = Time.get_ticks_usec()
	for index in 120:
		await RenderingServer.frame_post_draw
		var now = Time.get_ticks_usec()
		frame_ms.append((now - previous) / 1000.0)
		previous = now
		audio_ms.append(app.audio.process_ms)
		draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		triangles.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	frame_ms.sort()
	audio_ms.sort()
	draws.sort()
	triangles.sort()
	var lights = app.world.find_children("*", "Light3D", true, false)
	var enabled = lights.filter(func(light): return light.is_visible_in_tree())
	var shadows = enabled.filter(func(light): return light.shadow_enabled)
	print("DEMO_PROFILE ", JSON.stringify({
		"scene": name, "volume": volume, "frames": frame_ms.size(),
		"frame_ms_p50": percentile(frame_ms, 0.5), "frame_ms_p95": percentile(frame_ms, 0.95), "frame_ms_max": frame_ms[-1],
		"audio_process_ms_p50": percentile(audio_ms, 0.5), "audio_process_ms_p95": percentile(audio_ms, 0.95),
		"draw_calls_p50": percentile(draws, 0.5), "primitives_p50": percentile(triangles, 0.5),
		"visible_light_nodes": enabled.size(), "shadow_light_nodes": shadows.size(),
		"godot_peak_static_mib": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0, 0.1)
	}))
	if capture:
		root.get_texture().get_image().save_png("build/demo-profile-" + name + ".png")

func run() -> void:
	var world_start = Time.get_ticks_usec()
	app = App.new()
	root.add_child(app)
	app.slot = ""
	print("DEMO_PROFILE_TITLE_SETUP ", (Time.get_ticks_usec() - world_start) / 1000.0)
	var old_sound = app.audio
	app.remove_child(old_sound)
	old_sound.queue_free()
	app.audio = MeasuredSoundscape.new()
	app.audio.app = app
	app.add_child(app.audio)
	var began = Time.get_ticks_usec()
	app._close()
	await physics_frame
	while not app.world.spawn_checked: await process_frame
	print("DEMO_PROFILE_SPAWN ", (Time.get_ticks_usec() - began) / 1000.0)
	var inn = Generator.position(app.session.manifest, "inn")
	var crossing = Generator.position(app.session.manifest, "bridge")
	var foot = Generator.position(app.session.manifest, "footbridge")
	await sample("inn", inn + Vector3(-4, 0.5, 4), 0.5, true)
	await sample("bridge", crossing + Vector3(-25, 0.5, 3), 0.5, true)
	await sample("footbridge", foot + Vector3(-25, 0.5, 3), 0.5, true)
	var start = Time.get_ticks_usec()
	app._portal("dungeon", Vector3(0, 0.4, 3))
	app.autosave_pending = false
	while not app.world.spawn_checked: await process_frame
	print("DEMO_PROFILE_FANE_TRANSITION ", (Time.get_ticks_usec() - start) / 1000.0)
	await sample("fane", Vector3(0, 0.4, 3), 0.5, true)
	await sample("fane-muted", Vector3(0, 0.4, 3), 0.0)
	app._new_world("00000001", "Mage")
	while not app.world.spawn_checked: await process_frame
	for day in 30:
		if Generator.draw(app.session.manifest.seed, "events", "weather", day) % 3 == 0:
			app.session.data.tick = day * App.Session.DAY_TICKS + 720 * 90
			break
	var gate = Generator.position(app.session.manifest, "bridge")
	await sample("hold-rain", gate + Vector3(25, 0.5, 3), 0.5, true)
	var cold_start = Time.get_ticks_usec()
	app.audio.combat("swing")
	var cold_us = Time.get_ticks_usec() - cold_start
	var warm_start = Time.get_ticks_usec()
	app.audio.combat("swing")
	print("DEMO_PROFILE_SWING_CUE ", JSON.stringify({"cold_us": cold_us, "cached_us": Time.get_ticks_usec() - warm_start}))
	await create_timer(0.25).timeout
	paused = false
	app.queue_free()
	await process_frame
	quit()
