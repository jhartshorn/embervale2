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
	app._begin()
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
	for profile in 2:
		app.chosen_seed = "%08X" % profile
		app._begin()
		await frames(10)
		var crossing: Vector3 = App.Session.Generator.position(app.session.manifest, "footbridge")
		app.world.player.position = Vector3(-19, 0.1, crossing.z)
		app.world.player.rotation.y = -PI / 2
		app.router.emulation = true
		app.router.emulated_keys[KEY_W] = true
		await frames(360)
		app.router.clear()
		check(app.world.player.position.x > 0, "walking alternate crossing profile " + str(profile))
		check(app.session.data.hp == app.session.max_hp(), "alternate crossing requires no jump or damage")
	app._portal("dungeon", Vector3(0, 0.1, 3))
	await frames(10)
	check(app.world.player.is_on_floor(), "dungeon entry floor")
	app.session.command("lantern")
	app.session.command("mechanism")
	app.world.player.position = Vector3(0, 0.1, -36)
	app.world.player.rotation.y = -PI / 2
	app.router.emulation = true
	app.router.emulated_keys[KEY_W] = true
	await frames(270)
	app.router.clear()
	check(app.world.player.position.x > 10, "physical return chamber doorway")
	check(app.world.navigation_ready, "navigation bake finishes")
	app._pause_menu()
	app.get_tree().paused = false
	app.queue_free()
	await process_frame
	print("EMBERVALE_SCENE_RESULT " + JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
