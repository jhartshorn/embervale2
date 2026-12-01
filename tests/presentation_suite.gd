extends SceneTree

const App = preload("res://src/app/main.gd")
const Generator = preload("res://src/world/generator.gd")
const Session = preload("res://src/game/session.gd")
const Store = preload("res://src/save/store.gd")

var app: Node
var checks = 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(description)
		printerr("FAIL · " + description)

func settle(count: int = 5) -> void:
	for index in count: await physics_frame
	await process_frame
	await process_frame

func pose(at: Vector3, yaw: float = 0.0) -> void:
	app.world.player.position = at
	app.world.player.rotation.y = yaw
	app.world.player.velocity = Vector3.ZERO
	await settle()

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not "--capture-presentation" in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("build/fane-presentation-" + name + ".png")

func at_noon(weather: String) -> void:
	for day in 30:
		var rains = Generator.draw(app.session.manifest.seed, "events", "weather", day) % 3 == 0
		if rains == (weather == "Rain"):
			app.session.data.tick = day * Session.DAY_TICKS + 720 * 90
			await settle()
			return
	check(false, "fixture seed has a noon with " + weather)

func run() -> void:
	app = App.new()
	root.add_child(app)
	await process_frame
	app.slot = ""
	app.settings.volume = 0.0
	app._close()
	await settle(12)
	var inn = Generator.position(app.session.manifest, "inn")
	var yard = inn + Vector3(0, 0.1, 3)
	await pose(yard)
	await at_noon("Clear")
	var clear_energy: float = app.world.sunlight.light_energy
	check(app.location_label.text.contains("Clear") and not app.world.rain.emitting, "clear outdoor status matches the dry scene")
	await at_noon("Rain")
	var rainy_tick: int = app.session.data.tick
	check(app.location_label.text.contains("Rain") and app.world.rain.emitting and app.world.rain.visible, "rain status comes with visible outdoor precipitation while muted")
	check(app.world.sunlight.light_energy < clear_energy, "rain reduces direct sunlight")
	app.settings.volume = 0.5
	var audio = app.audio
	var river: AudioStreamPlayer = audio.ambient_players[audio.AmbientLayer.RIVER]
	var rain: AudioStreamPlayer = audio.ambient_players[audio.AmbientLayer.RAIN]
	var hearth: AudioStreamPlayer = audio.ambient_players[audio.AmbientLayer.HEARTH]
	var bridge = Generator.position(app.session.manifest, "bridge")
	var west_bank: float = app.session.river_edges(bridge.z).x
	await pose(Vector3(west_bank - 4.0, 0.1, bridge.z))
	await create_timer(1.7).timeout
	check(river.playing and db_to_linear(river.volume_db) > 0.18
		and rain.playing and db_to_linear(rain.volume_db) > 0.15 and not hearth.playing,
		"rain and river loops blend at the outdoor bank")
	await pose(inn + Vector3(0, 0.1, -7))
	check(app.location_label.text.contains("Indoors") and not app.world.rain.emitting and not app.world.rain.visible, "inn shelter hides rain and reports Indoors")
	await create_timer(1.7).timeout
	check(not rain.playing and not river.playing and hearth.playing and db_to_linear(hearth.volume_db) > 0.14,
		"outdoor loops stop after they fade and the sheltered inn plays the hearth")
	app.settings.volume = 0.0
	await pose(inn + Vector3(0, 0.1, -2.1))
	check(app.world.is_indoors(), "inner half of the inn doorway is sheltered")
	await pose(inn + Vector3(0, 0.1, -0.5))
	check(not app.world.is_indoors(), "outside the inn doorway rain remains visible")
	await pose(yard)
	check(app.location_label.text.contains("Rain") and app.world.rain.visible, "returning to the same wet yard restores outdoor rain")
	for pair in [["miller", "tally"], ["reeve", "order"]]:
		var approach: Vector3 = app.world.evidence_positions[pair[1]] + Vector3(0, 0, 2.7)
		await pose(approach)
		check(not app.world.is_indoors() and app.world.rain.visible, "%s frontage stays outdoors" % pair[0])
		check(app.world.focused().get("id") == pair[1] and app.world.evidence_focus.visible, "%s evidence is visible from its outdoor approach" % pair[0])
	var day_start = rainy_tick - posmod(rainy_tick, Session.DAY_TICKS)
	app.session.data.tick = day_start + 1199 * 90
	await settle()
	var before: float = app.world.environment.environment.fog_density
	app.session.data.tick = day_start + 1200 * 90
	await settle()
	var after: float = app.world.environment.environment.fog_density
	check(app.location_label.text.contains("Fog") and not app.world.rain.visible, "night fog has its own dry presentation")
	check(absf(after - before) < 0.002, "fog blends as the displayed weather changes")
	app.session.data.tick = rainy_tick

	app.settings.bob = 1.0
	app._portal("dungeon", Vector3(0, 0.1, 3))
	await settle(14)
	check(app.location_label.text.contains("Indoors") and app.world.rain == null, "Fane status omits surface weather even on a rain day")
	var flame: MeshInstance3D = app.world.geometry.get_node("BrazierFlame")
	var brazier: OmniLight3D = app.world.geometry.get_node("BrazierLight")
	check(flame.is_visible_in_tree() and app.world.player.lamp.visible, "Fane has visible braziers and basic orientation light")
	var flame_material := flame.material_override as ShaderMaterial
	check(flame_material != null and flame_material.shader != null and flame_material.shader.code.contains("unshaded")
		and brazier.light_color.r > brazier.light_color.b, "brazier flame reads in darkness and lights nearby stone amber")
	var threshold: OmniLight3D = app.world.geometry.get_node("ThresholdWarmth")
	check(app.world.sunlight.is_visible_in_tree() and not app.world.sunlight.shadow_enabled
		and not brazier.shadow_enabled and threshold.is_visible_in_tree() and not threshold.shadow_enabled
		and flame.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"the Fane's lights and brazier flame cast no shadows")
	await capture("entry")
	await pose(Vector3(-3.9, 0.1, -1.5))
	var first_time: Variant = flame.get_instance_shader_parameter("flame_time")
	var lowest_energy := brazier.light_energy
	var highest_energy := lowest_energy
	for sample in 4:
		await settle(3)
		lowest_energy = minf(lowest_energy, brazier.light_energy)
		highest_energy = maxf(highest_energy, brazier.light_energy)
	var next_time: Variant = flame.get_instance_shader_parameter("flame_time")
	check(first_time is float and next_time is float and next_time > first_time
		and flame.get_instance_shader_parameter("flame_motion") == 1.0, "brazier flame animates at full motion")
	check(not is_equal_approx(lowest_energy, highest_energy) and lowest_energy > 0.70 and highest_energy < 1.00,
		"brazier casts a softly flickering light at full motion")
	await capture("flame")
	app.settings.bob = 0.0
	await settle()
	var steady_energy := brazier.light_energy
	await settle()
	check(flame.is_visible_in_tree() and flame.get_instance_shader_parameter("flame_motion") == 0.0
		and is_equal_approx(steady_energy, 0.85) and is_equal_approx(brazier.light_energy, steady_energy),
		"zero motion keeps the flame visible and the amber light steady")
	app.settings.bob = 1.0
	await settle()
	check(flame.get_instance_shader_parameter("flame_motion") == 1.0, "flame animation resumes when motion is restored")
	var lantern_pose = Vector3(0, 0.1, -15.3)
	await pose(lantern_pose)
	check(app.world.focused().get("id") == "lantern" and app.world.evidence_focus.visible, "facing the lantern gives the normal prompt and in-world evidence focus")
	var pedestal_light: OmniLight3D = app.world.placed_lantern.get_node("PedestalLight")
	check(pedestal_light.is_visible_in_tree() and not pedestal_light.shadow_enabled and pedestal_light.light_color.g > pedestal_light.light_color.r, "uncollected lantern lights its pedestal with an independently recognisable glow")
	await capture("pedestal")
	await pose(lantern_pose, PI)
	check(not app.world.evidence_focus.visible, "evidence focus clears when the player turns away")
	await pose(lantern_pose)
	var wall: MeshInstance3D = app.world.box(app.world.geometry, Vector3(0, 1.5, -16.5), Vector3(2.3, 3.0, 0.4), Color.GRAY)
	await settle()
	check(app.world.focused().get("id") != "lantern" and not app.world.evidence_focus.visible, "solid walls block lantern focus")
	wall.queue_free()
	await settle()
	app._pause_menu()
	check(not app.world.evidence_focus.visible, "evidence focus clears when the pause menu covers the scene")
	app._close()
	await settle()
	check(app.world.placed_lantern.visible and not app.world.player.carried_lantern.visible and not app.world.lantern_marks[0].visible, "uncollected lantern is on its plinth and marks stay hidden")
	app._interact()
	await settle()
	check(app.session.data.lantern and not app.world.placed_lantern.visible and app.world.player.carried_lantern.visible, "normal interaction moves the lantern from the pedestal to the player")
	check(app.world.lantern_marks[0].visible and app.world.player.lamp.light_color.b > app.world.player.lamp.light_color.r, "acquired lantern reveals survey marks and changes light colour")
	check(not pedestal_light.is_visible_in_tree() and app.world.player.lamp.position.distance_to(app.world.player.carried_lantern.position) < 0.25, "lantern glow moves from the pedestal to the carried tool")
	check(app.world.focused().get("id") != "lantern" and not app.world.evidence_focus.visible, "the empty pedestal no longer advertises a lantern pickup")
	await capture("carried")

	var directory = OS.get_cache_dir().path_join("embervale-presentation-%s" % str(OS.get_process_id()))
	var test_store = Store.new(directory)
	check(test_store.save_session(app.session, "presentation"), "Fane lantern checkpoint writes")
	var restored = test_store.load_session("presentation")
	check(restored != null and restored.data.lantern, "Fane lantern acquisition persists in the checkpoint")
	if restored != null:
		app.session = restored
		app._new_world(restored.manifest.seed, restored.data.calling, false)
		await settle(12)
		check(app.world.player.carried_lantern.visible and app.world.lantern_marks[0].visible and not app.world.placed_lantern.visible, "loaded Fane scene reconstructs collected lantern presentation")
	var slot_directory = directory.path_join("presentation")
	if DirAccess.dir_exists_absolute(slot_directory):
		for file in DirAccess.get_files_at(slot_directory): DirAccess.remove_absolute(slot_directory.path_join(file))
		DirAccess.remove_absolute(slot_directory)
	DirAccess.remove_absolute(directory)
	app._portal("surface", yard)
	await settle(15)
	check(app.world.rain.visible and app.location_label.text.contains("Rain") and app.world.lantern_marks[0].visible, "return restores outdoor rain and lights revealed surface waystone marks")

	paused = false
	app.queue_free()
	# The audio thread retires stopped loop playback on its next mixes.
	await create_timer(0.2, true).timeout
	print("PRESENTATION_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
