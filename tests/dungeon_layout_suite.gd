extends "res://tests/authored_campaign_suite.gd"
## Revisit the optional routes with no enemies. Use normal walking input and
## check the closed map segments against collision before and after an unlock.

const ROUTES := {
	"fane": [Quest.SUNKEN_FANE, 1, [
		Vector2(0, 8.5), Vector2(-13, 8.5), Vector2(-13, 3.4), Vector2(-23, 3.4),
		Vector2(-25, 1), Vector2(-25, -9), Vector2(-23, -11.65), Vector2(-15, -11.65),
		Vector2(-13, -18.4), Vector2(3, -18.4)]],
	"hush": [Quest.HUSH_LAMP_FOCUS, 1, [
		Vector2(0, 9.8), Vector2(-8.5, 9.8), Vector2(-16.2, -1.5), Vector2(-19, -7),
		Vector2(-19, -10), Vector2(-21.4, -19.0), Vector2(-19, -29), Vector2(-6, -29),
		Vector2(-1, -25)]],
	"sea_gate": [Quest.SEA_GATE_PRIME, 0, [
		Vector2(0, -5), Vector2(5.5, -5), Vector2(5.5, -18), Vector2(23.5, -18), Vector2(23.5, -30)]],
	"pressure_gallery": [Quest.PRESSURE_GALLERY_INTAKE, 2, [
		Vector2(0, -1), Vector2(-17, -1), Vector2(-17, -7), Vector2(-23, -7), Vector2(-23, -27),
		Vector2(0, -27), Vector2(0, -40), Vector2(0, -66), Vector2(-12, -66), Vector2(-12, -91),
		Vector2(6, -91), Vector2(6, -86.8), Vector2(6, -91), Vector2(32, -91), Vector2(32, -108),
		Vector2(12, -108), Vector2(12, -134), Vector2(6, -134), Vector2(6, -155),
		Vector2(-32, -155), Vector2(17, -155), Vector2(6, -155), Vector2(6, -182)]],
	"headworks": [Quest.HEADWORKS_THRESHOLD, 0, [
		Vector2(0, -3), Vector2(7.5, -3), Vector2(7.5, -20), Vector2(24, -20)]],
	"headworks_hush": [Quest.HEADWORKS_HUSH_REFLECTOR, 2, [
		Vector2(0, 15), Vector2(-16.7, 15), Vector2(-16.7, 3.5), Vector2(-22, 3.5),
		Vector2(-22, -28), Vector2(-11, -28), Vector2(-11, -6)]],
}


func _run() -> void:
	var directory := OS.get_cache_dir().path_join("embervale-layouts-%d" % OS.get_process_id())
	var app := App.new()
	root.add_child(app)
	app.authored_store = ReplayStore.new(directory.path_join("story"))
	app.store = LegacyStore.new(directory.path_join("legacy"))
	await process_frame
	var save := Session.new()
	save.quest.stage = Quest.SUNKEN_FANE
	save.enter_area("fane", "entry")
	app._launch_handcrafted(save, app.authored_store.new_slot())
	var game: Node = app.authored
	await _frames(14)
	for area: String in ROUTES:
		await _visit(game, area, ROUTES[area])
	app.queue_free()
	await _frames(5)
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("DUNGEON LAYOUTS · %d checks · %d failures" % [checks, failures.size()])
	quit(int(not failures.is_empty()))


func _visit(game: Node, area: String, route_data: Array) -> void:
	game.settings.bob = 0.0
	game.session.quest = {"stage": route_data[0], "version": Quest.VERSION}
	game.session.enter_area(area, "entry")
	game._mount_world()
	await _frames(14)
	var world: Node3D = game.world
	var room: Node3D = world.interior
	var closed: Array[Vector4] = room.closed_gates()
	_check(closed.size() == route_data[1], area + " marks all closed gates")
	_check_gates(room, closed, true)
	_check_motion(room, false)
	game.settings.bob = 1.0
	await _frames(2)
	_check_motion(room, true)
	game.settings.bob = 0.0
	await _frames(2)
	_check_motion(room, false)
	game.session.quest = {"stage": Quest.COMPLETE, "version": Quest.VERSION, "charter": "watch"}
	game.session.data.lantern = true
	world.update_quest()
	await _frames(3)
	_check(room.closed_gates().is_empty(), area + " removes unlocked bars")
	_check_gates(room, closed, false)
	if area == "headworks_hush":
		var water := room.get_node("FloodWater") as MeshInstance3D
		var pads := water.get_node("InteriorDrum") as MultiMeshInstance3D
		var height := pads.to_global(pads.multimesh.get_instance_transform(0).origin).y
		_check(water.position.y < -2 and absf(height - water.position.y) < 0.05, "lilies float on the drained court")
	var path: Array[Vector2] = []
	path.assign(route_data[2])
	await _walk_route(world.player, path, area)
	path.reverse()
	await _walk_route(world.player, path, area + " return")


func _check_gates(room: Node3D, gates: Array[Vector4], blocked: bool) -> void:
	var space := room.get_world_3d().direct_space_state
	for segment in gates:
		var a := Vector2(segment.x, segment.y)
		var b := Vector2(segment.z, segment.w)
		var normal := a.direction_to(b).orthogonal()
		var offset := Vector3(normal.x, 0, normal.y)
		var mid := Vector3((a.x + b.x) / 2.0, 0, (a.y + b.y) / 2.0)
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			mid - offset + Vector3.UP * 6, mid - offset + Vector3.DOWN * 3, 1))
		if not _check(not ground.is_empty(), room.space_id + " has a floor at " + str(mid)): continue
		mid.y = ground.position.y + 1.0
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(mid - offset, mid + offset, 1))
		_check(wall.is_empty() != blocked, room.space_id + " collision matches the map at " + str(mid))


func _check_motion(room: Node3D, moving: bool) -> void:
	var seen := 0
	for mesh: GeometryInstance3D in room.find_children("*", "GeometryInstance3D", true, false):
		var surface := mesh.material_override as ShaderMaterial
		if not surface or surface.shader.resource_path.get_file() not in [
				"dungeon_water.gdshader", "dungeon_glow.gdshader", "dungeon_veil.gdshader"]:
			continue
		seen += 1
		_check(surface.get_shader_parameter("motion") == float(moving), room.space_id + " motion setting")
	_check(seen == (2 if room.space_id == "hush" else 3), room.space_id + " animated surfaces")
	if room.space_id in ["headworks", "headworks_hush"]:
		_check(room.is_processing() == moving, room.space_id + " millwheel")
