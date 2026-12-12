extends SceneTree
## Fast terrain and behaviour checks, independent of the renderer or save slots.
## Run Godot --headless --path . --script res://tests/authored_wildlife_suite.gd

const Geography := preload("res://src/world/authored_geography.gd")
const Terrain := preload("res://src/world/campaign_terrain.gd")
const Wildlife := preload("res://src/world/authored_wildlife.gd")

class Surface extends Node3D:
	var terrain: Node3D

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok: failures.append(note)


func _run() -> void:
	var geo := Geography.new()
	var terrain := Terrain.new()
	terrain.authored_geography = geo
	root.add_child(terrain)
	var surface := Surface.new()
	surface.terrain = terrain
	root.add_child(surface)
	var life := Wildlife.new()
	life.geography = geo
	surface.add_child(life)
	for region: String in geo.Layout.BIOMES:
		_check(not Wildlife.FAMILIES.get(region, []).is_empty(), "wildlife for " + region)
	var species := {}
	for i in Wildlife.HOMES.size():
		var home: Array = Wildlife.HOMES[i]
		var point: Vector2 = home[0]
		var local := surface.to_global(Vector3(point.x, 0, point.y))
		if maxf(absf(local.x), absf(local.z)) >= 1024.0:
			var shift := terrain.rebase(local)
			surface.position -= shift
			local -= shift
		terrain.update_chunks(local)
		life.update_nearby(point + Vector2(-4, 6), 540, "clear")
		_check(life._active.size() <= Wildlife.FAMILY_LIMIT, "bounded at " + str(point))
		var pack: Wildlife.Family = life._active.get(i)
		_check(pack != null and pack.kind == home[1] and pack.members.size() == home[2],
			"whole family on valid terrain at " + str(point))
		if pack == null: continue
		species[pack.kind] = true
		var lead := pack.members[0]
		var origin := lead.spot
		_check(pack.visual.global_position.is_equal_approx(surface.to_global(origin)),
			pack.kind + " keeps map coordinates after rebasing")
		for frame in 16: life.update_nearby(point, 541, "clear")
		_check(lead.spot.distance_to(origin) > 1.0, pack.kind + " responds to approach")
		var wet := geo.water_level(lead.spot.x, lead.spot.z)
		_check(is_equal_approx(lead.spot.y, wet) if pack.kind == "mallard" else lead.spot.y > wet,
			pack.kind + " stays in its habitat")
		for frame in 86: life.update_nearby(point + Vector2(12, 12), 545, "storm")
		_check(lead.spot.distance_to(origin) < 0.2, pack.kind + " returns to shelter")
		if i == 0:
			life.update_nearby(point + Vector2(8, 0), 1220, "mist")
			_check(is_instance_valid(life._swarm) and life._swarm.visible, "evening fireflies")
			life.update_nearby(point, 1220, "rain")
			_check(is_instance_valid(life._swarm) and not life._swarm.visible, "rain hides fireflies")
			life.update_nearby(point, 480, "clear")
			_check(not life._swarm.visible, "daylight hides fireflies")
		await process_frame
	_check(species.size() >= 10, "ten animal models at fixed locations")
	_check(life.find_children("*", "CollisionObject3D", true, false).is_empty(), "no blocking wildlife colliders")
	var still := Wildlife.new()
	still.geography = geo
	still.motion = 0.0
	surface.add_child(still)
	var last: int = Wildlife.HOMES.size() - 1
	var post: Vector2 = Wildlife.HOMES[last][0]
	still.update_nearby(post, 480, "clear")
	var animal: Wildlife.Animal = still._active[last].members[0]
	var at := animal.spot
	for frame in 25: still.update_nearby(post, 481, "clear")
	_check(animal.spot == at and still._coat.get_shader_parameter("motion") == 0.0, "motion off")
	surface.queue_free()
	terrain.queue_free()
	await process_frame
	for failure in failures: printerr("FAIL · " + failure)
	print("WILDLIFE · %d checks · %d failures" % [checks, failures.size()])
	quit(int(not failures.is_empty()))
