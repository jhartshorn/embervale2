extends SceneTree

const Atlas := preload("res://src/app/authored_atlas.gd")
const Minimap := preload("res://src/app/authored_minimap.gd")
const Map := preload("res://src/app/cartography.gd")
const Geography := preload("res://src/world/authored_geography.gd")

class TestWorld extends Node3D:
	const GROVES := []
	var surface: Node = self
	var player := Node3D.new()
	var active_area := "surface"
	var home: Node
	var doorways := {"doors": {}}
	var interior: Node = self
	var offset := Vector2.ZERO
	var exits := PackedVector2Array([Vector2(0, 2)])

	func global_map_point() -> Vector2:
		return Vector2(player.position.x, player.position.z) + offset

	func map_floors() -> Dictionary:
		return {"landing": [[-5, -5], [5, -5], [5, 5], [-5, 5]]}

	func exit_points() -> PackedVector2Array:
		return exits


var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, detail: String) -> void:
	if condition: return
	failures += 1
	printerr("FAIL: " + detail)


func run() -> void:
	var geography := Geography.new()
	var atlas := Atlas.new()
	atlas.geography = geography
	for site in geography.landmarks():
		atlas.player_point = site.point
		check(atlas.map_area().has_point(site.point), "Local sheet includes " + site.title)
	atlas.overview = true
	check(atlas.map_area() == geography.bounds(), "Whole valley uses the authored bounds")
	for size in [Vector2(1140, 480), Vector2(610, 146)]:
		var sheet := Map.sheet_rect(size, geography.bounds().size.aspect(), 1.4)
		check(Rect2(Vector2.ZERO, size).encloses(sheet) and sheet.has_area(), "Sheet fits at 140% text")
		check(size.x - sheet.end.x > 210.0, "Leave space for the key at 140% text")
	await check_inspection(atlas)
	atlas.free()

	var crossing := PackedVector2Array([Vector2(-20, 5), Vector2(16, 5)])
	var paths := Map.clip_paths([crossing], Rect2(0, 0, 10, 10))
	check(paths.size() == 1 and paths[0][0].distance_to(paths[0][1]) == 10.0, "Road crosses the entire crop")

	var world := TestWorld.new()
	root.add_child(world)
	world.add_child(world.player)
	var mini := Minimap.new()
	mini.geography = geography
	mini.size = Vector2.ONE * 172.0
	root.add_child(mini)
	world.player.position = Vector3(-400, 0, 100)
	world.offset = Vector2(400, -100)
	mini.track(world, {"position": Vector3(-380, 0, 125)})
	check(mini._point == Vector2.ZERO and mini._target == Vector2(20, 25), "Rebased guide stays aligned")
	check(not mini._roads.is_empty(), "Inn roads are in the local cache")
	world.home = world
	mini.track(world, {})
	check(not mini.visible, "Hide the outdoor compass inside a home")
	world.home = null
	world.active_area = "fane"
	world.player.position = Vector3.ZERO
	mini.track(world, {})
	check(mini.visible and mini._floors.size() == 1 and mini._exits == world.exits, "Use the interior floor plan")
	world.exits = PackedVector2Array([Vector2(0, 2), Vector2(3, -4)])
	mini._next_update = 0
	mini.track(world, {})
	check(mini._exits == world.exits, "Show the ladder when it opens while standing still")
	check(not mini._target.is_finite(), "No quest marker when the field guide is hidden")
	await process_frame
	world.free()
	mini.free()
	print("Authored cartography failures: ", failures)
	quit(1 if failures else 0)


func check_inspection(atlas: Control) -> void:
	atlas.player_point = Vector2(-1.6, 3.8)
	atlas.objective_id = "wayfarers_rest"
	atlas.size = Vector2(650, 217)
	atlas.text_scale = 1.4
	root.add_child(atlas)
	for overview in [false, true]:
		atlas.overview = overview
		await process_frame
		await process_frame
		var sites: Array = atlas.geography.landmarks().filter(func(site): return atlas.map_area().has_point(site.point))
		var titles := {}
		check(atlas.inspected.is_empty(), "Changing sheets clears the inspected name")
		for site in sites:
			atlas.browse(1)
			titles[atlas.inspected] = true
		for site in sites:
			check(titles.has(site.title), "At 140% text browsing reaches " + site.title)
		var pointer := InputEventMouseMotion.new()
		for marker in atlas._markers:
			pointer.position = marker.point
			atlas._gui_input(pointer)
			check(atlas.inspected == marker.title, "Pointing names " + marker.title)
		atlas.mouse_exited.emit()
		check(atlas.inspected.is_empty(), "Leaving the map clears pointer focus")

	# A few pixels at valley scale must not send the player the wrong way.
	for approach in [
		[Vector2(492, -30), "sunken_fane", "Sunken Fane", Vector2.LEFT],
		[Vector2(-570, 258), "saltfen_causeway", "Saltfen Causeway", Vector2.DOWN],
	]:
		atlas.player_point = approach[0]
		atlas.objective_id = approach[1]
		atlas.queue_redraw()
		await process_frame
		await process_frame
		var area: Rect2 = atlas.map_area()
		var sheet := Map.sheet_rect(atlas.size, area.size.aspect(), atlas.text_scale)
		var player: Vector2 = sheet.position + (atlas.player_point - area.position) * sheet.size / area.size
		var index: int = atlas._markers.find_custom(func(m): return m.title == approach[2])
		check(index >= 0 and player.direction_to(atlas._markers[index].point).dot(approach[3]) > 0.95,
			"An offset objective retains its bearing at " + approach[2])
