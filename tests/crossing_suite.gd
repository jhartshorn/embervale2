extends SceneTree

const App = preload("res://src/app/main.gd")
const Generator = preload("res://src/world/generator.gd")
const Layout = preload("res://src/world/settlement_layout.gd")
const CameraRouteInput = preload("res://tests/camera_route_input.gd")

var app: Node
var checks = 0
var failures = 0
var original_volume = 0.0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	checks += 1
	if condition: return
	failures += 1
	printerr("FAIL · " + description)

func frames(count: int) -> void:
	for frame in count: await physics_frame

func begin_muted() -> void:
	app.settings.volume = original_volume
	app._begin()
	app.settings.volume = 0.0
	app.audio.set_volume(0.0)

func set_player(position: Vector3, eastward: bool) -> void:
	app.router.clear()
	CameraRouteInput.use_for(app.world.player)
	app.world.player.position = position
	app.world.player.velocity = Vector3.ZERO
	app.world.player.rotation.y = -PI / 2.0 if eastward else PI / 2.0
	await frames(7)

func check_river_recovery() -> void:
	var world = app.world
	var session = app.session
	var z = 121.0
	var edges: Vector2 = world.River.edges(world.river_profile, z)
	session.data.position = [edges.x - 0.2, 0.05, z]
	session.defeat()
	session.data.hp -= 3
	# Preserve the cache from a real defeat path across both river recoveries.
	var cache: Dictionary = session.data.death_cache.duplicate(true)
	var possessions = [session.data.hp, session.data.coin, session.data.death_serial]
	for west in [true, false]:
		var edge = edges.x if west else edges.y
		var initial = Vector3(edge + (-1.4 if west else 1.4), 0.2, z)
		await set_player(initial, west)
		app.toast_label.text = ""
		app.router.emulated_keys[KEY_D if west else KEY_A] = true
		if not west:
			world.player.action("sprint")
			world.player.action("jump")
		for frame in 100:
			await physics_frame
			if app.toast_label.text.contains("strong current"): break
		app.router.clear()
		var shoreline: Vector3 = world.player.position
		check(app.world == world and app.toast_label.text.contains("strong current"), "entering the river recovers in place with a readable warning")
		check((shoreline.x < edges.x - 2.0 if west else shoreline.x > edges.y + 2.0) and absf(shoreline.z - z) < 0.1, "the current returns the capsule to the bank it left")
		check([session.data.hp, session.data.coin, session.data.death_serial] == possessions and session.data.death_cache == cache, "river recovery preserves quarter hearts, gold and the earlier cache")
	await set_player(Vector3(edges.x - 2.2, 0.1, z), true)
	check(world.focused().get("id", "") == "cache", "a fallen coin cache at the old bank edge remains reachable")
	app._route("interact")
	check(session.data.death_cache.is_empty() and session.data.coin == possessions[1] + cache.coin, "the bank cache can still be collected")
	session.data.hp = session.max_hp()

func check_approach(id: String, west: bool, expected: String) -> void:
	var crossing = Generator.position(app.session.manifest, id)
	await set_player(crossing + Vector3(-21.25 if west else 21.25, 0.1, 0), west)
	var focused: Dictionary = app.world.focused()
	check(focused.get("id", "") == expected, "%s offers the expected interaction from its %s approach" % [id, "west" if west else "east"])

func walk_span(id: String, west: bool, opened: bool) -> void:
	var crossing = Generator.position(app.session.manifest, id)
	var direction = 1.0 if west else -1.0
	await set_player(crossing + Vector3(direction * -19.6, 0.1, 0), west)
	app.router.emulated_keys[KEY_D if west else KEY_A] = true
	var player = app.world.player
	var starting_hp: int = app.session.data.hp
	var stayed_dry = true
	for frame in 500 if opened else 325:
		await physics_frame
		if app.world.player != player or player.position.y < -0.1:
			stayed_dry = false
			break
		if opened and player.position.x * direction > 18.0: break
	app.router.clear()
	check(stayed_dry and app.session.data.hp == starting_hp, "%s traversal stays dry and safe" % id)
	if stayed_dry:
		var x = player.position.x * direction
		check(x > 18.0 if opened else (x < -0.1 and x > -4.0), "%s %s the moving player capsule from the %s bank" % [id, "admits" if opened else "blocks", "west" if west else "east"])

func wagon_bounds() -> AABB:
	var cart: Node3D = app.world.cart
	var bounds = AABB()
	for mesh in cart.get_child(0).find_children("*", "MeshInstance3D", true, false):
		var relative: Transform3D = cart.global_transform.affine_inverse() * mesh.global_transform
		var part: AABB = relative * mesh.mesh.get_aabb()
		bounds = part if not bounds.has_volume() else bounds.merge(part)
	return bounds

