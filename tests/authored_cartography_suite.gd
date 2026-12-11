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

	func global_map_point() -> Vector2:
		return Vector2(player.position.x, player.position.z) + offset

	func map_floors() -> Dictionary:
		return {"landing": [[-5, -5], [5, -5], [5, 5], [-5, 5]]}

	func anchor(_id: String) -> Vector3:
		return Vector3(0, 0, 2)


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
	check(mini.visible and mini._floors.size() == 1 and mini._exit == Vector2(0, 2), "Use the interior floor plan")
	check(not mini._target.is_finite(), "No quest marker when the field guide is hidden")
	await process_frame
	world.free()
	mini.free()
	print("Authored cartography failures: ", failures)
	quit(1 if failures else 0)
