extends SceneTree
# Run with tools/run.py arcade-pacing-test, arcade-profile or arcade-startup-profile.
# These steering policies play the live clock, spells, drops and champions.
# They isolate balance from menu focus and device timing, which arcade_suite covers.

const Arcade = preload("res://src/arcade/run.gd")
const Profile = preload("res://src/arcade/profile.gd")
const Router = preload("res://src/input/router.gd")
const DELTA := 1.0 / 60.0
const OVERTIME_TARGET := 370.0
const SCENARIOS := [
	{"seed": 193, "challenge": Profile.STANDARD, "starter": "lantern",
		"evolution": "focused_bolt", "cash_out": true},
	{"seed": 351, "challenge": Profile.CROSSFIRE, "starter": "lantern",
		"evolution": "wide_sweep", "cash_out": false},
	{"seed": 1207, "challenge": Profile.CROSSFIRE, "starter": "cheese",
		"evolution": "focused_bolt", "cash_out": false},
	{"seed": 480, "challenge": Profile.SPECIALIST, "starter": "lantern",
		"evolution": "focused_bolt", "cash_out": true},
	{"seed": 971, "challenge": Profile.RELAXED, "starter": "lantern",
		"evolution": "wide_sweep", "cash_out": true},
	{"seed": 351, "challenge": Profile.CROSSFIRE, "starter": "lantern",
		"evolution": "wide_sweep", "cash_out": false, "second_crown": true},
]
const FOCUSED_PRIORITY := ["bell", "turnip", "lantern", "magnet", "cheese", "seconds", "gravy", "boots"]
const WIDE_PRIORITY := ["bell", "cheese", "turnip", "magnet", "lantern", "seconds", "gravy", "boots"]
const PROFILE_WINDOWS := {"crown": Vector2(294, 310), "overtime": Vector2(348, 356)}
const PROFILE_HISTORY_STRIDE := 15
const PROFILE_FOCUS_TIMEOUT_MS := 1500
const STARTUP_RANDOM_SEED := 351
const STARTUP_LIMIT_TICKS := 90 * 60
const RUN_START_FRAMES := 120
const GOOSE_CONTEXT_FRAMES := 180