func sweep_wagon(authority: String, backward: bool) -> void:
	var manifest: Dictionary = app.session.manifest
	var path = Layout.approach_path(manifest)
	var onward = Layout.cart_path(manifest, authority)
	path.append_array(onward.slice(1))
	if backward: path.reverse()
	var bounds = wagon_bounds()
	check(bounds.size.x > 1.8 and bounds.size.z > 3.0, "the swept hull includes wheels and the imported shafts")
	# Trim the hull below the axle so the ground and 5 cm shore lip can touch
	# the wheels. Test the complete width and length against scene colliders.
	var bottom = maxf(bounds.position.y, 0.1)
	var shape = BoxShape3D.new()
	shape.size = Vector3(bounds.size.x, bounds.end.y - bottom, bounds.size.z)
	var center = Vector3(bounds.get_center().x, bottom + shape.size.y / 2.0, bounds.get_center().z)
	var query = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	var physics: PhysicsDirectSpaceState3D = app.world.get_world_3d().direct_space_state
	var clear = true
	var last_heading = 0.0
	var collision_pose = Vector3.ZERO
	for index in range(1, path.size()):
		var a: Vector3 = path[index - 1]
		var b: Vector3 = path[index]
		var segment = b - a
		var heading = atan2(segment.x, segment.z)
		var steps = maxi(1, ceili(segment.length() / 0.35))
		var turn = angle_difference(last_heading, heading)
		var turn_steps = ceili(absf(turn) / deg_to_rad(7.5)) if index > 1 else 0
		for sample in range(-turn_steps, steps + 1):
			var angle = heading if sample >= 0 else heading + turn * float(sample) / turn_steps
			var location = a.lerp(b, maxf(0.0, float(sample)) / steps)
			var basis = Basis(Vector3.UP, angle)
			query.transform = Transform3D(basis, location + basis * center)
			if not physics.intersect_shape(query, 1).is_empty():
				clear = false
				collision_pose = location
				break
		if not clear: break
		last_heading = heading
	check(clear, "full wagon hull clears route and turns for %s (%s, %s) %s" % [authority, manifest.seed, "return" if backward else "delivery", "" if clear else str(collision_pose)])

func run() -> void:
	app = App.new()
	root.add_child(app)
	Engine.max_fps = 0
	original_volume = float(app.settings.volume)
	for profile in 2:
		app.chosen_seed = "%08X" % profile
		begin_muted()
		await frames(14)
		app.router.emulation = true
		check(app.session.manifest.profile == profile, "begin reference crossing profile %d" % profile)
		await check_river_recovery()
		await walk_span("footbridge", true, true)
		await walk_span("footbridge", false, true)
		await check_approach("causeway", true, "gate")
		app._route("interact")
		check(app.toast_label.text.contains("on this bank"), "western gate directions point to the nearby officer")
		await check_approach("causeway", false, "gate_east")
		app._route("interact")
		check(app.toast_label.text.contains("west bank") and app.toast_label.text.contains("south"), "eastern gate directions point to the officer and usable crossing")
		await walk_span("causeway", true, false)
		await walk_span("causeway", false, false)
		if profile == 0:
			await check_approach("bridge", true, "repair")
			await check_approach("bridge", false, "repair")
			app._route("interact")
			check(app.session.data.authority == "unsettled" and app.toast_label.text.contains("timber"), "repair from the east still requires supplies")
			await walk_span("bridge", true, false)
			await walk_span("bridge", false, false)
			# Loading a pre-gap pose inside the damaged section retreats to the
			# nearest bank while keeping the original journey and quest state.
			var crossing = Generator.position(app.session.manifest, "bridge")
			app.session.data.position = [1.7, 0.1, crossing.z]
			var session = app.session
			app._new_world(session.manifest.seed, session.data.calling, false)
			await frames(12)
			check(app.session == session and app.world.player.position.x > 15.0 and app.world.spawn_checked, "a legacy pose in the damaged gap resumes at the east bank")
			app.session.command("materials")
			await check_approach("bridge", false, "repair")
			app._route("interact")
			await frames(8)
			check(app.session.data.authority == "local" and app.world.crossing_guidance.bridge.repair.visible and not app.world.crossings.bridge.visible, "east-side repair bridges the physical gap and clears the barricades")
			await walk_span("bridge", true, true)
			await walk_span("bridge", false, true)
			sweep_wagon("repair", false)
			sweep_wagon("repair", true)
			# Separate new journey to exercise the alternate legal outcome.
			begin_muted()
			await frames(14)
		else:
			await check_approach("bridge", true, "gate")
			await check_approach("bridge", false, "gate_east")
		app.session.command("agreement")
		await frames(8)
		var freight = "causeway" if profile == 0 else "bridge"
		check(not app.world.crossings[freight].visible and app.world.crossing_guidance[freight].targets.all(
			func(area: Area3D): return area.collision_layer == 0),
			"hold agreement opens the freight route and clears gate prompts on both banks")
		await walk_span(freight, true, true)
		await walk_span(freight, false, true)
		sweep_wagon("hold", false)
		sweep_wagon("hold", true)
	print("CROSSINGS · %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
