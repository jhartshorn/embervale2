extends SceneTree
const App = preload("res://src/app/main.gd")
const Progression = preload("res://src/game/progression.gd")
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
	var cave: AudioStreamPlayer = audio.ambient_players[audio.AmbientLayer.CAVE]
	check(cave.playing and cave.stream.loop and cave.bus == audio.bus, "the Fane starts its looping cave layer on the shared bus")
	app.settings.volume = 0.5
	app.session.data.hp = app.session.max_hp()
	var stock: int = app.session.data.potions
	app._character_menu(0)
	await process_frame
	check(audio.bed.stream_paused and cave.stream_paused, "opening a menu pauses the ambient bed and recorded cave layer")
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
	check(not AudioServer.is_bus_mute(bus_index) and not audio.bed.stream_paused and not cave.stream_paused,
		"returning to gameplay resumes both ambience sources at the current volume")

func grounded_footsteps() -> void:
	app._portal("dungeon", Vector3(0, 0.1, 3))
	await frames(12)
	var counts = {"ground": 0, "hard": 0}
	var variants = {"ground": {}, "hard": {}}
	var audio = app.audio
	var count_steps = func(node: Node):
		if not node is AudioStreamPlayer: return
		var surface := ""
		if node.stream in audio.HARD_STEPS: surface = "hard"
		elif node.stream in audio.GROUND_STEPS: surface = "ground"
		if surface.is_empty(): return
		counts[surface] += 1
		variants[surface][node.stream] = true
	app.audio.child_entered_tree.connect(count_steps)
	await frames(30)
	check(counts.hard == 0, "stationary player does not make footsteps")
	event_key(KEY_W, true)
	await frames(54)
	event_key(KEY_W, false)
	var walk_steps: int = counts.hard
	check(walk_steps >= 2 and variants.hard.size() == 2, "grounded walking alternates between hard-surface steps in the Fane")
	var yard: Vector3 = App.Session.Generator.position(app.session.manifest, "inn") + Vector3(3, 0.1, 16)
	app._portal("surface", yard)
	await frames(12)
	event_key(KEY_D, true)
	await frames(3)
	event_key(KEY_1, true)
	event_key(KEY_1, false)
	await frames(54)
	var run_steps: int = counts.ground
	check(run_steps > walk_steps and variants.ground.size() == 2,
		"sprinting alternates between more frequent outdoor steps (walk %d, sprint %d)" % [walk_steps, run_steps])
	event_key(KEY_I, true)
	event_key(KEY_I, false)
	await frames(14)
	check(not app.world.player.is_on_floor() and counts.ground == run_steps, "airborne movement does not make footsteps")
	app._pause_menu()
	await frames(20)
	check(counts.ground == run_steps, "a paused player makes no steps")
	event_key(KEY_D, false)
	app.audio.child_entered_tree.disconnect(count_steps)

func optional_combat_audio() -> void:
	var audio = app.audio
	for cue: String in audio.LOCAL_COMBAT:
		var path: String = audio.LOCAL_COMBAT[cue]
		var position := Vector3(1, 0, 2)
		audio.combat(cue, position)
		var cue_player := audio.get_child(-1) as AudioStreamPlayer3D
		check(cue_player != null and cue_player.position == position and cue_player.max_distance == 35.0
			and cue_player.unit_size == 8.0 and cue_player.bus == audio.bus, "%s keeps positional attenuation" % cue)
		if cue_player == null: continue
		if ResourceLoader.exists(path, "AudioStream"):
			check(cue_player.stream.resource_path == path, "%s uses its installed local clip" % cue)
		else:
			check(cue_player.stream == audio.sample_cache.get("combat/" + cue), "%s synthesizes a fallback" % cue)

func tap(code: Key) -> void:
	event_key(code, true)
	event_key(code, false)

