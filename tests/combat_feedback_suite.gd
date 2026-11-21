extends SceneTree
const App = preload("res://src/app/main.gd")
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
func run() -> void:
	app = App.new()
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
	paused = false
	app.queue_free()
	await process_frame
	print("COMBAT_FEEDBACK_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