var scratch := OS.get_cache_dir().path_join("embervale-arcade-pacing-%s" % Crypto.new().generate_random_bytes(8).hex_encode())
var failures: Array[String] = []
var profiling := false
var profile_samples: Dictionary = {}
var previous_frame := 0
var previous_frame_focused := false
var previous_frame_focus_losses := 0
var profile_focus_losses := 0
var previous_history_frame := 0
var trace_crown := false
var trace_frame_phases := false
var frame_phases: Array[PackedFloat64Array] = []
var render_history_every := 0
var draw_started := 0
var process_started := 0
var previous_crown_state: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var startup_profile := "--arcade-startup-profile" in args
	if startup_profile or "--arcade-startup-check" in args:
		if startup_profile and DisplayServer.get_name() == "headless":
			printerr("The Arcade startup profile requires a graphical Mac session.")
			quit(2)
			return
		await _play_startup(startup_profile)
		print("ARCADE_STARTUP_RESULT ", JSON.stringify({"failures": failures}))
		quit(0 if failures.is_empty() else 1)
		return
	profiling = "--arcade-profile" in args
	trace_crown = "--trace-crown" in args
	trace_frame_phases = profiling and "--trace-frame-phases" in args
	if profiling and "--cold-profile" not in args:
		# Earlier champions and effects ordinarily exercise the renderer before
		# the Crown. Present enough of that history to retain their first draws.
		render_history_every = 1 if "--render-history" in args else PROFILE_HISTORY_STRIDE
	if profiling and (trace_crown or trace_frame_phases):
		RenderingServer.frame_pre_draw.connect(_mark_draw_start)
	if trace_frame_phases:
		process_frame.connect(_mark_process_start)
	if profiling and DisplayServer.get_name() == "headless":
		printerr("The Arcade profile requires a graphical Mac session.")
		quit(2)
		return
	var scenarios: Array = [SCENARIOS[1]] if profiling or trace_crown else SCENARIOS
	if not profiling and "--second-crown" in args:
		scenarios = [SCENARIOS[-1]]
	if profiling:
		Engine.max_fps = 60
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
		var focus_confirmed := await _confirm_profile_focus()
		print("ARCADE_PROFILE ", JSON.stringify({"engine": Engine.get_version_info().string,
			"renderer": RenderingServer.get_current_rendering_method(),
			"adapter": RenderingServer.get_video_adapter_name(), "viewport": str(root.size),
			"fps_cap": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode(),
			"render_history_every_ticks": render_history_every, "focus_confirmed": focus_confirmed,
			"seed": scenarios[0].seed, "challenge": scenarios[0].challenge}))
		if not focus_confirmed:
			failures.append("Could not bring the Arcade profile window to the foreground.")
			print("ARCADE_PACING_RESULT ", JSON.stringify({"runs": 0, "failures": failures}))
			quit(2)
			return
	if DirAccess.make_dir_recursive_absolute(scratch) != OK:
		printerr("Could not create an isolated Arcade pacing directory.")
		quit(1)
		return
	if trace_frame_phases:
		print("ARCADE_FRAME_PHASE_CONTEXT ", JSON.stringify({
			"unix_time": Time.get_unix_time_from_system(), "engine_us": Time.get_ticks_usec(),
			"focused": DisplayServer.window_is_focused(),
			"refresh_hz": DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen()),
			"hidpi_scale": DisplayServer.screen_get_scale(DisplayServer.window_get_current_screen())}))
	for scenario: Dictionary in scenarios:
		await _play(scenario)
	if profiling:
		for window: String in PROFILE_WINDOWS:
			_print_profile_window(window)
	if trace_frame_phases:
		_print_frame_phases()
	for file in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file))
	DirAccess.remove_absolute(scratch)
	print("ARCADE_PACING_RESULT ", JSON.stringify({"runs": scenarios.size(), "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func _confirm_profile_focus() -> bool:
	root.focus_exited.connect(_record_profile_focus_loss)
	DisplayServer.window_move_to_foreground()
	var deadline := Time.get_ticks_msec() + PROFILE_FOCUS_TIMEOUT_MS
	for _frame in 90:
		await process_frame
		if DisplayServer.window_is_focused(): return true
		if Time.get_ticks_msec() >= deadline: break
	return false


func _record_profile_focus_loss() -> void:
	profile_focus_losses += 1


func _startup_button(buttons: Array[Button], caption: String) -> bool:
	for button: Button in buttons:
		if button.text != caption or button.disabled or not button.is_visible_in_tree(): continue
		# Take the normal menu action without relying on which row has focus.
		button.pressed.emit()
		return true
	failures.append("The startup menu did not offer %s." % caption)
	return false


func _startup_draw(rendered: bool) -> int:
	if rendered: await RenderingServer.frame_post_draw
	else: await process_frame
	return Time.get_ticks_usec()


func _startup_phase(action_at: int, action_end: int, before_frame: int, frame_end: int) -> Dictionary:
	return {"action_ms": (action_end - action_at) / 1000.0,
		"to_first_draw_ms": (frame_end - action_at) / 1000.0,
		"interval_ms": (frame_end - before_frame) / 1000.0,
		"draw_ms": (frame_end - draw_started) / 1000.0,
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)}


func _play_startup(rendered: bool) -> void:
	# Set the path before Campaign._ready opens settings, journeys or Arcade.
	# The production title and Arcade read fresh data using their normal paths.
	ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
	ProjectSettings.set_setting("application/config/custom_user_dir_name", "Embervale Arcade Startup " + scratch.get_file())
	if rendered:
		Engine.max_fps = 60
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
		RenderingServer.frame_pre_draw.connect(_mark_draw_start)
	var title_at := Time.get_ticks_usec()
	var app: Node = load("res://scenes/campaign.tscn").instantiate()
	root.add_child(app)
	var title_draw := await _startup_draw(rendered)
	# Activate after the title layout has presented and processing resumes.
	var previous_draw := await _startup_draw(rendered)
	if rendered: await process_frame
	var lobby_at := Time.get_ticks_usec()
	if not _startup_button(app.buttons, "Survival Mode") or not is_instance_valid(app.arcade):
		failures.append("The title action did not mount the Survival Mode lobby.")
		return
	var lobby_mounted := Time.get_ticks_usec()
	var game: Arcade = app.arcade
	if game.state != "lobby" or game.profile.runs != 0 or game.profile.starter != "lantern":
		failures.append("The startup profile did not open a fresh Lantern lobby.")
		return
	var lobby_draw := await _startup_draw(rendered)
	var lobby: Dictionary = _startup_phase(lobby_at, lobby_mounted, previous_draw, lobby_draw) if rendered else {}
	previous_draw = await _startup_draw(rendered)
	if rendered: await process_frame
	if not _startup_button(game.hud._buttons, "Challenges"):
		return
	previous_draw = await _startup_draw(rendered)
	# Seed the same random call made when Crossfire is chosen by a player.
	seed(STARTUP_RANDOM_SEED)
	var run_at := Time.get_ticks_usec()
	if not _startup_button(game.hud._buttons, "Crossfire challenge") or game.state != "run" \
			or game.run_setup.get("challenge") != Profile.CROSSFIRE or game.run_setup.get("starter") != "lantern":
		failures.append("The Survival Mode lobby selected %s with setup %s (application active %s)." %
			[game.state, game.run_setup, game._application_active()])
		return
	var run_mounted := Time.get_ticks_usec()
	game.set_process(false)
	game.set_physics_process(false)
	var arena_draw := await _startup_draw(rendered)
	var arena: Dictionary = _startup_phase(run_at, run_mounted, previous_draw, arena_draw) if rendered else {}
	var intervals := PackedFloat64Array()
	var draws := PackedFloat64Array()
	if rendered:
		print("ARCADE_STARTUP_PROFILE ", JSON.stringify({"engine": Engine.get_version_info().string,
			"renderer": RenderingServer.get_current_rendering_method(), "adapter": RenderingServer.get_video_adapter_name(),
			"viewport": str(root.size), "fps_cap": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode(),
			"render_history_every_ticks": 1, "setup": game.run_setup,
			"title_to_first_draw_ms": (title_draw - title_at) / 1000.0, "lobby": lobby, "start": arena}))
		# Tick zero includes the real Start action and the first arena draw.
		intervals.append(arena.interval_ms)
		draws.append(arena.draw_calls)
	var first_regular_tick := -1
	var first_rig_tick := -1
	var first_visible_tick := -1
	var first_visible_frame: Dictionary = {}
	var slow_frames: Array[Dictionary] = []
	var previous := arena_draw
	for tick: int in range(1, STARTUP_LIMIT_TICKS + 1):
		if game.state == "event":
			game.hud.action_requested.emit("event_decline", null)
		if game.state == "cache":
			game.hud.action_requested.emit("cache_draft", null)
		if game.state == "upgrade":
			game._choose_upgrade(_pick(game.rewards.choices(), WIDE_PRIORITY, "wide_sweep"))
		if game.state != "run":
			failures.append("The startup run stopped before the full Goose window (%s)." % game.state)
			break
		var step_at := Time.get_ticks_usec()
		game.step(DELTA, _steer(game, true))
		var stepped := Time.get_ticks_usec()
		if rendered: game._update_hud()
		var before_draw := Time.get_ticks_usec()
		if rendered:
			var drawn := await _startup_draw(true)
			intervals.append((drawn - previous) / 1000.0)
			draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			previous = drawn
			if intervals[-1] > 1000.0 / 30.0:
				slow_frames.append({"tick": tick, "interval_ms": intervals[-1], "draw_calls": draws[-1],
					"step_ms": (stepped - step_at) / 1000.0, "draw_ms": (drawn - draw_started) / 1000.0})
		if first_regular_tick < 0:
			for mob: Arcade.Horde.Mob in game.horde.mobs:
				if mob.kind == &"goose" and not mob.champion and game.stage.camera.is_position_in_frustum(
						Vector3(mob.point.x, 0.6, mob.point.y)):
					first_regular_tick = tick
					break
		if first_visible_tick < 0:
			for mob: Arcade.Horde.Mob in game.stage.champion_visuals:
				if mob.kind != &"goose": continue
				if first_rig_tick < 0: first_rig_tick = tick
				var mesh: MeshInstance3D = game.stage.champion_visuals[mob].geometry
				if not mesh.is_visible_in_tree() or not game.stage.camera.is_position_in_frustum(
						mesh.global_transform * mesh.get_aabb().get_center()): continue
				first_visible_tick = tick
				if rendered:
					first_visible_frame = {"interval_ms": intervals[-1], "draw_calls": draws[-1],
						"step_ms": (stepped - step_at) / 1000.0, "hud_ms": (before_draw - stepped) / 1000.0,
						"draw_ms": (previous - draw_started) / 1000.0}
				break
		if first_visible_tick >= 0 and tick >= first_visible_tick + GOOSE_CONTEXT_FRAMES: break
	var last_tick := roundi(game.elapsed / DELTA)
	var complete := first_regular_tick > GOOSE_CONTEXT_FRAMES and first_visible_tick > first_regular_tick \
		and last_tick >= first_visible_tick + GOOSE_CONTEXT_FRAMES
	if rendered and (intervals.size() != last_tick + 1 or lobby.draw_calls <= 0 or arena.draw_calls <= 0 \
			or first_visible_frame.get("draw_calls", 0) <= 0):
		failures.append("The startup profile lost rendered frames or scene draws.")
	if not complete:
		failures.append("No complete before-and-after windows around the first in-view Goose and Goose champion.")
	elif rendered:
		_startup_window("run_start", intervals, draws, 0, RUN_START_FRAMES)
		_startup_window("run_to_first_goose_champion", intervals, draws, 0, first_visible_tick + 1)
		_startup_window("first_goose", intervals, draws, first_regular_tick - GOOSE_CONTEXT_FRAMES,
			first_regular_tick + GOOSE_CONTEXT_FRAMES + 1)
		_startup_window("first_goose_champion", intervals, draws, first_visible_tick - GOOSE_CONTEXT_FRAMES,
			first_visible_tick + GOOSE_CONTEXT_FRAMES + 1)
		print("ARCADE_STARTUP_SLOW_FRAMES ", JSON.stringify(slow_frames))
	print("ARCADE_FIRST_GOOSE ", JSON.stringify({"seed": game.seed_value, "regular_tick": first_regular_tick,
		"rig_tick": first_rig_tick, "visible_tick": first_visible_tick, "visible_seconds": first_visible_tick * DELTA,
		"frame": first_visible_frame, "simulated_ticks": last_tick, "kills": game.kills,
		"health": game.health, "rendered": rendered}))
	app.queue_free()
	if rendered: RenderingServer.frame_pre_draw.disconnect(_mark_draw_start)
	# The headless fixed-step clock can outrun the audio driver's real-time mix.
	await process_frame
	OS.delay_msec(120)
	await process_frame
	var user_path := OS.get_user_data_dir()
	if DirAccess.dir_exists_absolute(user_path): DirAccess.remove_absolute(user_path)


func _startup_window(window: String, intervals: PackedFloat64Array, draws: PackedFloat64Array,
		first: int, past_last: int) -> void:
	var timing := intervals.slice(first, past_last)
	var calls := draws.slice(first, past_last)
	timing.sort()
	calls.sort()
	var over_60 := 0
	var over_30 := 0
	for millis: float in timing:
		over_60 += int(millis > 1000.0 / 60.0)
		over_30 += int(millis > 1000.0 / 30.0)
	print("ARCADE_STARTUP_PROFILE ", JSON.stringify({"window": window, "frames": timing.size(),
		"first_tick": first, "last_tick": past_last - 1, "p50_ms": _profile_percentile(timing, 0.5),
		"p95_ms": _profile_percentile(timing, 0.95), "p99_ms": _profile_percentile(timing, 0.99),
		"max_ms": timing[-1], "over_16_67_ms": over_60, "over_33_33_ms": over_30,
		"draws_median": _profile_percentile(calls, 0.5)}))


func _play(scenario: Dictionary) -> void:
	var second_crown: bool = scenario.get("second_crown", false)
	var target := 635.0 if second_crown else OVERTIME_TARGET
	var profile_path := scratch.path_join("%s%s.json" % [scenario.seed, "-overtime" if second_crown else ""])
	# Exercise the alternate starter as a pre-existing, purchased loadout.
	if scenario.starter != "lantern":
		var file := FileAccess.open(profile_path, FileAccess.WRITE)
		if file == null:
			failures.append("Could not write alternate starter fixture.")
			return
		file.store_string(JSON.stringify({"version": 1, "unlocked": ["lantern", scenario.starter],
			"starter": scenario.starter}))
		file.close()
	var game := Arcade.new()
	game.configure(Router.new(), {"volume": 0.0, "bob": 0.0}, profile_path)
	root.add_child(game)
	game.start_run(scenario.seed, scenario.challenge)
	game.set_process(false)
	game.set_physics_process(false)
	var first_draft := -1.0
	var first_damage := -1.0
	var crown_at := -1.0
	var crown_cache_at := -1.0
	var second_cache_at := -1.0
	var evolution_at := -1.0
	var priorities: Array = WIDE_PRIORITY if scenario.evolution == "wide_sweep" else FOCUSED_PRIORITY
	var remaining_steps := ceili(target / DELTA) + 250
	while remaining_steps > 0 and game.state != "results":
		if game.state == "run" and game.elapsed >= target:
			break
		remaining_steps -= 1
		match game.state:
			"upgrade":
				if first_draft < 0.0:
					first_draft = game.elapsed
				var offers := game.rewards.choices()
				var chosen: String = _pick(offers, priorities, scenario.evolution)
				game._choose_upgrade(chosen)
				if chosen == scenario.evolution:
					evolution_at = game.elapsed
			"event":
				game.hud.action_requested.emit("event_decline", null)
			"cache":
				game.hud.action_requested.emit("cache_draft", null)
			"cashout":
				if crown_cache_at < 0.0:
					crown_cache_at = game.elapsed
					game.hud.action_requested.emit("end_run" if scenario.cash_out else "continue_run", null)
				else:
					second_cache_at = game.elapsed
					var deadline := game.bounty_deadline
					var earned_copy: bool = game.hud.find_children("*", "Label", true, false).any(
						func(item): return item.text.contains("Overtime bounty earned") and not item.text.contains("extra tickets"))
					_expect(earned_copy and game.bounty_tickets == Arcade.OVERTIME_BOUNTY_TICKETS,
						"second Crown presents the single earned bounty", scenario)
					game.hud.action_requested.emit("continue_run", null)
					_expect(game.state == "run" and game.bounty_deadline == deadline,
						"continuing after the second Crown keeps the settled attempt", scenario)
			"run":
				var trace_step := trace_crown and (render_history_every == 1 or not _profile_window(game.elapsed + DELTA).is_empty())
				var sample_phases := trace_frame_phases and not _profile_window(game.elapsed + DELTA).is_empty()
				var step_started := Time.get_ticks_usec() if trace_step or sample_phases else 0
				var heading := _steer(game, scenario.evolution == "wide_sweep")
				var hp := game.health
				game.step(DELTA, heading)
				if game.health < hp and first_damage < 0.0:
					first_damage = game.elapsed
				if game.boss_defeated and crown_at < 0.0:
					crown_at = game.elapsed
				if profiling:
					await _sample_rendered_step(game, step_started)
				elif trace_step:
					_trace_frame(game, _profile_window(game.elapsed), {"step_ms": (Time.get_ticks_usec() - step_started) / 1000.0})
			_:
				failures.append("Unexpected state %s on seed %s." % [game.state, scenario.seed])
				break
	if game.state == "run":
		game._pause()
		game.hud.action_requested.emit("end_run", null)

	var saved := Profile.new(profile_path)
	var banked := saved.seed_record(game.run_setup)
	var proof := {"seed": scenario.seed, "challenge": scenario.challenge, "starter": game.run_setup.starter,
		"first_draft": _seconds(first_draft), "first_damage": _seconds(first_damage),
		"crown_defeated": _seconds(crown_at), "crown_cache_collected": _seconds(crown_cache_at),
		"evolution": game.rewards.evolution, "evolved_spell": game.rewards.evolved_spell,
		"evolution_at": _seconds(evolution_at), "bank_at": _seconds(game.elapsed),
		"kills": game.kills, "health": game.health, "tickets": saved.tickets}
	if second_crown:
		proof.second_crown_cache_collected = _seconds(second_cache_at)
		_expect(second_cache_at >= 600.0 and game.profile.settled_ticket_breakdown.get("bonus") == Arcade.OVERTIME_BOUNTY_TICKETS,
			"naturally defeat two Crowns and settle one overtime bonus", scenario)
	print("ARCADE_PACING_RUN ", JSON.stringify(proof))
	_expect(remaining_steps > 0, "complete within the simulation budget", scenario)
	_expect(first_draft > 0.0 and first_draft < 45.0, "early draft", scenario)
	_expect(crown_at >= 300.0 and crown_cache_at >= crown_at, "real Crown defeat and cash-out cache", scenario)
	_expect(evolution_at >= first_draft and evolution_at < crown_at, "evolution chosen before the Crown", scenario)
	_expect(game.state == "results" and game.result_reason == "You cashed out" and banked.get("runs") == 1
		and saved.tickets > 0 and saved.runs == 1, "settle rewards and matching setup once", scenario)
	_expect(not scenario.cash_out or is_equal_approx(game.elapsed, crown_cache_at), "cash out at the Crown", scenario)
	_expect(scenario.cash_out or game.elapsed >= target, "finish the overtime sample alive", scenario)
	if scenario.challenge == Profile.SPECIALIST:
		_expect(game.rewards.spell_count() == 3, "fill exactly three spell slots through the Crown", scenario)
	game.queue_free()
	await process_frame

func _profile_window(elapsed: float) -> String:
	for name: String in PROFILE_WINDOWS:
		var bounds: Vector2 = PROFILE_WINDOWS[name]
		if elapsed >= bounds.x and elapsed < bounds.y: return name
	return ""


func _mark_draw_start() -> void:
	draw_started = Time.get_ticks_usec()


func _mark_process_start() -> void:
	process_started = Time.get_ticks_usec()


func _trace_frame(game: Arcade, window: String, timings: Dictionary) -> void:
	var slow: bool = timings.get("interval_ms", 0.0) >= 1000.0 / 30.0 or timings.step_ms >= 4.0
	if window.is_empty() and not slow: return
	var crown: Dictionary = {"present": false}
	for mob: Arcade.Horde.Mob in game.horde.mobs:
		if mob.kind != &"boss": continue
		var visual: Node3D = game.stage.champion_visuals.get(mob)
		crown = {"present": true, "model": visual != null, "in_view": game.stage.camera.is_position_in_frustum(
			Vector3(mob.point.x, 0.6, mob.point.y)), "honk": mob.honk_charge > 0.0,
			"rush": mob.phase > 0.0, "flash": mob.flash > 0.0}
		break
	if crown == previous_crown_state and not slow: return
	previous_crown_state = crown
	var models: Dictionary = {}
	for mob: Arcade.Horde.Mob in game.stage.champion_visuals:
		models[mob.kind] = models.get(mob.kind, 0) + 1
	print("ARCADE_CROWN_TRACE ", JSON.stringify({"elapsed": game.elapsed, "crown": crown, "champion_models": models,
		"window": window if not window.is_empty() else "history",
		"mobs": game.horde.mobs.size(), "drops": game.drops.size(), "timing": timings}))


func _sample_rendered_step(game: Arcade, step_started: int) -> void:
	var window := _profile_window(game.elapsed)
	if window.is_empty():
		previous_frame = 0
		if render_history_every <= 0 or roundi(game.elapsed / DELTA) % render_history_every != 0:
			return
	var step_finished := Time.get_ticks_usec() if step_started > 0 else 0
	game._update_hud()
	var hud_finished := Time.get_ticks_usec() if step_started > 0 else 0
	await RenderingServer.frame_post_draw
	var now := Time.get_ticks_usec()
	var focused := not window.is_empty() and DisplayServer.window_is_focused()
	if step_started > 0 and trace_frame_phases and not window.is_empty() and previous_frame > 0:
		frame_phases.append(PackedFloat64Array([roundi(game.elapsed / DELTA),
			(now - previous_frame) / 1000.0, (step_started - previous_frame) / 1000.0,
			(step_finished - step_started) / 1000.0, (hud_finished - step_finished) / 1000.0,
			(draw_started - hud_finished) / 1000.0, (now - draw_started) / 1000.0,
			(process_started - hud_finished) / 1000.0 if process_started >= hud_finished else -1.0,
			Engine.get_frames_drawn(), Engine.get_physics_frames(), now, int(focused)]))
	if step_started > 0 and trace_crown:
		var prior := previous_history_frame if window.is_empty() else previous_frame
		_trace_frame(game, window, {"step_ms": (step_finished - step_started) / 1000.0,
			"hud_ms": (hud_finished - step_finished) / 1000.0,
			"before_draw_ms": (draw_started - hud_finished) / 1000.0, "draw_ms": (now - draw_started) / 1000.0,
			"interval_ms": (now - prior) / 1000.0 if prior > 0 else 0.0})
	previous_history_frame = now
	if window.is_empty(): return
	if not profile_samples.has(window):
		profile_samples[window] = {"intervals": PackedFloat64Array(), "draws": PackedFloat64Array(),
			"unfocused_frames": 0, "peak_mobs": 0, "peak_drops": 0,
			"memory_start_mib": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0}
	var sample: Dictionary = profile_samples[window]
	if previous_frame > 0:
		sample.intervals.append((now - previous_frame) / 1000.0)
		if not focused or not previous_frame_focused or profile_focus_losses != previous_frame_focus_losses:
			sample.unfocused_frames += 1
	previous_frame = now
	previous_frame_focused = focused
	previous_frame_focus_losses = profile_focus_losses
	sample.draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	sample.peak_mobs = maxi(sample.peak_mobs, game.horde.mobs.size())
	sample.peak_drops = maxi(sample.peak_drops, game.drops.size())
	sample.memory_end_mib = Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	sample.memory_peak_mib = Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0


func _print_frame_phases() -> void:
	# Output after the sampled windows so terminal or pipe writes cannot lengthen them.
	print("ARCADE_FRAME_PHASE_COLUMNS ", JSON.stringify(["simulation_tick", "interval_ms",
		"after_previous_ms", "step_ms", "hud_ms", "before_draw_ms", "draw_ms",
		"before_process_ms", "rendered_frame", "physics_frame", "post_draw_us", "focused"]))
	for row: PackedFloat64Array in frame_phases:
		print("ARCADE_FRAME_PHASE ", JSON.stringify(Array(row)))


func _print_profile_window(window: String) -> void:
	var sample: Dictionary = profile_samples.get(window, {})
	var intervals: PackedFloat64Array = sample.get("intervals", PackedFloat64Array())
	if intervals.size() < 60:
		failures.append("Rendered %s window has too few frames." % window)
		return
	if sample.unfocused_frames > 0:
		failures.append("Rendered %s window lost foreground focus in %d of %d intervals." %
			[window, sample.unfocused_frames, intervals.size()])
	intervals.sort()
	var draws: PackedFloat64Array = sample.draws
	draws.sort()
	var slow := 0
	var over_budget := 0
	for millis: float in intervals:
		if millis > 1000.0 / 60.0: slow += 1
		if millis > 1000.0 / 30.0: over_budget += 1
	print("ARCADE_PROFILE ", JSON.stringify({"window": window, "frames": intervals.size(),
		"unfocused_frames": sample.unfocused_frames, "p50_ms": _profile_percentile(intervals, 0.5), "p95_ms": _profile_percentile(intervals, 0.95),
		"p99_ms": _profile_percentile(intervals, 0.99), "max_ms": intervals[-1],
		"over_16_67_ms": slow, "over_33_33_ms": over_budget, "draws_median": _profile_percentile(draws, 0.5),
		"peak_mobs": sample.peak_mobs, "peak_drops": sample.peak_drops,
		"memory_start_mib": sample.memory_start_mib, "memory_end_mib": sample.memory_end_mib,
		"memory_peak_mib": sample.memory_peak_mib}))


func _profile_percentile(ordered: PackedFloat64Array, fraction: float) -> float:
	return ordered[ceili(ordered.size() * fraction) - 1]


func _pick(offers: Array[Dictionary], priorities: Array, evolution: String) -> String:
	var chosen: String = offers[0].id
	if offers[0].has("evolves"):
		return evolution
	for offer: Dictionary in offers:
		if priorities.find(offer.id) < priorities.find(chosen):
			chosen = offer.id
	return chosen


func _steer(game: Arcade, close_range: bool) -> Vector2:
	var discomfort := 6.7 if close_range else 8.0
	var avoidance := Vector2.ZERO
	var dash := false
	for mob: Arcade.Horde.Mob in game.horde.mobs:
		var offset := game.player - mob.point
		var distance := offset.length()
		# Respect the marked Crown blast even if a tempting drop is inside.
		if mob.honk_charge > 0.0 and distance < Arcade.Horde.HONK_RADIUS + 0.7:
			avoidance += offset.normalized() * 2.0
			dash = dash or distance < Arcade.Horde.HONK_RADIUS - mob.honk_charge * Arcade.MOVE_SPEED
		if distance < discomfort:
			var danger := 2.0 if mob.champion else 1.0
			avoidance += offset.normalized() * pow((discomfort - distance) / discomfort, 3.0) * danger
			dash = dash or distance < 2.65
	for shot: Arcade.Horde.Potshot in game.horde.potshots:
		var offset := game.player - shot.point
		var distance := offset.length()
		if distance < 5.0:
			avoidance += offset.normalized() * pow((5.0 - distance) / 5.0, 3.0) * 2.0
	var goal := game.player.direction_to(Vector2.ZERO) * 0.24
	var best_pickup := -1.0
	for drop: Arcade.Pickup in game.drops:
		var offset := drop.point - game.player
		var value := 2.0 if drop.kind == &"xp" else 3.0
		if drop.kind == &"cache" or (drop.kind == &"feast" and game.health < game.rewards.max_health() - 15):
			value = 8.0
		var interest := value / maxf(1.0, offset.length())
		if interest > best_pickup:
			best_pickup = interest
			goal = offset.normalized() * 0.78
	if game.horde.lane_phase != Arcade.Horde.CrossfirePhase.OFF:
		var normal := game.horde.lane_direction.orthogonal()
		var distance := (game.player - game.horde.lane_origin).dot(normal)
		if absf(distance) < Arcade.Horde.CROSSFIRE_HALF_WIDTH + 1.2:
			avoidance += normal * (-2.0 if distance < 0.0 else 2.0)
	var heading := (goal + avoidance).limit_length()
	if dash:
		game._dash(heading)
	return heading


func _expect(condition: bool, result: String, scenario: Dictionary) -> void:
	if not condition:
		failures.append("%s %s · %s" % [scenario.challenge, scenario.seed, result])


func _seconds(value: float) -> float:
	return snappedf(value, 0.1)