func fighter_specialization() -> void:
	var player: CharacterBody3D = app.world.player
	var first: CharacterBody3D = app.world.enemies[0]
	var second: CharacterBody3D = app.world.enemies[1]
	first.set_physics_process(false)
	second.set_physics_process(false)
	player.position = Vector3(0, 0.1, 0)
	player.rotation.y = 0
	first.position = Vector3(0, 0.1, -1.35)
	second.position = Vector3(0.85, 0.1, -1.6)
	await frames(4)
	var initial_hp: int = first.hp
	var other_hp: int = second.hp
	var state: Dictionary = app.session.data
	state.stamina = 0
	state.last_resource_spend = state.tick
	var spend_tick: int = state.last_resource_spend
	tap(KEY_X)
	await frames(2)
	check(player.attack_cue.visible and not player.heavy_attack_cue.visible and state.stamina == 0
		and state.last_resource_spend == spend_tick, "quick strike works at zero Focus without interrupting recovery")
	await frames(30)
	check(first.hp == initial_hp - 18 and second.hp == other_hp, "one quick strike hits only the nearest eligible enemy")
	state.stamina = 19
	var attack_serial: int = state.attack_serial
	tap(KEY_E)
	check(not player.combat_ready("heavy") and state.attack_serial == attack_serial and state.stamina == 19
		and player.combat_cost("heavy") == 20 and app.toast_label.text.contains("Heavy cleave needs more Focus"),
		"unaffordable cleave gives feedback and preserves the listed cost")
	var training := Progression.new_record("Fighter")
	training.xp = Progression.xp_for_level(3)
	Progression.spend(training, "Fighter", "str")
	Progression.spend(training, "Fighter", "dex")
	state.progression = training
	state.stamina = 20
	tap(KEY_E)
	check(state.stamina == 0 and state.last_resource_spend == state.tick, "cleave pays Focus once on activation")
	await frames(2)
	check(player.heavy_attack_cue.visible and not player.attack_cue.visible, "heavy cleave uses its own broad windup cue")
	await frames(52)
	check(first.hp == initial_hp - 18 - 34 and second.hp == other_hp - 34,
		"cleave delivers the Strength bonus to each visible target once across its active frames")
	state.hp = app.session.max_hp()
	state.stamina = 10
	var starting_hp: int = state.hp
	event_key(KEY_Z, true)
	check(player.combat_cost("guard") == 10, "Dexterity reduces frontal guard cost")
	player.receive_damage(3, player.position + Vector3.BACK)
	check(state.hp == starting_hp - 3 and state.stamina == 10, "guard does not spend Focus or reduce a rear hit")
	player.receive_damage(3, player.position + Vector3.FORWARD)
	check(state.hp == starting_hp - 5 and state.stamina == 0, "front guard pays its lower trained cost and reduces the hit")
	event_key(KEY_Z, false)
	second.position.z = -5.15
	await frames(3)
	state.stamina = 18
	tap(KEY_Q)
	check(state.stamina == 0 and first.hp == 0 and second.hp == other_hp - 46,
		"equipped Shove spends Focus and trained Strength extends its reach")
	state.erase("progression")

func mage_specialization() -> void:
	var player: CharacterBody3D = app.world.player
	var target: CharacterBody3D = app.world.enemies[1]
	var previous: CharacterBody3D = app.world.enemies[0]
	previous.position.x = 3.8
	target.set_physics_process(false)
	target.position = Vector3(0, 0.1, -4)
	await frames(4)
	var state: Dictionary = app.session.data
	var training := Progression.new_record("Mage")
	training.xp = Progression.xp_for_level(2)
	Progression.spend(training, "Mage", "int")
	state.progression = training
	state.magicka = 0
	state.last_resource_spend = state.tick
	var spend_tick: int = state.last_resource_spend
	var original_hp: int = target.hp
	tap(KEY_X)
	await frames(2)
	check(player.attack_cue.visible and not player.heavy_attack_cue.visible and state.magicka == 0
		and state.last_resource_spend == spend_tick, "trained staff bolt is free and visibly distinct at zero Mana")
	await frames(40)
	check(target.hp == original_hp - 22, "ordinary bolt applies the Intelligence bonus")
	state.magicka = 23
	var attack_serial: int = state.attack_serial
	tap(KEY_E)
	check(not player.combat_ready("heavy") and state.attack_serial == attack_serial and state.magicka == 23
		and player.combat_cost("heavy") == 24 and app.toast_label.text.contains("Charged bolt needs more Mana"),
		"unaffordable charged bolt gives feedback and preserves the listed cost")
	state.magicka = 24
	tap(KEY_E)
	check(state.magicka == 0 and state.last_resource_spend == state.tick, "charged bolt pays Mana once at the start of windup")
	await frames(2)
	check(player.heavy_attack_cue.is_visible_in_tree() and player.heavy_attack_cue.get_child(0).is_visible_in_tree()
		and not player.attack_cue.visible, "charged bolt uses a visibly separate double arc")
	await frames(22)
	check(app.world.projectiles.size() == 1 and app.world.projectiles[0].node.name == "ChargedBolt",
		"charged cast releases its own projectile")
	await frames(24)
	check(target.hp == original_hp - 22 - 38, "charged bolt delivers its stronger wall-checked Intelligence-scaled damage")
	var wall: MeshInstance3D = app.world.box(app.world.geometry, Vector3(0, 1.2, -2), Vector3(3, 2.4, 0.4), Color.GRAY)
	await frames(3)
	state.magicka = 24
	tap(KEY_E)
	await frames(48)
	check(target.hp == original_hp - 22 - 38 and app.world.projectiles.is_empty(),
		"charged bolt stops at the first wall")
	wall.queue_free()
	state.magicka = 18
	tap(KEY_H)
	check(player.combat_name("ability") == "Ward" and player.combat_cost("ability") == 18
		and app.toast_label.text.contains("Ward equipped"), "slot switch identifies the equipped Ward")
	tap(KEY_Q)
	await frames(2)
	check(state.magicka == 0 and player.ward_cue.visible and player.ward_ticks > 180,
		"equipped Ward spends Mana, displays its ring and lasts longer with trained Intelligence")
	state.erase("progression")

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
	await begin("Fighter")
	await fighter_specialization()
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
	await mage_specialization()
	await interaction_and_volume()
	await grounded_footsteps()
	optional_combat_audio()
	await create_timer(0.3, true).timeout
	paused = false
	app.queue_free()
	# The audio thread retires stopped loop playback on its next mixes.
	await create_timer(0.2, true).timeout
	print("COMBAT_FEEDBACK_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
