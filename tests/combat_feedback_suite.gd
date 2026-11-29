extends SceneTree
const App = preload("res://src/app/main.gd")
class FeedbackApp extends App:
	func _load_settings() -> void: pass
	func _save_settings() -> void: pass
	func _save(_manual: bool) -> bool:
		autosave_pending = false
		return true

var app: Node
var checks = 0
var failures: Array[String] = []
func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(description)
		printerr("FAIL · " + description)
func _initialize() -> void: call_deferred("run")
func frames(n: int) -> void:
	for i in n: await physics_frame
func event_key(code: Key, down: bool) -> void:
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	app._input(event)
func begin(calling: String) -> void:
	app.chosen_seed = "00000000"
	app.chosen_calling = calling
	app._begin()
	await frames(8)
	app._portal("dungeon", Vector3(0, 0.1, 3))
	await frames(12)
	app.router.emulation = true

func interaction_and_volume() -> void:
	var audio = app.audio
	var bus_index = AudioServer.get_bus_index(audio.bus)
	app.settings.volume = 0.5
	app.session.data.hp = app.session.max_hp()
	var stock: int = app.session.data.potions
	app._character_menu(0)
	await process_frame
	check(audio.bed.stream_paused, "opening a menu pauses the ambient bed")
	app._execute("potion")
	check(app.toast_label.text.begins_with("×") and app.toast_label.text.contains("already well") and app.session.data.potions == stock, "refusing a full-health draught gives a visual refusal without consuming it")
	var refusal = audio.get_child(audio.get_child_count() - 1)
	app.session.data.hp -= 3
	app._execute("potion")
	var accepted = audio.get_child(audio.get_child_count() - 1)
	check(app.toast_label.text.begins_with("✓") and app.session.data.potions == stock - 1, "successful healing gives visual confirmation")
	check(refusal != accepted and refusal.stream != accepted.stream and accepted.bus == audio.bus and refusal.bus == audio.bus, "accepted and refused actions play different samples on the shared bus")
	app.settings.volume = 0.2
	audio.set_volume(app.settings.volume)
	check(is_equal_approx(AudioServer.get_bus_volume_db(bus_index), linear_to_db(0.2)) and accepted.playing, "volume changes reach an already playing cue")
	app.settings.volume = 0.0
	audio.set_volume(app.settings.volume)
	var existing = audio.get_child_count()
	app._execute("no_such_command")
	check(AudioServer.is_bus_mute(bus_index) and audio.get_child_count() == existing and app.toast_label.text.begins_with("×"), "exact mute silences active sounds and leaves readable refusal feedback")
	app.settings.volume = 0.5
	app._close()
	await process_frame
	await process_frame
	check(not AudioServer.is_bus_mute(bus_index) and not audio.bed.stream_paused, "returning to gameplay resumes ambience at the current volume")

func grounded_footsteps() -> void:
	app._portal("dungeon", Vector3(0, 0.1, 3))
	await frames(12)
	var counts = {"ground": 0, "hard": 0}
	var count_steps = func(node: Node):
		if not node is AudioStreamPlayer: return
		for surface in counts:
			if node.stream == app.audio.sample_cache.get("combat/step_" + surface): counts[surface] += 1
	app.audio.child_entered_tree.connect(count_steps)
	await frames(30)
	check(counts.hard == 0, "stationary player does not make footsteps")
	event_key(KEY_W, true)
	await frames(54)
	event_key(KEY_W, false)
	var walk_steps: int = counts.hard
	check(walk_steps >= 2, "grounded walking makes regular hard-surface steps in the Fane")
	var yard: Vector3 = App.Session.Generator.position(app.session.manifest, "inn") + Vector3(3, 0.1, 16)
	app._portal("surface", yard)
	await frames(12)
	event_key(KEY_D, true)
	await frames(3)
	event_key(KEY_1, true)
	event_key(KEY_1, false)
	await frames(54)
	var run_steps: int = counts.ground
	check(run_steps > walk_steps, "sprinting makes more frequent outdoor steps (walk %d, sprint %d)" % [walk_steps, run_steps])
	event_key(KEY_I, true)
	event_key(KEY_I, false)
	await frames(14)
	check(not app.world.player.is_on_floor() and counts.ground == run_steps, "airborne movement does not make footsteps")
	app._pause_menu()
	await frames(20)
	check(counts.ground == run_steps, "a paused player makes no steps")
	event_key(KEY_D, false)
	app.audio.child_entered_tree.disconnect(count_steps)

