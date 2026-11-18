extends SceneTree

const App = preload("res://src/app/main.gd")
var failures: Array[String] = []
var checks = 0
var app: Node

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		printerr("FAIL · " + description)

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for index in count: await physics_frame

func run() -> void:
	app = App.new()
	root.add_child(app)
	await process_frame
	await process_frame
	check(app.modal == "title", "normal title entry")
	check(not app.get_tree().quit_on_go_back, "Android Back is routed to in-game navigation instead of automatic process quit")
	app._load_menu()
	app._route("ui_cancel")
	check(app.modal == "title" and app.get_tree().paused, "cancelling title load returns to title without starting the preview world")
	# Replace a just-created preview before its deferred spawn check runs.
	app._new_world("00000000", "Fighter", false)
	app._begin()
	app._pause_menu()
	await frames(4)
	check(app.world.spawn_checked and app.session.data.tick == app.Session.START_TICK, "spawn validation finishes while the loading session is paused")
	app._close()
	await frames(15)
	check(app.world.player.is_on_floor(), "spawn settles on physical floor")
	var tick = app.session.data.tick
	app._route("inventory")
	await frames(6)
	check(app.session.data.tick == tick, "inventory freezes world clock")
	app._route("ui_cancel")
	await frames(6)
	check(app.session.data.tick > tick, "world resumes after menu")
	app.router.emulation = true
	app.router.emulated_keys[KEY_W] = true
	var start_z = app.world.player.position.z
	await frames(180)
	app.router.clear()
	check(app.world.player.position.z < start_z - 7, "ordinary walk through inn door")
	# Interaction must pass through the camera ray and scene collision, rather
	# than directly opening a named dialogue.
	var carter: Node3D = app.world.npcs.carter.node
	app.world.player.position = carter.position + Vector3(0, 0.1, 3)
	app.world.player.rotation.y = 0
	app.world.player.camera.rotation.x = -0.1
	await frames(2)
	app._route("interact")
	check(app.modal == "dialogue" and app.modal_subject == "carter", "camera ray reaches the actual carter")
	app._close()
	# A stationary enemy isolates contact from AI movement. One swing may only
	# damage it once, and solid geometry must obstruct the next swing.
	var enemy = app.world.enemies[0]
	enemy.set_physics_process(false)
	app.world.player.position = enemy.position + Vector3(0, 0.1, 2)
	app.world.player.rotation.y = 0
	app.world.player.camera.rotation.x = 0
	app.router.emulation = false
	await frames(2)
	var hp = enemy.hp
	app._route("primary")
	await frames(40)
	check(enemy.hp == hp - 18, "one melee hit per swing through the actual attack timeline")
	var wall = app.world.box(app.world.geometry, enemy.position + Vector3(0, 1.5, 1), Vector3(3, 3, 0.3), Color.GRAY)
	await frames(2)
	hp = enemy.hp
	app._route("heavy")
	await frames(60)
	check(enemy.hp == hp, "solid wall obstructs melee damage")
	wall.queue_free()
	app.router.guard_held = true
	hp = app.session.data.hp
	app.world.player.receive_damage(20, app.world.player.position + Vector3.FORWARD)
	var guarded_damage = hp - app.session.data.hp
	hp = app.session.data.hp
	app.world.player.receive_damage(20, app.world.player.position + Vector3.BACK)
	check(hp - app.session.data.hp > guarded_damage, "guard protects the front and leaves the rear exposed")
	app.router.clear()
	for profile in 2:
		app.chosen_seed = "%08X" % profile
		app._begin()
		await frames(10)
		var crossing: Vector3 = App.Session.Generator.position(app.session.manifest, "footbridge")
		app.world.player.position = Vector3(-19, 0.1, crossing.z)
		app.world.player.rotation.y = -PI / 2
		app.router.emulation = true
		app.router.emulated_keys[KEY_W] = true
		await frames(720)
		app.router.clear()
		check(app.world.player.position.x > 17, "walking bank to bank over alternate crossing profile " + str(profile))
		check(app.session.data.hp == app.session.max_hp(), "alternate crossing requires no jump or damage")
	app._portal("dungeon", Vector3(0, 0.1, 3))
	await frames(10)
	check(app.world.player.is_on_floor(), "dungeon entry floor")
	app.session.command("lantern")
	app.session.command("mechanism")
	app.world.player.position = Vector3(0, 0.1, -36)
	var branch_side = 1 if app.session.manifest.rooms[-1].x > 0 else -1
	app.world.player.rotation.y = -branch_side * PI / 2
	app.router.emulation = true
	app.router.emulated_keys[KEY_W] = true
	await frames(270)
	app.router.clear()
	check(abs(app.world.player.position.x) > 10, "physical return chamber doorway")
	check(app.world.navigation_ready, "navigation bake finishes")
	var saved_coin = app.session.data.coin
	app.session.data.space = "surface"
	app.session.data.position = [-111.7, -5.0, -43.0]
	app._new_world(app.session.manifest.seed, app.session.data.calling, false)
	await frames(30)
	check(app.world.player.position.distance_to(Vector3(-106, 0, -29)) < 2, "invalid loaded pose recovers to a safe approach")
	check(app.session.data.coin == saved_coin and app.session.data.lantern, "pose recovery preserves coin and quest possessions")
	app._pause_menu()
	app.get_tree().paused = false
	app.queue_free()
	await process_frame
	print("EMBERVALE_SCENE_RESULT " + JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
