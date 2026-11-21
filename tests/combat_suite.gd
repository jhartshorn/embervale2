extends SceneTree

# Input-driven Fane combat integration. The only travel shortcut is placing a
# newly created character at the normal dungeon entry; movement, facing,
# attacking, blocking and interactions are sent through the input router.
const App = preload("res://src/app/main.gd")
var app: Node
var checks = 0
var failures: Array[String] = []
var keys: Dictionary = {}

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(description)
		printerr("FAIL · " + description)

func key(code: Key, pressed: bool) -> void:
	if bool(keys.get(code, false)) == pressed: return
	keys[code] = pressed
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	app._input(event)

func release_all() -> void:
	for code in keys.keys(): key(code, false)

func tap(code: Key) -> void:
	key(code, true)
	key(code, false)

func frames(n: int) -> void:
	for i in n: await physics_frame

func _initialize() -> void:
	call_deferred("run")

func go_to(x: float, z: float, timeout: int = 900) -> bool:
	for i in timeout:
		var player = app.world.player
		if app.session.data.space != "dungeon": break
		var delta = Vector2(x-player.position.x, z-player.position.z)
		if delta.length() < 0.8:
			release_all()
			await frames(6)
			return true
		key(KEY_A, delta.x < -0.4)
		key(KEY_D, delta.x > 0.4)
		key(KEY_W, delta.y < -0.4)
		key(KEY_S, delta.y > 0.4)
		await physics_frame
	release_all()
	return false

func heal_with_inventory() -> bool:
	release_all()
	var before: int = app.session.data.hp
	var potions: int = app.session.data.potions
	tap(KEY_L)
	await process_frame
	await process_frame
	if app.modal != "character": return false
	# The healing draught is the first focused control on the inventory tab.
	tap(KEY_K)
	await process_frame
	await process_frame
	tap(KEY_L)
	await process_frame
	return app.session.data.hp > before and app.session.data.potions == potions - 1

func fight(id: String, calling: String) -> bool:
	var target: Node3D
	for e in app.world.enemies:
		if e.id == id: target = e
	if target == null: return false
	var strikes = 0
	var warnings = 0
	var observed_attack = false
	for tick in 1800:
		if app.session.data.space != "dungeon" or not is_instance_valid(target): break
		if target.hp <= 0: break
		if int(app.session.data.hp) <= 5 and int(app.session.data.potions) > 0:
			var healed = await heal_with_inventory()
			check(healed, calling + " heals through the inventory")
		var player = app.world.player
		var delta: Vector3 = target.global_position - player.global_position
		var distance = Vector2(delta.x, delta.z).length()
		if target.phase == "windup" and target.telegraph.visible: warnings += 1
		# Look with the emulated right stick while movement closes the distance.
		key(KEY_UP, delta.z < -0.2 and absf(delta.z) >= absf(delta.x))
		key(KEY_DOWN, delta.z > 0.2 and absf(delta.z) >= absf(delta.x))
		key(KEY_LEFT, delta.x < -0.2 and absf(delta.x) > absf(delta.z))
		key(KEY_RIGHT, delta.x > 0.2 and absf(delta.x) > absf(delta.z))
		var desired = 1.65 if calling == "Fighter" else 6.5
		var move = distance > desired
		key(KEY_A, move and delta.x < -0.5)
		key(KEY_D, move and delta.x > 0.5)
		key(KEY_W, move and delta.z < -0.5)
		key(KEY_S, move and delta.z > 0.5)
		key(KEY_Z, target.phase == "windup" and distance < 2.5)
		if tick % 52 == 0 and distance < (2.15 if calling == "Fighter" else 13.0):
			tap(KEY_X)
			strikes += 1
		if player.attack_tick >= 0: observed_attack = true
		await physics_frame
	release_all()
	if calling == "Fighter": check(warnings > 0, calling + " sees " + id + " attack warning")
	check(strikes > 0 and observed_attack, calling + " uses normal attack control against " + id)
	return app.session.data.kills.has(id)

func run_calling(calling: String) -> void:
	app.chosen_seed = "00000000"
	app.chosen_calling = calling
	app._begin()
	await frames(12)
	app._portal("dungeon", Vector3(0, 0.1, 3))
	await frames(15)
	app.router.emulation = true
	check(await go_to(0, -15.8), calling + " walks from Fane entry to lantern")
	# Face north and interact with the actual lantern pedestal.
	key(KEY_UP, true)
	await frames(2)
	key(KEY_UP, false)
	tap(KEY_K)
	await frames(3)
	check(app.session.data.lantern, calling + " acquires lantern through normal interaction")
	var first = await fight("fane/skirmisher", calling)
	check(first, calling + " defeats Fane skirmisher with ordinary controls")
	if not first: return
	check(await go_to(2, -15.5), calling + " moves aside of lantern pedestal")
	check(await go_to(2, -21.0), calling + " walks past lantern pedestal")
	check(await go_to(0, -36.0), calling + " walks to the Fane mechanism")
	var branch_side = 1 if app.session.manifest.rooms[-1].x > 0 else -1
	key(KEY_RIGHT if branch_side < 0 else KEY_LEFT, true)
	await frames(2)
	key(KEY_RIGHT if branch_side < 0 else KEY_LEFT, false)
	tap(KEY_K)
	await frames(3)
	check(app.session.data.mechanism, calling + " opens archive with normal interaction")
	if not app.session.data.mechanism: return
	var second = await fight("fane/guardian", calling)
	check(second, calling + " defeats Fane guardian with ordinary controls")
	if not second: return
	check(await go_to(0, -71.5), calling + " walks into the archive")
	key(KEY_UP, true)
	await frames(2)
	key(KEY_UP, false)
	# Stop based on the real interaction focus, rather than relying on the
	# movement helper's loose tolerance at the edge of the 3.8 m range.
	for attempt in 30:
		if app.world.focused().get("id", "") == "register": break
		key(KEY_W, true)
		await physics_frame
	key(KEY_W, false)
	await frames(2)
	check(app.world.focused().get("id", "") == "register", calling + " can focus the archive register")
	tap(KEY_K)
	await frames(3)
	check(app.session.data.evidence.has("register"), calling + " reads the archive register")
	if not app.modal.is_empty(): tap(KEY_L)
	check(await go_to(2, -21.0), calling + " returns towards the entrance")
	check(await go_to(2, -15.5), calling + " passes the lantern on the return")
	check(await go_to(0, 3.5), calling + " walks back to Fane entrance")
	key(KEY_DOWN, true)
	await frames(2)
	key(KEY_DOWN, false)
	tap(KEY_K)
	await frames(10)
	check(app.session.data.space == "surface", calling + " exits Fane through the entrance")

func run() -> void:
	app = App.new()
	root.add_child(app)
	await process_frame
	await run_calling("Fighter")
	release_all()
	await run_calling("Mage")
	release_all()
	paused = false
	app.queue_free()
	await process_frame
	print("COMBAT_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
