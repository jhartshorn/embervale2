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
	var gates: Array[Vector4] = [Vector4(-5, -3, 5, -3)]

	func global_map_point() -> Vector2:
		return Vector2(player.position.x, player.position.z) + offset

	func map_floors() -> Dictionary:
		return {"landing": [[-5, -5], [5, -5], [5, 5], [-5, 5]]}

	func exit_points() -> PackedVector2Array:
		return exits

	func closed_gates() -> Array[Vector4]:
		return gates.duplicate()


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
	atlas.exploration = Atlas.Exploration.new()
	check_zoom(atlas)
	for site in geography.landmarks():
		atlas.exploration.reveal(site.point)
		atlas.player_point = site.point
		check(atlas.map_area().has_point(site.point), "Local sheet includes " + site.title)
	atlas.overview = true
	check(atlas.map_area().grow(0.01).encloses(atlas.exploration.bounds()), "World fits the discovered sites")
	for size in [Vector2(1140, 480), Vector2(610, 146)]:
		var sheet := Map.sheet_rect(size, Atlas.ASPECT, 1.4)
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
	check(mini._gates == world.gates, "Mark the closed shortcut on entry")
	world.gates.clear()
	mini._next_update = 0
	mini.track(world, {})
	check(mini._gates.is_empty(), "Remove a gate even if the player and marker stay put")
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


func check_zoom(atlas: Atlas) -> void:
	atlas.size = Vector2(1140, 480)
	atlas.exploration.reveal(atlas.player_point)
	atlas.overview = true
	var opening := atlas.map_area()
	check(is_equal_approx(opening.size.y, atlas.exploration.bounds().size.y)
		and opening.size.x < 200.0, "The opening reveals only the starting neighbourhood")
	atlas.zoom_by(0.001)
	atlas.pan_by(Vector2(900, -200))
	check(atlas.map_area() == opening, "Zoom and pan stop at the initial footprint")
	var frame := Rect2(100, 0, 100, 100)
	check(Atlas._bearing(frame, Vector2(10, 50), Vector2(85, 50)) == "W",
		"Panning east past the player and objective points west to recover them")
	check(Atlas._bearing(frame, Vector2(185, 90), Vector2(205, 0)) == "N",
		"With the player in view, bearings are relative to the player")
	atlas.exploration.reveal(Vector2(400, 0))
	var wider := atlas.map_area()
	check(wider.size.x > opening.size.x and is_equal_approx(wider.size.x, atlas.exploration.bounds().size.x),
		"Eastward exploration grows the maximum span")
	var sheet := Map.sheet_rect(atlas.size, Atlas.ASPECT, atlas.text_scale)
	var pivot := Vector2(0.3, 0.5)
	atlas.zoom_by(1.713, sheet.position + sheet.size * pivot)
	var area := atlas.map_area()
	check(is_equal_approx(area.size.y, wider.size.y / 1.713) and not atlas.overview,
		"World accepts fractional zoom")
	check((wider.position + pivot * wider.size).is_equal_approx(area.position + pivot * area.size),
		"The point under the cursor remains fixed")
	atlas.pan_by(Vector2(200, 0))
	check(is_equal_approx(atlas.map_area().end.x, wider.end.x), "Panning stops at explored ground")
	atlas.zoom_by(10000)
	check(is_equal_approx(atlas.map_area().size.y, Atlas.MIN_HEIGHT), "Extreme zoom remains usable")
	atlas.zoom_by(0.00001)
	check(atlas.overview and atlas.map_area().is_equal_approx(wider), "Zoom out to the explored area only")
	atlas.overview = false
	check(atlas.map_area().has_point(atlas.player_point), "Nearby recentres on the player")


func check_inspection(atlas: Atlas) -> void:
	atlas.player_point = Vector2(-1.6, 3.8)
	atlas.objective_id = "wayfarers_rest"
	atlas.objective_point = Vector2.ZERO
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
			if marker.get("hidden", false): continue
			pointer.position = marker.point
			atlas._gui_input(pointer)
			check(atlas.inspected == marker.title, "Pointing names " + marker.title)
		atlas.mouse_exited.emit()
		check(atlas.inspected.is_empty(), "Leaving the map clears pointer focus")

	# The visible area can contain black gaps between visits. Neither the key
	# nor a pointer or shoulder button should give away what is in a gap.
	atlas.exploration = Atlas.Exploration.new()
	atlas.exploration.reveal(Vector2.ZERO)
	atlas.exploration.reveal(Vector2(480, -30))
	atlas.player_point = Vector2(141, 45)
	atlas.objective_id = "river_bridge"
	atlas.objective_point = Vector2(146.6, 50.45)
	atlas.side_id = "larchglass_grove"
	atlas.overview = true
	await process_frame
	await process_frame
	var area := atlas.map_area()
	check(not area.has_point(Vector2(-1400, -389)), "A distant story never expands World")
	check(not atlas._markers.any(func(m): return m.title in ["Alder Bridge", "Ashspine Pass", "Larchglass Grove"]),
		"Unvisited locations cannot be inspected or browsed")
	var index := atlas._markers.find_custom(func(m): return m.kind == "objective")
	var sheet := Map.sheet_rect(atlas.size, area.size.aspect(), atlas.text_scale)
	var exact := sheet.position + (atlas.objective_point - area.position) * sheet.size / area.size
	check(index >= 0 and atlas._markers[index].point.is_equal_approx(exact),
		"Keep the quest dot on the exact interaction, even within a few pixels of the player")
	check(not atlas._markers.any(func(m): return m.kind == "story"), "No false dot pinned to the sheet edge")
	atlas.exploration.reveal(atlas.player_point)
	atlas.side_id = "wayfarers_rest"
	atlas.side_points = PackedVector2Array([Vector2(-5, -8)])
	atlas.queue_redraw()
	await process_frame
	await process_frame
	area = atlas.map_area()
	var side := atlas._markers.find_custom(func(m): return m.kind == "story")
	var story := sheet.position + (atlas.side_points[0] - area.position) * sheet.size / area.size
	check(side >= 0 and atlas._markers[side].point.is_equal_approx(story), "Pin the selected story at its interaction")
	check(atlas._markers.any(func(m): return m.title == "Alder Bridge"), "Travel reveals the location name")
	for step in atlas._markers.size():
		atlas.browse(1)
		if atlas.inspected == atlas._markers[side].title: break
	for step in 20: atlas.zoom_by(Atlas.ZOOM_STEP)
	check(atlas.map_area().get_center().is_equal_approx(atlas.side_points[0]),
		"Repeated zoom keeps a selected regional point in view across empty ground")
	atlas.overview = true
	await process_frame
	await process_frame
	atlas.browse(1)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.position = sheet.get_center()
	wheel.pressed = true
	atlas._gui_input(wheel)
	check(atlas.inspected.is_empty() and atlas.map_area().size.x < area.size.x,
		"Wheel zoom also clears stale inspection targets")

	# Two quests can share a location, and a story can offer two choices.
	atlas.side_id = atlas.objective_id
	atlas.side_points = PackedVector2Array([Vector2(134, 46), Vector2(146, 46)])
	atlas.overview = true
	await process_frame
	await process_frame
	var browsed := {}
	for marker in atlas._markers:
		atlas.browse(1)
		browsed[atlas.inspected] = true
	check(browsed.size() == atlas._markers.size() and browsed.has("Main quest")
		and browsed.has("Regional story") and browsed.has("Regional story (2)"),
		"Shared quest sites and choice points each have their own focus and caption")