func run() -> void:
	app = FeedbackApp.new()
	root.add_child(app)
	await process_frame
	await begin("Fighter")
	var player = app.world.player
	var enemy = app.world.enemies[0]
	enemy.set_physics_process(false)
	player.position = Vector3(0, 0.1, 0)
	player.rotation.y = 0
	await frames(3)
	var hp: int = app.session.data.hp
	player.receive_damage(3, player.global_position + Vector3.FORWARD)
	check(hp - int(app.session.data.hp) == 3, "strong unguarded hit removes three quarter hearts")
	app.session.data.hp = app.session.max_hp()
	hp = app.session.data.hp
	event_key(KEY_Z, true)
	await frames(2)
	check(app.router.guard_held and player.guard_cue.visible, "normal guard input displays the guard indicator")
	player.receive_damage(3, player.global_position + Vector3.FORWARD)
	check(hp - int(app.session.data.hp) == 2, "frontal guard reduces three-quarter hit to two quarters")
	event_key(KEY_Z, false)
	await frames(2)
	check(not player.guard_cue.visible, "guard indicator clears on release")
	var old_hp: int = enemy.hp
	enemy.hit(1)
	check(enemy.hp == old_hp - 1 and enemy.animator.current_animation == "Hit_A", "ordinary enemy hit produces a reaction")
	var coin: int = app.session.data.coin
	enemy.set_physics_process(true)
	enemy.hit(enemy.hp)
	check(enemy.phase == "dead" and enemy.collision_layer == 0 and enemy.collision_mask == 0 and not app.world.enemies.has(enemy), "defeated enemy becomes a non-blocking corpse")
	check(app.session.data.kills.has(enemy.id) and app.session.data.coin == coin + 4, "enemy death immediately persists and rewards once")
	enemy.hit(10)
	check(app.session.data.coin == coin + 4, "repeated hit on corpse cannot repeat reward")
	await frames(45)
	check(is_instance_valid(enemy) and absf(enemy.mesh_root.position.y) < 0.001, "corpse remains above ground after death")
	app._pause_menu()
	var paused_elapsed: float = enemy.corpse_elapsed
	await create_timer(0.3, true).timeout
	check(is_instance_valid(enemy) and absf(enemy.corpse_elapsed - paused_elapsed) < 0.001, "pausing freezes corpse removal")
	app._close()
	await frames(180)
	check(is_instance_valid(enemy) and enemy.mesh_root.position.y < -0.05, "corpse visibly sinks after its delay")
	await frames(100)
	check(not is_instance_valid(enemy), "corpse is removed after sinking")
	await begin("Mage")
	player = app.world.player
	enemy = app.world.enemies[0]
	enemy.set_physics_process(false)
	player.position = Vector3(0, 0.1, 0)
	player.rotation.y = 0
	enemy.position = Vector3(0, 0.1, -4)
	await frames(5)
	await process_frame
	check(app.world.bolt_target(player.action_origin(), player.facing_direction()) == enemy and app.world.bolt_target_marker.visible, "Mage target marker shows a visible target")
	var wall = app.world.box(app.world.geometry, Vector3(0, 1.2, -2), Vector3(3, 2.4, 0.4), Color.GRAY)
	await frames(3)
	await process_frame
	check(app.world.bolt_target(player.action_origin(), player.facing_direction()) == null and not app.world.bolt_target_marker.visible, "Mage target marker respects walls")
	wall.queue_free()
	await frames(3)
	event_key(KEY_X, true)
	event_key(KEY_X, false)
	await frames(2)
	check(player.attack_cue.visible, "normal Mage attack input displays its windup cue")
	await frames(45)
	check(enemy.hp < 55, "Mage projectile damages a visible enemy")
	check(app.audio.sample_cache.has("combat/cast") and app.audio.sample_cache.has("combat/enemy_hit"), "distinct combat sounds are cached")
	await interaction_and_volume()
	await grounded_footsteps()
	await create_timer(0.3, true).timeout
	paused = false
	app.queue_free()
	await process_frame
	print("COMBAT_FEEDBACK_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
